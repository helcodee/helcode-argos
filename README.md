# helcode-argos

[Русская версия](README.ru.md)

Three small, opinionated [Argos](https://extensions.gnome.org/extension/1176/argos/) panels for GNOME:

- **NET** - Tailscale state, home server reachability, SSH port and site certificate;
- **OPS** - failed systemd units, disk, load, RAM and Fedora updates;
- **OC GO** - OpenCode Go limits (5-hour, weekly, monthly) and today's local usage.

Each panel keeps a short static title in the top bar. Details, resets and numbers live in the dropdown. `NET` refreshes every minute; `OPS` and `OC GO` every five minutes. Expensive checks are cached.

## Screenshots

| NET | OPS | OC GO |
|:--:|:--:|:--:|
| <img src="docs/net.png" width="240" alt="NET panel: Tailscale, home server and site certificate"> | <img src="docs/ops.png" width="240" alt="OPS panel: failed units, disk, RAM and Fedora updates"> | <img src="docs/oc-go.png" width="240" alt="OpenCode Go panel: limits and local usage"> |

Demo configuration: `100.64.0.0` and `example.com` are placeholders, not real addresses.

## Requirements

- Linux with GNOME Shell 45-50 and Argos.
- Python 3.8+ (standard library only).
- `tailscale` for `NET`.
- `dnf` and `systemd` for `OPS`.
- OpenCode with a local `auth.json` for `OC GO`.

## Install

### All panels

```bash
git clone https://github.com/helcodee/helcode-argos.git
cd helcode-argos
./install.sh
```

### One panel at a time

```bash
./install.sh net
./install.sh ops
./install.sh oc
```

`oc` and `opencode` are aliases for the same panel. Install only what you need; the other panels are not touched.

### Copy instead of symlink

Some Argos versions do not pick up symlinks reliably:

```bash
./install.sh --copy net
```

### Uninstall

```bash
./install.sh --uninstall net
./install.sh --uninstall all
```

After installing, reload Argos:

```bash
gnome-extensions disable argos@pew.worldwidemann.com
gnome-extensions enable argos@pew.worldwidemann.com
```

## Configuration

### NET

Argos is started by GNOME Shell, so it does not inherit `export` lines from `.bashrc`. Use the config file:

```bash
mkdir -p ~/.config/helcode
cp argos.env.example ~/.config/helcode/argos.env
```

```text
HELCODE_DEB_HOST=100.64.0.1
HELCODE_DEB_PORT=22
HELCODE_SITE=example.com
```

- `HELCODE_DEB_HOST` - Tailscale address of the home server.
- `HELCODE_DEB_PORT` - SSH port to check (default `22`).
- `HELCODE_SITE` - domain for HTTPS and certificate expiry checks.

Environment variables override the file. If `HELCODE_SITE` is not set, the panel checks `example.com` and will likely show a warning.

### OPS

Updates are counted with `dnf -C -q check-update` from the local metadata cache. If the panel shows `n/a`, run once:

```bash
sudo dnf makecache
```

`OPS` is Fedora-specific: it relies on `systemctl`, `df`, `free` and `dnf`.

### OC GO

The panel reads the OpenCode Go key from the local OpenCode store (`~/.local/share/opencode/auth.json` or its database). The key is never printed and never stored in this repository.

If the panel shows `Key not found`, run `opencode auth login` and reload Argos. The top bar stays `OC GO`; set `SHOW_PERCENT = True` at the top of the script to show the weekly percentage in the title.

## Compatibility

| Component | Supported |
|---|---|
| GNOME Shell | 45-50 (Argos metadata); tested on 50.6 |
| Argos | current extension from extensions.gnome.org |
| Python | 3.8+; tested on 3.14 |
| `NET` | Linux + Tailscale; SSH port configurable |
| `OPS` | Fedora with `dnf` and `systemd` |
| `OC GO` | OpenCode v2 with OpenCode Go auth |

Known limitations:

- `OPS` is Fedora-only by design. On Debian/Arch, replace the update command.
- `OC GO` uses OpenCode's Go usage endpoint. It is not a stable public API and may change.
- Argos must see the files in `~/.config/argos`; use `--copy` if symlinks do not show up.
- `NET` assumes the server answers on the configured SSH port. A blocked port does not mean the host is down.

## How it works

Argos treats every line before the first `---` as a top-bar title. If there are several such lines, it cycles them every three seconds. These scripts print one short title, then `---`, then the dropdown. Keep that order when editing.

Scripts are ordinary executables. They run as your user, print text to stdout and exit. No daemon, no root, no background service.

## Troubleshooting

- **Panel does not appear.** Check that the file is executable and lives in `~/.config/argos`; reload Argos. Try `--copy`.
- **Panel title cycles.** A line before `---` is missing the separator. Keep `---` immediately after the title.
- **`NET` shows `down`.** Run `tailscale status`; check `HELCODE_DEB_HOST` and `HELCODE_DEB_PORT`.
- **`OPS` shows `n/a`.** Run `sudo dnf makecache`; make sure `dnf` is installed.
- **`OC GO` shows `Key not found`.** Run `opencode auth login`; check that `~/.local/share/opencode/auth.json` exists.
- **Certificate warning.** Check `HELCODE_SITE`; the panel reports certificate days and HTTPS status.

## Security

- No tokens, private keys or personal addresses are stored in this repository.
- `OC GO` reads the local OpenCode credential and sends it only to `opencode.ai`.
- `argos.env` contains a host, port and domain, not credentials.
- Scripts run as your user and do not require root.

## Author

Made by Damir / Helcode. Telegram: [@helcode](https://t.me/helcode) · Site: [helcode.ru](https://helcode.ru)

## License

MIT. See [LICENSE](LICENSE).
