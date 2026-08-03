defmodule Picnic.ConfigTest do
  use ExUnit.Case, async: true

  alias Picnic.Config

  test "resolves sensible defaults" do
    config = Config.resolve()

    assert config.country == :nl
    assert config.api_version == "15"
    assert config.base_url == "https://storefront.picnic.app/api/15"
    assert config.client_id == 30_100
    assert is_binary(config.headers["x-picnic-agent"])
    assert is_binary(config.headers["x-picnic-did"])
    assert is_binary(config.headers["user-agent"])
  end

  test "an API version bump is a config change, not a code change" do
    assert Config.resolve(api_version: "16").base_url == "https://storefront.picnic.app/api/16"
  end

  test "an explicit base_url wins wholesale" do
    config = Config.resolve(base_url: "https://example.test/api/99", api_version: "15")
    assert config.base_url == "https://example.test/api/99"
  end

  test "custom headers merge over the defaults" do
    config = Config.resolve(headers: %{"x-picnic-did" => "AAAA", "x-extra" => "1"})

    assert config.headers["x-picnic-did"] == "AAAA"
    assert config.headers["x-extra"] == "1"
    assert is_binary(config.headers["x-picnic-agent"])
  end

  test "req_options from the app env act as defaults under explicit options" do
    config = Config.resolve(req_options: [retry: :transient])

    assert config.req_options[:retry] == :transient
    assert config.req_options[:plug] == {Req.Test, Picnic.Stub}
  end

  test "builds base URLs per country" do
    assert Config.base_url(:de, "15") =~ "/api/15"
  end
end
