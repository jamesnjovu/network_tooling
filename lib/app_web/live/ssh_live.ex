defmodule AppWeb.SshLive do
  use AppWeb, :live_view

  @defaults %{
    "host" => "",
    "port" => "22",
    "user" => "",
    "password" => "",
    "command" => "uname -a"
  }

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:form, to_form(@defaults, as: :ssh))
     |> assign(:show_password?, false)
     |> assign(:running?, false)
     |> assign(:result, nil)}
  end

  @impl true
  def handle_event("validate", %{"ssh" => params}, socket) do
    {:noreply, assign(socket, :form, to_form(params, as: :ssh))}
  end

  def handle_event("toggle_password", _, socket) do
    {:noreply, update(socket, :show_password?, &(!&1))}
  end

  def handle_event("run", %{"ssh" => params}, socket) do
    send(self(), {:run, params})

    {:noreply,
     socket
     |> assign(:running?, true)
     |> assign(:result, nil)
     |> assign(:form, to_form(params, as: :ssh))}
  end

  @impl true
  def handle_info({:run, params}, socket) do
    result = do_exec(params)
    {:noreply, socket |> assign(:running?, false) |> assign(:result, result)}
  end

  defp do_exec(params) do
    host = String.trim(params["host"] || "")
    user = String.trim(params["user"] || "")
    password = params["password"] || ""
    command = params["command"] || ""
    port = parse_port(params["port"])

    cond do
      host == "" -> {:error, "Host is required."}
      user == "" -> {:error, "Username is required."}
      command == "" -> {:error, "Command is required."}
      true -> exec(host, port, user, password, command)
    end
  end

  defp exec(host, port, user, password, command) do
    case App.Network.ssh_exec(host, port, user, password, command) do
      {:ok, %{out: out, err: err, status: status}} ->
        {:ok, format_output(host, command, status, out, err)}

      {:error, _} = err ->
        err
    end
  end

  defp format_output(host, command, status, out, err) do
    sections = [
      "$ #{command}    (exit #{inspect(status)} on #{host})",
      out != "" && "--- stdout ---\n" <> out,
      err != "" && "--- stderr ---\n" <> err
    ]

    sections
    |> Enum.reject(&(&1 == false))
    |> Enum.join("\n")
  end

  defp parse_port(port) when is_integer(port), do: port

  defp parse_port(port) when is_binary(port) do
    case Integer.parse(String.trim(port)) do
      {n, _} -> n
      :error -> 22
    end
  end

  defp parse_port(_), do: 22

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_path={@current_path}>
      <.tool_header
        icon="hero-command-line"
        title="SSH"
        subtitle="Open an SSH session and run a single remote command."
      />

      <.form for={@form} id="ssh-form" phx-change="validate" phx-submit="run" class="space-y-6">
        <fieldset class="rounded-2xl border border-base-300 bg-base-200 p-4 space-y-3">
          <legend class="px-1 text-xs font-semibold uppercase tracking-wider text-base-content/60">
            Connection
          </legend>
          <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <.input field={@form[:host]} type="text" label="Host" required />
            <.input field={@form[:port]} type="number" label="Port" min="1" max="65535" required />
            <.input field={@form[:user]} type="text" label="Username" required />
            <div>
              <.input
                field={@form[:password]}
                type={if @show_password?, do: "text", else: "password"}
                label="Password"
                required
              />
              <button
                type="button"
                phx-click="toggle_password"
                class="btn btn-ghost btn-xs mt-1 gap-1"
              >
                <.icon
                  name={if @show_password?, do: "hero-eye-slash-micro", else: "hero-eye-micro"}
                  class="size-4"
                />
                {if @show_password?, do: "Hide", else: "Show"}
              </button>
            </div>
          </div>
        </fieldset>

        <fieldset class="rounded-2xl border border-base-300 bg-base-200 p-4 space-y-3">
          <legend class="px-1 text-xs font-semibold uppercase tracking-wider text-base-content/60">
            Command
          </legend>
          <.input field={@form[:command]} type="textarea" label="Command to run" rows="3" required />
        </fieldset>

        <.button type="submit" variant="primary" disabled={@running?}>
          <.icon name="hero-play" class="size-4" />
          {if @running?, do: "Running…", else: "Run"}
        </.button>
      </.form>

      <.result_panel
        result={@result}
        running?={@running?}
        running_label="Connecting and running command…"
        placeholder="Remote output will appear here."
      />
    </Layouts.app>
    """
  end
end
