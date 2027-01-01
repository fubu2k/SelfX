# Mitarbeiten

[English](CONTRIBUTING.en.md) | **Deutsch**

Danke, dass du bei SelfX Service mithilfst. SelfX startet Skripte mit SYSTEM-Rechten. Deshalb wird jede Änderung
zuerst aus Sicht der Sicherheit betrachtet.

Die ausführlichen Regeln, auch für KI-Werkzeuge, stehen in [AGENTS.md](AGENTS.md) (englisch).

## Bevor du anfängst

- Du hast eine Schwachstelle gefunden? Öffne kein Issue. Folge der [Sicherheitsrichtlinie](SECURITY.md).
- Öffne vor einer größeren Änderung ein Issue und beschreibe, was du ändern willst und warum.
- Einen Fehler meldest du mit dem Issue-Formular *Bug report* (auf Englisch). SelfX erstellt nie selbst ein Issue und öffnet keine
  GitHub-Adresse. Ein Nutzer sendet den Bericht aus SelfX (Datei `SelfX-Problembericht.md`) per E-Mail oder Ticket an den internen
  Support; der Support oder ein Administrator übernimmt die Felder in das Formular. Der Datenschutzfilter von SelfX ist nicht
  vollständig: Lies den Text vor dem Einfügen und entferne alles, was nicht in ein öffentliches Issue gehört.

## Branch und Pull Request

1. Lege vom aktuellen `main` einen Branch mit klarem Namen an, zum Beispiel `fix/log-path-permissions`,
   `feature/new-action`, `security/harden-pipe` oder `docs/installation`.
2. Halte die Änderung klein und bei einem Thema.
3. Öffne einen Pull Request nach `main`. Beschreibe: Zweck, betroffener Teil (Paket, Werkzeuge, Doku), technische
   Änderung, Wirkung auf die Sicherheit, Rechtekontext (Nutzer, Administrator, SYSTEM), Tests, Risiken und den
   Rückweg.

## Regeln für den Code

- Nutzer dürfen dem Dienst nie einen Pfad, Code oder Argumente übergeben. Systemaktionen sind nur die, die im
  installierten Katalog stehen.
- Keine Geheimnisse, echten Firmendaten, Hostnamen oder personenbezogenen Daten in Code, Tests, Bildern oder
  Texten. Nimm die Beispielfirma *Contoso* und `example.com` / `example.org`.
- Nimm SIDs, keine Konto- oder Gruppennamen (die Namen sind auf lokalisiertem Windows anders).
- Skripte, die `Install.ps1`, `Uninstall.ps1` und `Detection.ps1` nutzen, müssen auch in Windows PowerShell 5.1
  laufen.
- Ein geändertes Skript bekommt eine neue Version und eine Verlaufszeile im Kopf.

## Tests

- Führe die Tests des Pakets (`SelfX Service\Test-*.ps1`) und der Werkzeuge (`tools\Test-*.ps1`) in PowerShell 7
  aus. Sie ersetzen jeden Befehl, der das Gerät ändert, durch eine Attrappe.
- Führe PSScriptAnalyzer mit `.github\PSScriptAnalyzerSettings.psd1` aus; er darf nichts melden.
- Schreibe für neue Logik einen Test und für jede neue Prüfung einen Negativtest.
- Sag im Pull Request, was du **nicht** auf einem echten Gerät ausprobiert hast.

## Dokumentation

Alle Texte gibt es auf Englisch und Deutsch; Englisch ist führend. Ändere beide Dateien eines Paares im selben Pull
Request. Schreib kurze, einfache Sätze. Die deutsche Doku spricht die Leser mit „du“ an.
