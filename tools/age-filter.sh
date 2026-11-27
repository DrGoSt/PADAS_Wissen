#!/usr/bin/env bash
# Git-Filter für age (post-quantum). Wird von Git aufgerufen, nicht von Hand.
#   age-filter.sh clean <Datei>   Klartext -> verschlüsselt (git add / git status)
#   age-filter.sh smudge <Datei>  verschlüsselt -> Klartext (git checkout / pull)
# Ohne Schlüssel bleibt eine Datei beim Checkout verschlüsselt (gesperrt), ohne Fehler.
# age verschlüsselt nicht deterministisch. Damit unveränderte Dateien nicht ständig als
# geändert erscheinen, merkt sich der Filter pro Klartext den Chiffretext in .git/agepq-cache.
set -u
MODE="${1:-}"
MAGIC="age-encryption.org/v1"

die() { echo "age-filter: $*" >&2; exit 1; }

AGE="$(git config --local agepq.agebin 2>/dev/null || true)"
if [ -z "$AGE" ] || [ ! -x "$AGE" ]; then AGE="$(command -v age || true)"; fi
[ -n "$AGE" ] || die "age nicht gefunden (bash setup.sh status)"

GITDIR="$(git rev-parse --absolute-git-dir)"
TOP="$(git rev-parse --show-toplevel)"
CACHE="$GITDIR/agepq-cache"
mkdir -p "$CACHE"
TMP="$(mktemp)"
trap 'rm -f "$TMP" "$TMP.out"' EXIT
cat > "$TMP"

is_age() { head -c 21 "$1" | grep -aqxF "$MAGIC"; }

clean() {
  if is_age "$TMP"; then cat "$TMP"; return; fi   # schon verschlüsselt (gesperrter Zustand)
  [ -f "$TOP/.age-recipients" ] || die ".age-recipients fehlt (bash setup.sh init <Schluesseldatei>)"
  local h
  h="$(sha256sum "$TMP" | cut -d' ' -f1)"
  if [ -f "$CACHE/$h" ]; then cat "$CACHE/$h"; return; fi
  "$AGE" -R "$TOP/.age-recipients" -o "$TMP.out" "$TMP" || die "Verschlüsselung fehlgeschlagen"
  cp "$TMP.out" "$CACHE/$h"
  cat "$TMP.out"
}

smudge() {
  if ! is_age "$TMP"; then cat "$TMP"; return; fi
  local id h
  id="${AGE_IDENTITY:-$(git config --local agepq.identity 2>/dev/null || true)}"
  if [ -z "$id" ] || [ ! -f "$id" ]; then cat "$TMP"; return; fi   # gesperrt
  if "$AGE" -d -i "$id" -o "$TMP.out" "$TMP" 2>/dev/null; then
    h="$(sha256sum "$TMP.out" | cut -d' ' -f1)"
    cp "$TMP" "$CACHE/$h"
    cat "$TMP.out"
  else
    echo "age-filter: Entschlüsselung nicht möglich (kein Empfänger?), Datei bleibt gesperrt." >&2
    cat "$TMP"
  fi
}

case "$MODE" in
  clean) clean ;;
  smudge) smudge ;;
  *) die "Aufruf: age-filter.sh clean|smudge <Datei>" ;;
esac
