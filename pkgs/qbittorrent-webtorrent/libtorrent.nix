# libtorrent from its 2.1 branch with WebTorrent compiled in: nixpkgs' own
# libtorrent-rasterbar package, with another source and one more flag.
{
  libtorrent-rasterbar,
  fetchFromGitHub,
  pin,
}:
libtorrent-rasterbar.overrideAttrs (old: {
  version = "2.1-webtorrent-${builtins.substring 0 7 pin.rev}";
  src = fetchFromGitHub {
    owner = "arvidn";
    repo = "libtorrent";
    inherit (pin) rev hash;
    # deps/libdatachannel and what it needs in turn.
    fetchSubmodules = true;
  };
  # nixpkgs' patches are for the 2.0 release.
  patches = [ ];
  # Off unless asked for.
  cmakeFlags = (old.cmakeFlags or [ ]) ++ [ "-Dwebtorrent=ON" ];
  # 2.1 installs its pkg-config file under the prefix twice over
  # ($out/nix/store/…-libtorrent/lib/pkgconfig) when the library directory
  # is given as an absolute path, as nixpkgs gives it.
  postInstall = (old.postInstall or "") + ''
    if [ -d "$out$out/lib/pkgconfig" ]; then
      mkdir -p "$dev/lib/pkgconfig"
      mv "$out$out/lib/pkgconfig/"* "$dev/lib/pkgconfig/"
      rm -rf "$out/nix"
    fi
  '';
  # The CMake file that tells qBittorrent where the library is sits in the
  # `dev` output and looks for the library beside itself; it is in `out`.
  postFixup = ''
    substituteInPlace "$dev/lib/cmake/LibtorrentRasterbar/LibtorrentRasterbarTargets-release.cmake" \
      --replace-quiet "\''${_IMPORT_PREFIX}/lib" "$out/lib"
  '';
})
