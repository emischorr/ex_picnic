defmodule Picnic.Resources.OrdersTest do
  use ExUnit.Case, async: true

  import Picnic.DriftCase
  import Picnic.Fixtures

  alias Picnic.{Client, Stub}
  alias Picnic.Schema.Order

  test "fetches one order" do
    Stub.stub(fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/api/15/order/ord-1"
      Req.Test.json(conn, load_fixture("order.json"))
    end)

    assert {:ok, %Order{id: "ord-1", total_price: 2350}} =
             Picnic.order(Client.new(), "ord-1", as: :struct)
  end

  test "survives the drift matrix" do
    assert_drift_matrix(
      fixture: load_fixture("order.json"),
      corrupt_field: "items",
      request: fn client, opts -> Picnic.order(client, "ord-1", opts) end
    )
  end
end
