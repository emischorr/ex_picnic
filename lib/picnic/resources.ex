defmodule Picnic.Resources do
  @moduledoc false

  # Shared plumbing for resource modules: every resource function accepts an
  # `:as` option controlling decoding — `nil`/`:map` (default, plain map),
  # `:struct` (the resource's default schema), or any `Picnic.Schema` module.

  @spec pop_schema(keyword(), module()) :: {module() | nil, keyword()}
  def pop_schema(opts, default) do
    case Keyword.pop(opts, :as) do
      {nil, opts} -> {nil, opts}
      {:map, opts} -> {nil, opts}
      {:struct, opts} -> {default, opts}
      {schema, opts} when is_atom(schema) -> {schema, opts}
    end
  end

  @spec path_segment(String.t()) :: String.t()
  def path_segment(value) when is_binary(value) do
    URI.encode(value, &URI.char_unreserved?/1)
  end
end
