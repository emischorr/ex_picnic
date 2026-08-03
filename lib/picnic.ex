defmodule Picnic do
  @moduledoc """
  An Elixir client for Picnic's unofficial supermarket API.

  The API is undocumented and changes without notice; this library is built
  around that fact. It may break at any time and using it may violate
  Picnic's terms of service — be a good citizen and don't hammer the
  endpoints.

  ## Usage

      client = Picnic.Client.new(country: :nl)
      {:ok, client} = Picnic.login(client, "user@example.com", "password")

      {:ok, results} = Picnic.search(client, "melk")
      {:ok, cart} = Picnic.add_to_cart(client, "s1019822", count: 2)
      {:ok, deliveries} = Picnic.deliveries(client)

  The client is a plain struct — no process, no global state. Login returns a
  new client carrying the token; persist `client.auth_token` and rebuild with
  `Picnic.Client.new(auth_token: token)` to skip login next time. For managed
  auth with automatic re-login, see the optional `Picnic.Session`.

  ## The escape hatch: `request/4`

  Because the API drifts ahead of any library, the generic passthrough is a
  first-class part of the public surface, not a debug affordance:

      Picnic.request(client, :get, "/user")
      Picnic.request(client, :post, "/cart/add_product", json: %{product_id: id, count: 2})

  It reaches **any** endpoint — including ones this library hasn't modelled
  or ones Picnic adds tomorrow. The named functions below are conveniences
  layered on top of it; they are never the only way in.

  ## Results, drift, and `:raw`

  Every function returns `{:ok, result} | {:error, %Picnic.Error{}}`; the
  bang variants raise the `Picnic.Error` instead. Results are plain maps by
  default. Pass `as: :struct` for loose typed structs — and note that every
  struct keeps the complete, untouched payload under `:raw`, which is your
  lifeline when Picnic ships a field the structs don't know about yet. See
  `Picnic.Decode` for the full drift-handling rules.
  """

  alias Picnic.{Auth, Client, Error, HTTP}
  alias Picnic.Resources.{Cart, Deliveries, Orders, Recipes, Search, User}

  @type result :: {:ok, term()} | {:error, Error.t()}

  @doc """
  Generic passthrough to any API endpoint — see the module documentation.

  `opts` takes anything `Req.request/1` accepts, most usefully `:json` and
  `:params`.
  """
  @spec request(Client.t(), HTTP.method(), String.t(), keyword()) :: result()
  def request(client, method, path, opts \\ []), do: HTTP.request(client, method, path, opts)

  @doc "Same as `request/4` but raises on error."
  @spec request!(Client.t(), HTTP.method(), String.t(), keyword()) :: term()
  def request!(client, method, path, opts \\ []), do: bang!(request(client, method, path, opts))

  @doc "Logs in and returns a client carrying the auth token. See `Picnic.Auth`."
  @spec login(Client.t(), String.t(), String.t()) :: {:ok, Client.t()} | {:error, Error.t()}
  defdelegate login(client, email, password), to: Auth

  @doc "Same as `login/3` but raises on error."
  @spec login!(Client.t(), String.t(), String.t()) :: Client.t()
  def login!(client, email, password), do: bang!(login(client, email, password))

  @doc "Searches the product catalogue. See `Picnic.Resources.Search.search/3`."
  @spec search(Client.t(), String.t(), keyword()) :: result()
  defdelegate search(client, term, opts \\ []), to: Search

  @doc "Same as `search/3` but raises on error."
  @spec search!(Client.t(), String.t(), keyword()) :: term()
  def search!(client, term, opts \\ []), do: bang!(search(client, term, opts))

  @doc "Fetches the account profile. See `Picnic.Resources.User.get/2`."
  @spec get_user(Client.t(), keyword()) :: result()
  defdelegate get_user(client, opts \\ []), to: User, as: :get

  @doc "Same as `get_user/2` but raises on error."
  @spec get_user!(Client.t(), keyword()) :: term()
  def get_user!(client, opts \\ []), do: bang!(get_user(client, opts))

  @doc "Fetches the shopping cart. See `Picnic.Resources.Cart.get/2`."
  @spec get_cart(Client.t(), keyword()) :: result()
  defdelegate get_cart(client, opts \\ []), to: Cart, as: :get

  @doc "Same as `get_cart/2` but raises on error."
  @spec get_cart!(Client.t(), keyword()) :: term()
  def get_cart!(client, opts \\ []), do: bang!(get_cart(client, opts))

  @doc "Adds a product to the cart. See `Picnic.Resources.Cart.add/3`."
  @spec add_to_cart(Client.t(), String.t(), keyword()) :: result()
  defdelegate add_to_cart(client, product_id, opts \\ []), to: Cart, as: :add

  @doc "Same as `add_to_cart/3` but raises on error."
  @spec add_to_cart!(Client.t(), String.t(), keyword()) :: term()
  def add_to_cart!(client, product_id, opts \\ []) do
    bang!(add_to_cart(client, product_id, opts))
  end

  @doc "Removes a product from the cart. See `Picnic.Resources.Cart.remove/3`."
  @spec remove_from_cart(Client.t(), String.t(), keyword()) :: result()
  defdelegate remove_from_cart(client, product_id, opts \\ []), to: Cart, as: :remove

  @doc "Same as `remove_from_cart/3` but raises on error."
  @spec remove_from_cart!(Client.t(), String.t(), keyword()) :: term()
  def remove_from_cart!(client, product_id, opts \\ []) do
    bang!(remove_from_cart(client, product_id, opts))
  end

  @doc "Empties the cart. See `Picnic.Resources.Cart.clear/2`."
  @spec clear_cart(Client.t(), keyword()) :: result()
  defdelegate clear_cart(client, opts \\ []), to: Cart, as: :clear

  @doc "Same as `clear_cart/2` but raises on error."
  @spec clear_cart!(Client.t(), keyword()) :: term()
  def clear_cart!(client, opts \\ []), do: bang!(clear_cart(client, opts))

  @doc "Lists deliveries. See `Picnic.Resources.Deliveries.list/2`."
  @spec deliveries(Client.t(), keyword()) :: result()
  defdelegate deliveries(client, opts \\ []), to: Deliveries, as: :list

  @doc "Same as `deliveries/2` but raises on error."
  @spec deliveries!(Client.t(), keyword()) :: term()
  def deliveries!(client, opts \\ []), do: bang!(deliveries(client, opts))

  @doc "Fetches one delivery. See `Picnic.Resources.Deliveries.get/3`."
  @spec delivery(Client.t(), String.t(), keyword()) :: result()
  defdelegate delivery(client, delivery_id, opts \\ []), to: Deliveries, as: :get

  @doc "Same as `delivery/3` but raises on error."
  @spec delivery!(Client.t(), String.t(), keyword()) :: term()
  def delivery!(client, delivery_id, opts \\ []), do: bang!(delivery(client, delivery_id, opts))

  @doc "Fetches a delivery's live position. See `Picnic.Resources.Deliveries.position/3`."
  @spec delivery_position(Client.t(), String.t(), keyword()) :: result()
  defdelegate delivery_position(client, delivery_id, opts \\ []), to: Deliveries, as: :position

  @doc "Same as `delivery_position/3` but raises on error."
  @spec delivery_position!(Client.t(), String.t(), keyword()) :: term()
  def delivery_position!(client, delivery_id, opts \\ []) do
    bang!(delivery_position(client, delivery_id, opts))
  end

  @doc "Fetches one order. See `Picnic.Resources.Orders.get/3`."
  @spec order(Client.t(), String.t(), keyword()) :: result()
  defdelegate order(client, order_id, opts \\ []), to: Orders, as: :get

  @doc "Same as `order/3` but raises on error."
  @spec order!(Client.t(), String.t(), keyword()) :: term()
  def order!(client, order_id, opts \\ []), do: bang!(order(client, order_id, opts))

  @doc "Lists recipes. See `Picnic.Resources.Recipes.list/2`."
  @spec recipes(Client.t(), keyword()) :: result()
  defdelegate recipes(client, opts \\ []), to: Recipes, as: :list

  @doc "Same as `recipes/2` but raises on error."
  @spec recipes!(Client.t(), keyword()) :: term()
  def recipes!(client, opts \\ []), do: bang!(recipes(client, opts))

  @doc "Fetches one recipe. See `Picnic.Resources.Recipes.get/3`."
  @spec recipe(Client.t(), String.t(), keyword()) :: result()
  defdelegate recipe(client, recipe_id, opts \\ []), to: Recipes, as: :get

  @doc "Same as `recipe/3` but raises on error."
  @spec recipe!(Client.t(), String.t(), keyword()) :: term()
  def recipe!(client, recipe_id, opts \\ []), do: bang!(recipe(client, recipe_id, opts))

  defp bang!({:ok, value}), do: value
  defp bang!({:error, %Error{} = error}), do: raise(error)
end
