# Facts about me that more than one place needs. Passed to every NixOS and
# Home Manager module as the "me" argument (flake.nix). This repo is public.
{
  username = "pganguli";
  fullName = "Prateek Ganguli";
  email = "prateek.ganguli@gmail.com";
  # ~/.ssh/ssh_ed25519.pub on lenowo (comment left off)
  sshKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPMNpAAZWPAwtL00ZP3XY41C9kd0fgVOUj1uFESYFFDj";
  # GPG key (pass, sops). Public part: secrets/gpg-public.asc
  gpgKey = "C29AE6E6D0DA008211EC726D3C5E65391FC7EFC5";
  # kitsune (the Oracle VM) is kitsune.<domain>
  domain = "prateekganguli.com";
}
