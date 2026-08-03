defmodule Picnic.Decode do
  @moduledoc """
  Lenient decoding of API payloads.

  The Picnic API is unofficial and its payloads drift. The decoder is built so
  that drift degrades gracefully instead of breaking callers:

    * By default responses stay **plain maps** — that always works.
    * Typed structs (`Picnic.Schema.*`) are an opt-in convenience: known
      fields are mapped in, unknown fields are ignored, missing fields become
      `nil`, and the complete original payload is stashed under `:raw` so
      nothing is ever lost.
    * A field with a surprising type is **not** an error: the value is kept
      as-is, a `[:picnic, :schema, :drift]` telemetry event is emitted, and a
      `Logger.warning` is logged. Callers who need a field the struct doesn't
      model can always reach into `:raw`.
    * Only a payload whose overall shape can't be reconciled with the struct
      at all (e.g. a bare string where an object was expected) becomes
      `{:error, %Picnic.Error{category: :schema}}`.
  """

  require Logger

  alias Picnic.Error

  @doc """
  Optionally casts a `Picnic.HTTP.request/4` result into a schema struct.

  With `schema` set to `nil` the result passes through untouched (plain map).
  With a `Picnic.Schema` module, maps are cast into the struct and lists are
  cast element-wise. Errors pass through untouched.
  """
  @spec as(Picnic.HTTP.result(), module() | nil) :: Picnic.HTTP.result()
  def as(result, schema \\ nil)

  def as({:error, _} = error, _schema), do: error
  def as({:ok, _} = ok, nil), do: ok
  def as({:ok, body}, schema) when is_map(body), do: {:ok, cast(body, schema)}

  def as({:ok, body}, schema) when is_list(body) do
    {:ok,
     Enum.map(body, fn
       item when is_map(item) -> cast(item, schema)
       item -> item
     end)}
  end

  def as({:ok, body}, schema) do
    {:error,
     %Error{
       category: :schema,
       reason: :unexpected_shape,
       message: "expected an object decodable as #{inspect(schema)}, got: #{inspect(body)}",
       raw: body
     }}
  end

  @doc """
  Casts one JSON object into `schema`'s struct, leniently.

  Never raises on payload contents: unknown fields are dropped, missing ones
  are `nil`, mistyped ones are kept verbatim (with a drift warning), and the
  whole original ends up under `:raw`.
  """
  @spec cast(map(), module()) :: struct()
  def cast(body, schema) when is_map(body) do
    {fields, drifted} =
      Enum.map_reduce(schema.fields(), [], fn {field, type}, drifted ->
        value = Map.get(body, Atom.to_string(field))

        if is_nil(value) or of_type?(value, type) do
          {{field, value}, drifted}
        else
          {{field, value}, [field | drifted]}
        end
      end)

    if drifted != [] do
      report_drift(
        schema,
        drifted,
        body,
        "unexpected types for #{inspect(drifted)}, kept verbatim"
      )
    end

    struct(schema, [{:raw, body} | fields])
  end

  @doc false
  @spec report_drift(module(), [atom()], term(), String.t()) :: :ok
  def report_drift(schema, fields, body, detail) do
    :telemetry.execute(
      [:picnic, :schema, :drift],
      %{count: length(fields)},
      %{schema: schema, fields: fields, raw: body}
    )

    Logger.warning(
      "Picnic API drift while decoding #{inspect(schema)}: #{detail}; full payload in :raw"
    )
  end

  defp of_type?(_value, :any), do: true
  defp of_type?(value, :string), do: is_binary(value)
  defp of_type?(value, :integer), do: is_integer(value)
  defp of_type?(value, :number), do: is_number(value)
  defp of_type?(value, :boolean), do: is_boolean(value)
  defp of_type?(value, :list), do: is_list(value)
  defp of_type?(value, :map), do: is_map(value)
end
