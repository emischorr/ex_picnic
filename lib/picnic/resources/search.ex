defmodule Picnic.Resources.Search do
  @moduledoc """
  Product search.

  A search returns a flat list of products, most relevant first:

      {:ok, products} = Picnic.search(client, "melk")

  Picnic serves search as a display page, so the response carries banners,
  category headers and promotion tiles around the products. This module keeps
  the products and drops the presentation. When you want the whole page, ask
  for it directly:

      Picnic.request(client, :get, "/pages/search-page-results",
        params: [search_term: "melk"]
      )
  """

  alias Picnic.{Client, Decode, Error, HTTP, Page, Resources}

  @path "/pages/search-page-results"

  @doc """
  Searches the product catalogue.

  Returns the matching products as plain maps; pass `as: :struct` to decode
  them into `Picnic.Schema.SearchResult` structs. Remaining options are
  forwarded to the request. A search that matches nothing is `{:ok, []}`.
  """
  @spec search(Client.t(), String.t(), keyword()) :: {:ok, term()} | {:error, Error.t()}
  def search(%Client{} = client, term, opts \\ []) do
    {schema, opts} = Resources.pop_schema(opts, Picnic.Schema.SearchResult)

    client
    |> HTTP.request(:get, @path, [params: [search_term: term]] ++ opts)
    |> Page.selling_units()
    |> Decode.as(schema)
  end
end
