defmodule Picnic.Resources.DeliveriesTest do
  use ExUnit.Case, async: true

  import Picnic.DriftCase
  import Picnic.Fixtures

  alias Picnic.{Client, Stub}
  alias Picnic.Schema.Delivery

  test "lists deliveries, sending status filters as the body" do
    Stub.stub(fn conn ->
      assert conn.method == "POST"
      assert conn.request_path == "/api/15/deliveries/summary"
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      assert Jason.decode!(body) == ["COMPLETED"]
      Req.Test.json(conn, load_fixture("deliveries.json"))
    end)

    assert {:ok, [%{"id" => "del-1"}]} =
             Picnic.deliveries(Client.new(), filters: ["COMPLETED"])
  end

  test "without filters it still posts an empty list to the summary path" do
    Stub.stub(fn conn ->
      assert conn.method == "POST"
      assert conn.request_path == "/api/15/deliveries/summary"
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      assert Jason.decode!(body) == []
      Req.Test.json(conn, load_fixture("deliveries.json"))
    end)

    assert {:ok, [%{"id" => "del-1"}]} = Picnic.deliveries(Client.new())
  end

  test "summary fields the list leaves out decode as nil" do
    Stub.stub_json(load_fixture("deliveries.json"))

    assert {:ok, [%Delivery{} = summary]} = Picnic.deliveries(Client.new(), as: :struct)

    assert summary.id == "del-1"
    assert summary.status == "COMPLETED"
    assert summary.orders == nil
    refute Map.has_key?(summary.raw, "orders")
  end

  test "fetches one delivery as a struct" do
    Stub.stub(fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/api/15/deliveries/del-1"
      Req.Test.json(conn, load_fixture("delivery.json"))
    end)

    assert {:ok, %Delivery{id: "del-1", status: "CURRENT"}} =
             Picnic.delivery(Client.new(), "del-1", as: :struct)
  end

  test "fetches the live position as a plain map" do
    Stub.stub(fn conn ->
      assert conn.request_path == "/api/15/deliveries/del-1/position"
      Req.Test.json(conn, load_fixture("delivery_position.json"))
    end)

    assert {:ok, %{"vehicle" => %{"latitude" => _}}} =
             Picnic.delivery_position(Client.new(), "del-1")
  end

  test "survives the drift matrix" do
    assert_drift_matrix(
      fixture: load_fixture("deliveries.json"),
      corrupt_field: "status",
      request: fn client, opts -> Picnic.deliveries(client, opts) end
    )
  end
end
