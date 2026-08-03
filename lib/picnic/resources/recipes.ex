defmodule Picnic.Resources.Recipes do
  @moduledoc """
  Recipes.
  """

  alias Picnic.{Client, Decode, Error, HTTP, Resources}

  @type result :: {:ok, term()} | {:error, Error.t()}

  @doc """
  Lists recipes. Pass `as: :struct` to decode into `Picnic.Schema.Recipe`
  structs.
  """
  @spec list(Client.t(), keyword()) :: result()
  def list(%Client{} = client, opts \\ []) do
    {schema, opts} = Resources.pop_schema(opts, Picnic.Schema.Recipe)

    client
    |> HTTP.request(:get, "/recipes", opts)
    |> Decode.as(schema)
  end

  @doc """
  Fetches one recipe by id. Pass `as: :struct` to decode into a
  `Picnic.Schema.Recipe`.
  """
  @spec get(Client.t(), String.t(), keyword()) :: result()
  def get(%Client{} = client, recipe_id, opts \\ []) do
    {schema, opts} = Resources.pop_schema(opts, Picnic.Schema.Recipe)

    client
    |> HTTP.request(:get, "/recipes/#{Resources.path_segment(recipe_id)}", opts)
    |> Decode.as(schema)
  end
end
