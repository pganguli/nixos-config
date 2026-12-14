# Fixes for nixpkgs packages, as an overlay. flake.nix applies it to lenowo and
# to the packages output, so both build the same thing.
#
# SEGGER's J-Link tarball is downloaded with a POST (curl --data, to accept the
# license), and nixpkgs' fetchurl always adds --continue-at. curl 8.23 (nixpkgs
# 26.11) refuses that combination: "curl: (43) HTTP upload cannot be resumed".
# This fetches it the same way minus the resume flag. Same file name and hash,
# so it's the same store path. nrfutil uses the separate -headless build.
# Remove when nixpkgs fixes it (build without this; the download should work).
# Bug: https://github.com/NixOS/nixpkgs/issues/580434
# Fix (adds a "resumable" flag to fetchurl, open as of 2026-12-07; it also has
# to reach nixos-26.11): https://github.com/NixOS/nixpkgs/pull/589505
(final: prev:
  let
    fetchNoResume = { url, hash, curlOpts ? "", ... }:
      final.runCommand (baseNameOf url) {
        nativeBuildInputs = [ final.curl ];
        outputHash = hash;
        outputHashMode = "flat";
        SSL_CERT_FILE = "${final.cacert}/etc/ssl/certs/ca-bundle.crt";
        inherit url curlOpts;
      } ''curl -L --fail $curlOpts -o "$out" "$url"'';
  in {
    segger-jlink = prev.segger-jlink.override { fetchurl = fetchNoResume; };
    segger-jlink-headless = prev.segger-jlink-headless.override { fetchurl = fetchNoResume; };
  })
