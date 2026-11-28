# PADAS Wissens-Repo

Privates Repo für das PADAS-Wissen. Der Inhalt ist mit **age (post-quantum)** verschlüsselt und auf GitHub nur als
verschlüsselte Datei sichtbar. Dateinamen, Ordnerstruktur und Commit-Nachrichten sind sichtbar.

## Erste Einrichtung auf einem Rechner (Git Bash, im Repo-Ordner)

```bash
git clone <URL> PADAS_Wissen
cd PADAS_Wissen
bash setup.sh join "/pfad/zur/age-schluesseldatei.txt"
bash setup.sh unlock
```

Ohne Schlüssel (oder wenn der Schlüssel kein Empfänger ist) bleiben die Dateien gesperrt. Das ist kein Fehler.
Danach: `STAND.md` lesen.

## Regeln
- Nie im Browser (GitHub-Weboberfläche) oder per Connector in dieses Repo schreiben. Das umgeht die Verschlüsselung.
- Den privaten Schlüssel nie ins Repo, nie in einen Chat. Backup im Passwortmanager.
- Vor jedem Push: `bash tools/verify-encrypted.sh head` muss `OK` melden.
