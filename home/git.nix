# git (signing with the SSH key) and the GitHub CLI
{ config, pkgs, me, ... }:
let
  home = config.home.homeDirectory;
in {
  programs.git = {
    enable = true;
    package = pkgs.gitFull;   # includes the libsecret credential helper
    lfs.enable = true;
    ignores = [ "CLAUDE.md" "**/.claude/" ];
    settings = {
      user = {
        name = me.fullName;
        email = me.email;
        signingkey = "${home}/.ssh/ssh_ed25519.pub";
      };
      core.editor = "nvim";
      init.defaultBranch = "main";
      alias = {
        ap = "add --patch";
        big = "!git rev-list --objects --all | git cat-file --batch-check='%(objecttype) %(objectname) %(objectsize:disk) %(rest)' | awk '/^blob/ {print $3, $4}' | sort -rn | numfmt --to=iec-i --suffix=B --padding=10 --field=1 | column -t";
        big-lfs = "!git lfs ls-files --size --all | awk '{gsub(/[()]/, \"\"); print $(NF-1) $NF, $3}' | sort -rh | column -t";
        bm = "branch --move --force";
        br = "branch";
        brh = "!f() { git branch --force \"$1\" HEAD; }; f";
        cb = "checkout -b";
        ci = "commit";
        cia = "commit --amend";
        co = "checkout";
        di = "diff";
        discard = "!echo -n 'Remove all untracked files? [y/N]: ' && read 'x' && [ $x = 'y' ] && git checkout --force && git clean -d --interactive";
        dl = "diff HEAD~1";
        ds = "diff --staged";
        ignore = "!git update-index --assume-unchanged";
        ignored = "!git ls-files -v |grep ^[a-z]";
        lg = "log --oneline --decorate --graph --all";
        ll = "log -1 HEAD --stat";
        lo = "log --oneline --decorate";
        lp = "log --patch";
        ls = "ls-tree --full-tree --name-only -r HEAD";
        mxt = "merge -X theirs";
        pu = "push";
        puo = "push --set-upstream origin";
        rao = "remote add origin";
        rau = "remote add upstream";
        re = "checkout --";
        ri = "rebase --interactive";
        rir = "rebase --interactive --root";
        rsuo = "remote set-url origin";
        sc = "switch --create";
        st = "status";
        subu = "submodule update --init --recursive";
        sw = "switch";
        unignore = "!git update-index --no-assume-unchanged";
        unstage = "reset HEAD --";
      };
      commit = {
        gpgsign = true;    # sign with the SSH key (user.signingkey), through ssh-agent
        verbose = true;
      };
      tag.gpgsign = true;
      gpg.format = "ssh";
      gpg.ssh.allowedSignersFile = "${home}/.ssh/allowed_signers";   # to verify signatures
      push = {
        default = "simple";
        autoSetupRemote = true;
      };
      pull.ff = "only";
      diff.algorithm = "histogram";
      merge = {
        ff = "no";
        commit = "no";
        tool = "nvimdiff2";
        conflictstyle = "zdiff3";
      };
      mergetool.keepBackup = false;
      rerere.enabled = true;
      url."git@github.com:".insteadOf = "https://github.com/";
      url."git@salsa.debian.org:".insteadOf = "https://salsa.debian.org/";
      url."git@es-git.cs.uni-tuebingen.de:".insteadOf = "https://es-git.cs.uni-tuebingen.de/";
      color.ui = "auto";
      credential.helper = "libsecret";
    };
  };

  # GitHub CLI. Run "gh auth login" once. git keeps using SSH keys (see the
  # url.insteadOf entries above), so gh must not take over the credential helper.
  programs.gh = {
    enable = true;
    gitCredentialHelper.enable = false;
    settings.git_protocol = "ssh";
  };
}
