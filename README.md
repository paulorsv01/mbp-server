# Home server

[![Check server configuration](https://github.com/paulorsv01/mbp-server/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/paulorsv01/mbp-server/actions/workflows/check.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

I use NixOS to keep my home server reproducible. When I move to another machine, I bring the host settings and restore the data. The same modules rebuild the services, users, network rules and update policy.

## How it fits together

```mermaid
flowchart LR
    repo["Signed commit on main"] --> checks{"CI passed for this commit?"}
    checks -->|Yes| host["Host flake"]
    site["Local settings + hardware"] --> host
    host --> generation["NixOS generation"]
    generation --> services["Running services"]
    state["Private files + data"] --> services
```

The [public flake](flake.nix) exports a reusable server module and a separate [MacBook profile](modules/macbook.nix). The host has its own flake in `/etc/nixos`. Its lock file pins this repository, which in turn pins Nixpkgs.

| Service | How it runs | What survives a rebuild |
| --- | --- | --- |
| [3D printer](modules/3d-printer.nix) | [KX-Bridge](https://github.com/paulorsv01/kx-bridge) as a sandboxed service | Tokens, certificate, jobs and printer database |
| [Discord bot](modules/discord-bot.nix) | A systemd service built from a private Rust checkout | SQLite database, media and deployment history |
| [GitHub runners](modules/github-runners.nix) | Separate CI and deployment accounts | Registration state. Workspaces are temporary |
| [Remote access](modules/access.nix) | Tailscale SSH and key-only OpenSSH on the LAN | Host identity, authorized keys and tailnet policy |
| [Workers tunnel](modules/cloudflared.nix) | An outbound-only Cloudflare Tunnel under a dynamic user | Nothing. The tunnel token lives in private state |

**Storage has two owners.** The printer bridge keeps its data in its state directory. CI uses its own rootless Docker daemon. Before each CI job, a [hook](modules/ci-cleanup.sh) removes unused anonymous volumes on that daemon. Named and attached volumes survive. This keeps disposable test databases from filling the SSD.

## Bring up a host

Start from an installed x86-64 NixOS system with a working console, networking and flakes enabled. Keep console access until you have verified a second SSH session.

1. Keep the generated `/etc/nixos/hardware-configuration.nix` and back up the existing configuration. Copy [the host flake](examples/flake.nix) and [site settings](examples/site.nix) into `/etc/nixos`. Keep the host's original `system.stateVersion`. On other hardware, replace the MacBook profile with the appropriate bootloader and network settings.
2. Set the admin account, hostname, trusted LAN interface, printer image digest, bot deployment name, runner URLs and labels. Replace every example value. Add a public key using `users.users.<admin>.openssh.authorizedKeys.keys` and ensure the admin has a local password for sudo.
3. Review the first revision before activation. Run the following as root from the console. The first deployment is manual.

```sh
cd /etc/nixos
nix flake lock
nixos-rebuild build --flake path:/etc/nixos#mbp-server
nixos-rebuild switch --flake path:/etc/nixos#mbp-server
tailscale up --ssh
```

4. Restore the private files below, then start the corresponding units. Verify access from the LAN and the tailnet. Tailscale SSH also needs an access policy that permits the local account.

### Private state

Keep secrets outside the repository and the host flake directory. Nix can copy the entire flake source into its store.

| Location | Contents |
| --- | --- |
| `/etc/mbp-server/kx-bridge/` | `ui-token`, `mcp-token`, `github-token`, `nix-access.conf`, `client.crt` and `client.key`, readable only by root |
| `/var/lib/kx-bridge/` | Print history and files, accessible to `printer` |
| `/var/lib/3d-printer/data/` | History of the previous bridge, imported on the first start |
| `/opt/<name>/` | Bot source with Cargo.lock, Makefile, media and deployment files, owned by `discord-bot` |
| `/var/lib/<name>/` | Consistent SQLite backup and persistent state, owned by `discord-bot` |
| `/etc/mbp-server/<name>.env` | Bot environment, including the absolute database path |
| `/etc/mbp-server/{ci,bot}.token` | One fresh GitHub runner registration token per file, without a trailing newline |
| `/etc/mbp-server/cloudflared.token` | Token for the remotely managed Cloudflare Tunnel |

Use the value of `mbp.botName` for `<name>`. The first start runs `make build` if `target/release/<name>_bot` is missing. Restore source and data instead of copying build caches. Restrict the environment and token files under `/etc/mbp-server` to root. The deployment runner can replace the bot executable, so only trusted workflows should run there.

```sh
sudo systemctl start kx-bridge discord-bot cloudflared
sudo systemctl start github-runner-ci github-runner-bot
systemctl --failed
```

## Printer access from Cloudflare Workers

A Worker reaches the MCP listener of KX-Bridge, `127.0.0.1:7126`, through a [Workers VPC](https://developers.cloudflare.com/workers-vpc/) service, carried by a [tunnel](modules/cloudflared.nix) that only connects outbound. The host opens no ports, and the tunnel needs no ingress rules because the VPC service owns the routing.

**Never give the bridge a public hostname.** The listener needs its own token and serves only what the Worker uses, but anyone with that token can print. The tunnel can reach any address the host can, so limit the Connectivity Directory Admin role in the Cloudflare account to people you trust.

1. Create a remotely managed tunnel and copy its token. In the dashboard, open **Workers VPC > Tunnels > Create**. With the [Cloudflare CLI](https://developers.cloudflare.com/cf/), run:

   ```sh
   TUNNEL_ID=$(cf tunnels create --name mbp-server --config-source cloudflare | jq -r '.id')
   cf tunnels token get "$TUNNEL_ID" | jq -r '.'
   ```

2. Save the token as `/etc/mbp-server/cloudflared.token`, owned by root with mode `0600`, and start the tunnel. Workers VPC requires QUIC, so the network must allow outbound UDP to port 7844.

   ```sh
   sudo systemctl start cloudflared
   journalctl -u cloudflared -n 50
   ```

3. Register the bridge as a VPC service and bind its ID in the Worker.

   ```sh
   npx wrangler vpc service create printer-bridge --type http --tunnel-id <tunnel-id> \
     --ipv4 127.0.0.1 --http-port 7126
   ```

## Deploy a change

The [updater](modules/update.sh) polls `main` every five minutes. It verifies the SSH signature against `/etc/nixos/allowed_signers`, checks the successful push workflow for the exact commit, and checks the candidate lock file again before switching. The server pulls changes over HTTPS. The host only signs in to GitHub to read the private KX-Bridge repository, with a read-only token in a root-only file that `nix.extraOptions` includes.

To enable updates, install a root-owned `allowed_signers` file with a trusted **public commit-signing key**. Anyone with the matching private key can deploy system changes. If you fork this repository, change the repository reference in both the host flake and the updater before enabling it.

```text
owner namespaces="git" ssh-ed25519 <public-key>
```

```sh
systemctl list-timers server-update.timer
journalctl -u server-update.service -n 50
```

Switching can restart affected services. Kernel changes wait for a manual reboot. To update the pinned packages, run `nix flake update nixpkgs` in this repository, review the lock diff, run `nix flake check` on x86-64 Linux with KVM and push a signed commit.

## Recovery

If activation fails, the updater restores the previous host lock file. Services may already have changed. Stop the timer before a manual rollback and reconcile the lock file before resuming updates.

```sh
sudo systemctl stop server-update.timer
sudo nixos-rebuild switch --rollback
```

If the host cannot boot, select an earlier generation in the boot menu. **A generation rollback does not restore databases, credentials or printer jobs.** Keep those backups on another machine.

## License

[MIT](LICENSE)
