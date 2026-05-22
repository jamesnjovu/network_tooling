defmodule AppWeb.PortCheckLive do
  use AppWeb, :live_view

  @defaults %{"host" => "example.com", "ports" => "22, 80, 443", "timeout" => "3000"}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:form, to_form(@defaults, as: :port))
     |> assign(:running?, false)
     |> assign(:result, nil)}
  end

  @impl true
  def handle_event("validate", %{"port" => params}, socket) do
    {:noreply, assign(socket, :form, to_form(params, as: :port))}
  end

  def handle_event("run", %{"port" => params}, socket) do
    send(self(), {:run, params})

    {:noreply,
     socket
     |> assign(:running?, true)
     |> assign(:result, nil)
     |> assign(:form, to_form(params, as: :port))}
  end

  @impl true
  def handle_info({:run, params}, socket) do
    result = do_check(params)
    {:noreply, socket |> assign(:running?, false) |> assign(:result, result)}
  end

  defp do_check(%{"host" => host, "ports" => ports_str} = params) do
    host = String.trim(host)
    timeout = clamp(params["timeout"], 100, 30_000, 3_000)
    ports = parse_ports(ports_str)

    cond do
      host == "" -> {:error, "Host is required."}
      not safe_host?(host) -> {:error, "Host contains invalid characters."}
      ports == [] -> {:error, "Provide at least one port (e.g. 22, 80, 443)."}
      true -> probe(host, ports, timeout)
    end
  end

  defp probe(host, ports, timeout) do
    rows =
      Enum.map(ports, fn port ->
        case App.Network.tcp_check(host, port, timeout) do
          {:ok, ms} -> {port, :open, ms}
          {:error, {reason, ms}} -> {port, :closed, {reason, ms}}
        end
      end)

    body =
      Enum.map_join(rows, "\n", fn
        {port, :open, ms} ->
          "  #{String.pad_leading(Integer.to_string(port), 5)}/tcp  OPEN     (#{ms} ms)"

        {port, :closed, {reason, ms}} ->
          "  #{String.pad_leading(Integer.to_string(port), 5)}/tcp  CLOSED   (#{inspect(reason)}, #{ms} ms)"
      end)

    summary = "TCP probe of #{host} (timeout #{timeout} ms):\n\n" <> body
    {:ok, summary}
  end

  defp parse_ports(str) do
    str
    |> String.split([",", " ", "\n", "\t"], trim: true)
    |> Enum.flat_map(&expand_range/1)
    |> Enum.filter(&(&1 in 1..65_535))
    |> Enum.uniq()
  end

  defp expand_range(token) do
    case String.split(token, "-", trim: true) do
      [single] ->
        case Integer.parse(single) do
          {n, ""} -> [n]
          _ -> []
        end

      [from, to] ->
        with {a, ""} <- Integer.parse(from),
             {b, ""} <- Integer.parse(to),
             true <- a <= b do
          Enum.to_list(a..b)
        else
          _ -> []
        end

      _ ->
        []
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
        icon="hero-bolt"
        title="Port Check"
        subtitle="Test TCP connectivity to one or more ports."
      />

      <.form for={@form} id="port-form" phx-change="validate" phx-submit="run" class="space-y-4">
        <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <.input field={@form[:host]} type="text" label="Host" required />
          <.input
            field={@form[:ports]}
            type="text"
            label="Ports"
            placeholder="22, 80, 443 or 8000-8010"
            required
          />
          <.input field={@form[:timeout]} type="number" label="Timeout (ms)" min="100" max="30000" />
        </div>

        <.button type="submit" variant="primary" disabled={@running?}>
          <.icon name="hero-play" class="size-4" />
          {if @running?, do: "Probing…", else: "Probe"}
        </.button>
      </.form>

      <.result_panel
        result={@result}
        running?={@running?}
        running_label="Probing ports…"
        placeholder="Per-port results will appear here."
      />
    </Layouts.app>
    """
  end
end
