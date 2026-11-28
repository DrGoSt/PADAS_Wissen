# Skripte

Alle Skripte laufen **lokal** mit Python 3 (Standardbibliothek). Nur `summarize.py` ruft eine KI auf und
**verbraucht Tokens**. Alles andere kostet nichts.

| Skript | Zweck | Tokens |
|---|---|---|
| `build_graph.py` | Wissensgraph aus Links und Front-Matter erzeugen (`ausgabe/graph.json`, `ausgabe/graph.md`, `ausgabe/report.md`) | nein |
| `check.py` | Qualitätsprüfung: kaputte Links, fehlende Übersichten, Secrets, Front-Matter, veraltete Seiten | nein |
| `summarize.py` | Zusammenfassungen pro Seite, pro Ordner (`_overview.md`) und für das Gesamtprojekt (`STAND.md`) | **ja** |

## Typischer Ablauf

```bash
python werkzeuge/wissensgraph/build_graph.py        # Graph aktualisieren (kostenlos)
python werkzeuge/wissensgraph/check.py              # Qualität prüfen (kostenlos)
python werkzeuge/wissensgraph/summarize.py --dry-run   # zeigt, was neu zusammengefasst würde und wie viele Tokens ca. nötig sind
python werkzeuge/wissensgraph/summarize.py --backend claude-cli   # Zusammenfassungen erzeugen
```

## Token sparen

- **Inkrementell:** Es werden nur geänderte Seiten neu zusammengefasst. Der Stand steckt in `werkzeuge/wissensgraph/ausgabe/summaries.json`
  und wird mit eingecheckt, sodass alle im Team davon profitieren.
- **Map-Reduce:** Ordner- und Gesamtübersicht nutzen die kurzen Seiten-Zusammenfassungen, nicht die Volltexte.
- **`--dry-run`** vor dem ersten echten Lauf, besonders beim Backend `api`.
- **Günstiges Modell:** Standard ist in `werkzeuge/wissensgraph/config.json` festgelegt. Mit `--model` überschreibbar.
- `logs/` wird standardmäßig ausgelassen (Einstellung `summarize_exclude_dirs` in `config.json`).

## Backends

| Backend | Voraussetzung | Abrechnung |
|---|---|---|
| `api` | `pip install anthropic`, Umgebungsvariable `ANTHROPIC_API_KEY` | pro Token (API-Konto) |
| `claude-cli` | Claude Code installiert und angemeldet (Pro oder höher) | Kontingent des Abos |
| `mock` | keine | keine (nur Testtexte) |

Wer nur den kostenlosen Web-Client nutzt, kann `summarize.py` nicht selbst ausführen. Das übernimmt jemand mit
Claude Code oder API-Key. Die Ergebnisse kommen per Pull Request ins Repo.

## Datenschutz

Seiteninhalte werden zur Zusammenfassung an den gewählten Dienst übertragen. Seiten mit `vertraulich: true`
im Front-Matter werden nie gesendet. Das Skript arbeitet nur im Knowledge-Repo, nie im verschlüsselten Code-Repo.

## Struktur-Regeln, die die Skripte voraussetzen

- Jeder Ordner hat eine `_overview.md`, im Root liegt `STAND.md`. Der Bereich zwischen
  `<!-- AUTO:BEGIN -->` und `<!-- AUTO:END -->` wird vom Skript überschrieben. Alles außerhalb ist Handarbeit.
- Verknüpfungen entstehen durch normale Markdown-Links, `[[Wiki-Links]]` und Front-Matter-Felder
  (`verweise: [...]`, `siehe_auch`, `abhaengig_von`, `projekt`).
- Dateien, die mit `_template` beginnen, werden ignoriert.
