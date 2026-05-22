defmodule AppWeb.TracerouteLive do
  use AppWeb, :live_view

  @defaults %{"host" => "1.1.1.1", "max_hops" => "20"}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:form, to_form(@defaults, as: :tr))
     |> assign(:running?, false)
     |> assign(:result, nil)}
  end

  @impl true
  def handle_event("validate", %{"tr" => params}, socket) do
    {:noreply, assign(socket, :form, to_form(params, as: :tr))}
  end

  def handle_event("run", %{"tr" => params}, socket) do
    send(self(), {:run, params})

    {:noreply,
     socket
     |> assign(:running?, true)
     |> assign(:result, nil)
     |> assign(:form, to_form(params, as: :tr))}
  end

  @impl true
  def handle_info({:run, params}, socket) do
    result = do_trace(params)
    {:noreply, socket |> assign(:running?, false) |> assign(:result, result)}
  end

  defp do_trace(%{"host" => host} = params) do
    host = String.trim(host)
    max_hops = clamp(params["max_hops"], 1, 64, 20)

    cond do
      host == "" -> {:error, "Host is required."}
      not safe_host?(host) -> {:error, "Host contains invalid characters."}
      true -> run_trace(host, max_hops)
    end
  end

  defp run_trace(host, max_hops) do
    case :os.type() do
      {:win32, _} ->
        App.Network.run_cmd("tracert", ["-h", Integer.to_string(max_hops), host])

      _ ->
        App.Network.run_cmd("traceroute", ["-m", Integer.to_string(max_hops), host])
    end
  end

  defp clamp(value, min, max, default) do
    parsed =
      case value do
        v when is_integer(v) ->
          v

        v when is_binary(v) ->
          case Integer.parse(String.trim(v)) do
            {n, _} -> n
            :error -> default
          end

        _ ->
          default
      end

    parsed |> Kernel.max(min) |> Kernel.min(max)
  end

  defp safe_host?(host), do: Regex.match?(~r/^[A-Za-z0-9\.\-:_]+$/, host)

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_path={@current_path}>
      <.tool_header
        icon="hero-map"
        title="Traceroute"
        subtitle="Trace the path packets take to a destination, hop by hop."
      />

      <.form for={@form} id="traceroute-form" phx-change="validate" phx-submit="run" class="space-y-4">
        <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <div class="sm:col-span-2">
            <.input
              field={@form[:host]}
              type="text"
              label="Host"
              placeholder="1.1.1.1 or example.com"
              required
            />
          </div>
          <.input field={@form[:max_hops]} type="number" label="Max hops" min="1" max="64" />
        </div>

        <.button type="submit" variant="primary" disabled={@running?}>
          <.icon name="hero-play" class="size-4" />
          {if @running?, do: "Tracing…", else: "Trace"}
        </.button>
      </.form>

      <.result_panel
        result={@result}
        running?={@running?}
        running_label="Tracing route — this can take up to a minute…"
        placeholder="Trace output will appear here."
      />
    </Layouts.app>
    """
  end
end
