defmodule Picnic.Client do
  @moduledoc """
  The client struct — plain data, not a process.

  `new/1` resolves configuration once (see `Picnic.Config`) and stores a base
  `Req.Request` template on the struct. Every request merges onto that
  template, so there is no global state and nothing to start or supervise.
  Resource functions take the client as their first argument and, where a call
  changes it (login), return an updated client.

  ## Options

  #{NimbleOptions.docs(NimbleOptions.new!(country: [type: {:in, [:nl, :de, :fr]}, doc: "Country whose storefront to talk to. Defaults to `:nl`."],
  api_version: [type: :string, doc: "Path version segment of the API, e.g. `\"15\"`."],
  base_url: [type: :string, doc: "Full base URL including the version segment. Overrides `:country`/`:api_version`."],
  client_id: [type: :integer, doc: "Client id sent with the login payload."],
  headers: [type: {:map, :string, :string}, doc: "Extra or replacement default headers, merged over the built-in ones."],
  auth_token: [type: :string, doc: "A previously obtained token; lets you skip `Picnic.login/3` entirely."],
  req_options: [type: :keyword_list, doc: "Options merged into the underlying `Req` request template (retry tuning, plug, …)."]))}

  ## Reusing a token

  The auth token is plain data on the struct. Persist `client.auth_token`
  wherever you like and rebuild a logged-in client later with
  `Picnic.Client.new(auth_token: token)`.
  """

  alias Picnic.Config

  @enforce_keys [:base_url, :headers, :req, :config]
  defstruct [:base_url, :headers, :auth_token, :req, :config]

  @type t :: %__MODULE__{
          base_url: String.t(),
          headers: %{String.t() => String.t()},
          auth_token: String.t() | nil,
          req: Req.Request.t(),
          config: Config.t()
        }

  @options_schema NimbleOptions.new!(
                    country: [type: {:in, [:nl, :de, :fr]}],
                    api_version: [type: :string],
                    base_url: [type: :string],
                    client_id: [type: :integer],
                    headers: [type: {:map, :string, :string}],
                    auth_token: [type: :string],
                    req_options: [type: :keyword_list]
                  )

  @doc """
  Builds a new client. Raises `NimbleOptions.ValidationError` on invalid
  options; see the module documentation for the accepted ones.
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    opts = NimbleOptions.validate!(opts, @options_schema)
    config = Config.resolve(opts)

    req =
      [base_url: config.base_url, headers: config.headers, retry: :safe_transient]
      |> Req.new()
      |> Req.merge(config.req_options)

    %__MODULE__{
      base_url: config.base_url,
      headers: config.headers,
      auth_token: Keyword.get(opts, :auth_token),
      req: req,
      config: config
    }
  end

  @doc """
  Returns a client that authenticates subsequent requests with `token`.
  """
  @spec put_token(t(), String.t() | nil) :: t()
  def put_token(%__MODULE__{} = client, token) when is_binary(token) or is_nil(token) do
    %{client | auth_token: token}
  end

  defimpl Inspect do
    import Inspect.Algebra

    # A client holds an entire %Req.Request{} template; printing it verbatim
    # buries the terminal and leaks the token, and clients ride along inside the
    # two-factor error users see most. Field access is untouched.
    def inspect(client, opts) do
      fields = [
        base_url: client.base_url,
        country: client.config.country,
        auth_token: if(client.auth_token, do: "***")
      ]

      container_doc("#Picnic.Client<", fields, ">", opts, fn {key, value}, opts ->
        concat([Atom.to_string(key), ": ", to_doc(value, opts)])
      end)
    end
  end
end
