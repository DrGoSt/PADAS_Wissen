#!/usr/bin/env bash
# Prüft, ob alle Dateien, die verschlüsselt sein sollen (filter=agepq), als age-Datei gespeichert sind.
#   bash tools/verify-encrypted.sh head     prüft den letzten Commit (HEAD)
#   bash tools/verify-encrypted.sh staged   prüft das, was gerade committet werden soll (Pre-Commit-Hook)
# Exit-Code 1, wenn eine Klartext-Datei gefunden wird.
# Pfade werden NUL-getrennt gelesen: Leerzeichen und Umlaute in Dateinamen sind kein Problem.
set -u
MODE="${1:-head}"
MAGIC="age-encryption.org/v1"
bad=0
n=0

if [ "$MODE" = "staged" ]; then
  git ls-files -s -z > /tmp/.verify-list.$$
else
  git rev-parse --verify -q HEAD >/dev/null || { echo "Noch kein Commit vorhanden."; exit 0; }
  git ls-tree -r -z HEAD > /tmp/.verify-list.$$
fi
trap 'rm -f /tmp/.verify-list.$$' EXIT

while IFS= read -r -d '' rec; do
  meta="${rec%%$'\t'*}"
  path="${rec#*$'\t'}"
  [ -n "$path" ] || continue
  if [ "$MODE" = "staged" ]; then
    sha="$(echo "$meta" | awk '{print $2}')"    # ls-files -s: Modus Objekt Stufe
  else
    sha="$(echo "$meta" | awk '{print $3}')"    # ls-tree: Modus Typ Objekt
  fi
  attr="$(git check-attr filter -- "$path" | sed 's/.*: filter: //')"
  [ "$attr" = "agepq" ] || continue
  n=$((n+1))
  if ! git cat-file -p "$sha" | head -c 21 | grep -aqxF "$MAGIC"; then
    echo "FEHLER: nicht verschlüsselt: $path"
    bad=$((bad+1))
  fi
done < /tmp/.verify-list.$$

if [ "$bad" -gt 0 ]; then
  echo ""
  echo "$bad Datei(en) liegen im Klartext. NICHT pushen. Ursache meist: Filter nicht eingerichtet."
  echo "Abhilfe: bash setup.sh join <Schluesseldatei>   (danach: git add --renormalize .)"
  exit 1
fi
echo "OK: $n Datei(en) sind mit age verschlüsselt."
