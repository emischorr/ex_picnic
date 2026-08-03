defmodule Picnic.Resources.Cart do
  @moduledoc """
  The shopping cart.

  Mutating calls return the updated cart, as the API does.

  In Picnic's model the cart *is* an order — the payload comes back as
  `"type" => "ORDER"` with the same line items a placed order has — which is
  why every call here returns an order-shaped document.
  """

  alias Picnic.{Client, Decode, Error, HTTP, Resources}

  @type result :: {:ok, term()} | {:error, Error.t()}

  @doc """
  Fetches the current cart. Pass `as: :struct` to decode into a
  `Picnic.Schema.Cart`.
  """
  @spec get(Client.t(), keyword()) :: result()
  def get(%Client{} = client, opts \\ []) do
    {schema, opts} = Resources.pop_schema(opts, Picnic.Schema.Cart)

    client
    |> HTTP.request(:get, "/cart", opts)
    |> Decode.as(schema)
  end

  @doc """
  Adds a product. Options: `:count` (default 1), `:as`, plus request options.
  """
  @spec add(Client.t(), String.t(), keyword()) :: result()
  def add(%Client{} = client, product_id, opts \\ []) do
    {count, opts} = Keyword.pop(opts, :count, 1)
    mutate(client, "/cart/add_product", %{product_id: product_id, count: count}, opts)
  end

  @doc """
  Removes a product. Options: `:count` (default 1), `:as`, plus request options.
  """
  @spec remove(Client.t(), String.t(), keyword()) :: result()
  def remove(%Client{} = client, product_id, opts \\ []) do
    {count, opts} = Keyword.pop(opts, :count, 1)
    mutate(client, "/cart/remove_product", %{product_id: product_id, count: count}, opts)
  end

  @doc """
  Empties the cart.
  """
  @spec clear(Client.t(), keyword()) :: result()
  def clear(%Client{} = client, opts \\ []) do
    mutate(client, "/cart/clear", %{}, opts)
  end

  defp mutate(client, path, payload, opts) do
    {schema, opts} = Resources.pop_schema(opts, Picnic.Schema.Cart)

    client
    |> HTTP.request(:post, path, [json: payload] ++ opts)
    |> Decode.as(schema)
  end
end
