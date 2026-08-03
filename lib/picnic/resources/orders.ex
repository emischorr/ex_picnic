defmodule Picnic.Resources.Orders do
  @moduledoc """
  Orders.

  Picnic mostly exposes orders through deliveries (see
  `Picnic.Resources.Deliveries`); this module covers direct lookups. For
  anything not modelled here, use `Picnic.request/4`.
  """

  alias Picnic.{Client, Decode, Error, HTTP, Resources}

  @doc """
  Fetches one order by id. Pass `as: :struct` to decode into a
  `Picnic.Schema.Order`.
  """
  @spec get(Client.t(), String.t(), keyword()) :: {:ok, term()} | {:error, Error.t()}
  def get(%Client{} = client, order_id, opts \\ []) do
    {schema, opts} = Resources.pop_schema(opts, Picnic.Schema.Order)

    client
    |> HTTP.request(:get, "/order/#{Resources.path_segment(order_id)}", opts)
    |> Decode.as(schema)
  end
end
