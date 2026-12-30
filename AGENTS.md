# AGENTS.md: how qbittorrent-webtorrent-flake is built

For whoever maintains this repository. What it is and how to use it is in
[README.md](README.md).

## Terms

| Term | Meaning |
|---|---|
| **WebTorrent** | BitTorrent's peer protocol carried over WebRTC data channels, with peers found through WebSocket trackers. The only kind of peer a browser can be |
| **libtorrent** | `arvidn/libtorrent` (libtorrent-rasterbar), the library qBittorrent is built on |
| **RC_2_1** | libtorrent's branch for its 2.1 series, where WebTorrent support lives. Not yet released |
| **libdatachannel** | the WebRTC library libtorrent uses, vendored as a git submodule under `deps/` |
| **nox** | qBittorrent built without its window, driven through the web UI |

## Decisions

**Override nixpkgs' packages rather than write new ones.** nixpkgs already
builds libtorrent and qBittorrent well; what differs here is two sources and
one flag. Overriding keeps this repository to a page of Nix and lets nixpkgs
carry the dependencies. The cost is that a nixpkgs change to either package
can break the overrides; `flake.lock` holds nixpkgs still until someone
moves it on purpose.

**libtorrent's vendored libdatachannel, not nixpkgs'.** libtorrent builds
the copy in its submodule and expects that version. Hence
`fetchSubmodules = true`.

**A commit of RC_2_1, not a release.** There is none with WebTorrent. When
libtorrent 2.1 is released, name the release instead; when nixpkgs'
`libtorrent-rasterbar` reaches 2.1, `libtorrent.nix` shrinks to the one
flag.

**qBittorrent 5.3 or later.** It is the first that builds against libtorrent
2.1. Its *WebTorrent STUN server* setting appears only when libtorrent was
built with WebTorrent.

## Files

```
flake.nix                               outputs: three packages per system, one overlay
flake.lock                              the nixpkgs everything is built against
pkgs/qbittorrent-webtorrent/default.nix the upstream pins (only here) and the wiring
pkgs/qbittorrent-webtorrent/libtorrent.nix   nixpkgs' libtorrent-rasterbar: RC_2_1 source, -Dwebtorrent=ON, two install fixes
pkgs/qbittorrent-webtorrent/qbittorrent.nix  nixpkgs' qbittorrent or qbittorrent-nox: pinned release, on that libtorrent
```

## What the build relies on

1. **`-Dwebtorrent=ON`** is the whole feature switch. Without it the build
   succeeds and seeds to no browser.
2. **nixpkgs' patches are dropped** (`patches = [ ]`): they are written for
   2.0 and need not apply to 2.1.
3. **The pkg-config file moves.** Given an absolute library directory, as
   nixpkgs gives, 2.1 installs `libtorrent-rasterbar.pc` under
   `$out/nix/store/<the same path again>/lib/pkgconfig`. `postInstall` moves
   it to `$dev/lib/pkgconfig` and removes the stray tree. The step is
   skipped when the stray tree isn't there, so an upstream fix needs no
   change here.
4. **The CMake targets file is pointed at `out`.** It is installed in the
   `dev` output and looks for the library relative to itself;
   `postFixup` rewrites that to `$out/lib`. Without it qBittorrent's
   configure step fails to find libtorrent.

## Moving to newer upstream commits

1. In `pkgs/qbittorrent-webtorrent/default.nix`, change `pins`: libtorrent's
   `rev` (the head of RC_2_1: `git ls-remote
   https://github.com/arvidn/libtorrent RC_2_1`), or qBittorrent's
   `version` (a `release-<version>` tag).
2. Set the matching `hash` to `""`, run `nix build`, and copy the hash from
   the `got:` line of the error.
3. Build and check as below.

To move nixpkgs: `nix flake update`, then the same checks.

## Checks

- `nix flake check`: the outputs evaluate.
- `nix build .#qbittorrent-nox` and `nix build .#qbittorrent`.
- `result/bin/qbittorrent-nox --version`.
- Start it with a throwaway profile (`--profile=<dir>`) and read
  `GET /api/v2/app/buildInfo` (libtorrent should be 2.1.x) and
  `GET /api/v2/app/preferences` (a `webtorrent_stun_server` key should be
  there). If the key is missing, WebTorrent was not compiled in.
- The real test: seed a torrent that has a `wss://` tracker and fetch it
  from a browser page on another network.

## Known limits

- Only `aarch64-darwin` has been built. Linux should need nothing more, but
  is untried.
- RC_2_1 is a moving development branch: a newer commit can change
  behaviour or break qBittorrent's build.
- qBittorrent fetches an IP geolocation database at startup unless that is
  turned off in its settings; nothing here changes its defaults.
