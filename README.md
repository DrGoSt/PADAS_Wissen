# PADAS Wissens-Repo

Zentrales, **privates** Wissens-Repo für Menschen und KI (Claude Code, Desktop, Web).
Der Inhalt ist mit **age (post-quantum, hybrid ML-KEM-768 + X25519)** verschlüsselt. Auf GitHub liegen die
Dateien nur verschlüsselt. Dateinamen, Ordnerstruktur und Commit-Nachrichten sind sichtbar.

- Gesamtbeschreibung: `OVERVIEW.md` (verschlüsselt, nach `unlock` lesbar)
- Einrichtung der Verschlüsselung: siehe unten und `howto/age-verschluesselung.md`

## Erste Einrichtung auf einem Rechner (Git Bash, im Repo-Ordner)

```bash
git clone <URL> PADAS_Wissen
cd PADAS_Wissen
bash setup.sh join "/pfad/zur/age-schluesseldatei.txt"
bash setup.sh unlock
```

Ohne Schlüssel (oder wenn dein Schlüssel kein Empfänger ist) bleiben die Dateien gesperrt. Das ist kein Fehler.

## Regeln
- **Nie** im Browser (GitHub-Weboberfläche) oder per Connector in dieses Repo schreiben. Das umgeht die Verschlüsselung.
- Den privaten Schlüssel nie ins Repo, nie in einen Chat. Backup im Passwortmanager. Ohne Schlüssel sind die Daten verloren.
- Vor jedem Push: `bash tools/verify-encrypted.sh head` muss `OK` melden.
- Wer entfernt wird, kann alte Stände weiterhin lesen. Echter Entzug heißt neues Repo mit frischer Historie.
