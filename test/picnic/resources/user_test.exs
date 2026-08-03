defmodule Picnic.Resources.UserTest do
  use ExUnit.Case, async: true

  import Picnic.DriftCase
  import Picnic.Fixtures

  alias Picnic.{Client, Stub}
  alias Picnic.Schema.User

  test "fetches the profile" do
    Stub.stub(fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/api/15/user"
      Req.Test.json(conn, load_fixture("user.json"))
    end)

    assert {:ok, %{"user_id" => _, "firstname" => "Jane"}} = Picnic.get_user(Client.new())
  end

  test "as: :struct decodes into a User" do
    Stub.stub_json(load_fixture("user.json"))

    assert {:ok, %User{firstname: "Jane", total_deliveries: 25} = user} =
             Picnic.get_user(Client.new(), as: :struct)

    assert user.raw["feature_toggles"] == []
  end

  test "survives the drift matrix" do
    assert_drift_matrix(
      fixture: load_fixture("user.json"),
      corrupt_field: "address",
      request: fn client, opts -> Picnic.get_user(client, opts) end
    )
  end
end
