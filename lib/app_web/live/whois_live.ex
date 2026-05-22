defmodule AppWeb.WhoisLive do
  use AppWeb, :live_view

  @defaults %{"query" => "example.com"}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:form, to_form(@defaults, as: :whois))
     |> assign(:running?, false)
     |> assign(:result, nil)}
  end

  @impl true
  def handle_event("validate", %{"whois" => params}, socket) do
    {:noreply, assign(socket, :form, to_form(params, as: :whois))}
  end

  def handle_event("run", %{"whois" => params}, socket) do
    send(self(), {:run, params})

    {:noreply,
     socket
     |> assign(:running?, true)
     |> assign(:result, nil)
     |> assign(:form, to_form(params, as: :whois))}
  end

  @impl true
  def handle_info({:run, %{"query" => query}}, socket) do
    result =
      case String.trim(query) do
        "" -> {:error, "Query is required."}
        q -> lookup(q)
      end

    {:noreply, socket |> assign(:running?, false) |> assign(:result, result)}
  end

  defp lookup(query) do
    if safe?(query) do
      App.Network.run_cmd("whois", [query])
    else
      {:error, "Query contains invalid characters."}
    end
  end

  defp safe?(query), do: Regex.match?(~r/^[A-Za-z0-9\.\-:_]+$/, query)

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_path={@current_path}>
      <.tool_header
        icon="hero-identification"
        title="WHOIS"
        subtitle="Look up registration details for a domain or IP."
      />

      <.form for={@form} id="whois-form" phx-change="validate" phx-submit="run" class="space-y-4">
        <.input field={@form[:query]} type="text" label="Domain or IP" required />

        <.button type="submit" variant="primary" disabled={@running?}>
          <.icon name="hero-magnifying-glass" class="size-4" />
          {if @running?, do: "Looking up…", else: "Lookup"}
        </.button>
      </.form>

      <.result_panel
        result={@result}
        running?={@running?}
        running_label="Querying WHOIS server…"
        placeholder="Registration details will appear here."
      />
    </Layouts.app>
    """
  end
end
