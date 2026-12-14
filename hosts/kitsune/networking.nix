# PLACEHOLDER so the flake evaluates. Replace it with the one nixos-infect writes
# (OCI's static addresses, routes and DNS):
#   scp root@kitsune.prateekganguli.com:/etc/nixos/networking.nix hosts/kitsune/
{ ... }: {
  networking.useDHCP = false;
  networking.interfaces.ens3.useDHCP = true;
}
