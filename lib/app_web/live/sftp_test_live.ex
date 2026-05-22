defmodule AppWeb.SftpTestLive do
  use AppWeb, :live_view

  require Logger

  @default_conn %{
    "host" => "",
    "user" => "",
    "password" => "",
    "port" => "22"
  }

  @default_op %{
    "operation" => "connect",
    "remote_path" => "/",
    "new_path" => "",
    "local_path" => "",
    "content" => ""
  }

  @operations [
    {"Connect (test only)", "connect"},
    {"List directory", "list_dir"},
    {"File / directory info", "file_info"},
    {"Read remote file", "read_file"},
    {"Write remote file", "write_file"},
    {"Upload local file", "upload_file"},
    {"Download remote file", "download_file"},
    {"Make directory", "make_dir"},
    {"Delete file", "delete_file"},
    {"Delete directory", "delete_dir"},
    {"Rename / move", "rename"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    params = Map.merge(@default_conn, @default_op)

    {:ok,
     socket
     |> assign(:form, to_form(params, as: :sftp))
     |> assign(:operation, params["operation"])
     |> assign(:operations, @operations)
     |> assign(:running?, false)
     |> assign(:show_password?, false)
     |> assign(:result, nil)}
  end

  @impl true
  def handle_event("validate", %{"sftp" => params}, socket) do
    {:noreply,
     socket
     |> assign(:form, to_form(params, as: :sftp))
     |> assign(:operation, params["operation"] || "connect")}
  end

  def handle_event("toggle_password", _params, socket) do
    {:noreply, update(socket, :show_password?, &(!&1))}
  end

  def handle_event("run", %{"sftp" => params}, socket) do
    send(self(), {:run, params})

    {:noreply,
     socket
     |> assign(:running?, true)
     |> assign(:result, nil)
     |> assign(:form, to_form(params, as: :sftp))
     |> assign(:operation, params["operation"] || "connect")}
  end

  @impl true
  def handle_info({:run, params}, socket) do
    result = run_operation(params)
    {:noreply, socket |> assign(:running?, false) |> assign(:result, result)}
  end

  defp run_operation(params) do
    with {:ok, pid} <- open(params) do
      try do
        do_run(params["operation"], pid, params)
      after
        SFTPClient.disconnect(pid)
      end
    end
    |> normalize()
  end

  defp do_run("connect", _pid, params) do
    {:ok, "Connected to #{params["host"]}:#{params["port"]} as #{params["user"]}."}
  end

  defp do_run("list_dir", pid, %{"remote_path" => path}) do
    case SFTPClient.list_dir(pid, path) do
      {:ok, entries} ->
        listing =
          entries
          |> Enum.sort()
          |> Enum.join("\n")

        {:ok, "Contents of #{path}:\n\n#{listing}"}

      other ->
        other
    end
  end

  defp do_run("file_info", pid, %{"remote_path" => path}) do
    case SFTPClient.file_info(pid, path) do
      {:ok, info} -> {:ok, format_file_info(path, info)}
      other -> other
    end
  end

  defp do_run("read_file", pid, %{"remote_path" => path}) do
    case SFTPClient.read_file(pid, path) do
      {:ok, data} -> {:ok, "Read #{byte_size(data)} bytes from #{path}:\n\n#{preview(data)}"}
      other -> other
    end
  end

  defp do_run("write_file", pid, %{"remote_path" => path, "content" => content}) do
    pid
    |> SFTPClient.write_file(path, content)
    |> tag_ok("Wrote #{byte_size(content)} bytes to #{path}.")
  end

  defp do_run("upload_file", pid, %{"local_path" => local, "remote_path" => remote}) do
    pid
    |> SFTPClient.upload_file(local, remote)
    |> tag_ok("Uploaded #{local} to #{remote}.")
  end

  defp do_run("download_file", pid, %{"remote_path" => remote, "local_path" => local}) do
    pid
    |> SFTPClient.download_file(remote, local)
    |> tag_ok("Downloaded #{remote} to #{local}.")
  end

  defp do_run("make_dir", pid, %{"remote_path" => path}) do
    pid
    |> SFTPClient.make_dir(path)
    |> tag_ok("Created directory #{path}.")
  end

  defp do_run("delete_file", pid, %{"remote_path" => path}) do
    pid
    |> SFTPClient.delete_file(path)
    |> tag_ok("Deleted file #{path}.")
  end

  defp do_run("delete_dir", pid, %{"remote_path" => path}) do
    pid
    |> SFTPClient.delete_dir(path)
    |> tag_ok("Deleted directory #{path}.")
  end

  defp do_run("rename", pid, %{"remote_path" => old, "new_path" => new}) do
    pid
    |> SFTPClient.rename(old, new)
    |> tag_ok("Renamed #{old} → #{new}.")
  end

  defp do_run(op, _pid, _params), do: {:error, "Unknown operation: #{op}"}

  defp tag_ok({:error, _} = err, _message), do: err
  defp tag_ok(_, message), do: {:ok, message}

  defp open(%{"host" => host, "user" => user, "password" => pass, "port" => port}) do
    SFTPClient.connect(
      host: String.trim(host),
      user: String.trim(user),
      password: pass,
      port: parse_port(port),
      connect_timeout: 12_000,
      operation_timeout: 12_000
    )
  end

  defp parse_port(port) when is_integer(port), do: port

  defp parse_port(port) when is_binary(port) do
    case Integer.parse(String.trim(port)) do
      {n, _} -> n
      :error -> 22
    end
  end

  defp parse_port(_), do: 22

  defp normalize({:ok, message}) when is_binary(message), do: {:ok, message}
  defp normalize({:ok, value}), do: {:ok, inspect(value, pretty: true)}
  defp normalize({:error, %{message: message}}), do: {:error, message}
  defp normalize({:error, message}) when is_binary(message), do: {:error, message}
  defp normalize({:error, reason}), do: {:error, inspect(reason)}

  defp format_file_info(path, %File.Stat{} = info) do
    """
    #{path}
    type:    #{info.type}
    size:    #{info.size} bytes
    access:  #{info.access}
    mode:    #{Integer.to_string(info.mode, 8)}
    mtime:   #{inspect(info.mtime)}
    atime:   #{inspect(info.atime)}
    ctime:   #{inspect(info.ctime)}
    uid:     #{info.uid}
    gid:     #{info.gid}
    """
  end

  defp preview(data) when byte_size(data) <= 2_000, do: data

  defp preview(data) do
    <<head::binary-size(2_000), _rest::binary>> = data
    head <> "\n\n… (truncated)"
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_path={@current_path}>
      <div class="space-y-6">
        <div>
          <h1 class="text-2xl font-semibold">SFTP Test Console</h1>
          <p class="text-sm text-base-content/70">
            All values are taken from this form — no database lookup.
          </p>
        </div>

        <.form for={@form} phx-change="validate" phx-submit="run" class="space-y-6">
          <fieldset class="fieldset bg-base-200 rounded-box border border-base-300 p-4 space-y-2">
            <legend class="fieldset-legend px-1">Connection</legend>
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <.input field={@form[:host]} type="text" label="Host" required />
              <.input field={@form[:port]} type="number" label="Port" required />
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

          <fieldset class="fieldset bg-base-200 rounded-box border border-base-300 p-4 space-y-2">
            <legend class="fieldset-legend px-1">Operation</legend>
            <.input
              field={@form[:operation]}
              type="select"
              label="Service"
              options={@operations}
            />

            <.op_fields operation={@operation} form={@form} />
          </fieldset>

          <div class="flex items-center gap-3">
            <.button type="submit" variant="primary" disabled={@running?}>
              {if @running?, do: "Running...", else: "Run"}
            </.button>
            <span :if={@running?} class="text-sm text-base-content/70">
              Talking to SFTP server…
            </span>
          </div>
        </.form>

        <div :if={@result} class="mt-4">
          <%= case @result do %>
            <% {:ok, message} -> %>
              <div class="alert alert-success items-start">
                <.icon name="hero-check-circle" class="size-5 mt-0.5" />
                <pre class="whitespace-pre-wrap break-all text-sm">{message}</pre>
              </div>
            <% {:error, message} -> %>
              <div class="alert alert-error items-start">
                <.icon name="hero-x-circle" class="size-5 mt-0.5" />
                <pre class="whitespace-pre-wrap break-all text-sm">{to_string(message)}</pre>
              </div>
          <% end %>
        </div>
      </div>
    </Layouts.app>
    """
  end

  attr :operation, :string, required: true
  attr :form, :any, required: true

  defp op_fields(%{operation: op} = assigns)
       when op in ~w(list_dir file_info read_file make_dir delete_file delete_dir) do
    ~H"""
    <.input field={@form[:remote_path]} type="text" label="Remote path" required />
    """
  end

  defp op_fields(%{operation: "write_file"} = assigns) do
    ~H"""
    <.input field={@form[:remote_path]} type="text" label="Remote path" required />
    <.input field={@form[:content]} type="textarea" label="Content" />
    """
  end

  defp op_fields(%{operation: "upload_file"} = assigns) do
    ~H"""
    <.input field={@form[:local_path]} type="text" label="Local path (on server filesystem)" required />
    <.input field={@form[:remote_path]} type="text" label="Remote path" required />
    """
  end

  defp op_fields(%{operation: "download_file"} = assigns) do
    ~H"""
    <.input field={@form[:remote_path]} type="text" label="Remote path" required />
    <.input
      field={@form[:local_path]}
      type="text"
      label="Local destination (on server filesystem)"
      required
    />
    """
  end

  defp op_fields(%{operation: "rename"} = assigns) do
    ~H"""
    <.input field={@form[:remote_path]} type="text" label="Current remote path" required />
    <.input field={@form[:new_path]} type="text" label="New remote path" required />
    """
  end

  defp op_fields(assigns) do
    ~H"""
    """
  end
end
