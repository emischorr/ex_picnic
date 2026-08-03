defmodule Picnic.HTTP do
  @moduledoc """
  The single HTTP chokepoint.

  This is the only module in the library that talks to `Req`. Auth, every
  resource module, and the session layer all route through it, which keeps
  request building, error mapping, and telemetry in exactly one place — the
  seam that makes offline testing and API-drift handling tractable.

  ## Telemetry

  Every request emits a `:telemetry` span:

    * `[:picnic, :request, :start]` — measurements: `:system_time`;
      metadata: `:method`, `:path`
    * `[:picnic, :request, :stop]` — measurements: `:duration`;
      metadata adds `:status` and, on failure, `:error` (the error category)
    * `[:picnic, :request, :exception]` — if the request raised
  """

  alias Picnic.{Client, Error}

  @type method :: :get | :post | :put | :patch | :delete
  @type result :: {:ok, term()} | {:error, Error.t()}

  @doc """
  Executes a request and returns the decoded body.

  `opts` is passed to `Req` after `:method` and `:url` are set, so anything
  `Req.request/1` accepts works here — most usefully `:json` for a request
  body and `:params` for query parameters.

  Success is `{:ok, body}` where `body` is the decoded JSON (a map or list),
  or `nil` for an empty body. All failures map onto `Picnic.Error` categories;
  see that module.
  """
  @spec request(Client.t(), method(), String.t(), keyword()) :: result()
  def request(client, method, path, opts \\ []) do
    with {:ok, resp} <- raw_request(client, method, path, opts) do
      decoded_body(resp)
    end
  end

  @doc """
  Like `request/4` but returns the full `Req.Response` on success, for the
  rare caller that needs response headers (login reads the auth token from
  the `x-picnic-auth` header).
  """
  @spec raw_request(Client.t(), method(), String.t(), keyword()) ::
          {:ok, Req.Response.t()} | {:error, Error.t()}
  def raw_request(%Client{} = client, method, path, opts \\ []) do
    with {:ok, resp} <- response(client, method, path, opts) do
      if success?(resp), do: {:ok, resp}, else: {:error, status_error(resp)}
    end
  end

  @doc """
  Like `raw_request/4` but hands back the response for *any* HTTP status,
  leaving classification to the caller; only transport and decoding failures
  become errors.

  Login needs this: Picnic can signal "second factor required" with a
  non-success status while still returning the provisional token in the
  `x-picnic-auth` header, and that token is unrecoverable once the response has
  been reduced to an error. Classify what you get back with `status_error/1`.
  """
  @spec response(Client.t(), method(), String.t(), keyword()) ::
          {:ok, Req.Response.t()} | {:error, Error.t()}
  def response(%Client{} = client, method, path, opts \\ []) do
    req =
      client.req
      |> put_auth(client)
      |> Req.merge([method: method, url: path] ++ opts)

    metadata = %{method: method, path: path}

    :telemetry.span([:picnic, :request], metadata, fn ->
      result = req |> Req.request() |> handle_result()
      {result, stop_metadata(metadata, result)}
    end)
  end

  @doc """
  Maps a non-success response onto the matching `Picnic.Error` category. Pairs
  with `response/4` for callers that classify a response themselves.
  """
  @spec status_error(Req.Response.t()) :: Error.t()
  def status_error(%Req.Response{status: 401} = resp) do
    error(:auth, :unauthorized, resp, "authentication failed (401)")
  end

  def status_error(%Req.Response{status: 403} = resp) do
    error(:auth, :forbidden, resp, "access denied (403)")
  end

  def status_error(%Req.Response{status: 429} = resp) do
    error(:rate_limit, :too_many_requests, resp, "rate limited (429)")
  end

  def status_error(%Req.Response{status: status} = resp) when status >= 500 do
    error(:http, :server_error, resp, "server error (#{status})")
  end

  def status_error(%Req.Response{status: status} = resp) do
    error(:http, :client_error, resp, "unexpected status (#{status})")
  end

  defp put_auth(req, %Client{auth_token: nil}), do: req

  defp put_auth(req, %Client{auth_token: token}) do
    Req.merge(req, headers: %{"x-picnic-auth" => token})
  end

  defp handle_result({:ok, %Req.Response{} = resp}), do: {:ok, resp}
  defp handle_result({:error, exception}), do: {:error, exception_error(exception)}

  defp success?(%Req.Response{status: status}), do: status in 200..299

  defp error(category, reason, resp, message) do
    %Error{
      category: category,
      reason: reason,
      status: resp.status,
      message: message,
      raw: resp.body
    }
  end

  defp exception_error(%Req.TransportError{reason: reason} = exception) do
    %Error{
      category: :network,
      reason: reason,
      message: "transport error: #{Exception.message(exception)}",
      raw: exception
    }
  end

  defp exception_error(%Jason.DecodeError{} = exception) do
    %Error{
      category: :decode,
      reason: :invalid_json,
      message: "response body is not valid JSON",
      raw: exception
    }
  end

  defp exception_error(exception) do
    %Error{
      category: :network,
      reason: exception,
      message: Exception.message(exception),
      raw: exception
    }
  end

  defp decoded_body(%Req.Response{body: body}) when is_map(body) or is_list(body), do: {:ok, body}
  defp decoded_body(%Req.Response{body: body}) when body in [nil, ""], do: {:ok, nil}

  defp decoded_body(%Req.Response{status: status, body: body}) do
    {:error,
     %Error{
       category: :decode,
       reason: :unexpected_body,
       status: status,
       message: "response body is not JSON",
       raw: body
     }}
  end

  defp stop_metadata(metadata, {:ok, %Req.Response{status: status} = resp}) do
    metadata = Map.put(metadata, :status, status)

    # Classified here rather than at the call site so a failing status reports
    # the same telemetry whether the caller used raw_request/4 or response/4.
    if success?(resp), do: metadata, else: Map.put(metadata, :error, status_error(resp).category)
  end

  defp stop_metadata(metadata, {:error, %Error{} = error}) do
    metadata |> Map.put(:status, error.status) |> Map.put(:error, error.category)
  end
end
