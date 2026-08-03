defmodule Picnic.Session.TokenStore do
  @moduledoc """
  Behaviour for persisting the auth token across `Picnic.Session` restarts.

  The store is purely functional: the session holds the store's state and
  threads it through these callbacks, so an implementation can be anything
  from a value held in memory to an ETS table, a file, or a database row.

  The default is `Picnic.Session.TokenStore.Memory`.
  """

  @doc "Builds the store's initial state from the options given to the session."
  @callback init(keyword()) :: term()

  @doc "Returns a previously stored token, or `:error` if there is none."
  @callback fetch(state :: term()) :: {:ok, String.t()} | :error

  @doc "Stores a freshly obtained token, returning the updated store state."
  @callback put(state :: term(), token :: String.t()) :: term()
end

defmodule Picnic.Session.TokenStore.Memory do
  @moduledoc """
  The default token store: keeps the token in the session's own state.

  Pass `token_store: {Picnic.Session.TokenStore.Memory, token: "..."}` to
  seed it with a previously persisted token.
  """

  @behaviour Picnic.Session.TokenStore

  @impl true
  def init(opts), do: Keyword.get(opts, :token)

  @impl true
  def fetch(nil), do: :error
  def fetch(token), do: {:ok, token}

  @impl true
  def put(_state, token), do: token
end
