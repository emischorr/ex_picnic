defmodule Picnic.Auth do
  @moduledoc """
  Login, password hashing, and the two-factor handshake.

  Picnic's login endpoint expects the password as an **MD5 hex digest** —
  that is Picnic's scheme, not this library's choice; MD5 offers no real
  protection and the value should be treated exactly like the plaintext
  password. `hash_password/1` also accepts an already-hashed value, and a
  previously obtained token can skip login entirely via
  `Picnic.Client.new(auth_token: token)`.

  The auth token is returned by the API in the `x-picnic-auth` response
  header and stored on the client struct; subsequent requests send it
  automatically.

  ## Two-factor authentication

  Accounts with 2FA enabled don't log in invisibly. `login/4` returns
  `{:error, %Picnic.Error{category: :auth, reason: :two_factor_required}}` —
  note that it hands back an *error*, not a client. The error carries the
  provisional client needed to finish the handshake, so feed the login result
  straight into the 2FA calls:

      result = Picnic.login(client, email, password)
      # {:error, %Picnic.Error{reason: :two_factor_required}}

      :ok = Picnic.Auth.generate_2fa(result)
      {:ok, client} = Picnic.Auth.verify_2fa(result, code_from_sms)

  Pass `send_2fa: true` to have `login/4` request the code itself, which
  collapses the flow to two steps. It is opt-in because sending a code is a
  side effect — the default keeps one login to one request, and leaves the
  delivery channel your choice:

      result = Picnic.login(client, email, password, send_2fa: true)
      {:ok, client} = Picnic.Auth.verify_2fa(result, code_from_sms)

  The provisional token is also on the error as `error.raw.auth_token`, for
  callers who need to carry it across processes rather than pipe the result.
  """

  alias Picnic.{Client, Error, HTTP}

  @auth_header "x-picnic-auth"

  @doc """
  MD5-hashes a plaintext password into the lowercase hex digest Picnic's
  login endpoint expects. A value that already looks like an MD5 digest
  (32 hex characters) is passed through unchanged, so pre-hashed secrets can
  be stored instead of plaintext.
  """
  @spec hash_password(String.t()) :: String.t()
  def hash_password(password) when is_binary(password) do
    if Regex.match?(~r/\A[0-9a-fA-F]{32}\z/, password) do
      String.downcase(password)
    else
      :md5 |> :crypto.hash(password) |> Base.encode16(case: :lower)
    end
  end

  @typedoc """
  Anything `generate_2fa/2` and `verify_2fa/2` accept: a client, or the result
  of `login/4` passed through unopened.
  """
  @type resumable :: Client.t() | {:ok, Client.t()} | {:error, Error.t()}

  @doc """
  Logs in and returns a client carrying the auth token.

  Returns `{:error, %Picnic.Error{category: :auth, reason: :two_factor_required}}`
  when the account needs a second factor; pipe that result into
  `generate_2fa/2` and `verify_2fa/2` to finish the handshake.

  ## Options

    * `:send_2fa` — request the second-factor code as part of logging in,
      instead of leaving `generate_2fa/2` to the caller. Defaults to `false`.
    * `:channel` — delivery channel for that code, default `"SMS"`. Only used
      with `send_2fa: true`.
  """
  @spec login(Client.t(), String.t(), String.t(), keyword()) ::
          {:ok, Client.t()} | {:error, Error.t()}
  def login(%Client{} = client, email, password, opts \\ []) do
    payload = %{
      key: email,
      secret: hash_password(password),
      client_id: client.config.client_id
    }

    case HTTP.response(client, :post, "/user/login", json: payload) do
      {:ok, resp} -> handle_login(client, resp, opts)
      {:error, error} -> {:error, error}
    end
  end

  @doc """
  Requests a second-factor code to be sent. Options: `:channel` (default `"SMS"`).

  Takes either a client carrying the provisional token or the `login/4` result
  that carries it — see the module documentation. Any other error is returned
  unchanged, so a failed login propagates rather than being masked.
  """
  @spec generate_2fa(resumable(), keyword()) :: :ok | {:error, Error.t()}
  def generate_2fa(client_or_result, opts \\ [])

  def generate_2fa(%Client{} = client, opts) do
    channel = Keyword.get(opts, :channel, "SMS")

    case HTTP.request(client, :post, "/user/2fa/generate", json: %{channel: channel}) do
      {:ok, _body} -> :ok
      {:error, error} -> {:error, error}
    end
  end

  def generate_2fa({:error, %Error{} = error}, opts) do
    case two_factor_client(error) do
      nil -> {:error, error}
      client -> generate_2fa(client, opts)
    end
  end

  def generate_2fa({:ok, %Client{}}, _opts) do
    {:error,
     %Error{
       category: :auth,
       reason: :no_second_factor_pending,
       message: "login succeeded without requiring a second factor"
     }}
  end

  @doc """
  Verifies a second-factor code and returns the fully authenticated client.

  Like `generate_2fa/2`, takes a client or the `login/4` result. A login that
  needed no second factor passes through as `{:ok, client}`, so the call is
  safe to leave in a pipeline; any other error is returned unchanged.
  """
  @spec verify_2fa(resumable(), String.t()) :: {:ok, Client.t()} | {:error, Error.t()}
  def verify_2fa(%Client{} = client, code) do
    case HTTP.raw_request(client, :post, "/user/2fa/verify", json: %{otp: code}) do
      {:ok, resp} ->
        case auth_token(resp) do
          nil -> {:ok, client}
          token -> {:ok, Client.put_token(client, token)}
        end

      {:error, error} ->
        {:error, error}
    end
  end

  def verify_2fa({:error, %Error{} = error}, code) do
    case two_factor_client(error) do
      nil -> {:error, error}
      client -> verify_2fa(client, code)
    end
  end

  def verify_2fa({:ok, %Client{} = client}, _code), do: {:ok, client}

  defp handle_login(client, resp, opts) do
    cond do
      two_factor_required?(resp.body) ->
        {:error, two_factor_error(client, resp, opts)}

      not success?(resp) ->
        {:error, HTTP.status_error(resp)}

      token = auth_token(resp) ->
        {:ok, Client.put_token(client, token)}

      true ->
        {:error,
         %Error{
           category: :auth,
           reason: :missing_token,
           status: resp.status,
           message: "login response did not include an #{@auth_header} header",
           raw: resp.body
         }}
    end
  end

  # The 2FA branch is checked before the status is classified: Picnic may answer
  # the challenge with a non-success status, and reducing that to a plain HTTP
  # error would discard the provisional token the handshake needs.
  defp two_factor_error(client, resp, opts) do
    token = auth_token(resp)

    error = %Error{
      category: :auth,
      reason: :two_factor_required,
      status: resp.status,
      message:
        "two-factor authentication required; pass this result to " <>
          "Picnic.Auth.generate_2fa/2 and verify_2fa/2",
      raw: %{body: resp.body, auth_token: token, client: Client.put_token(client, token)}
    }

    if Keyword.get(opts, :send_2fa, false), do: send_code(error, opts), else: error
  end

  defp send_code(%Error{} = error, opts) do
    case generate_2fa({:error, error}, opts) do
      :ok ->
        error

      {:error, %Error{} = failure} ->
        %{
          error
          | message: error.message <> "; sending the code failed: #{Exception.message(failure)}",
            raw: Map.put(error.raw, :generate_error, failure)
        }
    end
  end

  defp two_factor_client(%Error{reason: :two_factor_required, raw: %{client: %Client{} = client}}) do
    client
  end

  defp two_factor_client(%Error{}), do: nil

  defp success?(%Req.Response{status: status}), do: status in 200..299

  defp two_factor_required?(%{"second_factor_authentication_required" => true}), do: true
  defp two_factor_required?(_body), do: false

  defp auth_token(resp) do
    case Req.Response.get_header(resp, @auth_header) do
      [token | _rest] -> token
      [] -> nil
    end
  end
end
