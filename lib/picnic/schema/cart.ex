defmodule Picnic.Schema.Cart do
  @moduledoc """
  Loose struct for the shopping cart. Prices are integers in cents, as the
  API sends them. Unknown fields are ignored; the complete original payload
  is always available under `:raw`.
  """

  @behaviour Picnic.Schema

  defstruct [
    :id,
    :type,
    :items,
    :delivery_slots,
    :selected_slot,
    :total_count,
    :total_price,
    :total_savings,
    :checkout_total_price,
    :raw
  ]

  @type t :: %__MODULE__{}

  @impl true
  def fields do
    %{
      id: :string,
      type: :string,
      items: :list,
      delivery_slots: :list,
      selected_slot: :map,
      total_count: :integer,
      total_price: :integer,
      total_savings: :integer,
      checkout_total_price: :integer
    }
  end
end
