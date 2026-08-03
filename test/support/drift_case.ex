defmodule Picnic.DriftCase do
  @moduledoc """
  Shared assertions for the drift matrix every resource must survive:
  happy path, unknown extra fields, missing fields, a wrong-typed field,
  a non-JSON body, and 401/429/timeout error mapping.
  """

  import ExUnit.Assertions
  import ExUnit.CaptureLog

  alias Picnic.{Error, Stub}

  @extra_key "field_added_by_picnic_tomorrow"

  @doc """
  Runs the full matrix. Required options:

    * `:fixture` — the decoded happy-path payload (map, or list of maps)
    * `:request` — `fn client, opts -> result end`; `opts` carries `:as`
    * `:corrupt_field` — a string key present in the fixture, to be
      re-stubbed with a wrong-typed value (a boolean, so don't pick a
      field the schema declares as `:boolean` or `:any`)

  Optional:

    * `:mutate` — `fn fixture, fun -> fixture end`, applying `fun` to each
      object the resource actually decodes. Defaults to mapping over the
      top-level payload, which is right whenever the decoded objects *are*
      the payload; resources that dig records out of a wrapper (a display
      page, say) pass their own.
  """
  def assert_drift_matrix(opts) do
    fixture = Keyword.fetch!(opts, :fixture)
    request = Keyword.fetch!(opts, :request)
    corrupt_field = Keyword.fetch!(opts, :corrupt_field)
    mutate = Keyword.get(opts, :mutate, &map_fixture/2)
    client = Picnic.Client.new()

    Stub.stub_json(fixture)
    assert {:ok, _body} = request.(client, [])

    Stub.stub_json(mutate.(fixture, &Map.put(&1, @extra_key, "surprise")))
    assert {:ok, decoded} = request.(client, as: :struct)
    assert %{raw: %{@extra_key => "surprise"}} = first(decoded)

    Stub.stub_json(mutate.(fixture, &Map.delete(&1, corrupt_field)))
    assert {:ok, decoded} = request.(client, as: :struct)
    assert Map.fetch!(first(decoded), String.to_existing_atom(corrupt_field)) == nil

    ref = attach_drift_handler()
    corrupt_atom = String.to_existing_atom(corrupt_field)
    Stub.stub_json(mutate.(fixture, &Map.put(&1, corrupt_field, true)))

    log =
      capture_log(fn ->
        assert {:ok, decoded} = request.(client, as: :struct)
        assert %{raw: _raw} = first(decoded)
      end)

    assert log =~ "Picnic API drift"

    # Telemetry handlers are global, so concurrent tests may deliver their own
    # drift events here too — receive selectively on the corrupted field.
    assert_receive {[:picnic, :schema, :drift], ^ref, %{count: _count},
                    %{fields: [^corrupt_atom]}}

    Stub.stub_html("<html><body>Something went wrong</body></html>")
    assert {:error, %Error{category: :decode}} = request.(client, [])

    Stub.stub_json(%{"error" => "unauthorized"}, 401)
    assert {:error, %Error{category: :auth, status: 401}} = request.(client, [])

    Stub.stub_json(%{"error" => "slow down"}, 429)
    assert {:error, %Error{category: :rate_limit, status: 429}} = request.(client, [])

    Stub.stub_transport_error(:timeout)
    assert {:error, %Error{category: :network, reason: :timeout}} = request.(client, [])
  end

  defp map_fixture(fixture, fun) when is_map(fixture), do: fun.(fixture)
  defp map_fixture(fixture, fun) when is_list(fixture), do: Enum.map(fixture, fun)

  defp first([head | _rest]), do: head
  defp first(single), do: single

  defp attach_drift_handler do
    :telemetry_test.attach_event_handlers(self(), [[:picnic, :schema, :drift]])
  end
end
