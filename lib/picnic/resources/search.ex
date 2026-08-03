defmodule Picnic.Resources.Search do
  @moduledoc """
  Product search.
  """

  alias Picnic.{Client, Decode, Error, HTTP, Resources}

  @doc """
  Searches the product catalogue.

  Returns a list of result groups, each holding matching products under
  `"items"`. Pass `as: :struct` to decode into `Picnic.Schema.SearchResult`
  structs. Remaining options are forwarded to the request.
  """
  @spec search(Client.t(), String.t(), keyword()) :: {:ok, term()} | {:error, Error.t()}
  def search(%Client{} = client, term, opts \\ []) do
    {schema, opts} = Resources.pop_schema(opts, Picnic.Schema.SearchResult)

    client
    |> HTTP.request(:get, "/search", [params: [search_term: term]] ++ opts)
    |> Decode.as(schema)
  end
end
