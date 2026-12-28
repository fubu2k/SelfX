# SelfX Service

[English](README.en.md) | **Deutsch**

Dieser Ordner ist das Paket von SelfX Service. Es wird maschinenweit installiert und läuft on-premises: Katalog,
Skripte und Dienst liegen auf dem Gerät, ohne Downloads, ohne Fernkonfiguration und ohne zentralen Server. Manche
Aktionen brauchen trotzdem das Netz, damit sie wirken, zum Beispiel die Intune-Synchronisierung. Was SelfX für
Nutzer und Administratoren leistet, steht in der [README](../README.de.md) des Repositorys und in der
[Dokumentation](../docs/de/Configuration.md).

## Aufbau des Pakets

| Pfad | Inhalt |
|---|---|
| `Install.ps1` | Maschinenweiter Installer. Starte ihn als Administrator. |
| `Uninstall.ps1` | Schließt offene SelfX-Fenster und Statussymbole und entfernt dann Dienst, Dateien, Verknüpfungen und den Eintrag unter Apps & Features. |
| `Detection.ps1` | Erkennungsskript für Intune oder Configuration Manager. `$ExpectedVersion` muss zu `Version.txt` passen; sonst bricht das Paketieren ab. |
| `Version.txt` | Die Version des Pakets, eine Zeile. |
| `Sources\` | Fenster (`Self_X.ps1`, reines WPF ohne zusätzliche Assemblies), Dienst-Client (`SelfXServiceClient.ps1`), Branding und Designs (`Branding.ps1`), Sprachen (`Localization.ps1`, `Languages\`), Katalog, Konfiguration und `Scripts_to_run`. |
| `Sources\Issues_List.xml` | Der Aktionskatalog. Jede Aktion hat einen `Context`: `User` läuft in der Sitzung des angemeldeten Nutzers, `System` läuft über den Dienst mit SYSTEM-Rechten (mit Schild markiert), `Link` öffnet nur eine Adresse, `Settings` öffnet nur eine Seite der Windows-Einstellungen ([Konfiguration](../docs/de/Configuration.md#settings-pages)). |
| `Sources\SelfXLog.ps1` | Gemeinsame Protokollierung aller Skripte nach `%ProgramData%\SelfXService\Logs` und die nutzerseitige Bereinigung der Protokolle. |
| `Sources\Scripts_to_run\SelfX_Device_Restart.ps1`, `SelfX_Apps_RetryInstall.ps1` | Reparaturen der Seite Gerätestatus: Neustart nach Bestätigung, fehlgeschlagene App-Installationen erneut versuchen. Die Zeile Updates öffnet nur „Nach Updates suchen“ in den Einstellungen als angemeldeter Nutzer (`Settings="windowsupdate-action"` in `Health_Config.xml`, kein Skript). |
| `Sources\Scripts_to_run\SelfX_Account_RepairSignIn.ps1` | Aktion *Teams, Outlook oder OneDrive fragen ständig nach der Anmeldung* (Nutzerkontext): prüft das Anmeldetoken von Windows, bittet um Sperren und Entsperren oder registriert das Anmeldepaket neu. Siehe [Configuration](../docs/de/Configuration.md#anmeldung-reparieren). |
| `Sources\Scripts_to_run\SelfX_Keyboard_ResetLayout.ps1` | Aktion *Die Tastatur schreibt falsche Zeichen* (Nutzerkontext): stellt die Tastatur des Nutzers wieder auf das Layout der Windows-Anzeigesprache. Siehe [Configuration](../docs/de/Configuration.md#tastaturlayout). |
| `Sources\Scripts_to_run\SelfX_Printer_ClearQueue.ps1` | Aktion *Der Drucker druckt nicht oder ein Druckauftrag hängt*: stoppt den Druckdienst, löscht die wartenden Druckaufträge des Geräts und startet den Dienst wieder. Siehe [Configuration](../docs/de/Configuration.md#druckerwarteschlange). |
| `Sources\SelfX_Tray.ps1` | Statussymbol im Infobereich (startet bei der Anmeldung über den HKLM-Run-Eintrag `SelfXTray` und direkt nach der Installation für angemeldete Nutzer). |
| `Sources\Scripts_to_run\Collect-DeviceLogs.ps1`, `Sources\Scripts_to_run\SelfX_Device_CollectLogs.ps1`, `Sources\SupportReport.ps1` | Geräteprotokolle: Sammler (nur lesend), System-Hülle und der E-Mail-Helfer des Fensters. |
| `Sources\HealthStatus.ps1`, `Sources\Health_Config.xml` | Sammler auf Dienstseite und die Gesundheitseinstellungen des Administrators. Eigene Skripte gehören nach `Sources\HealthChecks`. |
| `Service\SelfXService\` | Quelltext des Windows-Dienstes: eine Klasse in mehreren Dateien (`SelfXService.cs` und `SelfXService.<Aufgabe>.cs`), dazu `SafeTree.cs`, `SelfXTrust.cs` und `Program.cs`. Alle `.cs`-Dateien des Ordners werden einmal mit `tools\Build-SelfXBinaries.ps1` zum .NET-10-Programm des Dienstes gebaut (siehe [Installation](../docs/de/Installation.md#schritt-2-paket-erstellen)). |
| `Service\SelfXLauncher.cs` | Quelltext von `SelfX.exe`, dem Starter ohne Konsolenfenster für die Verknüpfungen und den Autostart des Statussymbols. Wird wie der Dienst als .NET-10-Programm gebaut. |
| `Service\SelfXSessionStarter.cs` | Quelltext von `SelfXSessionStarter.dll` (netstandard2.0), die `Install.ps1` nutzt: startet das Statussymbol direkt nach der Installation in den Sitzungen der angemeldeten Nutzer, mit deren normalen Rechten. |
| `Service\Projects\` | .NET-10-Projektdateien (Dienst, Starter, Session-Starter) und die NuGet-Lock-Datei. Nur für den Build-Rechner; das Intune-Paket enthält sie nicht. |
| `Bin\` (Pflicht, nicht in Git) | Gebaute `SelfXService.exe`, `SelfX.exe`, `SelfXSessionStarter.dll` und das Manifest `SelfX.Binaries.json` aus `tools\Build-SelfXBinaries.ps1`. `Install.ps1` prüft die Dateien vor allem anderen und installiert sie; ohne `Bin` bricht die Installation ab. |
| `Test-*.ps1` | Tests des Pakets. Sie ersetzen jeden Befehl, der das Gerät ändert, durch eine Attrappe; siehe die Tabelle unten. |

Die wichtigsten Tests:

| Test | Was er prüft |
|---|---|
| `Test-Catalog.ps1` | Statische Sicherheitsprüfung des Aktionskatalogs, von `Health_Config.xml` und der Skripte, die als SYSTEM laufen (reine Dateinamen, ein Kontext je Skript, keine Pflichtparameter, Kontext im Kopf, Zeitgrenzen der Reparaturen). Es läuft nichts. |
| `Test-ServicePipe.ps1` | Kompiliert den Dienst im Speicher und startet nur seinen Pipe-Listener unter einem Test-Pipe-Namen: Lesefrist, langsame Sender, zu große Anfragen und das Verbindungslimit je Nutzer. Es wird nichts installiert, keine Aktion läuft. |
| `Test-SafeDelete.ps1` | Den Lösch-Helfer in `SelfXService.exe` (`/removetree:`, `/cleandata:`) in einem temporären Ordner: Junctions werden entfernt und nie verfolgt, schreibgeschützte Dateien, lange Pfade, Besitzerprüfung, falsche Argumente. Braucht `Bin\SelfXService.exe` (sonst übersprungen). |
| `Test-Uninstall.ps1` | Die Löschfunktion von `Uninstall.ps1` in einem temporären Ordner: Junctions werden entfernt und nie verfolgt. |
| `Test-InstallBinaries.ps1` | Die Prüfung der vorgebauten Programme in `Install.ps1` gegen ein gefälschtes Paket (fehlendes `Bin`, fehlende oder geänderte Dateien, geänderte Quellen, defektes oder altes Manifest). |
| `Test-InstallConfigOnly.ps1` | `Install.ps1 -ConfigOnly` mit einer nachgebauten Installation: Austausch von `Config`, Rückbau, abgebrochener Lauf, `MinCodeVersion`, Verknüpfungen, geänderte Liste, falscher Vertrauensmodus, Ordner in Benutzung. |
| `Test-Detection.ps1` | Die Prüfsummen der Dateilisten in der Erkennung: `Detection.ps1` und `tools\SelfXPackage.Common.ps1` berechnen denselben Wert; eine geänderte, fehlende oder beschädigte Liste wird gemeldet. |
| `Test-UserView.ps1`, `Test-CollectorOutput.ps1` | Den Nutzermodus von `Collect-DeviceLogs.ps1` (Daten anderer Nutzer werden entfernt) und das sichere Anlegen der Berichtsdatei. |
| `Test-DeviceLogs.ps1`, `Test-HealthStatus.ps1`, `Test-UI.ps1`, `Test-Scripts.ps1` | Geräteprotokolle, Gesundheitsprüfungen, Oberfläche und jedes Aktions- und Reparaturskript in einer Sandbox mit Attrappen. |
| `Test-ReportMail.ps1` | Ticket-Datei und Kopie der Geräteprotokolle ohne klassisches Outlook: Ordner des Nutzers in Downloads (Links, Netzwerkpfade, OneDrive, Eigentümer, Rückfall, Aufräumen nach 14 Tagen), Explorer mit markierter Datei, mailto um ganze Zeilen gekürzt mit Hinweis, Texte der 24 Sprachdateien. |
| `Test-LanguageFiles.ps1`, `Test-TextOverrides.ps1` | Die Sprachdateien gegen `en.xml` und den Katalog und die Textanpassungen `Texts\<Kultur>.xml`. |
| `Test-OfficeHelper.ps1`, `Test-SupportLinks.ps1` | Den Office-Helfer (Programmpfade, nur die eigene Sitzung) und die Links des Hilfe-Dialogs (nur https, mailto mit einer Adresse, Support-Agent). |

## So funktioniert es

```text
Nutzer ──► Self_X.ps1 (Nutzersitzung)
            │  User-Aktion ──► pwsh.exe -File Scripts_to_run\<Skript>.ps1   (Nutzerrechte)
            │  System-Aktion
            ▼
         Named Pipe \\.\pipe\SelfX.Service  (nur lokal)
            ▼
         SelfXService (LocalSystem) ──► prüft Katalog ──► pwsh.exe -File <Skript>.ps1 (SYSTEM)
