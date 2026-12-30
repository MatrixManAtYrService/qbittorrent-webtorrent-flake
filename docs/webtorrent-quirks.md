# WebTorrent quirks and field notes

Notes from running qBittorrent on libtorrent's `RC_2_1` branch with WebTorrent enabled. These are behaviours in libtorrent and the surrounding WebTorrent ecosystem—not specific to this flake's packaging—that can cause confusing failures when seeding to browsers.

> **Status of these notes:** These observations are based on hands-on testing and a review of public issue trackers and downstream projects (late 2026). Quirk #1 has been filed upstream as [`arvidn/libtorrent#9538`](https://github.com/arvidn/libtorrent/issues/9538); if you plan to report other issues to `arvidn/libtorrent`, re-verify the exact lines against current `RC_2_1` / `master` head first.

---

## 1. First WebRTC handshake sends the wrong (or all-zero) info-hash on v2 and hybrid torrents

### Symptom
- **v2-only torrents:** On the first WebRTC connection to a new peer, libtorrent sends an all-zero 20-byte info-hash (`0000...0000`) in the BitTorrent handshake.
- **Hybrid (v1 + v2) torrents:** If a peer joins via the truncated v2 info-hash, libtorrent sends the **v1** info-hash on the first handshake instead.
- Strict peers reject the handshake with an invalid info-hash error, so the first connection attempt fails. Later connections to the same peer succeed with the right info-hash, which typically looks like a ~30-second stall before transfer starts.

### Likely cause
When a WebRTC peer is first added, its `torrent_peer` entry starts with `protocol_v2 = false`. Because both sides send their BitTorrent handshake immediately over the WebRTC data channel, libtorrent chooses the handshake info-hash from `torrent_peer::protocol_v2` rather than from which swarm's announce carried the WebRTC offer or answer.

With `protocol_v2 = false`, libtorrent uses the v1 info-hash slot—which is the v1 hash on a hybrid torrent, and all zeros on a v2-only torrent. Once the remote peer's handshake sets `protocol_v2`, subsequent connections reuse that peer entry and send the expected hash.

### Upstream status & workarounds
- **Upstream (`arvidn/libtorrent`):** Tracked in [`arvidn/libtorrent#9538`](https://github.com/arvidn/libtorrent/issues/9538).
- **Downstream precedent:** [`Lillite/Partage-P2P-Android` PR #177](https://github.com/Lillite/Partage-P2P-Android/pull/177) independently diagnosed the same mechanism on hybrid torrents and patched it downstream (`0010-webrtc-handshake-swarm-info-hash.patch`) by recording the announce's info-hash on each `rtc_offer` / `rtc_answer` and using that for the handshake. In their testing, that cut first-connection transfer start time on truncated-v2 magnets from 30.1 s (failing every first handshake) to 1.0 s.
- **Practical workarounds:**
  - Use **v1 torrents** if you don't specifically need BitTorrent v2.
  - On hybrid or v2 torrents, expect the first WebRTC handshake to fail and make sure the client retries cleanly.

---

## 2. Inbound WebRTC offers are silently dropped after 10 per announce

### Symptom
After handling 10 WebRTC offers in a single announce cycle, libtorrent stops answering additional offers until the next tracker announce. The 11th browser peer simply times out waiting for an answer, with no log line or alert explaining that the offer was dropped.

### Cause
libtorrent bounds inbound WebRTC negotiations per torrent using a per-announce quota (`m_offer_quota`), defaulted to `10` (`max_webtorrent_offers`) and refilled when the torrent re-announces to the WebSocket tracker. This limit was tightened as a DoS/resource-hardening measure in `arvidn/libtorrent` PR #8677 (*"Bound WebSocket RTC offers"*, shipped in v2.1.1).

Three details make this easy to trip over:
1. **No diagnostics:** Dropped offers are not logged and do not raise a libtorrent alert.
2. **Undocumented setting:** `max_webtorrent_offers` is missing from libtorrent's public settings reference (which only documents `webtorrent_stun_server`, `min_websocket_announce_interval` [default 60 s], and `webtorrent_connection_timeout` [default 120 s]), and qBittorrent does not yet expose it in Advanced settings (see `qbittorrent/qBittorrent` issue #25466).
3. **Echoed self-offers can burn the budget:** If a tracker echoes a seeder's own offers back to it, those echoed offers can decrement `m_offer_quota` before real browser peers connect (observed downstream in `civil-ist/giza-kmp` PR #162).

### Workarounds & trade-offs
- **When using qBittorrent as packaged here:** Expect a busy swarm to stall newly arriving browser peers until the next WebSocket announce cycle (at least `min_websocket_announce_interval`, default 60 s).
- **When building your own client on `packages.<system>.libtorrent`:** You can raise `max_webtorrent_offers` or lower `min_websocket_announce_interval` if you expect bursts of browser peers. Raise the cap conservatively—PR #8677 exists to protect against offer floods, and libtorrent 2.1 still has open WebRTC resource/deadlock issues (e.g. `arvidn/libtorrent` #9052, #9276).

---

## 3. BitTorrent v2-only support in browser WebTorrent clients is rare

Even aside from the handshake bug above, the mainstream JavaScript WebTorrent ecosystem has very limited BitTorrent v2 (BEP 52) support:
- `webtorrent/bittorrent-tracker` issue #480 notes that the reference tracker server does not support v2 torrents.
- `parse-torrent` (#88) and `create-torrent` (#177) still track v2 support as open feature requests (only `magnet-uri` has gained `btmh` parsing).
- Upstream libtorrent supports both WebTorrent and BEP 52 individually, but does not state whether v2-only WebTorrent is tested or supported.

In practice, standard JS WebTorrent pages cannot join a v2-only swarm. Clients that do work with v2-only WebTorrent magnets are typically non-JS or BEP 52-aware implementations (such as libtorrent itself or `SpawnDev.WebTorrent`, which keys v2-only magnets by the truncated 20-byte SHA-256 info-hash).

**Recommendation:** If you want broad compatibility with existing browser WebTorrent clients, prefer **v1** torrents (or **hybrid** torrents if you also want v2 support for desktop clients, keeping [quirk #1](#1-first-webrtc-handshake-sends-the-wrong-or-all-zero-info-hash-on-v2-and-hybrid-torrents) in mind).
