defmodule App.Network do
  @moduledoc """
  Thin wrappers around system networking utilities used by the LiveView tools.
  """

  @doc """
  Runs a command and returns `{:ok, output}` or `{:error, output}`.

  Stderr is folded into stdout so users see warnings inline.
  """
  def run_cmd(binary, args) do
    case System.find_executable(binary) do
      nil ->
        {:error, "Executable not found on this server: #{binary}"}

      path ->
        case System.cmd(path, args, stderr_to_stdout: true) do
          {output, 0} -> {:ok, output}
          {output, status} -> {:error, "#{binary} exited with status #{status}\n\n#{output}"}
        end
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  @doc """
  Resolves DNS records of a given type for a hostname.

  Returns `{:ok, [String.t()]}` on success.
  """
  def dns_lookup(name, type) when is_binary(name) and is_atom(type) do
    charlist = String.to_charlist(name)

    case :inet_res.lookup(charlist, :in, type, [], 5000) do
      [] -> {:ok, []}
      records when is_list(records) -> {:ok, Enum.map(records, &format_record(type, &1))}
    end
  rescue
    e -> {:error, Exception.message(e)}
  catch
    kind, reason -> {:error, "DNS lookup #{kind}: #{inspect(reason)}"}
  end

  defp format_record(:a, {a, b, c, d}), do: "#{a}.#{b}.#{c}.#{d}"

  defp format_record(:aaaa, tuple) when tuple_size(tuple) == 8 do
    tuple |> Tuple.to_list() |> Enum.map_join(":", &Integer.to_string(&1, 16))
  end

  defp format_record(:mx, {priority, host}), do: "#{priority} #{List.to_string(host)}"
  defp format_record(type, value) when type in [:ns, :cname, :ptr], do: List.to_string(value)

  defp format_record(:txt, parts) when is_list(parts) do
    parts |> Enum.map(&List.to_string/1) |> Enum.join("")
  end

  defp format_record(_, value), do: inspect(value)

  @doc """
  Tests TCP connectivity to host:port with a timeout in milliseconds.
  """
  def tcp_check(host, port, timeout_ms) when is_binary(host) and is_integer(port) do
    host_charlist = String.to_charlist(host)
    started = System.monotonic_time(:millisecond)

    case :gen_tcp.connect(host_charlist, port, [:binary, active: false], timeout_ms) do
      {:ok, socket} ->
        elapsed = System.monotonic_time(:millisecond) - started
        :gen_tcp.close(socket)
        {:ok, elapsed}

      {:error, reason} ->
        elapsed = System.monotonic_time(:millisecond) - started
        {:error, {reason, elapsed}}
    end
  end

  @doc """
  Runs a single command on a remote host over SSH and returns the output.

  Uses the Erlang :ssh application with password auth and host-key checking off.
  Production use would lock this down, but for an interactive testing console this is intentional.
  """
  def ssh_exec(host, port, user, password, command, timeout_ms \\ 15_000) do
    :ok = ensure_ssh_started()

    opts = [
      user: String.to_charlist(user),
      password: String.to_charlist(password),
      silently_accept_hosts: true,
      user_interaction: false,
      auth_methods: ~c"password"
    ]

    with {:ok, conn} <- :ssh.connect(String.to_charlist(host), port, opts, timeout_ms),
         {:ok, channel} <- :ssh_connection.session_channel(conn, timeout_ms),
         :success <- :ssh_connection.exec(conn, channel, String.to_charlist(command), timeout_ms) do
      result = collect_ssh(conn, channel, timeout_ms, %{out: "", err: "", status: nil})
      :ssh.close(conn)
      result
    else
      :failure -> {:error, "Remote command exec failed"}
      {:error, reason} -> {:error, format_ssh_error(reason)}
    end
  end

  defp ensure_ssh_started do
    case :application.ensure_all_started(:ssh) do
      {:ok, _} -> :ok
      {:error, _} = err -> err
    end
  end

  defp collect_ssh(conn, channel, timeout_ms, acc) do
    receive do
      {:ssh_cm, ^conn, {:data, ^channel, 0, data}} ->
        collect_ssh(conn, channel, timeout_ms, %{acc | out: acc.out <> data})

      {:ssh_cm, ^conn, {:data, ^channel, 1, data}} ->
        collect_ssh(conn, channel, timeout_ms, %{acc | err: acc.err <> data})

      {:ssh_cm, ^conn, {:eof, ^channel}} ->
        collect_ssh(conn, channel, timeout_ms, acc)

      {:ssh_cm, ^conn, {:exit_status, ^channel, status}} ->
        collect_ssh(conn, channel, timeout_ms, %{acc | status: status})

      {:ssh_cm, ^conn, {:closed, ^channel}} ->
        {:ok, acc}

      {:ssh_cm, ^conn, _other} ->
        collect_ssh(conn, channel, timeout_ms, acc)
    after
      timeout_ms -> {:error, "Timed out waiting for SSH command output"}
    end
  end

  defp format_ssh_error(reason) when is_binary(reason), do: reason
  defp format_ssh_error(reason) when is_list(reason), do: List.to_string(reason)
  defp format_ssh_error(reason), do: inspect(reason)
end
