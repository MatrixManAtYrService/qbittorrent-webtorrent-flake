# The family's entry: the upstream commits (the only place they are named)
# and how the pieces fit together.
#
# To move to newer upstream commits, change `pins` and follow AGENTS.md.
{ pkgs }:
let
  pins = {
    # libtorrent's RC_2_1 branch has no release yet, so a commit is named:
    # the branch's head on 2026-12-29. libdatachannel, which does the
    # WebRTC, comes with it as a git submodule.
    libtorrent = {
      rev = "172aa2eece09ffb243f105b77287ad52d1b7545c";
      hash = "sha256-620MldHWAobHrXIq2z+TDmun2F40/AFTrfYQOQRsYtc=";
    };
    # qBittorrent 5.3 is the first that builds on libtorrent 2.1.
    qbittorrent = {
      version = "5.3.2";
      hash = "sha256-i58l3seyScSVgneXQsuJbv5Thc9Kjjsn5CmGfSXZ59Y=";
    };
  };

  libtorrent = import ./libtorrent.nix {
    inherit (pkgs) libtorrent-rasterbar fetchFromGitHub;
    pin = pins.libtorrent;
  };
  onLibtorrent = import ./qbittorrent.nix {
    inherit (pkgs) fetchFromGitHub;
    inherit libtorrent;
    pin = pins.qbittorrent;
  };
in
{
  inherit libtorrent;
  # Headless, driven through its web UI: what a seeder wants.
  qbittorrent-nox = onLibtorrent pkgs.qbittorrent-nox;
  # With the desktop window.
  qbittorrent = onLibtorrent pkgs.qbittorrent;
}
