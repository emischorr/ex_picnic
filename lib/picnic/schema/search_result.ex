defmodule Picnic.Schema.SearchResult do
  @moduledoc """
  Loose struct for one product matched by a search. Prices are integer cents,
  so `129` is €1.29. Unknown fields are ignored; the complete original payload
  is always available under `:raw`.
  """

  @behaviour Picnic.Schema

  defstruct [
    :id,
    :type,
    :name,
    :display_price,
    :price,
    :image_id,
    :unit_quantity,
    :decorators,
    :raw
  ]

  @type t :: %__MODULE__{}

  @impl true
  def fields do
    %{
      id: :string,
      type: :string,
      name: :string,
      display_price: :integer,
      price: :integer,
      image_id: :string,
      unit_quantity: :string,
      decorators: :list
    }
  end
end
