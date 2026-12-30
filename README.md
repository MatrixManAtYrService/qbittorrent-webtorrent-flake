# qbittorrent-webtorrent-flake

A Nix flake that builds [qBittorrent](https://www.qbittorrent.org/) with WebTorrent support, allowing it to seed directly to web browsers.

Standard BitTorrent relies on raw TCP/UDP connections that browsers cannot make, so browser-based torrent clients transfer data over WebRTC instead (WebTorrent). Stock qBittorrent builds use libtorrent 2.0, which does not support WebTorrent—meaning browsers cannot download from them.

libtorrent's `RC_2_1` development branch adds WebTorrent support behind a build flag. This flake compiles libtorrent 2.1 with WebTorrent enabled and builds qBittorrent on top of it, so a single client can seed to both traditional BitTorrent peers and web browsers at the same time.

> **Note:** Because libtorrent 2.1 has not been released yet, this flake pins a commit from its development branch. This is unofficial, third-party packaging and is not affiliated with the qBittorrent or libtorrent projects.

## Quick start

```sh
# Run headless qBittorrent (web UI at http://localhost:8080)
nix run github:MatrixManAtYrService/qbittorrent-webtorrent-flake

# Run the desktop GUI
nix run github:MatrixManAtYrService/qbittorrent-webtorrent-flake#qbittorrent

# Install into your Nix profile
nix profile install github:MatrixManAtYrService/qbittorrent-webtorrent-flake
```

The first build compiles both libtorrent and qBittorrent from source and takes a few minutes.

For details on how the packages are built and how to update upstream pins, see [AGENTS.md](AGENTS.md).

## Flake outputs

| Output | Description |
| --- | --- |
| `packages.<system>.qbittorrent-nox` (default) | Headless qBittorrent controlled through its web UI. |
| `packages.<system>.qbittorrent` | Desktop qBittorrent with a GUI. |
| `packages.<system>.libtorrent` | libtorrent 2.1 built with WebTorrent enabled, for use in other builds. |
| `overlays.default` | Exposes `qbittorrent-nox-webtorrent`, `qbittorrent-webtorrent`, and `libtorrent-rasterbar-webtorrent` alongside nixpkgs' existing packages without overriding them. |

**Platform support:** Built and tested on `aarch64-darwin`. The `x86_64-linux`, `aarch64-linux`, and `x86_64-darwin` outputs evaluate cleanly, but have not been built or tested yet.

## Seeding to browsers

Having WebTorrent compiled in is necessary, but browsers still won't be able to connect unless the torrent and client are configured properly:

1. **Include a WebSocket tracker.** Browsers cannot use `udp://` or `http://` trackers and cannot find peers via DHT. They only discover peers through `ws://` or `wss://` trackers (pages served over HTTPS require `wss://`). Add at least one WebSocket tracker to the torrent. Public trackers that have worked in testing:
   - `wss://tracker.openwebtorrent.com`
   - `wss://tracker.webtorrent.dev`
2. **Announce to all trackers in a tier.** Trackers added together are placed in the same tier, and by default qBittorrent stops announcing once the first tracker responds. If a browser connects to a different tracker in that tier, the two will never find each other. Enable **Always announce to all trackers in a tier** under *Options → Advanced* (or set `announce_to_all_trackers` via the Web API).
3. **Configure STUN on both ends.** WebRTC peers behind NAT (such as home routers or cellular networks) need a STUN server to discover their external address. qBittorrent preconfigures its side via the **WebTorrent STUN server** setting (`stun.l.google.com:19302`). The browser client must also configure a STUN server; without one, transfers will only work on the same local network.
4. **Expect silent throttling past 10 offers per announce.** libtorrent caps inbound WebRTC offers at 10 per announce cycle and silently drops extras until the next announce refills the quota (minimum interval defaults to 60 seconds). On a busy torrent, a new browser peer may time out or wait until the next announce before connecting.

### Known quirks

Beyond basic setup, we've run into a few subtler libtorrent and ecosystem behaviours worth knowing about—including an all-zero/mismatched first-handshake info-hash on BitTorrent v2 and hybrid torrents, the silent 10-offer cap, and limited v2 support in JS WebTorrent clients. See [docs/webtorrent-quirks.md](docs/webtorrent-quirks.md) for details, root causes, and workarounds.

### Verifying the build

To confirm that WebTorrent support is active:
- Check qBittorrent's settings for **WebTorrent STUN server**—this option only appears when libtorrent was built with WebTorrent enabled.
- Query `GET /api/v2/app/buildInfo` and confirm the reported libtorrent version is `2.1.x`.

## Testing status

- **Tested:** Seeding BitTorrent v2 torrents from `qbittorrent-nox` on `aarch64-darwin` to browsers on both the same LAN and a phone over a cellular network, using the two public trackers listed above.
- **Not yet tested:** Downloading *from* browsers into qBittorrent, BitTorrent v1-only torrents, the desktop GUI (`qbittorrent`), and builds on Linux or `x86_64-darwin`.
