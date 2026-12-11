# devserve

Local dev servers on the tailnet, like VS Code's port forwarding: start
`npm run dev` on a Linux machine and open
`https://<machine>.<tailnet>.ts.net:<port>/` from any of your devices, over
HTTPS, with Vite's hot reload working as on localhost.

> [!NOTE]
> This is a personal project shared as-is under the MIT license. No promises or
> guarantees are made regarding maintenance, backwards compatibility, issues, or
> pull requests — feel free to fork and adapt it to your needs.

## How it works

`devserve` (one Python file, stdlib only) polls listening TCP sockets with
`ss` every 2 seconds. A listener on an allowed port (`5173-5199`, `8787-8799`),
owned by an allowed program (`node`, `workerd`, `bun`, `deno`), gets a
foreground `tailscale serve --https=<port> http://<its address>:<port>` child of
its own; the child is stopped once the listener has been gone for 3 polls.

- **Same port on the tailnet as on localhost.** The page and Vite's HMR
  websocket then share one origin (`wss://<machine>…:<port>`), so no `hmr`
  settings are needed in any project. Tailscale provides the certificate.
- **No stale mappings.** A foreground serve mapping lives in its CLI process's
  Tailscale session, which `tailscaled` deletes when the process dies, even on
  `SIGKILL`. Children also get `PR_SET_PDEATHSIG` and the unit kills its whole
  cgroup, so stopping or crashing `devserve` withdraws everything.
- **Hand-made mappings are left alone** (e.g. a service on `443`): a port
  already mapped outside `devserve` is skipped and logged once.
- **IPv4 or IPv6**: Node often binds `localhost` to `::1` only; the proxy
  targets the address the server actually took. A listener bound to one
  specific interface (LAN, tailnet) is ignored.
- **Program names** come from `/proc/<pid>/exe`: `ss` shows the thread name,
  which Node sets to `MainThread`.
- **Restarts**: Vite restarting on a config change keeps its URL (3 polls of
  grace). Children start 0.5 s apart: two serve sessions starting at once race
  on the serve config and one exits.
- Dev servers keep listening on localhost only: never `vite --host`, which
  opens them in plain HTTP to the LAN.

## Requirements

- **Linux** with `systemd` (user units), `ss` (`iproute2`), `python3`, `jq`,
  and `bash` (`install.sh` updates `~/.bashrc`)
- **Tailscale** with [HTTPS certificates](https://tailscale.com/kb/1153/enabling-https)
  enabled on your tailnet

## Files

| | |
|---|---|
| `devserve` | the watcher; `devserve list` prints what is served on this machine |
| `systemd/devserve.service` | user unit, `Restart=on-failure`, `KillMode=control-group` |
| `shell/devserve.sh` | sourced from `~/.bashrc`: `DEVSERVE_HOST` and `__VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS` |
| `vite/tailnet-url.ts` | Vite plugin printing `➜  Tailnet: https://…` at startup |
| `tailscale/policy.hujson` | example tailnet ACL policy restricting access to dev ports |
| `install.sh` | symlinks, `.bashrc` line, enables the service |

Settings, as environment variables of the unit (`systemctl --user edit devserve`):
`DEVSERVE_PORTS` (`5173-5199,8787-8799`), `DEVSERVE_PROCESSES`
(`node,workerd,bun,deno`), `DEVSERVE_POLL` (`2`), `DEVSERVE_GRACE` (`3`).

## Install

```bash
git clone https://github.com/tomlindet/devserve ~/devserve
sudo tailscale set --operator=$USER      # once, lets the user run tailscale serve
sudo loginctl enable-linger $USER        # once, runs the user service at boot
~/devserve/install.sh
```

Then open a new shell (or `. ~/devserve/shell/devserve.sh`) before starting a
dev server, so Vite gets the allowed hosts.

## Vite

- `Blocked request. This host (…) is not allowed`: the shell that started Vite
  didn't source `shell/devserve.sh`. Non-login shells (such as IDE or agent
  terminals) read `~/.bashrc` only, hence `install.sh` places the source line
  above its interactive guard. Vite versions without
  `__VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS` support need
  `server.allowedHosts: ['.<tailnet>.ts.net']`.
- To print the tailnet URL, add `vite/tailnet-url.ts` to the project's plugins.

## Tailnet policy (optional)

[tailscale/policy.hujson](tailscale/policy.hujson) is an example ACL policy
where your devices (`autogroup:member`) can reach `tag:dev-server` machines on
the dev port ranges only, while keeping SSH (`22`), plain HTTP (`80`), and the
Node inspector (`9229`) closed, and preventing tagged servers from reaching each
other on dev ports.

Tag your dev machine with `tag:dev-server` and replace `you@example.com` in the
test block before applying. Changing the port ranges means updating both
`DEVSERVE_PORTS` and the grant in the policy:

```bash
curl -u "$TS_API_KEY:" -X POST https://api.tailscale.com/api/v2/tailnet/-/acl/validate \
  -H 'Content-Type: application/hujson' --data-binary @tailscale/policy.hujson
curl -u "$TS_API_KEY:" -X POST https://api.tailscale.com/api/v2/tailnet/-/acl \
  -H 'Content-Type: application/hujson' -H 'If-Match: "<etag>"' \
  --data-binary @tailscale/policy.hujson
```

## License

[MIT](LICENSE)
