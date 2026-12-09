# OS-agnostic Neovim toolchain — the single source of truth shared by the Mac
# host (kickstart.nvim) and the Linux guests (LazyVim). Imported by both
# home.nix and guests.nix so the two can't drift apart. Only the shared CLI
# deps live here; the neovim BINARY is installed per-host (programs.neovim on
# the Mac to pin kickstart's init.lua, plain pkgs.neovim in the guests).
#
# Covers: telescope grep/find (ripgrep, fd), fuzzy pickers that shell out to
# fzf, git UI (lazygit, the `lg` alias from shared.nix), tree-sitter parser
# compilation (tree-sitter CLI + gcc, gnumake), node-based tooling (nodejs —
# markdown preview / prettier / Copilot / node LSPs, useful on the note-taking
# host too), and archive/plugin unpacking (unzip).
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    ripgrep
    fd
    fzf
    lazygit
    gcc           # C compiler for tree-sitter / telescope-fzf-native compilation
    gnumake
    tree-sitter   # parser CLI (mason can't install it in the sealed guest)
    nodejs        # markdown preview / prettier / Copilot / node-based LSPs
    unzip         # mason / plugin unpacking
  ];
}
