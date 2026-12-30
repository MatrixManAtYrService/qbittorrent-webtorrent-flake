# qBittorrent that seeds to browsers.
#
# This file only wires things up: the nixpkgs it builds against, and the
# packages and overlay it offers. How the two builds differ from nixpkgs' own
# is in pkgs/qbittorrent-webtorrent; why, and how to move to newer upstream
# commits, is in AGENTS.md.
{
  description = "qBittorrent built on libtorrent 2.1 with WebTorrent on, so that it seeds to browsers";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs =
    { self, nixpkgs }:
    let
      lib = nixpkgs.lib;
      systems = [
        "aarch64-darwin"
        "x86_64-darwin"
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = lib.genAttrs systems;
      family = pkgs: import ./pkgs/qbittorrent-webtorrent { inherit pkgs; };
    in
    {
      packages = forAllSystems (
        system:
        let
          built = family nixpkgs.legacyPackages.${system};
        in
        {
          default = built.qbittorrent-nox;
          inherit (built) qbittorrent-nox qbittorrent libtorrent;
        }
      );

      # For a NixOS or home-manager configuration: adds the three packages
      # under names that leave nixpkgs' own untouched.
      overlays.default = final: prev: {
        qbittorrent-webtorrent = (family prev).qbittorrent;
        qbittorrent-nox-webtorrent = (family prev).qbittorrent-nox;
        libtorrent-rasterbar-webtorrent = (family prev).libtorrent;
      };
    };
}
