# Supacode Remote (iOS)

A native iOS companion app that remotely controls a Mac running **Supacode**,
over a private **Tailscale** tailnet.

## How it works

Supacode already ships a CLI (`supacode`) that talks to the running macOS app
through a local Unix-domain socket (`/tmp/supacode-<uid>/pid-<pid>`). The app
itself only listens locally — it never opens a network port. Rather than modify
the macOS app to expose a network service, this companion takes the
zero-server-changes path:

```
iPhone  ──SSH over Tailscale──▶  Mac  ──Unix socket──▶  Supacode.app
 (this app)                    (supacode CLI)
```

The app opens an SSH session to the Mac (reachable on the tailnet via its
MagicDNS name or `100.x.y.z` address) and runs `supacode` subcommands, parsing
their output back into a native SwiftUI interface. Reads map to the CLI's query
commands (`repo list`, `worktree list`, `tab list`, `surface list`,
`worktree script list`); actions map to the CLI's deeplink commands (focus,
run/stop scripts, pin, archive, new tab, split, **send input to a surface**).

`surface focus --input "<text>"` is the core remote-control primitive: it types
a command (or control keys) straight into the agent's terminal, so you can drive
a coding agent from your phone.

## Architecture

| Layer | Files | Responsibility |
|-------|-------|----------------|
| Transport | `Sources/Transport/` | `RemoteCommandRunner` protocol; `SSHCommandRunner` (Citadel); `MockCommandRunner` (tests/previews) |
| Client | `Sources/Client/` | `SupacodeClient` (CLI command mapping), `CLIOutputParser`, `ShellQuote` |
| State | `Sources/Stores/` | `AppModel` (`@Observable`), `KeychainStore` |
| UI | `Sources/Views/`, `Sources/App/` | SwiftUI screens |

The transport is abstracted behind `RemoteCommandRunner`, so the entire client +
parser layer is unit-tested without a network using `MockCommandRunner`.

## Build

Requires Xcode 16+ (tested on Xcode 26) and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
cd SupacodeRemote
xcodegen generate          # produces SupacodeRemote.xcodeproj (gitignored)
open SupacodeRemote.xcodeproj
```

Or from the command line:

```bash
xcodebuild -project SupacodeRemote.xcodeproj -scheme SupacodeRemote \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
```

The only third-party dependency is [Citadel](https://github.com/orlandos-nl/citadel)
(pure-Swift SSH on SwiftNIO), resolved via SwiftPM.

## Setup on the device

1. Install [Tailscale](https://tailscale.com) on both the Mac and the iPhone and
   join the same tailnet.
2. Enable **Remote Login** (SSH) on the Mac (System Settings → General → Sharing).
3. Launch the app, enter the Mac's tailnet host, your macOS username, and a
   password (or paste an unencrypted OpenSSH RSA private key).
4. Make sure Supacode is running on the Mac. Connect.

## Authentication & security — current state

This is a first iteration; the threat model assumes the SSH traffic already
rides inside a private Tailscale tailnet.

- **Auth**: password or unencrypted OpenSSH **RSA** private key. The secret is
  stored in the iOS Keychain. ed25519 keys and ssh-agent are not yet supported.
- **Host key**: validation is currently permissive (`.acceptAnything()`).

### Planned hardening

- Pin/trust the host key on first connect (TOFU).
- ed25519 key support and on-device key generation.
- Optional jump-host / `ProxyCommand` support.
