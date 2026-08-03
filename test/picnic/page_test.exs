defmodule Picnic.PageTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias Picnic.{Error, Page}

  defp tile(id, type \\ "SELLING_UNIT_TILE") do
    %{"id" => "tile-#{id}", "content" => %{"type" => type, "sellingUnit" => %{"id" => id}}}
  end

  defp page(child), do: {:ok, %{"body" => %{"child" => child}}}

  test "collects selling units from mixed depths in document order" do
    tree = %{
      "children" => [
        tile("a"),
        %{"children" => [%{"child" => tile("b")}]},
        tile("c")
      ]
    }

    assert {:ok, [%{"id" => "a"}, %{"id" => "b"}, %{"id" => "c"}]} =
             Page.selling_units(page(tree))
  end

  test "skips tiles that are not selling units" do
    tree = %{"children" => [tile("banner", "PROMO_BANNER_TILE"), tile("a")]}

    assert {:ok, [%{"id" => "a"}]} = Page.selling_units(page(tree))
  end

  test "a node carrying both child and children is not counted twice" do
    tree = %{"child" => tile("a"), "children" => [tile("b")]}

    assert {:ok, [%{"id" => "a"}, %{"id" => "b"}]} = Page.selling_units(page(tree))
  end

  test "unfamiliar nesting is skipped rather than raising" do
    tree = %{
      "children" => ["not-a-node", 42, %{"content" => %{"type" => "SELLING_UNIT_TILE"}}],
      "child" => "not-a-node-either"
    }

    assert {:ok, []} = Page.selling_units(page(tree))
  end

  test "an empty page is an empty list without complaint" do
    log = capture_log(fn -> assert {:ok, []} = Page.selling_units(page(%{})) end)

    # Async tests share the log, so match this module rather than the generic
    # drift prefix — other schemas warn about their own drift concurrently.
    refute log =~ inspect(Page)
  end

  test "a payload with no usable body yields [] and reports drift" do
    ref = :telemetry_test.attach_event_handlers(self(), [[:picnic, :schema, :drift]])

    log =
      capture_log(fn ->
        assert {:ok, []} = Page.selling_units({:ok, %{"unexpected" => "shape"}})
      end)

    assert log =~ "Picnic API drift while decoding #{inspect(Page)}"

    assert_received {[:picnic, :schema, :drift], ^ref, %{count: 1},
                     %{schema: Page, fields: [:body]}}
  end

  test "a non-map payload yields [] rather than raising" do
    capture_log(fn ->
      assert {:ok, []} = Page.selling_units({:ok, [1, 2, 3]})
      assert {:ok, []} = Page.selling_units({:ok, nil})
    end)
  end

  test "errors pass through untouched" do
    error = {:error, %Error{category: :auth}}

    assert Page.selling_units(error) == error
  end
end
