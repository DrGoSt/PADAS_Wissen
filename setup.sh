#!/usr/bin/env bash
# Einrichtung der age-Verschlüsselung (post-quantum) für dieses Repo.
# Aufruf im Repo-Ordner, am besten in Git Bash:
#   bash setup.sh keygen                       neuen PQ-Schlüssel erzeugen (falls noch keiner da ist)
#   bash setup.sh init <Schluesseldatei>       Repo einrichten (Owner, einmalig)
#   bash setup.sh join <Schluesseldatei>       diesen Klon einrichten (jede Person, jeder Klon)
#   bash setup.sh unlock                       Dateien in diesem Klon entschlüsseln (nach join)
#   bash setup.sh add-recipient <age1pq1...>   neue Person aufnehmen (Owner)
#   bash setup.sh status                       Zustand anzeigen
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
CMD="${1:-help}"
FILTER_DST="$HOME/.local/bin/age-pq-filter.sh"

die() { echo "FEHLER: $*" >&2; exit 1; }
info() { echo "$*"; }

need_age() {
  command -v age >/dev/null || die "age nicht gefunden. Installieren (z. B. scoop install age) und Git Bash neu öffnen."
  command -v age-keygen >/dev/null || die "age-keygen nicht gefunden."
  local v
  v="$(age --version | sed 's/^v//' | cut -d' ' -f1)"
  [ "$(printf '%s\n1.3.0\n' "$v" | sort -V | head -n1)" = "1.3.0" ] || die "age $v ist zu alt. Version 1.3.0 oder neuer wird benötigt."
}

norm_path() {  # Pfad absolut und, unter Windows, im Mixed-Format (C:/...)
  local p="$1" d
  d="$(cd "$(dirname "$p")" && pwd)/$(basename "$p")"
  if command -v cygpath >/dev/null 2>&1; then cygpath -m "$d"; else echo "$d"; fi
}

public_key_of() {  # öffentlicher Schlüssel (erste Zeile) aus einer Schlüsseldatei
  age-keygen -y "$1" 2>/dev/null | head -n1
}

has_recipient() {  # steht der öffentliche Schlüssel in .age-recipients? (CRLF-sicher)
  [ -f .age-recipients ] && tr -d '\r' < .age-recipients | grep -qxF "$1"
}

check_identity() {
  local id="$1" pub
  [ -f "$id" ] || die "Schlüsseldatei nicht gefunden: $id"
  pub="$(public_key_of "$id")"
  if [ -z "$pub" ]; then
    echo "FEHLER: '$id' ist kein age-Schlüssel." >&2
    echo "  Vielleicht ist es ein git-crypt-Schlüssel. Dann einen neuen PQ-Schlüssel erzeugen:" >&2
    echo "    bash setup.sh keygen" >&2
    exit 1
  fi
  case "$pub" in
    age1pq1*) ;;
    *) if [ "${ALLOW_CLASSIC:-0}" != "1" ]; then
         echo "FEHLER: Dieser Schlüssel ist KLASSISCH (nicht post-quantum): ${pub:0:12}..." >&2
         echo "  Ein PQ-Schlüssel beginnt mit age1pq1. Neuen erzeugen: bash setup.sh keygen" >&2
         echo "  (Bewusst trotzdem verwenden: ALLOW_CLASSIC=1 bash setup.sh $CMD <Datei>)" >&2
         exit 1
       fi ;;
  esac
  echo "$pub"
}

configure() {  # Filter und Identität für diesen Klon setzen
  local id="$1"
  mkdir -p "$(dirname "$FILTER_DST")"
  cp tools/age-filter.sh "$FILTER_DST"
  chmod +x "$FILTER_DST"
  git config filter.agepq.clean  "bash \"$FILTER_DST\" clean %f"
  git config filter.agepq.smudge "bash \"$FILTER_DST\" smudge %f"
  git config filter.agepq.required true
  git config agepq.identity "$id"
  git config agepq.agebin "$(command -v age)"
  cat > .git/hooks/pre-commit <<'HOOK'
#!/usr/bin/env bash
exec bash "$(git rev-parse --show-toplevel)/tools/verify-encrypted.sh" staged
HOOK
  chmod +x .git/hooks/pre-commit
}

