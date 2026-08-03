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
      stub_2fa_challenge()

      assert {:error, %Error{category: :auth, reason: :two_factor_required} = error} =
               Picnic.login(Client.new(), "jane@example.com", "test")

      assert error.raw.auth_token == "provisional-token"
      assert %Client{auth_token: "provisional-token"} = error.raw.client
    end

    test "a 2FA challenge returned with a non-success status keeps the token" do
      stub_2fa_challenge(403)

      assert {:error, %Error{reason: :two_factor_required, status: 403} = error} =
               Picnic.login(Client.new(), "jane@example.com", "test")

      assert error.raw.auth_token == "provisional-token"
      assert %Client{auth_token: "provisional-token"} = error.raw.client
    end

    test "send_2fa: true requests the code with the provisional token" do
      stub_login_then_generate(200)

      assert {:error, %Error{reason: :two_factor_required} = error} =
               Picnic.login(Client.new(), "jane@example.com", "test", send_2fa: true)

      refute Map.has_key?(error.raw, :generate_error)
      assert_received :code_generated
    end

    test "send_2fa: true reports a failure to send without losing the client" do
      stub_login_then_generate(401)

      assert {:error, %Error{reason: :two_factor_required} = error} =
               Picnic.login(Client.new(), "jane@example.com", "test", send_2fa: true)

      assert %Error{reason: :unauthorized} = error.raw.generate_error
      assert error.message =~ "sending the code failed"
      assert %Client{auth_token: "provisional-token"} = error.raw.client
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

  describe "resuming from the login result" do
    test "the login error carries the client through the whole handshake" do
      stub_2fa_challenge()
      result = Picnic.login(Client.new(), "jane@example.com", "test")

      Stub.stub(fn conn ->
        assert conn.request_path == "/api/15/user/2fa/generate"
        assert Plug.Conn.get_req_header(conn, "x-picnic-auth") == ["provisional-token"]
        Req.Test.json(conn, %{})
      end)

      assert :ok = Auth.generate_2fa(result)

      Stub.stub(fn conn ->
        assert conn.request_path == "/api/15/user/2fa/verify"
        assert Plug.Conn.get_req_header(conn, "x-picnic-auth") == ["provisional-token"]

        conn
        |> Plug.Conn.put_resp_header("x-picnic-auth", "verified-token")
        |> Req.Test.json(%{})
      end)

      assert {:ok, %Client{auth_token: "verified-token"}} = Auth.verify_2fa(result, "1234")
    end

    test "a 2FA challenge sent with a non-success status still resumes" do
      stub_2fa_challenge(403)
      result = Picnic.login(Client.new(), "jane@example.com", "test")

      Stub.stub(fn conn ->
        assert Plug.Conn.get_req_header(conn, "x-picnic-auth") == ["provisional-token"]
        Req.Test.json(conn, %{})
      end)

      assert :ok = Auth.generate_2fa(result)
    end

    test "any other error passes through untouched" do
      failed = {:error, %Error{category: :auth, reason: :unauthorized, status: 401}}

      assert ^failed = Auth.generate_2fa(failed)
      assert ^failed = Auth.verify_2fa(failed, "1234")
    end

    test "a login that needed no second factor is not verified again" do
      client = Client.new(auth_token: "fresh-token")

      assert {:ok, ^client} = Auth.verify_2fa({:ok, client}, "1234")

      assert {:error, %Error{reason: :no_second_factor_pending}} =
               Auth.generate_2fa({:ok, client})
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

  defp stub_2fa_challenge(status \\ 200) do
    Stub.stub(fn conn ->
      conn
      |> Plug.Conn.put_resp_header("x-picnic-auth", "provisional-token")
      |> Plug.Conn.put_status(status)
      |> Req.Test.json(load_fixture("login_2fa_required.json"))
    end)
  end

  defp stub_login_then_generate(generate_status) do
    test_process = self()

    Stub.stub(fn conn ->
      case conn.request_path do
        "/api/15/user/login" ->
          conn
          |> Plug.Conn.put_resp_header("x-picnic-auth", "provisional-token")
          |> Req.Test.json(load_fixture("login_2fa_required.json"))

        "/api/15/user/2fa/generate" ->
          assert Plug.Conn.get_req_header(conn, "x-picnic-auth") == ["provisional-token"]
          send(test_process, :code_generated)

          conn
          |> Plug.Conn.put_status(generate_status)
          |> Req.Test.json(%{})
      end
    end)
  end
end
