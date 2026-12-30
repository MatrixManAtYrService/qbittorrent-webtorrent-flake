# Given one of nixpkgs' qBittorrent packages (qbittorrent or
# qbittorrent-nox), the same package at the pinned release and built on the
# WebTorrent libtorrent.
{
  fetchFromGitHub,
  libtorrent,
  pin,
}:
package:
(package.override { libtorrent-rasterbar = libtorrent; }).overrideAttrs (old: {
  inherit (pin) version;
  src = fetchFromGitHub {
    owner = "qbittorrent";
    repo = "qBittorrent";
    tag = "release-${pin.version}";
    inherit (pin) hash;
  };
})
