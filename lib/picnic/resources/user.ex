defmodule Picnic.Resources.User do
  @moduledoc """
  The account profile — address, contact details, and household settings.

      {:ok, user} = Picnic.get_user(client)

  This endpoint needs an authenticated client, which makes it the cheapest
  way to check whether a stored token is still good: an expired one comes
  back as `%Picnic.Error{category: :auth, reason: :unauthorized}`.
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
