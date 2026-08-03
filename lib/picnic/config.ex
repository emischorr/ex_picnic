defmodule Picnic.Config do
  @moduledoc """
  Resolves client configuration.

  All values are plain data and every one of them can be overridden through
  `Picnic.Client.new/1`, so an API change on Picnic's side — a bumped path
  version, a new required header — is a configuration change for users of this
  library, never a code change.

  Resolution order for each setting:

    1. options passed to `Picnic.Client.new/1`
    2. application environment for `:ex_picnic` (defaults only — the core never
       reads app env at request time)
    3. the built-in defaults below

  The default base URL is
  `https://storefront-prod.<country>.picnicinternational.com/api/<version>`;
  pass `:base_url` to replace it wholesale (the `:api_version` and `:country`
  settings are then ignored for URL building).
  """

  @default_country :nl
  @default_api_version "15"
  @default_client_id 30_100

  @hosts %{
    nl: "https://storefront-prod.nl.picnicinternational.com",
    de: "https://storefront-prod.de.picnicinternational.com",
    fr: "https://storefront-prod.fr.picnicinternational.com"
  }

  # Header values mimic the official mobile app; Picnic rejects requests
  # without a plausible agent/device pair.
  @default_headers %{
    "x-picnic-agent" => "30100;1.15.232-15108",
    "x-picnic-did" => "3C417201548B2E3B",
    "user-agent" => "okhttp/3.12.2"
  }

  @type t :: %{
          country: :nl | :de | :fr,
          api_version: String.t(),
          base_url: String.t(),
          client_id: integer(),
          headers: %{String.t() => String.t()},
          req_options: keyword()
        }

  @doc """
  Resolves the full configuration map from the given options, the `:ex_picnic`
  application environment, and built-in defaults — in that order of precedence.
  """
  @spec resolve(keyword()) :: t()
  def resolve(opts \\ []) do
    env = Application.get_all_env(:ex_picnic)

    country = layered(opts, env, :country, @default_country)
    api_version = layered(opts, env, :api_version, @default_api_version)

    %{
      country: country,
      api_version: api_version,
      base_url: layered(opts, env, :base_url, base_url(country, api_version)),
      client_id: layered(opts, env, :client_id, @default_client_id),
      headers:
        @default_headers
        |> Map.merge(Keyword.get(env, :headers, %{}))
        |> Map.merge(Keyword.get(opts, :headers, %{})),
      req_options:
        Keyword.merge(
          Keyword.get(env, :req_options, []),
          Keyword.get(opts, :req_options, [])
        )
    }
  end

  @doc """
  Builds the default base URL for a country and API version.
  """
  @spec base_url(:nl | :de | :fr, String.t()) :: String.t()
  def base_url(country, api_version) do
    "#{Map.fetch!(@hosts, country)}/api/#{api_version}"
  end

  defp layered(opts, env, key, default) do
    Keyword.get(opts, key, Keyword.get(env, key, default))
  end
end
