<p align="center"><img src="assets/icon-on.png" width="128" alt="MiniMode icon"></p>

<h1 align="center">MiniMode</h1>
<p align="center"><b>One click turns your MacBook into an always-on home server. One click turns it back into a laptop.</b></p>
<p align="center"><a href="README.zh-CN.md">中文说明</a></p>

---

Got a MacBook sitting at home? MiniMode turns it into a little Mac mini: plugged in, lid closed, screen off, still running your server, your downloads, your AI agents, or your remote sessions.

When you want your laptop back, click once (or just unplug it) and it sleeps like a normal laptop again.

## What it does

| | MiniMode **OFF** (laptop) | MiniMode **ON** (home server) |
|---|---|---|
| Close the lid | Mac sleeps | Mac keeps running, **screen turns off** |
| On the charger | Sleeps when idle | Never sleeps; disk stays awake; wakes on network |
| Unplug it | — | **Switches itself off** automatically (optional) |
| Menu bar | <img src="docs/icon-off.png" height="16"> crossed-out Mac mini | <img src="docs/icon-on.png" height="16"> Mac mini |

- **Click** the menu bar icon to toggle. **Two-finger click** for status and options.
- **Your settings come back.** MiniMode saves your charger sleep settings before switching on and restores exactly those when you switch off.
- **Hooks.** Scripts in `~/.config/minimode/on.d/` and `off.d/` run when you switch, so you can start and stop your own servers, tunnels, or agents along with it.
- **Terminal too.** `minimode on | off | toggle | status`. The app and the command share the same logic.
- Tiny native Swift app, no dependencies, Apple Silicon + Intel, macOS 13+.

## Install

**From a release:** download `MiniMode-x.y.z.zip` from [Releases](../../releases), unzip, and move `MiniMode.app` to Applications.
The app isn't notarized yet, so the first time, **right-click → Open** (or System Settings → Privacy & Security → *Open Anyway*).

**From source** (needs Xcode Command Line Tools):

```bash
git clone https://github.com/Briistlecone/minimode.git && cd minimode && ./scripts/install.sh
```

On first launch MiniMode asks once for your password to add a permission rule (see [Security](#security)). After that, switching never asks again.

## Use it as a server

MiniMode keeps the Mac awake; reaching it from elsewhere is up to you. Common setups:

- **Remote access:** System Settings → General → Sharing → turn on **Remote Login** (SSH) and/or **Screen Sharing**. Add [Tailscale](https://tailscale.com) to reach it from anywhere.
- **Run something only while in server mode:** drop a script into `~/.config/minimode/on.d/` (and a matching one in `off.d/`). See [`examples/hooks`](examples/hooks).
- **Battery health:** if it lives on the charger, turn on the 80% charge limit in System Settings → Battery.
- **Heat:** MacBook Airs have no fan. Leave it somewhere with a bit of airflow, not under a pillow.

## How it works

MiniMode is a thin, readable wrapper around Apple's `pmset`:

```
on:   pmset -a disablesleep 1
      pmset -c sleep 0 disksleep 0 displaysleep 2 womp 1 powernap 0
off:  pmset -a disablesleep 0
      pmset -c <your saved settings>
```

With `disablesleep` on, macOS leaves the built-in screen lit when you close the lid, so the app watches the lid sensor and turns the screen off (`pmset displaysleepnow`). Battery settings are never changed.

The whole thing is [`cli/minimode`](cli/minimode) (a ~100-line zsh script) plus [`App/main.swift`](App/main.swift).

## Security

Changing sleep settings needs admin rights. Instead of a background helper running as root, MiniMode adds one line to `/etc/sudoers.d/minimode`:

```
<your-user> ALL=(root) NOPASSWD: /usr/bin/pmset
```

That lets your account run **only** `pmset` (power settings) without a password. It can't run anything else as root. Remove it any time:

```bash
minimode unsetup
```

## Uninstall

```bash
minimode off; minimode unsetup
rm -rf ~/Applications/MiniMode.app ~/.local/bin/minimode ~/Library/Application\ Support/MiniMode ~/.config/minimode
```

## Similar projects

Keeping a Mac awake with the lid closed isn't new. [Amphetamine](https://apps.apple.com/app/amphetamine/id937984704), [Sleepless](https://github.com/Aboudjem/Sleepless), [LidAwake](https://github.com/TurboKach/LidAwake) and others do it too. MiniMode is narrower on purpose: a single on/off **server mode** for a MacBook that lives at home part of the time, which puts your own settings back when you take it with you.

## License

MIT
