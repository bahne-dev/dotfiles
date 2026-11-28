#!/usr/bin/env bash
# One-shot Anki setup for Japanese, done over AnkiConnect (Nix-managed add-on,
# see nixos/modules/packages/apps.nix). Anki must be running.
#
#   1. imports the Kaishi 1.5k deck
#   2. gives it its own options preset: NEW_PER_DAY new cards, MAX_REVIEWS cap
#   3. syncs to AnkiWeb, so AnkiDroid only has to log in and pull
#
# Usage: scripts/sh/setup/anki.sh [path/to/Kaishi.apkg]
#        (default: newest Kaishi*.apkg in ~/Downloads)
# Get the deck from https://github.com/donkuri/Kaishi/releases
# Safe to re-run: Anki skips notes it already has, preset is updated in place.
set -euo pipefail

NEW_PER_DAY="${NEW_PER_DAY:-5}"
MAX_REVIEWS="${MAX_REVIEWS:-100}"
PRESET="Kaishi ${NEW_PER_DAY}/day"
URL="http://127.0.0.1:8765"

ac() { # ac <action> [params-json] -> prints .result, fails on .error
  local req
  req=$(jq -nc --arg a "$1" --argjson p "${2:-{\}}" '{action: $a, version: 6, params: $p}')
  curl -sS --max-time 300 "$URL" -d "$req" |
    jq -c 'if .error != null then error("AnkiConnect: " + .error) else .result end'
}

apkg="${1:-$(ls -t "$HOME"/Downloads/[Kk]aishi*.apkg 2>/dev/null | head -n1 || true)}"
if [[ -z "$apkg" || ! -f "$apkg" ]]; then
  echo "No deck file. Download Kaishi from https://github.com/donkuri/Kaishi/releases"
  echo "then: $0 path/to/Kaishi.apkg"
  exit 1
fi
apkg=$(realpath "$apkg")

if ! ac version >/dev/null 2>&1; then
  echo "Can't reach AnkiConnect on $URL — start Anki (the Nix one, after rebuild) first."
  exit 1
fi

find_deck() {
  ac deckNames | jq -r '[.[] | select(test("kaishi"; "i")) | select(contains("::") | not)][0] // empty'
}

deck=$(find_deck)
if [[ -z "$deck" ]]; then
  # Not AnkiConnect's importPackage: in 25.11.9.0 (nixpkgs) it uses Anki's legacy
  # Python importer, which fails on current-format .apkg files (Kaishi 2.4.x)
  # with an empty error. Passing the file to `anki` hands it to the running
  # instance's own importer instead.
  echo "Opening $apkg in Anki — click Import in the dialog ..."
  anki "$apkg" >/dev/null 2>&1 &
  for _ in $(seq 300); do # up to 10 min
    sleep 2
    deck=$(find_deck)
    [[ -n "$deck" ]] && break
  done
  if [[ -z "$deck" ]]; then
    echo "No 'Kaishi' deck showed up. Import it via File > Import, then rerun. Decks now:"
    ac deckNames | jq -r '.[]'
    exit 1
  fi
else
  echo "Deck already imported, skipping import."
fi
echo "Deck: $deck"

conf=$(ac getDeckConfig "$(jq -nc --arg d "$deck" '{deck: $d}')")
if [[ $(jq -r .name <<<"$conf") != "$PRESET" ]]; then
  # clone the deck's shipped preset so its learning steps etc. are kept
  id=$(ac cloneDeckConfigId "$(jq -nc --arg n "$PRESET" --argjson c "$(jq .id <<<"$conf")" '{name: $n, cloneFrom: $c}')")
  ac setDeckConfigId "$(jq -nc --arg d "$deck" --argjson i "$id" '{decks: [$d], configId: $i}')" >/dev/null
  conf=$(ac getDeckConfig "$(jq -nc --arg d "$deck" '{deck: $d}')")
fi

conf=$(jq -c --argjson n "$NEW_PER_DAY" --argjson r "$MAX_REVIEWS" \
  '.new.perDay = $n | .rev.perDay = $r' <<<"$conf")
ac saveDeckConfig "$(jq -nc --argjson c "$conf" '{config: $c}')" >/dev/null
echo "Preset '$PRESET': $NEW_PER_DAY new/day, max $MAX_REVIEWS reviews/day"

echo "Syncing (log in to AnkiWeb in Anki first if it asks) ..."
if ac sync >/dev/null; then
  echo "Done. On the phone: AnkiDroid -> sync -> log in -> download from AnkiWeb."
else
  echo "Sync failed — Tools > Preferences > Syncing in Anki, log in, then press Sync."
fi
