defmodule Picnic.Resources.User do
  @moduledoc """
  The account profile.
  """

  alias Picnic.{Client, Decode, Error, HTTP, Resources}

  @doc """
  Fetches the logged-in user's profile. Pass `as: :struct` to decode into a
  `Picnic.Schema.User`.
  """
  @spec get(Client.t(), keyword()) :: {:ok, term()} | {:error, Error.t()}
  def get(%Client{} = client, opts \\ []) do
    {schema, opts} = Resources.pop_schema(opts, Picnic.Schema.User)

    client
    |> HTTP.request(:get, "/user", opts)
    |> Decode.as(schema)
  end
end
