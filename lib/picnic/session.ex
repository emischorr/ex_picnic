defmodule Picnic.Session do
  @moduledoc """
  Optional managed-auth layer: a GenServer that holds the client and
  re-authenticates for you.

  The functional core (`Picnic` + `%Picnic.Client{}`) is fully usable without
  this module; reach for it only when you want a long-lived, self-healing
  handle:

      {:ok, session} =
        Picnic.Session.start_link(country: :nl, email: "user@example.com", password: "...")

      {:ok, cart} = Picnic.Session.get_cart(session)

  On any result with error category `:auth`, the session re-logs-in **once**
  and retries the call once; if that still fails, the error is returned as-is.
  Login is lazy — the first authenticated call triggers it — so starting the
  session never blocks on the network.

  A login that requires two-factor authentication cannot be completed
  transparently; the `:two_factor_required` error is returned to the caller,
  who should complete the flow with `Picnic.Auth` and pass the resulting
  token via the token store or `:client`.

  Tokens can be persisted across restarts through a `Picnic.Session.TokenStore`.

  Besides the named wrappers below, `run/2` executes any function of the
  current client under the same re-auth policy:

      Picnic.Session.run(session, &Picnic.search(&1, "melk"))
  """

  use GenServer

  alias Picnic.{Auth, Client, Error}

  @session_keys [:email, :password, :client, :token_store]

  @doc """
  Starts a session.

  Options: `:email` and `:password` (required), `:client` (a prebuilt
  `%Picnic.Client{}`; otherwise one is built from the remaining options,
  which are passed to `Picnic.Client.new/1`), `:token_store`
  (`{module, opts}`, default the in-memory store), and `:name` for GenServer
  registration.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    {name, opts} = Keyword.pop(opts, :name)
    server_opts = if name, do: [name: name], else: []
    GenServer.start_link(__MODULE__, opts, server_opts)
  end

  @doc """
  Runs `fun` with the session's current client, re-authenticating once on an
  `:auth` error.
  """
  @spec run(GenServer.server(), (Client.t() -> result)) :: result when result: var
  def run(session, fun) when is_function(fun, 1) do
    GenServer.call(session, {:run, fun}, :infinity)
  end

  @doc "Returns the session's current client, e.g. to persist its token."
  @spec client(GenServer.server()) :: Client.t()
  def client(session), do: GenServer.call(session, :client)

  @doc "Generic passthrough under the session's re-auth policy. See `Picnic.request/4`."
  @spec request(GenServer.server(), Picnic.HTTP.method(), String.t(), keyword()) ::
          Picnic.result()
  def request(session, method, path, opts \\ []) do
    run(session, &Picnic.request(&1, method, path, opts))
  end

  @doc "See `Picnic.search/3`."
  @spec search(GenServer.server(), String.t(), keyword()) :: Picnic.result()
  def search(session, term, opts \\ []), do: run(session, &Picnic.search(&1, term, opts))

  @doc "See `Picnic.get_user/2`."
  @spec get_user(GenServer.server(), keyword()) :: Picnic.result()
  def get_user(session, opts \\ []), do: run(session, &Picnic.get_user(&1, opts))

  @doc "See `Picnic.get_cart/2`."
  @spec get_cart(GenServer.server(), keyword()) :: Picnic.result()
  def get_cart(session, opts \\ []), do: run(session, &Picnic.get_cart(&1, opts))

  @doc "See `Picnic.add_to_cart/3`."
  @spec add_to_cart(GenServer.server(), String.t(), keyword()) :: Picnic.result()
  def add_to_cart(session, product_id, opts \\ []) do
    run(session, &Picnic.add_to_cart(&1, product_id, opts))
  end

  @doc "See `Picnic.remove_from_cart/3`."
  @spec remove_from_cart(GenServer.server(), String.t(), keyword()) :: Picnic.result()
  def remove_from_cart(session, product_id, opts \\ []) do
    run(session, &Picnic.remove_from_cart(&1, product_id, opts))
  end

  @doc "See `Picnic.clear_cart/2`."
  @spec clear_cart(GenServer.server(), keyword()) :: Picnic.result()
  def clear_cart(session, opts \\ []), do: run(session, &Picnic.clear_cart(&1, opts))

  @doc "See `Picnic.deliveries/2`."
  @spec deliveries(GenServer.server(), keyword()) :: Picnic.result()
  def deliveries(session, opts \\ []), do: run(session, &Picnic.deliveries(&1, opts))

  @impl true
  def init(opts) do
    {session_opts, client_opts} = Keyword.split(opts, @session_keys)

    email = Keyword.fetch!(session_opts, :email)
    password = Keyword.fetch!(session_opts, :password)

    {store_mod, store_opts} =
      Keyword.get(session_opts, :token_store, {Picnic.Session.TokenStore.Memory, []})

    store_state = store_mod.init(store_opts)

    client = Keyword.get_lazy(session_opts, :client, fn -> Client.new(client_opts) end)

    client =
      case store_mod.fetch(store_state) do
        {:ok, token} -> Client.put_token(client, token)
        :error -> client
      end

    {:ok,
     %{
       client: client,
       email: email,
       password: password,
       store_mod: store_mod,
       store_state: store_state
     }}
  end

  @impl true
  def handle_call({:run, fun}, _from, state) do
    {reply, state} = run_with_reauth(fun, state)
    {:reply, reply, state}
  end

  def handle_call(:client, _from, state) do
    {:reply, state.client, state}
  end

  defp run_with_reauth(fun, state) do
    case fun.(state.client) do
      {:error, %Error{category: :auth}} ->
        case relogin(state) do
          {:ok, state} -> {fun.(state.client), state}
          {:error, login_error} -> {{:error, login_error}, state}
        end

      result ->
        {result, state}
    end
  end

  defp relogin(state) do
    case Auth.login(state.client, state.email, state.password) do
      {:ok, client} ->
        store_state = state.store_mod.put(state.store_state, client.auth_token)
        {:ok, %{state | client: client, store_state: store_state}}

      {:error, error} ->
        {:error, error}
    end
  end
end
