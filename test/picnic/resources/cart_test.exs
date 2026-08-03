defmodule Picnic.Resources.CartTest do
  use ExUnit.Case, async: true

  import Picnic.DriftCase
  import Picnic.Fixtures

  alias Picnic.{Client, Stub}
  alias Picnic.Schema.Cart

  test "fetches the cart" do
    Stub.stub(fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/api/15/cart"
      Req.Test.json(conn, load_fixture("cart.json"))
    end)

    assert {:ok, %{"id" => "shopping_cart"}} = Picnic.get_cart(Client.new())
  end

  test "add_to_cart posts product id and count and returns the updated cart" do
    Stub.stub(fn conn ->
      assert conn.method == "POST"
      assert conn.request_path == "/api/15/cart/add_product"
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      assert Jason.decode!(body) == %{"product_id" => "s1019822", "count" => 2}
      Req.Test.json(conn, load_fixture("cart.json"))
    end)

    assert {:ok, %Cart{total_count: 2}} =
             Picnic.add_to_cart(Client.new(), "s1019822", count: 2, as: :struct)
  end

  test "remove_from_cart defaults to a count of 1" do
    Stub.stub(fn conn ->
      assert conn.request_path == "/api/15/cart/remove_product"
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      assert Jason.decode!(body) == %{"product_id" => "s1019822", "count" => 1}
      Req.Test.json(conn, load_fixture("cart.json"))
    end)

    assert {:ok, _cart} = Picnic.remove_from_cart(Client.new(), "s1019822")
  end

  test "clear_cart posts an empty payload" do
    Stub.stub(fn conn ->
      assert conn.request_path == "/api/15/cart/clear"
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      assert Jason.decode!(body) == %{}
      Req.Test.json(conn, load_fixture("cart.json"))
    end)

    assert {:ok, _cart} = Picnic.clear_cart(Client.new())
  end

  test "survives the drift matrix" do
    assert_drift_matrix(
      fixture: load_fixture("cart.json"),
      corrupt_field: "items",
      request: fn client, opts -> Picnic.get_cart(client, opts) end
    )
  end
end
