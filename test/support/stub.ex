defmodule Picnic.Stub do
  @moduledoc """
  The `Req.Test` stub name (wired via `:req_options` in `config/test.exs`)
  plus small helpers for the common canned responses.
  """

  def stub(fun), do: Req.Test.stub(__MODULE__, fun)

  def stub_json(data, status \\ 200) do
    stub(fn conn -> conn |> Plug.Conn.put_status(status) |> Req.Test.json(data) end)
  end

  def stub_html(html, status \\ 200) do
    stub(fn conn -> conn |> Plug.Conn.put_status(status) |> Req.Test.html(html) end)
  end

  def stub_transport_error(reason) do
    stub(fn conn -> Req.Test.transport_error(conn, reason) end)
  end
end
