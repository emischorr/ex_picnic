defmodule Picnic.SessionTest do
  use ExUnit.Case, async: true

  import Picnic.Fixtures

  alias Picnic.{Error, Session, Stub}

  # Routes by path and authenticates /cart only for the given token; login
  # always hands that token out. No call sequencing needed.
  defp stub_reauth_world(valid_token) do
    Stub.stub(fn conn ->
      case {conn.method, conn.request_path} do
        {"POST", "/api/15/user/login"} ->
          conn
          |> Plug.Conn.put_resp_header("x-picnic-auth", valid_token)
          |> Req.Test.json(load_fixture("login_success.json"))

        {"GET", "/api/15/cart"} ->
          cart_response(conn)
      end
    end)
  end

  defp cart_response(conn) do
    if Plug.Conn.get_req_header(conn, "x-picnic-auth") == ["good-token"] do
      Req.Test.json(conn, load_fixture("cart.json"))
    else
      conn |> Plug.Conn.put_status(401) |> Req.Test.json(%{"error" => "expired"})
    end
  end

  defp start_session(opts \\ []) do
    opts = Keyword.merge([email: "jane@example.com", password: "test"], opts)
    session = start_supervised!({Session, opts})
    Req.Test.allow(Picnic.Stub, self(), session)
    session
  end

  test "transparently logs in on the first :auth error and retries once" do
    stub_reauth_world("good-token")
    session = start_session()

    assert {:ok, %{"id" => "shopping_cart"}} = Session.get_cart(session)
    assert Session.client(session).auth_token == "good-token"
  end

  test "a stored token is used without logging in" do
    Stub.stub(fn conn ->
      assert conn.request_path == "/api/15/cart"
      assert Plug.Conn.get_req_header(conn, "x-picnic-auth") == ["good-token"]
      Req.Test.json(conn, load_fixture("cart.json"))
    end)

    session =
      start_session(token_store: {Session.TokenStore.Memory, token: "good-token"})

    assert {:ok, %{"id" => "shopping_cart"}} = Session.get_cart(session)
  end

  test "re-auths only once: a still-failing call returns its error" do
    stub_reauth_world("still-bad-token")
    session = start_session()

    assert {:error, %Error{category: :auth, status: 401}} = Session.get_cart(session)
  end

  test "a failed re-login surfaces the login error" do
    Stub.stub(fn conn ->
      case {conn.method, conn.request_path} do
        {"POST", "/api/15/user/login"} ->
          conn
          |> Plug.Conn.put_resp_header("x-picnic-auth", "provisional-token")
          |> Req.Test.json(load_fixture("login_2fa_required.json"))

        {"GET", "/api/15/cart"} ->
          conn |> Plug.Conn.put_status(401) |> Req.Test.json(%{})
      end
    end)

    session = start_session()

    assert {:error, %Error{category: :auth, reason: :two_factor_required}} =
             Session.get_cart(session)
  end

  test "run/2 applies the re-auth policy to arbitrary calls" do
    stub_reauth_world("good-token")
    session = start_session()

    assert {:ok, %{"id" => "shopping_cart"}} =
             Session.run(session, &Picnic.request(&1, :get, "/cart"))
  end
end
