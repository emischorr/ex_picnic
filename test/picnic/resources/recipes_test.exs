defmodule Picnic.Resources.RecipesTest do
  use ExUnit.Case, async: true

  import Picnic.DriftCase
  import Picnic.Fixtures

  alias Picnic.{Client, Stub}
  alias Picnic.Schema.Recipe

  test "lists recipes" do
    Stub.stub(fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/api/15/recipes"
      Req.Test.json(conn, load_fixture("recipes.json"))
    end)

    assert {:ok, [%{"id" => "r-1"} | _]} = Picnic.recipes(Client.new())
  end

  test "fetches one recipe as a struct" do
    Stub.stub(fn conn ->
      assert conn.request_path == "/api/15/recipes/r-1"
      Req.Test.json(conn, load_fixture("recipe.json"))
    end)

    assert {:ok, %Recipe{name: "Pasta pesto", servings: 2}} =
             Picnic.recipe(Client.new(), "r-1", as: :struct)
  end

  test "survives the drift matrix" do
    assert_drift_matrix(
      fixture: load_fixture("recipes.json"),
      corrupt_field: "ingredients",
      request: fn client, opts -> Picnic.recipes(client, opts) end
    )
  end
end
