{ config, pkgs, ... }:
{
  imports = [ ../guests.nix ];

  programs.git.settings = {
    user.name = "tysonxor";
    user.email = "12140944+tysonxor@users.noreply.github.com";
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings."github.com".identityFile = "~/.ssh/id_ed25519";
    # Separate key for GitLab (revocable on its own, unlinkable to the GitHub
    # key). identitiesOnly: offer only this key to gitlab.com.
    settings."gitlab.com" = {
      identityFile = "~/.ssh/id_ed25519_gitlab";
      identitiesOnly = true;
    };
  };

  # Guest-specific extras (merged with the shared set in guests.nix).
  home.packages = with pkgs; [
    uv       # Python package/deps manager
    ffmpeg   # audio/video processing
  ];

  # Secrets for this VM (edit with: vm secrets minimal). Add only what this
  # guest needs — snowflake per guest.
  sops.defaultSopsFile = ./minimal/secrets.yaml;
  sops.secrets."ssh_key" = { path = "/home/tyson.guest/.ssh/id_ed25519"; mode = "0600"; };
  sops.secrets."gitlab_ssh_key" = { path = "/home/tyson.guest/.ssh/id_ed25519_gitlab"; mode = "0600"; };
  # sops.secrets."aws_config" = { path = "/home/tyson.guest/.aws/config"; };
  # sops.secrets."env_local"  = { path = "/home/tyson.guest/.config/minimal/env.local"; };
}
