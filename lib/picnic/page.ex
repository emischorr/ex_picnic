defmodule Picnic.Page do
  @moduledoc """
  Flattens Picnic's display-page payloads into plain lists.

  Some endpoints answer with a page of display tiles rather than a collection:
  a tree of banners, headers and product tiles, with the records worth having
  buried at arbitrary depth. This module walks that tree and pulls them out so
  resource modules keep returning flat lists.

  It is as lenient as `Picnic.Decode` on purpose. An unfamiliar page never
  raises and never becomes an error: unrecognised nodes are skipped, and a
  payload with no usable body yields `[]` plus a drift warning rather than a
  failure. Callers who need the tiles themselves can fetch the untouched page
  through `Picnic.request/4`.
  """

  alias Picnic.{Decode, HTTP}

  @selling_unit_tile "SELLING_UNIT_TILE"

  @doc """
  Collects the products out of a search page, in the order the page lists them.

  Takes and returns a `Picnic.HTTP.request/4` result so it drops straight into
  a resource pipeline; errors pass through untouched.
  """
  @spec selling_units(HTTP.result()) :: HTTP.result()
  def selling_units({:error, _} = error), do: error
  def selling_units({:ok, %{"body" => %{} = body}}), do: {:ok, collect(body)}
  def selling_units({:ok, page}), do: {:ok, no_body(page)}

  defp collect(node), do: node |> collect([]) |> Enum.reverse()

  defp collect(%{} = node, acc) do
    node
    |> children()
    |> Enum.reduce(selling_unit(node, acc), &collect/2)
  end

  defp collect(_node, acc), do: acc

  defp selling_unit(node, acc) do
    case node["content"] do
      %{"type" => @selling_unit_tile, "sellingUnit" => %{} = unit} -> [unit | acc]
      _other -> acc
    end
  end

  # Nesting appears as both a single `child` and a `children` list depending on
  # the tile; following each independently keeps a node carrying both from
  # being counted twice.
  defp children(node) do
    single = if is_map(node["child"]), do: [node["child"]], else: []
    many = if is_list(node["children"]), do: node["children"], else: []

    single ++ many
  end

  defp no_body(page) do
    Decode.report_drift(__MODULE__, [:body], page, "no recognisable page body, no results read")
    []
  end
end
