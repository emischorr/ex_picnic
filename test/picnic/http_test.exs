defmodule Picnic.HTTPTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias Picnic.{Client, Error, Stub}

  defp client(opts \\ []), do: Client.new(opts)

  describe "the generic escape hatch" do
    test "reaches any endpoint and returns the decoded body" do
      Stub.stub(fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == "/api/15/unmodelled/endpoint"
        Req.Test.json(conn, %{"hello" => "world"})
      end)

      assert {:ok, %{"hello" => "world"}} =
               Picnic.request(client(), :get, "/unmodelled/endpoint")
    end

    test "passes json bodies and params through" do
      Stub.stub(fn conn ->
        assert conn.method == "POST"
        assert conn.query_string == "foo=bar"
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        assert Jason.decode!(body) == %{"product_id" => "p1", "count" => 2}
        Req.Test.json(conn, %{"ok" => true})
      end)

      assert {:ok, %{"ok" => true}} =
               Picnic.request(client(), :post, "/cart/add_product",
                 json: %{product_id: "p1", count: 2},
                 params: [foo: "bar"]
               )
    end

    test "sends the auth token once the client has one" do
      Stub.stub(fn conn ->
        assert Plug.Conn.get_req_header(conn, "x-picnic-auth") == ["tok-1"]
        assert [agent] = Plug.Conn.get_req_header(conn, "x-picnic-agent")
        assert is_binary(agent)
        Req.Test.json(conn, %{})
      end)

      client = Client.put_token(client(), "tok-1")
      assert {:ok, %{}} = Picnic.request(client, :get, "/user")
    end

    test "an empty body is {:ok, nil}" do
      Stub.stub(fn conn -> Plug.Conn.send_resp(conn, 204, "") end)
      assert {:ok, nil} = Picnic.request(client(), :get, "/whatever")
    end
  end

  describe "error mapping" do
    test "404 is an :http client error" do
      Stub.stub_json(%{"error" => "nope"}, 404)

      assert {:error, %Error{category: :http, reason: :client_error, status: 404}} =
               Picnic.request(client(), :get, "/user")
    end

    test "500 is an :http server error carrying the raw body" do
      Stub.stub_json(%{"error" => "boom"}, 500)

      assert {:error, %Error{category: :http, reason: :server_error, raw: %{"error" => "boom"}}} =
               Picnic.request(client(), :get, "/user")
    end

    test "403 is an :auth error" do
      Stub.stub_json(%{}, 403)

      assert {:error, %Error{category: :auth, reason: :forbidden}} =
               Picnic.request(client(), :get, "/user")
    end

    test "a connection error is a :network error" do
      Stub.stub_transport_error(:econnrefused)

      assert {:error, %Error{category: :network, reason: :econnrefused}} =
               Picnic.request(client(), :get, "/user")
    end
  end

  describe "telemetry" do
    test "emits request start and stop events" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:picnic, :request, :start],
          [:picnic, :request, :stop]
        ])

      Stub.stub_json(%{})
      Picnic.request(client(), :get, "/user")

      assert_received {[:picnic, :request, :start], ^ref, %{system_time: _},
                       %{method: :get, path: "/user"}}

      assert_received {[:picnic, :request, :stop], ^ref, %{duration: _}, %{status: 200}}
    end

    test "stop metadata carries the error category on failure" do
      ref = :telemetry_test.attach_event_handlers(self(), [[:picnic, :request, :stop]])

      Stub.stub_json(%{}, 429)
      Picnic.request(client(), :get, "/user")

      assert_received {[:picnic, :request, :stop], ^ref, _measurements,
                       %{status: 429, error: :rate_limit}}
    end
  end

  describe "retries" do
    test "transient server errors are retried" do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      Stub.stub(fn conn ->
        Agent.update(counter, &(&1 + 1))
        conn |> Plug.Conn.put_status(500) |> Req.Test.json(%{})
      end)

      client = client(req_options: [retry: :safe_transient, retry_delay: 0, max_retries: 2])

      capture_log(fn ->
        assert {:error, %Error{category: :http, status: 500}} =
                 Picnic.request(client, :get, "/user")
      end)

      assert Agent.get(counter, & &1) == 3
    end

    test "auth failures are never retried" do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      Stub.stub(fn conn ->
        Agent.update(counter, &(&1 + 1))
        conn |> Plug.Conn.put_status(401) |> Req.Test.json(%{})
      end)

      client = client(req_options: [retry: :safe_transient, retry_delay: 0, max_retries: 2])

      assert {:error, %Error{category: :auth}} = Picnic.request(client, :get, "/user")
      assert Agent.get(counter, & &1) == 1
    end
  end

  describe "response/4" do
    test "hands back failing responses instead of classifying them" do
      Stub.stub_json(%{"error" => "nope"}, 401)

      assert {:ok, %Req.Response{status: 401}} =
               Picnic.HTTP.response(client(), :get, "/user")

      Stub.stub_json(%{"error" => "nope"}, 401)

      assert {:error, %Error{category: :auth, reason: :unauthorized}} =
               Picnic.HTTP.raw_request(client(), :get, "/user")
    end

    test "transport failures are still errors" do
      Stub.stub_transport_error(:econnrefused)

      assert {:error, %Error{category: :network, reason: :econnrefused}} =
               Picnic.HTTP.response(client(), :get, "/user")
    end
  end
end
