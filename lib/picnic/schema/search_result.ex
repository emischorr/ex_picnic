defmodule Picnic.Schema.SearchResult do
  @moduledoc """
  Loose struct for one search result group; the matching products sit in
  `:items` as plain maps. Unknown fields are ignored; the complete original
  payload is always available under `:raw`.
  """

  @behaviour Picnic.Schema

  defstruct [:id, :type, :name, :items, :links, :raw]

  @type t :: %__MODULE__{}

  @impl true
  def fields do
    %{id: :string, type: :string, name: :string, items: :list, links: :list}
  end
end
