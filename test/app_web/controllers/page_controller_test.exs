defmodule AppWeb.PageControllerTest do
  use AppWeb.ConnCase

  import Phoenix.LiveViewTest

  test "GET / renders the dashboard with tool links", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/")

    assert html =~ "Network Tooling"
    assert has_element?(view, "a[href=\"/ping\"]")
    assert has_element?(view, "a[href=\"/ssh\"]")
    assert has_element?(view, "a[href=\"/sftp-test\"]")
  end
end