case "$CMD" in
  keygen)
    need_age
    mkdir -p "$HOME/.config/age"
    out="$HOME/.config/age/code-repo.txt"
    [ ! -e "$out" ] || die "$out existiert bereits. Nichts überschrieben."
    age-keygen -pq -o "$out" 2>/dev/null
    info "Neuer PQ-Schlüssel: $out"
    info "WICHTIG: Diese Datei ist dein PRIVATER Schlüssel. Backup im Passwortmanager, nie weitergeben."
    info "Dein öffentlicher Schlüssel (zum Weitergeben, beginnt mit age1pq1):"
    public_key_of "$out"
    info "Weiter mit: bash setup.sh init \"$out\""
    ;;
  init)
    need_age
    [ -n "${2:-}" ] || die "Aufruf: bash setup.sh init <Schluesseldatei>"
    id="$(norm_path "$2")"
    pub="$(check_identity "$id")"
    touch .age-recipients
    has_recipient "$pub" || echo "$pub" >> .age-recipients
    configure "$id"
    info "Fertig. Dein öffentlicher Schlüssel steht in .age-recipients."
    info "Nächste Schritte:"
    info "  git add ."
    info "  git commit -m \"chore: age-Verschlüsselung einrichten\""
    info "  bash tools/verify-encrypted.sh head     (muss 'OK' melden)"
    info "  git push"
    ;;
  join)
    need_age
    [ -n "${2:-}" ] || die "Aufruf: bash setup.sh join <Schluesseldatei>"
    id="$(norm_path "$2")"
    pub="$(check_identity "$id")"
    [ -f .age-recipients ] || die ".age-recipients fehlt. Erst auschecken: git checkout HEAD -- .age-recipients .gitattributes tools setup.sh"
    if ! has_recipient "$pub"; then
      echo "HINWEIS: Dein öffentlicher Schlüssel ist (noch) kein Empfänger in diesem Repo." >&2
      echo "  Die Dateien bleiben gesperrt. Schicke deinen öffentlichen Schlüssel an den Owner:" >&2
      echo "  $pub" >&2
    fi
    configure "$id"
    info "Klon eingerichtet. Jetzt die Dateien entschlüsseln mit: bash setup.sh unlock"
    ;;
  unlock)
    need_age
    id="$(git config --local agepq.identity || true)"
    [ -n "$id" ] || die "Noch nicht eingerichtet. Erst: bash setup.sh join <Schluesseldatei>"
    MAGIC="age-encryption.org/v1"
    ok=0; locked=0
    while IFS= read -r f; do
      attr="$(git check-attr filter -- "$f" | sed 's/.*: filter: //')"
      [ "$attr" = "agepq" ] || continue
      if [ ! -e "$f" ] || head -c 21 "$f" | grep -aqxF "$MAGIC"; then
        rm -f -- "$f"
        git checkout -- "$f"
      fi
      if head -c 21 "$f" | grep -aqxF "$MAGIC"; then locked=$((locked+1)); else ok=$((ok+1)); fi
    done < <(git -c core.quotepath=off ls-files)
    info "Entschlüsselt: $ok Datei(en). Weiterhin gesperrt: $locked."
    if [ "$locked" -gt 0 ]; then
      info "Gesperrt heißt: Dein öffentlicher Schlüssel ist kein Empfänger (bash setup.sh status) oder der Schlüssel passt nicht."
    fi
    ;;
  add-recipient)
    need_age
    pub="${2:-}"
    case "$pub" in age1pq1*) ;; *) die "Aufruf: bash setup.sh add-recipient age1pq1... (öffentlicher PQ-Schlüssel)";; esac
    has_recipient "$pub" && die "Dieser Schlüssel ist schon Empfänger."
    echo "$pub" >> .age-recipients
    rm -rf "$(git rev-parse --absolute-git-dir)/agepq-cache"
    git add .age-recipients
    git add --renormalize .
    info "Empfänger hinzugefügt, alle Dateien neu verschlüsselt. Jetzt:"
    info "  git commit -m \"chore: Empfänger hinzugefügt\" && git push"
    ;;
  status)
    echo "age:        $(age --version 2>/dev/null || echo 'NICHT GEFUNDEN')"
    id="$(git config --local agepq.identity || true)"
    echo "Schlüssel:  ${id:-nicht gesetzt}"
    if [ -n "$id" ] && [ -f "$id" ]; then
      pub="$(public_key_of "$id")"
      case "$pub" in age1pq1*) echo "            post-quantum: ja";; "") echo "            kein age-Schlüssel";; *) echo "            post-quantum: NEIN (klassisch)";; esac
      if has_recipient "$pub"; then echo "            Empfänger in diesem Repo: ja"; else echo "            Empfänger in diesem Repo: NEIN"; fi
    fi
    echo "Empfänger:  $( [ -f .age-recipients ] && grep -c . .age-recipients || echo 0 ) in .age-recipients"
    echo "Filter:     $(git config --local filter.agepq.clean >/dev/null 2>&1 && echo eingerichtet || echo 'NICHT eingerichtet')"
    echo "Hook:       $( [ -x .git/hooks/pre-commit ] && echo installiert || echo 'NICHT installiert')"
    bash tools/verify-encrypted.sh head || true
    ;;
  *)
    sed -n '2,10p' "$0"
    ;;
esac
