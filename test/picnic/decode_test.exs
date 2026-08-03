defmodule Picnic.DecodeTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias Picnic.{Decode, Error}
  alias Picnic.Schema.User

  test "without a schema the body passes through as a plain map" do
    assert Decode.as({:ok, %{"anything" => 1}}) == {:ok, %{"anything" => 1}}
    assert Decode.as({:ok, %{"anything" => 1}}, nil) == {:ok, %{"anything" => 1}}
  end

  test "errors pass through untouched" do
    error = {:error, %Error{category: :auth}}
    assert Decode.as(error, User) == error
  end

  test "casts known fields and keeps the full original under :raw" do
    body = %{"user_id" => "u-1", "firstname" => "Jane", "brand_new_field" => "surprise"}

    assert {:ok, %User{} = user} = Decode.as({:ok, body}, User)
    assert user.user_id == "u-1"
    assert user.firstname == "Jane"
    assert user.raw == body
    refute Map.has_key?(user, :brand_new_field)
  end

  test "missing fields become nil without complaint" do
    assert {:ok, %User{lastname: nil, total_deliveries: nil}} =
             Decode.as({:ok, %{"user_id" => "u-1"}}, User)
  end

  test "a wrong-typed field is kept verbatim and reported as drift" do
    ref = :telemetry_test.attach_event_handlers(self(), [[:picnic, :schema, :drift]])
    body = %{"user_id" => "u-1", "total_deliveries" => "twenty-five"}

    log =
      capture_log(fn ->
        assert {:ok, %User{total_deliveries: "twenty-five"}} = Decode.as({:ok, body}, User)
      end)

    assert log =~ "Picnic API drift"

    assert_received {[:picnic, :schema, :drift], ^ref, %{count: 1},
                     %{schema: User, fields: [:total_deliveries]}}
  end

  test "list bodies are cast element-wise" do
    assert {:ok, [%User{user_id: "u-1"}, %User{user_id: "u-2"}]} =
             Decode.as({:ok, [%{"user_id" => "u-1"}, %{"user_id" => "u-2"}]}, User)
  end

  test "a body that cannot hold the struct at all is a :schema error" do
    assert {:error, %Error{category: :schema, reason: :unexpected_shape, raw: "oops"}} =
             Decode.as({:ok, "oops"}, User)
  end
end
