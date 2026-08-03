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

  Accounts with 2FA enabled don't log in invisibly. `login/3` returns
  `{:error, %Picnic.Error{category: :auth, reason: :two_factor_required}}`;
  the error's `:raw` map holds the provisional `:auth_token` needed for the
  verification calls:

      {:error, %Picnic.Error{reason: :two_factor_required} = error} =
        Picnic.login(client, email, password)

      client = Picnic.Client.put_token(client, error.raw.auth_token)
      :ok = Picnic.Auth.generate_2fa(client)
      {:ok, client} = Picnic.Auth.verify_2fa(client, code_from_sms)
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

  @doc """
  Logs in and returns a client carrying the auth token.

  Returns `{:error, %Picnic.Error{category: :auth, reason: :two_factor_required}}`
  when the account needs a second factor — see the module documentation for
  completing that flow.
  """
  @spec login(Client.t(), String.t(), String.t()) :: {:ok, Client.t()} | {:error, Error.t()}
  def login(%Client{} = client, email, password) do
    payload = %{
      key: email,
      secret: hash_password(password),
      client_id: client.config.client_id
    }

    case HTTP.raw_request(client, :post, "/user/login", json: payload) do
      {:ok, resp} -> handle_login(client, resp)
      {:error, %Error{category: :auth, raw: body} = error} -> {:error, refine_2fa(error, body)}
      {:error, error} -> {:error, error}
    end
  end

  @doc """
  Requests a second-factor code to be sent. Options: `:channel` (default `"SMS"`).

  The client must carry the provisional token from the failed login — see the
  module documentation.
  """
  @spec generate_2fa(Client.t(), keyword()) :: :ok | {:error, Error.t()}
  def generate_2fa(%Client{} = client, opts \\ []) do
    channel = Keyword.get(opts, :channel, "SMS")

    case HTTP.request(client, :post, "/user/2fa/generate", json: %{channel: channel}) do
      {:ok, _body} -> :ok
      {:error, error} -> {:error, error}
    end
  end

  @doc """
  Verifies a second-factor code and returns the fully authenticated client.
  """
  @spec verify_2fa(Client.t(), String.t()) :: {:ok, Client.t()} | {:error, Error.t()}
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

  defp handle_login(client, resp) do
    cond do
      two_factor_required?(resp.body) ->
        {:error,
         %Error{
           category: :auth,
           reason: :two_factor_required,
           status: resp.status,
           message:
             "two-factor authentication required; call Picnic.Auth.generate_2fa/2 " <>
               "and verify_2fa/2 with the token in this error's :raw",
           raw: %{body: resp.body, auth_token: auth_token(resp)}
         }}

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

  defp refine_2fa(error, body) do
    if two_factor_required?(body) do
      %{error | reason: :two_factor_required, message: "two-factor authentication required"}
    else
      error
    end
  end

  defp two_factor_required?(%{"second_factor_authentication_required" => true}), do: true
  defp two_factor_required?(_body), do: false

  defp auth_token(resp) do
    case Req.Response.get_header(resp, @auth_header) do
      [token | _rest] -> token
      [] -> nil
    end
  end
end
