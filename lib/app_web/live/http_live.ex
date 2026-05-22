defmodule AppWeb.HttpLive do
  use AppWeb, :live_view

  @methods [
    {"GET", "GET"},
    {"POST", "POST"},
    {"PUT", "PUT"},
    {"PATCH", "PATCH"},
    {"DELETE", "DELETE"},
    {"HEAD", "HEAD"},
    {"OPTIONS", "OPTIONS"}
  ]

  @defaults %{
    "method" => "GET",
    "url" => "https://httpbin.org/get",
    "headers" => "",
    "body" => ""
  }

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:form, to_form(@defaults, as: :http))
     |> assign(:methods, @methods)
     |> assign(:running?, false)
     |> assign(:result, nil)}
  end

  @impl true
  def handle_event("validate", %{"http" => params}, socket) do
    {:noreply, assign(socket, :form, to_form(params, as: :http))}
  end

  def handle_event("run", %{"http" => params}, socket) do
    send(self(), {:run, params})

    {:noreply,
     socket
     |> assign(:running?, true)
     |> assign(:result, nil)
     |> assign(:form, to_form(params, as: :http))}
  end

  @impl true
  def handle_info({:run, params}, socket) do
    result = do_request(params)
    {:noreply, socket |> assign(:running?, false) |> assign(:result, result)}
  end

  defp do_request(%{"method" => method, "url" => url} = params) do
    url = String.trim(url)
    headers = parse_headers(params["headers"] || "")
    body = params["body"] || ""

    cond do
      url == "" ->
        {:error, "URL is required."}

      not String.starts_with?(url, ["http://", "https://"]) ->
        {:error, "URL must start with http:// or https://."}

      true ->
        case method_atom(method) do
          {:ok, atom} -> send_request(atom, url, headers, body)
          :error -> {:error, "Unsupported HTTP method: #{method}"}
        end
    end
  end

  defp method_atom("GET"), do: {:ok, :get}
  defp method_atom("POST"), do: {:ok, :post}
  defp method_atom("PUT"), do: {:ok, :put}
  defp method_atom("PATCH"), do: {:ok, :patch}
  defp method_atom("DELETE"), do: {:ok, :delete}
  defp method_atom("HEAD"), do: {:ok, :head}
  defp method_atom("OPTIONS"), do: {:ok, :options}
  defp method_atom(_), do: :error

  defp send_request(method, url, headers, body) do
    opts = [
      method: method,
      url: url,
      headers: headers,
      receive_timeout: 20_000,
      connect_options: [timeout: 10_000],
      retry: false,
      decode_body: false
    ]

    opts =
      if body == "" or method in [:get, :head, :options],
        do: opts,
        else: Keyword.put(opts, :body, body)

    started = System.monotonic_time(:millisecond)

    case Req.request(opts) do
      {:ok, %Req.Response{} = resp} ->
        elapsed = System.monotonic_time(:millisecond) - started
        {:ok, format_response(resp, elapsed)}

      {:error, exception} ->
        {:error, Exception.message(exception)}
    end
  end

  defp format_response(%Req.Response{status: status, headers: headers, body: body}, elapsed) do
    header_lines =
      headers
      |> Enum.flat_map(fn {k, values} -> Enum.map(List.wrap(values), &"#{k}: #{&1}") end)
      |> Enum.join("\n")

    """
    HTTP #{status}  (#{elapsed} ms)

    Headers
    -------
    #{header_lines}

    Body
    ----
    #{truncate_body(body)}
    """
  end

  defp truncate_body(body) when is_binary(body) do
    if byte_size(body) > 20_000 do
      <<head::binary-size(20_000), _::binary>> = body
      head <> "\n\n… (truncated, body is #{byte_size(body)} bytes)"
    else
      body
    end
  end

  defp truncate_body(other), do: inspect(other, pretty: true)

  defp parse_headers(raw) do
    raw
    |> String.split(["\n", "\r\n"], trim: true)
    |> Enum.flat_map(fn line ->
      case String.split(line, ":", parts: 2) do
        [k, v] -> [{String.trim(k), String.trim(v)}]
        _ -> []
      end
    end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_path={@current_path}>
      <.tool_header
        icon="hero-arrow-top-right-on-square"
        title="HTTP Request"
        subtitle="Send a request and inspect status, headers, and body."
      />

      <.form for={@form} id="http-form" phx-change="validate" phx-submit="run" class="space-y-4">
        <div class="grid grid-cols-1 sm:grid-cols-[120px_1fr] gap-4">
          <.input field={@form[:method]} type="select" label="Method" options={@methods} />
          <.input
            field={@form[:url]}
            type="text"
            label="URL"
            placeholder="https://example.com"
            required
          />
        </div>

        <.input
          field={@form[:headers]}
          type="textarea"
          label="Headers"
          rows="3"
          placeholder="Content-Type: application/json\nAuthorization: Bearer ..."
        />
        <.input field={@form[:body]} type="textarea" label="Body" rows="5" />

        <.button type="submit" variant="primary" disabled={@running?}>
          <.icon name="hero-paper-airplane" class="size-4" />
          {if @running?, do: "Sending…", else: "Send"}
        </.button>
      </.form>

      <.result_panel
        result={@result}
        running?={@running?}
        running_label="Sending request…"
        placeholder="Response will appear here."
      />
    </Layouts.app>
    """
  end
end
