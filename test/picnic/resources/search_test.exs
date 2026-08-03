defmodule Picnic.Resources.SearchTest do
  use ExUnit.Case, async: true

  import Picnic.DriftCase
  import Picnic.Fixtures

  alias Picnic.{Client, Stub}
  alias Picnic.Schema.SearchResult

  test "builds the search request" do
    Stub.stub(fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/api/15/search"
      assert conn.query_string == "search_term=melk"
      Req.Test.json(conn, load_fixture("search_melk.json"))
    end)

    assert {:ok, [%{"id" => "melk", "items" => [_ | _]}]} =
             Picnic.search(Client.new(), "melk")
  end

  test "as: :struct decodes result groups into SearchResult structs" do
    Stub.stub_json(load_fixture("search_melk.json"))

    assert {:ok, [%SearchResult{id: "melk", items: [item | _]} = result]} =
             Picnic.search(Client.new(), "melk", as: :struct)

    assert item["id"] == "s1019822"
    assert result.raw["type"] == "CATEGORY"
  end

  test "survives the drift matrix" do
    assert_drift_matrix(
      fixture: load_fixture("search_melk.json"),
      corrupt_field: "items",
      request: fn client, opts -> Picnic.search(client, "melk", opts) end
    )
  end
end
