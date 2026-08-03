defmodule Picnic.Resources.SearchTest do
  use ExUnit.Case, async: true

  import Picnic.DriftCase
  import Picnic.Fixtures

  alias Picnic.{Client, Stub}
  alias Picnic.Schema.SearchResult

  test "builds the search request" do
    Stub.stub(fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/api/15/pages/search-page-results"
      assert conn.query_string == "search_term=melk"
      Req.Test.json(conn, load_fixture("search_melk.json"))
    end)

    assert {:ok, [%{"id" => "s1019822"}, %{"id" => "s1019823"}]} =
             Picnic.search(Client.new(), "melk")
  end

  test "flattens the page into products and skips non-product tiles" do
    Stub.stub_json(load_fixture("search_melk.json"))

    assert {:ok, products} = Picnic.search(Client.new(), "melk")

    assert Enum.map(products, & &1["name"]) == ["Halfvolle melk", "Volle melk"]
    refute Enum.any?(products, &Map.has_key?(&1, "title"))
  end

  test "as: :struct decodes products into SearchResult structs" do
    Stub.stub_json(load_fixture("search_melk.json"))

    assert {:ok, [%SearchResult{} = first | _rest]} =
             Picnic.search(Client.new(), "melk", as: :struct)

    assert first.id == "s1019822"
    assert first.name == "Halfvolle melk"
    assert first.display_price == 119
    assert first.unit_quantity == "1 liter"
    assert first.raw["max_count"] == 50
  end

  test "a page with no matching tiles is an empty list, not an error" do
    Stub.stub_json(%{"body" => %{"child" => %{"children" => []}}})

    assert {:ok, []} = Picnic.search(Client.new(), "zzzzqqq")
  end

  test "survives the drift matrix" do
    assert_drift_matrix(
      fixture: load_fixture("search_melk.json"),
      corrupt_field: "unit_quantity",
      mutate: &map_selling_units/2,
      request: fn client, opts -> Picnic.search(client, "melk", opts) end
    )
  end

  # The drift matrix corrupts the objects the resource decodes; for search
  # those are the selling units buried in the page rather than the payload.
  defp map_selling_units(
         %{"content" => %{"type" => "SELLING_UNIT_TILE", "sellingUnit" => unit} = content} = node,
         fun
       ) do
    node
    |> Map.put("content", Map.put(content, "sellingUnit", fun.(unit)))
    |> descend(fun)
  end

  defp map_selling_units(%{} = node, fun), do: descend(node, fun)
  defp map_selling_units(node, _fun), do: node

  defp descend(node, fun) do
    Map.new(node, fn
      {"content", value} -> {"content", value}
      {key, %{} = value} -> {key, map_selling_units(value, fun)}
      {key, value} when is_list(value) -> {key, Enum.map(value, &map_selling_units(&1, fun))}
      pair -> pair
    end)
  end
end
