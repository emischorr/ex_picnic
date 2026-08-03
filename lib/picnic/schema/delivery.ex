defmodule Picnic.Schema.Delivery do
  @moduledoc """
  Loose struct for a delivery. Unknown fields are ignored; the complete
  original payload is always available under `:raw`.
  """

  @behaviour Picnic.Schema

  defstruct [
    :id,
    :delivery_id,
    :creation_time,
    :status,
    :delivery_time,
    :slot,
    :orders,
    :eta2,
    :raw
  ]

  @type t :: %__MODULE__{}

  @impl true
  def fields do
    %{
      id: :string,
      delivery_id: :string,
      creation_time: :string,
      status: :string,
      delivery_time: :map,
      slot: :map,
      orders: :list,
      eta2: :map
    }
  end
end
