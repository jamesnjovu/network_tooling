defmodule AppWeb.ToolComponents do
  @moduledoc """
  Shared building blocks for the networking-tool LiveViews.
  """
  use Phoenix.Component

  import AppWeb.CoreComponents

  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :icon, :string, default: nil
  slot :inner_block
  slot :actions

  def tool_header(assigns) do
    ~H"""
    <div class="flex items-start justify-between gap-4 border-b border-base-300 pb-4">
      <div class="flex items-start gap-3">
        <div :if={@icon} class="rounded-xl bg-primary/10 text-primary p-2.5 mt-0.5">
          <.icon name={@icon} class="size-5" />
        </div>
        <div>
          <h1 class="text-2xl font-semibold tracking-tight">{@title}</h1>
          <p :if={@subtitle} class="text-sm text-base-content/70 mt-0.5">{@subtitle}</p>
        </div>
      </div>
      <div :if={@actions != []} class="flex items-center gap-2">
        {render_slot(@actions)}
      </div>
    </div>
    {render_slot(@inner_block)}
    """
  end

  @doc """
  Renders a result panel for a `{:ok, message}` / `{:error, message}` tuple, or `nil`.
  """
  attr :result, :any, required: true
  attr :running?, :boolean, default: false
  attr :running_label, :string, default: "Working…"
  attr :placeholder, :string, default: "Run the tool to see results here."

  def result_panel(assigns) do
    ~H"""
    <div class="rounded-2xl border border-base-300 bg-base-100">
      <div class="flex items-center gap-2 border-b border-base-300 px-4 py-2.5">
        <.icon name="hero-rectangle-stack-micro" class="size-4 text-base-content/60" />
        <h2 class="text-xs font-semibold uppercase tracking-wider text-base-content/60">
          Output
        </h2>
      </div>
      <div class="p-4">
        {render_result(assigns)}
      </div>
    </div>
    """
  end

  defp render_result(%{running?: true} = assigns) do
    ~H"""
    <div class="flex items-center gap-3 text-sm text-base-content/70">
      <.icon name="hero-arrow-path" class="size-4 motion-safe:animate-spin" />
      {@running_label}
    </div>
    """
  end

  defp render_result(%{result: nil} = assigns) do
    ~H"""
    <p class="text-sm text-base-content/50 italic">{@placeholder}</p>
    """
  end

  defp render_result(%{result: {:ok, message}} = assigns) do
    assigns = assign(assigns, :message, message)

    ~H"""
    <pre
      phx-no-curly-interpolation
      class="whitespace-pre-wrap break-words text-sm font-mono leading-relaxed"
    ><%= @message %></pre>
    """
  end

  defp render_result(%{result: {:error, message}} = assigns) do
    assigns = assign(assigns, :message, to_string(message))

    ~H"""
    <div class="flex items-start gap-2 text-error">
      <.icon name="hero-x-circle" class="size-5 mt-0.5 shrink-0" />
      <pre
        phx-no-curly-interpolation
        class="whitespace-pre-wrap break-words text-sm font-mono leading-relaxed text-base-content"
      ><%= @message %></pre>
    </div>
    """
  end
end
