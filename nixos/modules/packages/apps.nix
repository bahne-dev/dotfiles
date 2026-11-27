{
  pkgs,
  lib,
  ...
}: {
  environment.systemPackages = with pkgs; [
    # Source-built anki, not anki-bin: only this one can load Nix-managed
    # add-ons (anki-bin ignores ANKI_ADDONS). Add-ons are read-only here —
    # the add-ons dialog is disabled and config changes go through Nix.
    (anki.withAddons (with ankiAddons; [
      anki-connect # HTTP API on 127.0.0.1:8765 — Yomitan / GameSentenceMiner card mining, scripts/sh/setup/anki.sh
      review-heatmap # streak calendar on the deck screen
    ]))
    mullvad
    distrobox
    newsboat
    woeusb # rufus
    firefox # WORK browser (default profile); personal one is profiles/firefox.nix
    qbittorrent
    discord
    pavucontrol
    wtype
    thunderbird
    obsidian
    element-desktop

    pi-coding-agent
  ];

  nixpkgs.config.allowUnfreePredicate = pkg:
    builtins.elem (lib.getName pkg) ["obsidian"];
}
