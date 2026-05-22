defmodule AppWeb.PingLive do
  use AppWeb, :live_view

  @defaults %{"host" => "1.1.1.1", "count" => "4", "timeout" => "5"}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:form, to_form(@defaults, as: :ping))
     |> assign(:running?, false)
     |> assign(:result, nil)}
  end

  @impl true
  def handle_event("validate", %{"ping" => params}, socket) do
    {:noreply, assign(socket, :form, to_form(params, as: :ping))}
  end

  def handle_event("run", %{"ping" => params}, socket) do
    send(self(), {:run, params})

    {:noreply,
     socket
     |> assign(:running?, true)
     |> assign(:result, nil)
     |> assign(:form, to_form(params, as: :ping))}
  end

  @impl true
  def handle_info({:run, params}, socket) do
    result = do_ping(params)
    {:noreply, socket |> assign(:running?, false) |> assign(:result, result)}
  end

  defp do_ping(%{"host" => host} = params) do
    host = String.trim(host)
    count = clamp_int(params["count"], 1, 20, 4)
    timeout = clamp_int(params["timeout"], 1, 30, 5)

    cond do
      host == "" ->
        {:error, "Host is required."}

      not safe_host?(host) ->
        {:error, "Host contains invalid characters."}

      true ->
        args = ping_args(host, count, timeout)
        App.Network.run_cmd("ping", args)
    end
  end

  defp ping_args(host, count, timeout) do
    case :os.type() do
      {:unix, :darwin} ->
        ["-c", Integer.to_string(count), "-W", Integer.to_string(timeout * 1000), host]

      {:unix, _} ->
        ["-c", Integer.to_string(count), "-W", Integer.to_string(timeout), host]

      {:win32, _} ->
        ["-n", Integer.to_string(count), "-w", Integer.to_string(timeout * 1000), host]
    end
  end

  defp clamp_int(value, min, max, default) do
    parsed =
      case value do
        v when is_integer(v) -> v
        v when is_binary(v) -> v |> String.trim() |> Integer.parse() |> elem_or(default)
        _ -> default
      end

    parsed |> max(min) |> min(max)
  end

  defp elem_or(:error, default), do: default
  defp elem_or({n, _}, _default), do: n

  defp safe_host?(host), do: Regex.match?(~r/^[A-Za-z0-9\.\-:_]+$/, host)

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_path={@current_path}>
      <.tool_header
        icon="hero-signal"
        title="Ping"
        subtitle="Send ICMP echo requests to a host and measure latency."
      />

      <.form for={@form} id="ping-form" phx-change="validate" phx-submit="run" class="space-y-4">
        <div class="grid grid-cols-1 sm:grid-cols-4 gap-4">
          <div class="sm:col-span-2">
            <.input
              field={@form[:host]}
              type="text"
              label="Host"
              placeholder="1.1.1.1 or example.com"
              required
            />
          </div>
          <.input field={@form[:count]} type="number" label="Count" min="1" max="20" />
          <.input field={@form[:timeout]} type="number" label="Timeout (s)" min="1" max="30" />
        </div>

        <div class="flex items-center gap-3">
          <.button type="submit" variant="primary" disabled={@running?}>
            <.icon name="hero-play" class="size-4" />
            {if @running?, do: "Pinging…", else: "Ping"}
          </.button>
        </div>
      </.form>

      <.result_panel
        result={@result}
        running?={@running?}
        running_label="Pinging…"
        placeholder="Pings appear here."
      />
    </Layouts.app>
    """
  end
end
