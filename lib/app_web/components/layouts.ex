defmodule AppWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use AppWeb, :html

  embed_templates "layouts/*"

  @nav_items [
    %{path: "/", label: "Dashboard", icon: "hero-squares-2x2"},
    %{path: "/ping", label: "Ping", icon: "hero-signal"},
    %{path: "/traceroute", label: "Traceroute", icon: "hero-map"},
    %{path: "/dns", label: "DNS", icon: "hero-globe-alt"},
    %{path: "/port-check", label: "Port Check", icon: "hero-bolt"},
    %{path: "/whois", label: "WHOIS", icon: "hero-identification"},
    %{path: "/http", label: "HTTP", icon: "hero-arrow-top-right-on-square"},
    %{path: "/ssh", label: "SSH", icon: "hero-command-line"},
    %{path: "/sftp-test", label: "SFTP", icon: "hero-folder-arrow-down"}
  ]

  def nav_items, do: @nav_items

  @doc """
  Renders your app layout.

  ## Examples

      <Layouts.app flash={@flash} current_path={@current_path}>
        <h1>Content</h1>
      </Layouts.app>
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  attr :current_path, :string, default: "/", doc: "the current request path"
  attr :wide, :boolean, default: true, doc: "whether the content area uses the wide container"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header class="border-b border-base-300 bg-base-100/80 backdrop-blur sticky top-0 z-30">
      <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 navbar">
        <div class="flex-1">
          <.link navigate={~p"/"} class="flex w-fit items-center gap-2">
            <img src={~p"/images/logo.svg"} width="32" />
            <span class="text-base font-semibold tracking-tight">NetTools</span>
            <span class="hidden sm:inline text-xs text-base-content/50 ml-1">
              v{Application.spec(:phoenix, :vsn)}
            </span>
          </.link>
        </div>
        <div class="flex-none">
          <.theme_toggle />
        </div>
      </div>
      <nav class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 pb-2 -mt-1 overflow-x-auto">
        <ul class="flex gap-1 text-sm">
          <li :for={item <- nav_items()}>
            <.link
              navigate={item.path}
              class={[
                "flex items-center gap-1.5 rounded-lg px-3 py-1.5 transition-colors whitespace-nowrap",
                @current_path == item.path && "bg-primary text-primary-content shadow-sm",
                @current_path != item.path &&
                  "text-base-content/70 hover:text-base-content hover:bg-base-200"
              ]}
            >
              <.icon name={item.icon} class="size-4" />
              {item.label}
            </.link>
          </li>
        </ul>
      </nav>
    </header>

    <main class="px-4 py-8 sm:px-6 lg:px-8">
      <div class={[
        "mx-auto space-y-6",
        if(@wide, do: "max-w-5xl", else: "max-w-2xl")
      ]}>
        {render_slot(@inner_block)}
      </div>
    </main>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
