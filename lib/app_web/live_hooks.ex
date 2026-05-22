defmodule AppWeb.LiveHooks do
  @moduledoc """
  Shared LiveView on_mount hooks.
  """
  import Phoenix.Component
  import Phoenix.LiveView

  def on_mount(:track_path, _params, _session, socket) do
    {:cont,
     socket
     |> assign_new(:current_path, fn -> "/" end)
     |> attach_hook(:track_path, :handle_params, &set_current_path/3)}
  end

  defp set_current_path(_params, url, socket) do
    path =
      case URI.parse(url) do
        %URI{path: nil} -> "/"
        %URI{path: path} -> path
      end

    {:cont, assign(socket, :current_path, path)}
  end
end
