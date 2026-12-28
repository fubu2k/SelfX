# SelfX Service

[English](README.md) | **Deutsch**

[![CI](https://github.com/fubu2k/SelfX/actions/workflows/service-ci.yml/badge.svg)](https://github.com/fubu2k/SelfX/actions/workflows/service-ci.yml) [![Release](https://img.shields.io/github/v/release/fubu2k/SelfX)](https://github.com/fubu2k/SelfX/releases) [![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE.md)

SelfX Service hilft Menschen, häufige Probleme an ihrem Windows-PC selbst zu lösen: Teams, Office, OneDrive,
Outlook, Windows Update, Netzwerk und mehr. Sie öffnen ein Fenster, wählen, was nicht geht, und bestätigen. Den
Rest erledigt SelfX und sagt in einfachen Worten, was passiert ist.

SelfX läuft on-premises auf jedem Windows-11-Gerät, mit Intune-Anbindung für Verteilung und Verwaltung. Ein
eigenes Cloud-Backend braucht es nicht.

![Seite Fehlerbehebung mit Status-Kopf und häufigen Problemen, helles Design, Akzent Pink](docs/images/selfx-home-light-pink-de.png)

## Für wen

- **Menschen bei der Arbeit**, deren PC wieder laufen soll, ohne IT-Wissen und ohne auf den Support zu warten.
- **IT-Teams**, die weniger einfache Tickets wollen und bessere Tickets, wenn ein Problem bleibt. SelfX kommt als
  ein Intune-Paket, das du mit einem geführten Assistenten einrichtest.

## So sieht es aus

SelfX gibt es in einem hellen und einem dunklen Design. Du wechselst in den Einstellungen, und dort wählst du auch
die Akzentfarbe, Pink oder Blau. Das Bild oben zeigt das helle Design mit Pink. Hier ist das dunkle Design mit Blau:

![Seite Fehlerbehebung im dunklen Design mit der Akzentfarbe Blau](docs/images/selfx-home-dark-blue-de.png)

| Erst bestätigen | Hat geklappt | Hat nicht geklappt |
|---|---|---|
| ![Bestätigung einer Aktion mit: Das passiert, Das bleibt unverändert, Das kann verloren gehen, So lange dauert es](docs/images/selfx-confirm-inline-de.png) | ![Ergebnis einer Lösung: Das hat geklappt, mit den Schritten Bestätigt, Läuft und Ergebnis](docs/images/selfx-result-success-de.png) | ![Ergebnis einer Lösung: Das hat nicht geklappt, mit Fehlercode und den Schaltflächen Ticket erstellen und Noch einmal versuchen](docs/images/selfx-result-failed-de.png) |

Das Fenster sehen die Nutzer. Der Paket-Assistent ist für das IT-Team: Er baut das Intune-Paket, und jede seiner
Seiten erklärt die Felder, nach denen sie fragt.

| Gerätestatus | Paket-Assistent mit Erklärungen |
|---|---|
| ![Seite Gerätestatus mit Problemen und Warnungen, dunkles Design, Akzent Pink](docs/images/selfx-device-status-de.png) | ![Paket-Assistent, Seite Support mit aufgeklappter Erklärung zu einem Feld](docs/images/selfx-wizard-support-help-de.png) |

Weitere Bilder stehen im [Benutzerhandbuch](docs/de/User-Manual.md) und in der Anleitung zum
[Paket-Assistenten](docs/de/Assistent.md).

## Was SelfX kann

**Für Nutzer**

- **Geführte Hilfe:** mehr als 40 Lösungen für über 70 häufige Probleme, in einfacher Sprache, mit Suche. Bevor etwas läuft, sagt SelfX, was passiert,
  was bleibt und was verloren gehen kann. Ohne *Ja* läuft nichts.
- **Gerätestatus:** Prüfungen im Hintergrund (Updates, Speicherplatz, Defender, BitLocker, Firmen-Apps und mehr),
  mit der Schaltfläche **Beheben**, wo es eine Reparatur gibt.
- **Systeminformationen:** alles, was der Support fragt, an einer Stelle, zum Kopieren oder Exportieren.
- **Hilfe, wenn es nicht geklappt hat:** Geräteprotokolle senden, ein Ticket per E-Mail eröffnen, Copilot Chat fragen
  oder, wenn die Firma einen eingerichtet hat, ihren Support-Agenten in Microsoft 365 Copilot öffnen. Der Nutzer sieht
  jede E-Mail und sendet sie selbst; SelfX schickt nichts von allein.
- **Statussymbol** neben der Uhr, 24 Sprachen, helles und dunkles Design, Bedienung mit Tastatur und Sprachausgabe.

**Für die IT**

- **Ein Paket für Intune**, gebaut mit dem Paket-Assistenten. Jedes Feld hat eine Erklärung, du brauchst zum
  Ausfüllen keine weitere Doku.
- **Lokaler Dienst** für Reparaturen, die Administratorrechte brauchen. Nutzer brauchen nie ein Administratorkonto.
- **Dein Erscheinungsbild:** Name, Logo, Farben, Support-Kontakte, Firmen-Wiki.
- **Gruppenrichtlinie oder Intune:** Einstellungen ändern oder Aktionen sperren, mit der administrativen Vorlage
  `SelfX.admx`, ohne neues Paket.
- **Tickets ans richtige Team:** Zuordnung nach OU oder Autopilot-Group-Tag, wahlweise mit Intune-Gerätekategorie.
- **Gerätestatus in Intune:** Skript für Intune-Remediations, Inventardatei für Log Analytics und das
  Windows-Ereignisprotokoll *SelfX*.
- **Eigene Aktionen und Prüfungen** in XML-Dateien.
- **Remote Help oder Quick Assist** direkt aus dem Hilfe-Fenster.

## Barrierefreiheit

SelfX Service ist so gebaut, dass du es mit der Tastatur und einem Bildschirmleser bedienen kannst. Ziel ist
WCAG 2.1 und 2.2, Stufe AA. Unten steht, was bisher auf einem Gerät geprüft ist. Alles andere steht als noch nicht geprüft da.

- **Kontrastmodus:** Das Fenster folgt der Windows-Kontrasteinstellung und ändert sich, während es offen ist. Der
  Paket-Assistent folgt ihr beim Start.
- **Textgröße:** Die Windows-Textgröße funktioniert bis 200 %. Das Layout wurde bei 200 % geprüft. Eine Änderung im laufenden
  Betrieb wurde bis 150 % geprüft.
- **Skalierung:** SelfX folgt der Skalierung jedes Monitors (PerMonitorV2). Eine Änderung im laufenden Betrieb wurde bei 150 % geprüft.
- **Tastatur:** Mit Tab gehst du im Paket-Assistenten der Reihe nach weiter. In der Suche setzt Strg+F den Fokus, Esc leert sie.
  Bei einer Bestätigung tut Enter nichts, Esc bricht ab. Der Fokus springt zurück zu dem Knopf, von dem du kamst. F1 öffnet im Paket-Assistenten die Hilfe.
- **Bildschirmleser:** Listen, der Gerätestatus, das Hilfe-Fenster und das Statussymbol haben Namen. Geprüft mit Narrator.
- **Status nicht nur über Farbe:** Das Statussymbol zeigt seinen Zustand mit Farbe und Form.
- **Transparenz aus:** Die Windows-Einstellung für Transparenz wird beachtet.
- **Animationen aus:** Ist diese Windows-Einstellung aus, zeigt der Status ein ruhendes Symbol statt eines drehenden.

**Noch nicht auf einem Gerät geprüft:** das Verschieben des Fensters zwischen Monitoren mit unterschiedlicher Skalierung
und Narrator bei den aufklappbaren Bereichen des Paket-Assistenten.

## Schnellstart

1. **Laden und prüfen.** Öffne das [neueste Release](https://github.com/fubu2k/SelfX/releases/latest) und lade
   alle Dateien in einen Ordner. Führe in PowerShell in diesem Ordner aus. Jede Zeile muss mit `OK` beginnen:

   ```powershell
   Get-Content -LiteralPath .\SHA256SUMS.txt | ForEach-Object {
       if ($_ -match '^([0-9a-f]{64})  (\S+)$') {
           $hash = (Get-FileHash -LiteralPath $Matches[2] -Algorithm SHA256).Hash.ToLowerInvariant()
           '{0}  {1}' -f $(if ($hash -eq $Matches[1]) { 'OK    ' } else { 'FAILED' }), $Matches[2]
       }
   }
   ```

   Steht bei einer Datei `FAILED`, verwende sie nicht.

2. **Paket bauen.** Entpacke `SelfX-Service-<Version>-payload.zip` und doppelklicke
   `tools\Start-SelfXPackageWizard.cmd`. Der Assistent fragt nach Logo, Support-Kontakt und Ticket-Adresse und
   schreibt dein `.intunewin`, das Erkennungsskript und eine kurze Intune-Anleitung. Er braucht das Win32 Content
   Prep Tool von Microsoft (`IntuneWinAppUtil.exe`). Für einen ersten Test kannst du auch
   `SelfX-Service-<Version>.intunewin` aus dem Release nehmen; es enthält die Beispielfirma *Contoso*.

3. **Mit Intune verteilen.** Verteile die .NET 10 Runtime (x64, 10.0.16 oder ein neuerer 10.0-Patch;
   [Installation, 3.3](docs/de/Installation.md#33-net-10-runtime-als-eigene-win32-app)) und PowerShell 7 (aktuelle Version, MSI von Microsoft;
   Mindestversion in [Installation, 3.2](docs/de/Installation.md#32-powershell-7-als-eigene-win32-app)) als eigene Win32-Apps und lade dann das SelfX-Paket mit seinem
   Erkennungsskript hoch. Die Geräte brauchen Windows 11 25H2 (Build 26200) oder neuer.

Schritt für Schritt: [Installation](docs/de/Installation.md) und [Paket-Assistent](docs/de/Assistent.md).

## Sicherheit

SelfX Service kann Skripte mit SYSTEM-Rechten starten. Deshalb ist es mit Sorgfalt gebaut:

- **Nur freigegebene Aktionen.** Der Dienst startet nur Skripte, die im installierten Katalog als Systemaktion
  stehen. Nutzer können nie einen Pfad, Code oder Argumente übergeben.
- **Geschützte Verbindung.** Das Fenster spricht über eine lokale Pipe mit dem Dienst, mit Grenzen je Nutzer und
  einer kurzen Frist je Anfrage. Das Fenster prüft, dass es mit dem echten Dienst spricht.
- **Mehrere Nutzer auf einem Gerät.** Jeder sieht im Gerätebericht nur seine eigenen Daten. Aktionen, die eine
  andere angemeldete Person stören würden, sind für normale Nutzer gesperrt.
- **Geprüfte Programme.** Dienst und Starter werden einmal gebaut und bei der Installation per Hash geprüft; auf dem
  Gerät wird nichts kompiliert. AppLocker-Hash-Regeln und App Control for Business (WDAC) werden unterstützt.
- **Getestet.** Jeder Pull Request baut die Programme und führt die Tests und eine Skriptanalyse mit
  Sicherheitsregeln aus.
- **Funde behoben.** Die Versionen 3.1.2 und 3.1.4 bis 3.1.6 beheben Sicherheitsfunde, die mit Claude Security gefunden und behoben wurden. Das
  [Änderungsprotokoll](CHANGELOG.md) beschreibt die Änderungen.

Mehr dazu: [Sicherheitsmodell](SelfX%20Service/README.md#sicherheitsmodell) und [Architektur](docs/de/Architecture.md).
Sicherheitslücken meldest du vertraulich, wie in der [Sicherheitsrichtlinie](SECURITY.md) beschrieben.

## Terminalserver (Vorschau)

SelfX läuft auch auf Terminalservern mit Windows Server 2022 und 2025. Dort bietet es nur Aktionen an, die die
eigene Sitzung betreffen, und es wird ohne Intune installiert. Statt der Geräteprotokolle sendet ein Nutzer die
Protokolle der eigenen Sitzung: ein gefiltertes Paket mit den eigenen SelfX-Protokollen und den Angaben zur Sitzung, ohne
Daten anderer Nutzer. Dieser Modus gilt als Vorschau, bis er auf einem
Server getestet ist; siehe [Installation](docs/de/Installation.md#windows-server-terminalserver).

## Dokumentation

| Ich will … | Lies |
|---|---|
| SelfX mit Intune installieren | [Installation](docs/de/Installation.md) |
| mein Paket mit dem Assistenten bauen | [Paket-Assistent](docs/de/Assistent.md) |
| Einstellungen, Aktionen, Erscheinungsbild oder Ticket-Zuordnung ändern | [Konfiguration](docs/de/Configuration.md) |
| Einstellungen per Gruppenrichtlinie oder Intune setzen, ohne neues Paket | [Richtlinien](docs/de/Policies.md) |
| den Gerätestatus in Intune oder Log Analytics sehen | [Überwachung](docs/de/Monitoring.md) |
| das Paket mit unserem Zertifikat signieren | [Codesignatur-Zertifikat](docs/de/Zertifikat.md) |
| Dateien, Vertrauen und Dienst verstehen | [Architektur](docs/de/Architecture.md) |
| SelfX den Nutzern erklären | [Benutzerhandbuch](docs/de/User-Manual.md) |
| sehen, was sich geändert hat | [Änderungsprotokoll](CHANGELOG.md) |
| mitarbeiten | [Mitarbeiten](CONTRIBUTING.md) |
| eine Sicherheitslücke melden | [Sicherheitsrichtlinie](SECURITY.md) |

Das Repository enthält das Paket (`SelfX Service`), die Werkzeuge zum Bauen und Paketieren (`tools`) und die
Dokumentation (`docs`, Deutsch in `docs/de`).

## Herkunft und Dank

SelfX wurde von **Damien Van Robaeys** ([Syst & Deploy](https://www.systanddeploy.com)) als Werkzeug entwickelt,
mit dem Nutzer häufige IT-Probleme selbst lösen. **Wolfgang Baeck** ([wbaeck/SelfX](https://github.com/wbaeck/SelfX))
hat darauf SelfX Service aufgebaut: den lokalen Windows-Dienst, den zusammengeführten Aktionskatalog, die
Gesundheitsprüfungen, das Statussymbol, die Sprachen und das Intune-Paket. SelfX Service in diesem Repository baut
auf seiner Arbeit auf.

- Ursprüngliches Repository: [damienvanrobaeys/SelfX](https://github.com/damienvanrobaeys/SelfX)
- Vorstellung des Werkzeugs: [Blogbeitrag auf Syst & Deploy (August 2022)](https://www.systanddeploy.com/2022/08/selfx-tool-allowing-users-to-solve.html)

Vielen Dank an Damien für die Idee, die ursprüngliche WPF-Oberfläche, den XML-Aktionskatalog und die Skripte zur
Fehlerbehebung. Vielen Dank an Wolfgang Baeck für SelfX Service, seinen klaren Aufbau, seine Dokumentation und
seine Tests. Die Lizenz des ursprünglichen Projekts steht in der [Lizenz](LICENSE.md); Autoren und Quellen stehen im
[Hinweis zu Autoren und Quellen](NOTICE.md).

Die Seite Systeminformationen beruht auf der Idee und den Datenpunkten des
[System Information Tool](https://github.com/JayRHa/windows-system-information) von Jannik Reinhard (MIT-Lizenz,
Copyright (c) 2026 Jannik Reinhard). SelfX setzt die Erfassung in `SelfX Service\Sources\SystemInfo.ps1` neu um.

Das Intune-Paket wird mit dem
[Win32 Content Prep Tool](https://github.com/microsoft/Microsoft-Win32-Content-Prep-Tool) von Microsoft gebaut. Die
Programmdatei ist nicht im Repository; das Build-Skript prüft vor der Nutzung ihre Authenticode-Signatur von
Microsoft.

## Lizenz

MIT, siehe [LICENSE.md](LICENSE.md). Das gilt für den Code dieses Repositorys.

Die Programme `SelfXService.exe` und `SelfX.exe` enthalten den nativen Starter von .NET von Microsoft. Microsoft zählt ihn
zur .NET-Laufzeit und lizenziert ihn in einem Programm für Windows unter der Microsoft .NET
Library License: der Text steht in [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt). Diese Teile bleiben unter den
Bedingungen von Microsoft. Das Paket installiert den Text nach `App\Licenses`. Alle Teile anderer Hersteller und
ihre Lizenzen stehen im [Hinweis zu Autoren und Quellen](NOTICE.md). Die .NET 10 Runtime selbst gehört nicht zu SelfX: Sie wird getrennt
installiert, und für sie gelten die Bedingungen von Microsoft.

Wer SelfX Service herunterlädt, installiert, nutzt oder weitergibt, erkennt die MIT-Lizenz an und für die dort
genannten Teile die Microsoft .NET Library License und die übrigen Lizenzen in `THIRD-PARTY-NOTICES.txt`. Lies sie
vorher.
