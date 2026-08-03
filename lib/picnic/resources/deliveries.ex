defmodule Picnic.Resources.Deliveries do
  @moduledoc """
  Past and upcoming deliveries.
  """

  alias Picnic.{Client, Decode, Error, HTTP, Resources}

  @type result :: {:ok, term()} | {:error, Error.t()}

  @doc """
  Lists deliveries.

  Options: `:filters` — a list of status strings (e.g. `["COMPLETED"]`) sent
  as the request body; empty for all — plus `:as` and request options.
  """
  @spec list(Client.t(), keyword()) :: result()
  def list(%Client{} = client, opts \\ []) do
    {filters, opts} = Keyword.pop(opts, :filters, [])
    {schema, opts} = Resources.pop_schema(opts, Picnic.Schema.Delivery)

    client
    |> HTTP.request(:post, "/deliveries", [json: filters] ++ opts)
    |> Decode.as(schema)
  end

  @doc """
  Fetches one delivery by id. Pass `as: :struct` to decode into a
  `Picnic.Schema.Delivery`.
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
