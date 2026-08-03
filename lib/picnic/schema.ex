defmodule Picnic.Schema do
  @moduledoc """
  Behaviour for the optional, deliberately loose domain structs under
  `Picnic.Schema.*`.

  A schema declares its expected fields and their rough JSON types via
  `c:fields/0`; `Picnic.Decode` uses that to cast payloads leniently. Schemas
  carry no validation logic on purpose — they are a convenience layer over
  plain maps, and every struct keeps the untouched original payload in its
  `:raw` field.
  """

  @typedoc "Rough JSON type used for drift detection — not validation."
  @type field_type :: :any | :string | :integer | :number | :boolean | :list | :map

  @callback fields() :: %{atom() => field_type()}
end
