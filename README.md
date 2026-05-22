# NetTools

A browser-based console for common networking tasks, built with Phoenix LiveView.
Pick a tool, fill in a target, and run it from this server — no terminal required.

## Tools

| Route          | Tool         | What it does                                                        |
| -------------- | ------------ | ------------------------------------------------------------------- |
| `/`            | Dashboard    | Grid of every tool with quick navigation                            |
| `/ping`        | Ping         | ICMP echo with count + timeout, OS-aware `ping` flags               |
| `/traceroute`  | Traceroute   | Hop-by-hop trace via `traceroute` (`tracert` on Windows)            |
| `/dns`         | DNS Lookup   | Resolve A, AAAA, MX, NS, TXT, CNAME, PTR records via `:inet_res`    |
| `/port-check`  | Port Check   | TCP connectivity probe — single ports, comma lists, ranges (`a-b`)  |
| `/whois`       | WHOIS        | Domain / IP registration lookup via the `whois` binary              |
| `/http`        | HTTP Request | GET/POST/PUT/PATCH/DELETE/HEAD/OPTIONS — status, headers, body      |
| `/ssh`         | SSH          | Open an SSH session and run a single remote command                 |
| `/sftp-test`   | SFTP         | Browse and transfer files over SFTP                                 |

The shell-based tools (`ping`, `traceroute`, `whois`) require the corresponding
binaries to be installed on the host that runs the app.

## Architecture

```
lib/
├── app/
│   └── network.ex                # run_cmd / dns_lookup / tcp_check / ssh_exec helpers
└── app_web/
    ├── components/
    │   ├── layouts.ex            # app shell + nav bar with active-state highlighting
    │   └── tool_components.ex    # <.tool_header /> and <.result_panel /> used by every tool
    ├── live_hooks.ex             # on_mount :track_path → assigns @current_path
    └── live/
        ├── dashboard_live.ex     # /
        ├── ping_live.ex          # /ping
        ├── traceroute_live.ex    # /traceroute
        ├── dns_live.ex           # /dns
        ├── port_check_live.ex    # /port-check
        ├── whois_live.ex         # /whois
        ├── http_live.ex          # /http
        ├── ssh_live.ex           # /ssh
        └── sftp_test_live.ex     # /sftp-test
```

Each tool LiveView follows the same pattern:

1. A form bound via `to_form/2` with a `validate` / `run` event pair.
2. `handle_event("run", ...)` sends a message to `self()` so the heavy work runs
   asynchronously and the UI shows a running indicator immediately.
3. `handle_info({:run, params}, ...)` does the work and assigns
   `{:ok, message}` or `{:error, message}` to `@result`.
4. `<.result_panel result={@result} running?={@running?} />` renders the output.

## Getting started

Requires Elixir / Erlang and PostgreSQL (for the existing Phoenix scaffold).

```bash
mix setup                 # install deps + create DB + build assets
mix phx.server            # http://localhost:4000
```

The first request to `/` shows the dashboard; click any card to use the tool.

## Notes on the tools

- **Ping / Traceroute / WHOIS** shell out to the OS binaries. If a binary is
  missing the tool returns a clear `Executable not found` error.
- **DNS Lookup** uses Erlang's built-in `:inet_res`, so it has no external
  dependency.
- **Port Check** uses `:gen_tcp.connect` with a configurable timeout and
  measures connect latency for each port. Accepts ranges like `8000-8010`.
- **HTTP Request** is implemented with `Req` (already in the project) and
  supports custom headers and a request body.
- **SSH** uses Erlang's `:ssh` application with password auth and
  `silently_accept_hosts: true`. This is intentional for a testing console;
  it is *not* a hardened production interface.
- **SFTP** uses the `sftp_client` library and supports list / read / write /
  upload / download / make_dir / delete_dir / delete_file / rename.

## Development

```bash
mix test                         # run the test suite
mix format                       # apply formatting
mix precommit                    # compile + format + tests
```

The layout has a built-in light/dark/system theme toggle and a sticky nav that
highlights the current route — adding a new tool means:

1. Create `lib/app_web/live/<name>_live.ex` following the existing pattern.
2. Add a `live "/<path>", <Name>Live, :index` line to `lib/app_web/router.ex`.
3. Add an entry to `@nav_items` in `lib/app_web/components/layouts.ex` and to
   `@tools` in `lib/app_web/live/dashboard_live.ex`.

## Security

This app is intentionally permissive — it accepts arbitrary hosts, runs system
commands with user-supplied (validated) arguments, and skips SSH host-key
verification. Run it on a trusted network only. Inputs are restricted to
`[A-Za-z0-9.\-:_]` for host fields to prevent shell-arg abuse, and arguments
are passed to `System.cmd/3` (which never invokes a shell), but you should
still treat this as a local-only utility.
