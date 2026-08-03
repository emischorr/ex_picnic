defmodule PicnicTest do
  use ExUnit.Case, async: true

  alias Picnic.{Client, Error, Stub}

  test "the facade returns tagged tuples" do
    Stub.stub_json(%{"hello" => "world"})
    assert {:ok, %{"hello" => "world"}} = Picnic.request(Client.new(), :get, "/anything")
  end

  test "bang variants return the value directly" do
    Stub.stub_json(%{"hello" => "world"})
    assert %{"hello" => "world"} = Picnic.request!(Client.new(), :get, "/anything")
  end

  test "bang variants raise the categorised error" do
    Stub.stub_json(%{"error" => "nope"}, 401)

    error =
      assert_raise Error, fn ->
        Picnic.search!(Client.new(), "melk")
      end

    assert error.category == :auth
  end
end
