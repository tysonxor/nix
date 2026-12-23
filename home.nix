{ config, pkgs, ... }:
let
  # kickstart.nvim, pinned. Only init.lua is shipped (as a store symlink), so
  # the ~/.config/nvim dir stays writable for lazy.nvim's lazy-lock.json.
  # Bump: rev + hash via `nix store prefetch-file --unpack <archive-url>`.
  kickstart = pkgs.fetchFromGitHub {
    owner = "nvim-lua";
    repo = "kickstart.nvim";
    rev = "f0a2108ed51547793c758d9318bad94f242b22e5";
    hash = "sha256-FHNAmiGS51jy6RhP/0bPJPHtl2d8+tMwpAM1PTtJQf8=";
  };
in
{
  imports = [ ./shared.nix ./nvim.nix ];

  home.username = "tyson";
  home.homeDirectory = "/Users/tyson";
  home.stateVersion = "24.05";  # set once, don't bump casually
  home.packages= [
    (pkgs.writeShellScriptBin "vm" (builtins.readFile ./vm))
    # sops-nix authoring tools (Mac host only — used to create/edit per-VM
    # secrets and generate age keypairs). NOT needed inside guests.
    pkgs.sops
    pkgs.age
    pkgs.yq-go   # robust .sops.yaml edits for `vm new` / `vm rekey`

    # Python on the host is managed by uv, not Nix: prebuilt interpreters, no
    # local compile, per-project versions via .python-version. One-time setup
    # (not declarative — re-run on a fresh Mac):
    #   uv python install 3.14.11
    # That links only python3.14 into ~/.local/bin. Deliberately NO --default:
    # that would also link python3, shadowing macOS's /usr/bin/python3.
    pkgs.uv

    # `python` -> uv's 3.14. A real executable (not a shell alias) so it also
    # works for `#!/usr/bin/env python` scripts and editors. macOS has had no
    # `python` since 12.3, so this shadows nothing; `python3` stays Apple's.
    # Tracks `uv python upgrade`, which repoints the python3.14 link.
    (pkgs.writeShellScriptBin "python" ''
      exec "$HOME/.local/bin/python3.14" "$@"
    '')

    # kickstart.nvim's runtime toolchain (ripgrep, fd, fzf, lazygit, gcc,
    # gnumake, tree-sitter, nodejs, unzip) now comes from ./nvim.nix — the
    # single source of truth shared with the guests, so the two can't drift.
  ];

  # uv's install dir (python3.14, `uv tool install` binaries). It's prepended,
  # but holds no python3, so macOS's /usr/bin/python3 is not shadowed.
  home.sessionPath = [ "$HOME/.local/bin" ];

  programs.git = {
    enable = true;
    settings = {
      user.name = "tysonxor";
      user.email = "12140944+tysonxor@users.noreply.github.com";
      init.defaultBranch = "main";
      push.autoSetupRemote = true;
    };
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "*" = {
        addKeysToAgent = "yes";
      };
      "github.com" = {
        identityFile = "~/.ssh/id_ed25519";
        UseKeychain = "yes";
      };
    };
  };

  # Ghostty is installed manually on the host (not via Nix).

  programs.neovim = {
    enable = true;
    withRuby = false;
    withPython3 = false;
    defaultEditor = true;            # sets $EDITOR; optional
    viAlias = true;                  # `vi` -> nvim; optional
    vimAlias = true;                 # `vim` -> nvim; optional
    # No extraConfig on purpose: with empty rc content home-manager generates
    # no init.lua, leaving the path free for the kickstart symlink below.
  };

  # kickstart.nvim's init.lua, pinned via Nix. lazy.nvim bootstraps the plugins
  # into ~/.local/share/nvim on first launch. init.lua itself is a read-only
  # store symlink — to customise, fork kickstart and repoint `rev`/`hash` above.
  xdg.configFile."nvim/init.lua".source = "${kickstart}/init.lua";

  # Declaratively-provided tree-sitter grammars. nvim-treesitter treats a
  # `parser/<lang>.so` found anywhere on the runtimepath as "installed", and
  # ~/.config/nvim is on that path — so exposing the Nix-built parsers here
  # means kickstart's `auto_install = true` finds them already present and
  # never shells out to the tree-sitter CLI / gcc for these languages.
  # Add a language: append `p.<lang>` below and rebuild. Grammar version comes
  # from nixpkgs while the nvim-treesitter plugin is pinned by lazy-lock.json;
  # if they drift and queries error, bump both together. The CLI + gcc stay in
  # home.packages as the runtime fallback for any language not listed here.
  xdg.configFile."nvim/parser".source =
    "${pkgs.vimPlugins.nvim-treesitter.withPlugins (p: [
      p.lua p.vim p.vimdoc p.bash p.nix p.markdown p.markdown_inline p.query
    ])}/parser";

  # File navigation: oil.nvim instead of a sidebar tree. Edit the filesystem
  # like a normal buffer — `-` opens the parent directory, then rename/move/
  # delete by editing lines and `:w`. Installed via Neovim's built-in vim.pack
  # (the same mechanism kickstart uses), from a plugin/ file that auto-sources
  # after init.lua. Like all vim.pack plugins here, oil is fetched at runtime
  # into ~/.local/share/nvim (writable) — not pinned by Nix.
  xdg.configFile."nvim/plugin/oil.lua".text = ''
    vim.pack.add({ 'https://github.com/stevearc/oil.nvim' })
    require('oil').setup()
    vim.keymap.set('n', '-', '<cmd>Oil<cr>', { desc = 'Open parent directory (oil)' })
  '';

 # programs.zsh = {
 #   enable = true;
 #   autosuggestion.enable = true;
 #   syntaxHighlighting.enable = true;
 #   enableCompletion = true;
 # };

#  programs.atuin = {
#    enable = true;
#    enableZshIntegration = true;
#  };

#  programs.starship = {
#    enable = true;
#    enableZshIntegration = true;
#  };
}
