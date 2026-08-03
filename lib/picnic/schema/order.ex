defmodule Picnic.Schema.Order do
  @moduledoc """
  Loose struct for an order. Unknown fields are ignored; the complete
  original payload is always available under `:raw`.
  """

  @behaviour Picnic.Schema

  defstruct [:id, :creation_time, :status, :total_price, :items, :delivery_id, :raw]

  @type t :: %__MODULE__{}

  @impl true
  def fields do
    %{
      id: :string,
      creation_time: :string,
      status: :string,
      total_price: :integer,
      items: :list,
      delivery_id: :string
    }
  end
end