```

Der Dienst nimmt `PING` für die Erreichbarkeit an, `HEALTH [<Id> [<Base64-Name>]]` für den festen lokalen
Status-Sammler (wahlweise eine geprüfte Einzelprüfung), `STATUS` für das zwischengespeicherte Ergebnis der
Hintergrundprüfungen (antwortet sofort, startet nichts), `RUN <Skript>.ps1` für Reparaturen und `APPRETRY <App-Id>`
für den erneuten Versuch einer Intune-App (nur eine GUID; der Dienst nimmt sie nur an, wenn seine eigene Auswertung
des lokalen IME-Caches die App als nicht installiert führt, und gibt sie dem festen `SelfX_Apps_RetryInstall.ps1` in
`SELFX_APP_ID` mit). Eine Reparatur wird nur angenommen, wenn:

- der Skriptname ein reiner Dateiname ohne Pfad ist,
- die installierte `Issues_List.xml` (`%ProgramFiles%\SelfXService\Config`) eine Aktion mit diesem Skript und
  `<Context>System</Context>` enthält,
- die Datei in `%ProgramFiles%\SelfXService\App\Scripts_to_run` liegt (Skript des Projekts) oder in
  `%ProgramFiles%\SelfXService\Config\Scripts_to_run` mit Eintrag und aktuellem SHA256 in `Config\SelfX.Config.json`
  (eigenes Skript der Firma).

Nutzer können keine Parameter, keinen Skriptinhalt und keine Pfade senden. Es läuft immer nur eine System-Aktion;
andere Anfragen bekommen die Antwort *busy*. Jede Aktion wird nach ihrem `TimeoutSeconds` beendet: Standard 900,
höchstens 7200. Der Dienst gibt dem Skript die SID des anfragenden Nutzers (aus dem Token des Pipe-Clients) in
`SELFX_CALLER_SID` mit, damit ein Skript Ergebnisse nur diesem Nutzer geben kann, zum Beispiel den Bericht mit den
Geräteprotokollen. Der Dienst gibt außerdem die Vorgangsnummer des Starts in `SELFX_RUN_ID` mit; `Write-SelfXLog` schreibt
sie in das Skriptlog. Andere `SELFX_*`-Variablen aus der Umgebung des Dienstes erreichen das Skript nicht.

## Sicherheitsmodell

- `%ProgramFiles%\SelfXService` (mit dem Code-Ordner `App` und dem Konfigurationsordner `Config`) dürfen nur SYSTEM und
  Administratoren schreiben; Nutzer haben Lese- und Ausführungsrechte. Die Skripte, die als SYSTEM laufen, können
  Nutzer daher nicht ändern.
- Die Pipe verweigert Netzwerkzugriff; nur lokale, angemeldete Nutzer können sich verbinden.
- Bevor eine Anfrage gesendet wird, prüft der Client, dass hinter der Pipe der laufende `SelfXService` steht
  (Prozess-ID des Pipe-Servers verglichen mit der Prozess-ID aus der Dienststeuerung). Ist der Dienst gestoppt, wird
  ein Nutzerprozess abgelehnt, der den Pipe-Namen angelegt hat. Lässt sich die Prüfung selbst nicht ausführen (zum
  Beispiel ist `SelfXNative.dll` nicht geladen), wird keine Anfrage gesendet, auch keine Abfrage des Status, und SelfX
  zeigt den Dienst als nicht verfügbar. Im Konsolenmodus des Dienstes zur Fehlersuche lehnt die Prüfung die Pipe ab.
- Der Dienst schreibt zwei Protokolle in `%ProgramData%\SelfXService\Logs`: `SelfXService.log` ist die Prüfspur (Zeilen des
  Dienstes, die Start- und Endzeile jeder Aktion als SYSTEM mit der SID des anfragenden Nutzers und einem kurzen Teil der
  Ausgabe); `SelfXService.Requests.log` enthält die Ablehnungen und Fehler von Anfragen, die Statusprüfungen und die ganze
  Skriptausgabe. Jedes Skript schreibt außerdem sein eigenes Protokoll. Nur SYSTEM und Administratoren können die
  Protokolle lesen; Nutzer lesen nur ihren eigenen Ordner unter `Logs\Users`.
- Nutzer können in ihren eigenen Ordner unter `Logs\Users` schreiben, deshalb liest SYSTEM ihn nie: Der Bericht mit
  den Geräteprotokollen enthält nur die Geräteprotokolle aus `%ProgramData%\SelfXService\Logs`. Das SelfX-Fenster fügt die
  eigenen Nutzerprotokolle mit den Rechten des Nutzers seiner Kopie des Berichts hinzu.
- Geräte mit mehreren Nutzern: Der Bericht mit den Geräteprotokollen enthält nur die eigenen Daten des anfragenden
  Nutzers. Nur ein Administrator mit erhöhten Rechten (Token vom Dienst gelesen, `SELFX_CALLER_ADMIN=1`) bekommt
  den vollständigen Bericht. Siehe [Konfiguration](../docs/de/Configuration.md#geräteprotokolle-für-den-support).
- Gesperrte Aktionen auf Geräten mit mehreren Nutzern: Bei Aktionen mit `OtherSessions=Block` (Neustart,
  Datenträgerprüfung, Neustart der Netzwerkadapter und des Intune-Dienstes, Zeitsynchronisierung, Druckerwarteschlange) bekommt ein normaler
  Nutzer statt der Aktion einen Hinweis, solange ein anderer Nutzer angemeldet ist (aktive oder getrennte Sitzung,
  zum Beispiel nach schnellem Benutzerwechsel). Administratoren mit erhöhten Rechten sind nicht eingeschränkt. Lassen
  sich die Sitzungen nicht lesen, wird die Aktion gesperrt.
- Grenzen der Pipe: Eine Verbindung muss ihre ganze Anfrage innerhalb einer Frist von 5 Sekunden senden (langsames
  Senden verlängert sie nicht) und die Antwort lesen, sonst schließt der Dienst sie. Die Pipe nutzt überlappende
  Ein-/Ausgabe, damit die Frist ein hängendes Lesen oder Schreiben sicher beendet. Höchstens 64 Verbindungen sind
  gleichzeitig offen, 8 je Nutzer; die Grenze je Nutzer gilt schon beim Annehmen der Verbindung, bevor etwas gelesen
  wird. Nach einer Prüfung muss derselbe Nutzer 3 Sekunden bis zur nächsten warten, nach einer Aktion 15 Sekunden,
  bis dieselbe Aktion wieder starten kann; der Dienst antwortet dann *busy*. Der Nutzer ist der Besitzer des
  Client-Prozesses, wie Windows ihn meldet; Verbindungen, deren Besitzer sich nicht lesen lässt, teilen sich eine
  Grenze von 8. `Test-ServicePipe.ps1` prüft diese Grenzen mit dem echten Code des Dienstes.
- Programme: `SelfXService.exe` und `SelfX.exe` sind .NET-10-Programme, die einmal auf einem Build-Rechner gebaut
  werden (Ordner `Bin`). Sie bringen keine .NET-Laufzeit mit: Sie nutzen die .NET 10 Runtime (x64, 10.0.16 oder ein neuerer 10.0-Patch) des
  Geräts, die Microsoft Update oder WSUS aktuell hält ([Installation](../docs/de/Installation.md#33-net-10-runtime-als-eigene-win32-app)). Die
  Installation prüft die Programme gegen das SHA256-Manifest, bevor sie etwas ändert; freigegeben
  werden sie mit AppLocker-Hash-Regeln. Auf dem Gerät wird nichts kompiliert. Siehe
  [Installation](../docs/de/Installation.md#schritt-2-paket-erstellen).
- Text aus Anfragen wird vor dem Protokollieren bereinigt (Steuerzeichen und Zeilentrenner werden zu `?`, langer
  Text wird gekürzt). Jede Zeile, die eine Anfrage auslösen kann (Ablehnungen, *busy*, Fehler von Anfragen und
  Verbindungen, Statusprüfungen, Dateien der Prüfung, die ein anderes Programm offen hält, R40), kommt in
  `SelfXService.Requests.log`, höchstens 20 Zeilen pro Minute. Ein Nutzer kann höchstens 20 Aktionen als SYSTEM je Stunde
  starten (dann *busy*, R39), und jedes Problem der Prüfungen vor einem Start kommt höchstens einmal je Grundcode und Stunde
  in die Prüfspur `SelfXService.log`; beide Grenzen gelten über einen Neustart hinweg
  (`%ProgramData%\SelfXService\Cache\AuditLimits.json`). So wächst die Prüfspur je Nutzer um höchstens etwa 480 KB am Tag,
  dazu höchstens etwa 170 KB am Tag an Prüfproblemen für alle Nutzer zusammen: Ein Nutzer kann keine Protokollzeilen
  fälschen und braucht mindestens etwa drei Wochen ununterbrochener Anfragen (etwa 12 Tage bei Ausgabe außerhalb von
  ASCII; etwa eine Woche, wenn er zusätzlich das Gerät ohne Pause neu startet), um einen älteren Eintrag aus der Prüfspur
  zu verdrängen.
- Jede System-Aktion kann jeder angemeldete Nutzer starten. Nimm nur Skripte in den Katalog auf, die für alle
  sicher sind.
- Den Status-Cache der Hintergrundprüfungen (`%ProgramData%\SelfXService\Cache`) können nur SYSTEM und Administratoren
  lesen; Nutzer und das Statussymbol bekommen das geprüfte Ergebnis über die Anfrage `STATUS` der Pipe.
- Berichte mit Geräteprotokollen liegen in `%ProgramData%\SelfXService\Reports\<Nutzer-SID>`. Nur SYSTEM, Administratoren
  und dieser Nutzer können sie lesen; sie werden beim nächsten Lauf ersetzt und nach 7 Tagen gelöscht. Der Bericht
  enthält Geräte-, Nutzer- und Tenant-Namen; gesendet wird er nur, wenn der Nutzer die E-Mail sendet. Das Fenster
  kopiert ihn mit den Rechten des Nutzers nach *Downloads\SelfX-Berichte* dieses Nutzers (geprüft: lokal, kein Link,
  nicht in OneDrive; eigene SelfX-Dateien dort löscht es nach 14 Tagen).

## Schnellstart

```powershell
# mit erhöhten Rechten, 64-Bit-Windows-PowerShell 5.1
Set-Location 'C:\Pfad\zu\SelfX Service'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1
```

Nimm den Paketordner aus dem Nutzlast-Archiv eines Release (er enthält `Bin`). Der Installer startet in Windows
PowerShell 5.1 und läuft in PowerShell 7 weiter, wenn ein geprüftes PowerShell 7 installiert ist.

Für Intune siehe [Installation](../docs/de/Installation.md#schritt-3-in-intune-einrichten), danach
[Konfiguration](../docs/de/Configuration.md#die-wichtigsten-einstellungen) und das
[Benutzerhandbuch](../docs/de/User-Manual.md#selfx-öffnen).
