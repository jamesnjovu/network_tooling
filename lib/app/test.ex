defmodule App.Service.Integration.FileServer do
  require Logger

  def init do
    case ApiManagementContext.get_by_name_and_type_internal("FileServer", "SFTP") do
      nil -> {:error, "File Server is not configured"}
      configs -> {:ok, configs, Poison.decode!(configs.data)}
    end
  end

  defp connect(host, user, pass, port) do
    port =
      if String.trim(port) != "",
        do: NumberFunctions.convert_to_int(port),
        else: 0

    SFTPClient.connect(
      host: host,
      user: user,
      password: pass,
      port: port,
      connect_timeout: 12_000,
      operation_timeout: 12_000
    )
  end

  def upload_file(soc_file_path, file_name) do
    with {:ok, configs, data} <- init(),
         {:ok, pid} <- connect(configs.base_url, data["username"], configs.key, data["port"]),
         {:ok, _} <- SFTPClient.upload_file(pid, soc_file_path, data["file_path"] <> file_name) do
      SFTPClient.disconnect(pid)
      {:ok, "/fetch/files/#{file_name}"}
    else
      {:error, %SFTPClient.ConnError{message: message}} ->
        {:error, message}

      {:error, message} ->
        {:error, message}

      {:error, message, pid} ->
        SFTPClient.disconnect(pid)
        {:error, message}

      a ->
        Logger.error("Upload file error: #{inspect(a)}")
        {:error, "Upload failed"}
    end
  end

  def test do
    with {:ok, configs, data} <- init(),
         {:ok, pid} <- connect(configs.base_url, data["username"], configs.key, data["port"]) do
      SFTPClient.disconnect(pid)
      {:ok, "/fetch/files/"}
    else
      {:error, %SFTPClient.ConnError{message: message}} ->
        {:error, message}

      {:error, message} ->
        {:error, message}

      {:error, message, pid} ->
        SFTPClient.disconnect(pid)
        {:error, message}

      a ->
        a
    end
  end

  def test1 do
    case connect("192.168.253.110", "ftpuser", "FtpUser@2024", "22") do
      {:ok, pid} ->
        SFTPClient.disconnect(pid)
        {:ok, "/fetch/files/"}

      {:error, %SFTPClient.ConnError{message: message}} ->
        {:error, message}

      {:error, message} ->
        {:error, message}

      {:error, message, pid} ->
        SFTPClient.disconnect(pid)
        {:error, message}

      a ->
        a
    end
  end

  def download_file(file_name) do
    with {:ok, configs, data} <- init(),
         {:ok, pid} <- connect(configs.base_url, data["username"], configs.key, data["port"]),
         remote_path <- data["file_path"] <> file_name,
         {:ok, file_data} <- SFTPClient.read_file(pid, remote_path) do
      SFTPClient.disconnect(pid)
      {:ok, file_data}
    else
      {:error, %SFTPClient.ConnError{message: message}} ->
        {:error, message}

      {:error, message} ->
        {:error, message}

      {:error, message, pid} ->
        SFTPClient.disconnect(pid)
        {:error, message}

      a ->
        Logger.error("Download file error: #{inspect(a)}")
        {:error, "Download failed"}
    end
  end
end
