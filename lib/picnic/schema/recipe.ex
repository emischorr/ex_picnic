defmodule Picnic.Schema.Recipe do
  @moduledoc """
  Loose struct for a recipe. Unknown fields are ignored; the complete
  original payload is always available under `:raw`.
  """

  @behaviour Picnic.Schema

  defstruct [
    :id,
    :name,
    :description,
    :image_id,
    :ingredients,
    :servings,
    :preparation_time,
    :raw
  ]

  @type t :: %__MODULE__{}

  @impl true
  def fields do
    %{
      id: :string,
      name: :string,
      description: :string,
      image_id: :string,
      ingredients: :list,
      servings: :integer,
      preparation_time: :integer
    }
  end
end
