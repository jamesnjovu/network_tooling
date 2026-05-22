defmodule AppWeb.DashboardLive do
  use AppWeb, :live_view

  @tools [
    %{
      path: "/ping",
      label: "Ping",
      icon: "hero-signal",
      blurb: "Measure round-trip time and packet loss to any host.",
      tag: "ICMP"
    },
    %{
      path: "/traceroute",
      label: "Traceroute",
      icon: "hero-map",
      blurb: "Trace the network path packets take to reach a destination.",
      tag: "UDP/ICMP"
    },
    %{
      path: "/dns",
      label: "DNS Lookup",
      icon: "hero-globe-alt",
      blurb: "Resolve A, AAAA, MX, NS, TXT, CNAME and PTR records.",
      tag: "DNS"
    },
    %{
      path: "/port-check",
      label: "Port Check",
      icon: "hero-bolt",
      blurb: "Test TCP connectivity to one or more ports on a host.",
      tag: "TCP"
    },
    %{
      path: "/whois",
      label: "WHOIS",
      icon: "hero-identification",
      blurb: "Look up registration details for a domain.",
      tag: "WHOIS"
    },
    %{
      path: "/http",
      label: "HTTP Request",
      icon: "hero-arrow-top-right-on-square",
      blurb: "Make GET/POST/PUT/PATCH/DELETE requests and inspect responses.",
      tag: "HTTP"
    },
    %{
      path: "/ssh",
      label: "SSH",
      icon: "hero-command-line",
      blurb: "Open an SSH session and run a single remote command.",
      tag: "SSH"
    },
    %{
      path: "/sftp-test",
      label: "SFTP",
      icon: "hero-folder-arrow-down",
      blurb: "Browse, transfer, and manage files over SFTP.",
      tag: "SFTP"
    }
  ]

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :tools, @tools)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_path={@current_path}>
      <section class="space-y-2 text-center sm:text-left">
        <p class="text-xs uppercase tracking-widest text-primary font-semibold">
          Network Tooling
        </p>
        <h1 class="text-3xl sm:text-4xl font-semibold tracking-tight">
          A console for your network.
        </h1>
        <p class="text-base text-base-content/70 max-w-2xl">
          Pick a tool below to test connectivity, resolve names, transfer files, or run
          remote commands. Everything runs from this server — pick a target and go.
        </p>
      </section>

      <section class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
        <.link
          :for={tool <- @tools}
          navigate={tool.path}
          class="group relative rounded-2xl border border-base-300 bg-base-100 p-5 hover:border-primary hover:shadow-lg transition-all hover:-translate-y-0.5"
        >
          <div class="flex items-start justify-between">
            <div class="rounded-xl bg-primary/10 text-primary p-2.5 group-hover:bg-primary group-hover:text-primary-content transition-colors">
              <.icon name={tool.icon} class="size-5" />
            </div>
            <span class="text-[10px] font-mono uppercase tracking-wider text-base-content/50">
              {tool.tag}
            </span>
          </div>
          <h2 class="mt-4 text-lg font-semibold tracking-tight">{tool.label}</h2>
          <p class="mt-1 text-sm text-base-content/70 leading-relaxed">{tool.blurb}</p>
          <div class="mt-4 flex items-center gap-1 text-xs font-medium text-primary opacity-0 group-hover:opacity-100 transition-opacity">
            Open <.icon name="hero-arrow-right-micro" class="size-3" />
          </div>
        </.link>
      </section>
    </Layouts.app>
    """
  end
end
