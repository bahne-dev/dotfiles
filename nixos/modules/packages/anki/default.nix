{
  pkgs,
  lib,
  ...
}: let
  # Pinned by Nix. Read-only: config goes through `.withConfig` here.
  nixAddons = with pkgs.ankiAddons; [
    anki-connect # HTTP API on 127.0.0.1:8765 — Yomitan / GameSentenceMiner card mining, scripts/sh/setup/anki.sh
    review-heatmap # streak calendar on the deck screen
    anki-mcp-server # MCP on 127.0.0.1:3141 — lets Claude Code read/edit the decks while Anki is open
    bootstrap
  ];

  # Installed by Anki itself from AnkiWeb on first start (see ./bootstrap).
  # Not pinned: for add-ons that aren't packaged, or that have to save their
  # own settings (API keys must not end up in the Nix store or this repo).
  ankiWebAddons = [
    "1853880217" # Card Coach — type answers / chat about the current card
  ];

  bootstrap = pkgs.anki-utils.buildAnkiAddon {
    pname = "nix-bootstrap";
    version = "1.0";
    src = ./bootstrap;
  };

  # anki.withAddons makes the whole add-ons folder read-only, so nothing can
  # save its config. Instead: a normal writable folder with the Nix add-ons
  # symlinked in on every start. Must be the source-built anki, because
  # anki-bin ignores ANKI_ADDONS.
  linkAddons = pkgs.writeShellScript "anki-link-addons" ''
    export ANKI_ADDONS="''${XDG_DATA_HOME:-$HOME/.local/share}/Anki2/addons-nix"
    mkdir -p "$ANKI_ADDONS"
    for old in "$ANKI_ADDONS"/*; do
      if [[ -L "$old" && ! -e "${addonsDir}/''${old##*/}" ]]; then rm "$old"; fi
    done
    for new in "${addonsDir}"/*; do
      ln -sfn "$new" "$ANKI_ADDONS/''${new##*/}"
    done
  '';
  addonsDir = pkgs.anki-utils.buildAnkiAddonsDir nixAddons;

  anki = pkgs.symlinkJoin {
    pname = "anki-mixed-addons";
    inherit (pkgs.anki) version;
    paths = [pkgs.anki];
    nativeBuildInputs = [pkgs.makeWrapper];
    postBuild = ''
      wrapProgram $out/bin/anki \
        --run "source ${linkAddons}" \
        --set ANKI_WEB_ADDONS "${lib.concatStringsSep " " ankiWebAddons}"
    '';
  };
in {
  environment.systemPackages = [anki];
}
