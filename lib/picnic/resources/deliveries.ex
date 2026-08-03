defmodule Picnic.Resources.Deliveries do
  @moduledoc """
  Past and upcoming deliveries.

      {:ok, all} = Picnic.deliveries(client)
      {:ok, done} = Picnic.deliveries(client, filters: ["COMPLETED"])

  Listing is a `POST` and the status filter travels in the request body, not
  as a query parameter — a quirk of the API, not of this library.

  The list returns *summaries*: the same shape as a full delivery but with
  some fields left out, so they come back `nil`. Use `get/3` on an id from the
  list when you need the complete record.

  Deliveries are also where placed orders live — `get/3` returns them under
  `"orders"`. Picnic has no endpoint that fetches an order by its own id, so
  this is the route to one.
  """

  alias Picnic.{Client, Decode, Error, HTTP, Resources}

  @type result :: {:ok, term()} | {:error, Error.t()}

  @list_path "/deliveries/summary"

  @doc """
  Lists deliveries, as summaries.

  Options: `:filters` — a list of status strings (e.g. `["COMPLETED"]`) sent
  as the request body; empty for all — plus `:as` and request options.
  """
  @spec list(Client.t(), keyword()) :: result()
  def list(%Client{} = client, opts \\ []) do
    {filters, opts} = Keyword.pop(opts, :filters, [])
    {schema, opts} = Resources.pop_schema(opts, Picnic.Schema.Delivery)

    client
    |> HTTP.request(:post, @list_path, [json: filters] ++ opts)
    |> Decode.as(schema)
  end

  @doc """
  Fetches one delivery by id, in full rather than as a summary. Pass
  `as: :struct` to decode into a `Picnic.Schema.Delivery`.
  """
  @spec get(Client.t(), String.t(), keyword()) :: result()
  def get(%Client{} = client, delivery_id, opts \\ []) do
    {schema, opts} = Resources.pop_schema(opts, Picnic.Schema.Delivery)

    client
    |> HTTP.request(:get, "/deliveries/#{Resources.path_segment(delivery_id)}", opts)
    |> Decode.as(schema)
  end

  @doc """
  Fetches the live position of a delivery. Always a plain map — the shape of
  this payload changes too often to be worth a struct.
  """
  @spec position(Client.t(), String.t(), keyword()) :: result()
  def position(%Client{} = client, delivery_id, opts \\ []) do
    HTTP.request(
      client,
      :get,
      "/deliveries/#{Resources.path_segment(delivery_id)}/position",
      opts
    )
  end
end
