defmodule AppWeb.DnsLive do
  use AppWeb, :live_view

  @types [
    {"A (IPv4)", "a"},
    {"AAAA (IPv6)", "aaaa"},
    {"MX (mail)", "mx"},
    {"NS (nameservers)", "ns"},
    {"TXT", "txt"},
    {"CNAME", "cname"},
    {"PTR (reverse)", "ptr"}
  ]

  @defaults %{"name" => "example.com", "type" => "a"}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:form, to_form(@defaults, as: :dns))
     |> assign(:types, @types)
     |> assign(:running?, false)
     |> assign(:result, nil)}
  end

  @impl true
  def handle_event("validate", %{"dns" => params}, socket) do
    {:noreply, assign(socket, :form, to_form(params, as: :dns))}
  end

  def handle_event("run", %{"dns" => params}, socket) do
    send(self(), {:run, params})

    {:noreply,
     socket
     |> assign(:running?, true)
     |> assign(:result, nil)
     |> assign(:form, to_form(params, as: :dns))}
  end

  @impl true
  def handle_info({:run, params}, socket) do
    result = do_lookup(params)
    {:noreply, socket |> assign(:running?, false) |> assign(:result, result)}
  end

  defp do_lookup(%{"name" => name, "type" => type}) do
    name = String.trim(name)

    cond do
      name == "" ->
        {:error, "Name is required."}

      not safe_name?(name) ->
        {:error, "Name contains invalid characters."}

      true ->
        atom_type = String.to_existing_atom(type)

        case App.Network.dns_lookup(name, atom_type) do
          {:ok, []} -> {:ok, "No #{String.upcase(type)} records for #{name}."}
          {:ok, records} -> {:ok, format_records(name, type, records)}
          {:error, _} = err -> err
        end
    end
  rescue
    ArgumentError -> {:error, "Unsupported record type."}
  end

  defp format_records(name, type, records) do
    "#{String.upcase(type)} records for #{name}:\n\n" <>
      Enum.map_join(records, "\n", &"  #{&1}")
  end

  defp safe_name?(name), do: Regex.match?(~r/^[A-Za-z0-9\.\-:_]+$/, name)

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_path={@current_path}>
      <.tool_header
        icon="hero-globe-alt"
        title="DNS Lookup"
        subtitle="Resolve A, AAAA, MX, NS, TXT, CNAME, and PTR records."
      />

      <.form for={@form} id="dns-form" phx-change="validate" phx-submit="run" class="space-y-4">
        <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <div class="sm:col-span-2">
            <.input field={@form[:name]} type="text" label="Name" placeholder="example.com" required />
          </div>
          <.input field={@form[:type]} type="select" label="Record type" options={@types} />
        </div>

        <.button type="submit" variant="primary" disabled={@running?}>
          <.icon name="hero-magnifying-glass" class="size-4" />
          {if @running?, do: "Looking up…", else: "Lookup"}
        </.button>
      </.form>

      <.result_panel
        result={@result}
        running?={@running?}
        running_label="Querying DNS…"
        placeholder="Records will appear here."
      />
    </Layouts.app>
    """
  end
end
