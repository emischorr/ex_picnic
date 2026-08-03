defmodule Picnic.ClientTest do
  use ExUnit.Case, async: true

  alias Picnic.Client

  test "new/1 resolves config onto the struct and the Req template" do
    client = Client.new(api_version: "16")

    assert client.base_url == "https://storefront-prod.nl.picnicinternational.com/api/16"
    assert client.auth_token == nil
    assert %Req.Request{} = client.req
    assert client.req.options.base_url == client.base_url
  end

  test "new/1 validates options" do
    assert_raise NimbleOptions.ValidationError, fn -> Client.new(country: :us) end
    assert_raise NimbleOptions.ValidationError, fn -> Client.new(api_version: 15) end
  end

  test "new/1 accepts a previously obtained token, skipping login" do
    assert Client.new(auth_token: "token-123").auth_token == "token-123"
  end

  test "put_token/2 returns an updated client" do
    client = Client.new()
    assert Client.put_token(client, "abc").auth_token == "abc"
    assert client.auth_token == nil
  end

  test "inspecting a client hides the token and the Req template" do
    inspected = inspect(Client.new(country: :de, auth_token: "secret-token"))

    refute inspected =~ "secret-token"
    refute inspected =~ "Req.Request"
    assert inspected =~ "country: :de"
    assert inspected =~ ~s(auth_token: "***")
    assert inspect(Client.new()) =~ "auth_token: nil"
  end
end
