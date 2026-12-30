# qbittorrent-webtorrent-flake

A Nix flake for a [qBittorrent](https://www.qbittorrent.org/) that seeds to
browsers.

A browser can't open the connections ordinary BitTorrent uses, so a page
that downloads a torrent does it over WebRTC instead: "WebTorrent". Stock
qBittorrent is built on libtorrent 2.0, which speaks to ordinary peers only,
so however long it seeds, a browser never gets a byte from it. libtorrent's
2.1 branch can speak WebTorrent as well, when built with it switched on.
This flake builds that libtorrent and qBittorrent on top of it. The result
seeds to ordinary peers and to browsers at once.

> libtorrent 2.1 has no release yet: this builds a named commit of its
> development branch. It is third-party packaging, not from the qBittorrent
> or libtorrent projects.

## Using it

This part is for people who want to run it. How the build works and how to
maintain it is in [AGENTS.md](AGENTS.md).

```sh
# headless, driven through the web UI at http://localhost:8080
nix run github:<owner>/qbittorrent-webtorrent-flake

# with the desktop window
nix run github:<owner>/qbittorrent-webtorrent-flake#qbittorrent

# or into your profile
nix profile install github:<owner>/qbittorrent-webtorrent-flake
```

The first build compiles libtorrent and qBittorrent, which takes a few
minutes.

| Output | What it is |
|---|---|
| `packages.<system>.qbittorrent-nox` (default) | qBittorrent without a window, driven through its web UI |
| `packages.<system>.qbittorrent` | qBittorrent with its desktop window |
| `packages.<system>.libtorrent` | libtorrent 2.1 with WebTorrent on, for building something else on |
| `overlays.default` | the three as `qbittorrent-nox-webtorrent`, `qbittorrent-webtorrent` and `libtorrent-rasterbar-webtorrent`, leaving nixpkgs' own in place |

Built and run on `aarch64-darwin`. The other systems (`x86_64-linux`,
`aarch64-linux`, `x86_64-darwin`) evaluate but have not been built.

## Seeding so that a browser can find you

Building it is half of it. These are the things that decided whether a
browser got data, in the order they bit:

1. **The torrent needs a WebSocket tracker.** Browsers find peers only
   through trackers they reach over `ws://` or `wss://` (a page served over
   https can use only `wss://`). A torrent with only `udp://` or `http://`
   trackers is invisible to them, and so is one found only through DHT.
   Public ones that worked when this was written:
   `wss://tracker.openwebtorrent.com` and `wss://tracker.webtorrent.dev`.
2. **Announce to all of them.** Trackers added to a torrent together land in
   one tier, and qBittorrent announces to the first that answers and stops.
   If the browser is on a different tracker from that one, they never meet.
   Turn on *Always announce to all trackers in a tier* (Options, Advanced;
   `announce_to_all_trackers` in the web API).
3. **A STUN server, on both ends.** Two machines behind home routers or a
   phone network can't reach each other until each has asked a STUN server
   what its address looks like from outside. qBittorrent's is the *WebTorrent
   STUN server* setting and comes filled in
   (`stun.l.google.com:19302`). The browser's side is up to the page: if it
   names no STUN server, it works across one LAN and fails everywhere else.
4. **Give a newcomer a few seconds.** Each announce carries a limited number
   of connection offers (about ten), so on a busy torrent a browser may wait
   for the next announce before the seeder reaches it.

To check a build is the right one: in the web UI or the window, the
*WebTorrent STUN server* setting exists only when WebTorrent was compiled
in, and `GET /api/v2/app/buildInfo` reports libtorrent 2.1.

## What was tested

Seeding BitTorrent v2 torrents from `qbittorrent-nox` on a Mac to browser
pages (on the same LAN, and on a phone on a mobile network) through the two public trackers above. Downloading
*from* browsers into qBittorrent, v1-only torrents, and the desktop window's
own use were not tested.
