defmodule Picnic.AuthTest do
  use ExUnit.Case, async: true

  import Picnic.Fixtures

  alias Picnic.{Auth, Client, Error, Stub}

  # "test" -> md5
  @test_md5 "098f6bcd4621d373cade4e832627b4f6"

  describe "hash_password/1" do
    test "MD5-hashes plaintext to lowercase hex" do
      assert Auth.hash_password("test") == @test_md5
    end

    test "passes an already-hashed value through, normalised to lowercase" do
      assert Auth.hash_password(String.upcase(@test_md5)) == @test_md5
    end
  end

  describe "login/3" do
    test "posts hashed credentials and stores the token from x-picnic-auth" do
      Stub.stub(fn conn ->
        assert conn.method == "POST"
        assert conn.request_path == "/api/15/user/login"

        {:ok, body, conn} = Plug.Conn.read_body(conn)

        assert Jason.decode!(body) == %{
                 "key" => "jane@example.com",
                 "secret" => @test_md5,
                 "client_id" => 30_100
               }

        conn
        |> Plug.Conn.put_resp_header("x-picnic-auth", "fresh-token")
        |> Req.Test.json(load_fixture("login_success.json"))
      end)

      assert {:ok, %Client{auth_token: "fresh-token"}} =
               Picnic.login(Client.new(), "jane@example.com", "test")
    end

    test "a 2FA challenge is an explicit :two_factor_required error" do
      Stub.stub(fn conn ->
        conn
        |> Plug.Conn.put_resp_header("x-picnic-auth", "provisional-token")
        |> Req.Test.json(load_fixture("login_2fa_required.json"))
      end)

      assert {:error, %Error{category: :auth, reason: :two_factor_required} = error} =
               Picnic.login(Client.new(), "jane@example.com", "test")

      assert error.raw.auth_token == "provisional-token"
    end

    test "a success response without the auth header is a :missing_token error" do
      Stub.stub_json(load_fixture("login_success.json"))

      assert {:error, %Error{category: :auth, reason: :missing_token}} =
               Picnic.login(Client.new(), "jane@example.com", "test")
    end

    test "bad credentials map to an :auth error" do
      Stub.stub_json(%{"error" => %{"code" => "AUTH_ERROR"}}, 401)

      assert {:error, %Error{category: :auth, reason: :unauthorized, status: 401}} =
               Picnic.login(Client.new(), "jane@example.com", "wrong")
    end
  end

  describe "the 2FA handshake" do
    test "generate_2fa/2 posts the delivery channel" do
      Stub.stub(fn conn ->
        assert conn.request_path == "/api/15/user/2fa/generate"
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        assert Jason.decode!(body) == %{"channel" => "SMS"}
        Req.Test.json(conn, %{})
      end)

      client = Client.new(auth_token: "provisional-token")
      assert :ok = Auth.generate_2fa(client)
    end

    test "verify_2fa/2 sends the code and picks up a refreshed token" do
      Stub.stub(fn conn ->
        assert conn.request_path == "/api/15/user/2fa/verify"
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        assert Jason.decode!(body) == %{"otp" => "1234"}

        conn
        |> Plug.Conn.put_resp_header("x-picnic-auth", "verified-token")
        |> Req.Test.json(%{})
      end)

      client = Client.new(auth_token: "provisional-token")
      assert {:ok, %Client{auth_token: "verified-token"}} = Auth.verify_2fa(client, "1234")
    end

    test "verify_2fa/2 keeps the current token when none is returned" do
      Stub.stub_json(%{})

      client = Client.new(auth_token: "provisional-token")
      assert {:ok, %Client{auth_token: "provisional-token"}} = Auth.verify_2fa(client, "1234")
    end
  end
end
