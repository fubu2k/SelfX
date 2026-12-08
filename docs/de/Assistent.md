# Paketassistent (geführte Konfiguration)

[English](../Guided-Setup.md) | **Deutsch**

Der Assistent `tools\New-SelfXPackage.ps1` führt dich mit Fragen durch die Einstellungen von SelfX Service
und baut daraus das Intune-Paket. Zu jeder Frage zeigt er eine **Empfehlung**. Am Ende erklärt er in
Kurzform, was du in Intune tun musst. Er läuft auf dem Build-Rechner, in Windows PowerShell 5.1 und
PowerShell 7 und braucht keinen Netzwerkzugriff. Ein Kennwort fragt er nur ab, wenn du mit einer PFX-Datei signierst (siehe
[Signieren](#paket-signieren-vertrauensmodus-signatur)).

Nach der letzten Antwort baut der Assistent alles **in einem Lauf, ohne weitere Fragen**: Er prüft die Dateien, schreibt deine
Einstellungen und das Logo, signiert (optional), verpackt, schreibt das Erkennungsskript, die AppLocker- und App-Control-Dateien, die
Skripte für Intune und die Anleitung. Das Ergebnis ersetzt den Ausgabeordner erst, wenn jeder Schritt gelungen ist: Ein Fehler
hinterlässt keinen halb fertigen Ordner, und ein früheres Ergebnis bleibt unverändert. Derselbe Lauf steht anderen Programmen als
Funktion `Invoke-SelfXPackageBuild` zur Verfügung (`tools\Wizard\SelfXWizard.ps1`): Antworten, Nutzlast-Ordner, Ausgabeordner,
Werkzeugpfad, optionales Zertifikat und ein Rückruf für den Fortschritt.

## Das Fenster (empfohlen)

`tools\Start-SelfXPackageWizard.cmd` öffnet den Assistenten als Fenster im Stil von SelfX. Doppelklicke die Datei im entpackten
Nutzlast-Archiv (oder im Repository). Sie startet PowerShell 7 aus seinem Ordner unter `%ProgramFiles%`, wenn es dort installiert ist,
sonst Windows PowerShell 5.1, immer mit `-NoProfile -STA`. Du kannst das Fensterskript auch selbst starten
(`pwsh -NoProfile -STA -File .\tools\Wizard\SelfXWizardGui.ps1`). Administratorrechte sind nicht nötig.

**Dunkelmodus.** Im Dunkelmodus von Windows hat das Fenster auch eine dunkle Titelleiste, und es folgt einem Wechsel von Windows bei
offenem Fenster (hell oder dunkel, Kontrastmodus an oder aus) innerhalb von etwa zwei Sekunden. Die Titelleiste nutzt `SelfXNative.dll`,
die Bibliothek des SelfX-Fensters. Sie ist für .NET 10 gebaut und lädt deshalb nur in PowerShell 7 und nur, wenn die Programme gebaut
sind: im Repository nach `tools\Build-SelfXBinaries.ps1`, im Nutzlast-Archiv sind sie enthalten. Der Assistent prüft die Datei gegen die
Liste der Programme (`SelfX.Binaries.json` oder `SelfX.Code.json`), bevor er sie lädt. In Windows PowerShell 5.1, ohne gebaute
Programme oder nach einer fehlgeschlagenen Prüfung behält die Titelleiste die Farben von Windows; das Fenster arbeitet wie bisher, und
die Konsole der Startdatei nennt den Grund in einer Zeile. In Windows PowerShell 5.1 bleibt die Titelleiste im Dunkelmodus deshalb hell.
Läuft die Startdatei in einer 32-Bit-Eingabeaufforderung, zeigt `%ProgramFiles%` auf `Program Files (x86)`, und die Datei startet ohne
Hinweis Windows PowerShell 5.1; starte sie dann aus dem Explorer oder einer 64-Bit-Eingabeaufforderung.

Du kannst die Datei auch aus einer PowerShell-7-Sitzung starten. Eine PowerShell-7-Sitzung gibt ihre Modulordner an jedes Programm weiter,
das sie startet, und Windows PowerShell 5.1 kann die Module darin nicht verwenden (der Bau brach mit *Get-FileHash wurde nicht erkannt* ab).
Die Datei leert deshalb `PSModulePath` für ihren eigenen Prozess, bevor sie PowerShell startet. Ohne `PSModulePath` bildet
PowerShell 7 bzw. Windows PowerShell den eigenen Standard-Modulpfad: die Ordner des aktuellen Benutzers, aller Benutzer und dieser
PowerShell selbst (about_PSModulePath für [PowerShell 7](https://learn.microsoft.com/de-de/powershell/module/microsoft.powershell.core/about/about_psmodulepath?view=powershell-7.6) und
[Windows PowerShell 5.1](https://learn.microsoft.com/de-de/powershell/module/microsoft.powershell.core/about/about_psmodulepath?view=powershell-5.1)). Die Einstellungen des Rechners und deines Kontos
werden nicht geändert. Dasselbe gilt für jedes Programm, das der Assistent und die Werkzeuge in Windows PowerShell starten (die Skripte für
AppLocker- und App-Control-Regeln). Nimmt Windows PowerShell trotzdem ein Kernmodul aus einem PowerShell-7-Ordner (zum Beispiel, wenn du das
Fensterskript aus einer veränderten Umgebung direkt mit `powershell.exe` startest), bricht der Assistent gleich am Anfang mit einer Meldung ab,
die die Module nennt, und baut nichts. Schließe ihn und starte `Start-SelfXPackageWizard.cmd` neu.

| Seite | Was du einstellst |
|---|---|
| Sprache | Sprache des Assistenten (de, en) und Standardsprache von SelfX auf den Geräten |
| Grundlagen | Name deiner Organisation und des Programms, wo SelfX läuft |
| Support | E-Mail-Adresse, Telefon, Servicezeiten und Webseite des Supports, Agent-ID des Support-Agenten |
| Branding | Logo (Dateiauswahl, Vorschau), die Farbvariante *Pink* oder *Blau* (`Ui_Accent`) und optional eine Firmenfarbe; das Fenster und die Vorschau zeigen die Wahl sofort |
| Ticket | Ticket-E-Mail und, bei mehreren Organisationen, Zuordnungen: je Zeile ein Group Tag oder eine OU, optional mit Kategorie, jede mit eigenem Postfach |
| Verbindungstest | Verbindungstest einschalten, die mitgelieferten Microsoft-Ziele ein oder aus, die Prüfung der Netzlaufwerke ein oder aus, Hostnamen im Bericht ein oder aus, die Netzwerkpfade der Netzlaufwerke ein oder aus und eigene Ziele (Name, Host, Port, Gruppe, Art; bis zu 8 eigene Ziele). Siehe [Netzwerk-Messungen](Configuration.md#netzwerk-messungen) |
| Weitere Einstellungen | Copilot Chat, Firmen-Wiki, Statussymbol, Hinweis vor störenden Aktionen, Überwachung (Intune-Remediations, Inventardatei), Prüfungen des Gerätestatus (Intune-Dienst, Defender, BitLocker), Verknüpfungen, Experteneinstellungen, AppLocker und App Control (empfohlene Werte vorbelegt) |
| Signatur | Kein Zertifikat (Vertrauensmodus Hash), Zertifikat aus dem Speicher (nur geeignete, gültige) oder PFX-Datei mit Kennwort; Zeitstempeldienst; weitere Signierer für einen Zertifikatswechsel. Zeigt Antragsteller, Aussteller, Ablauf, Fingerabdruck und die Sperrlisten-Adressen mit Warnungen. Siehe [Codesignatur-Zertifikat](Zertifikat.md) |
| Zusammenfassung | Deine Antworten, Paketordner, Ausgabeordner, `IntuneWinAppUtil.exe` (nicht für Windows Server), „Nur die Konfiguration schreiben“ |
| Intune-Paket bauen | Ein Klick; eine Liste zeigt jeden Schritt; **Abbrechen** beendet den Bau, der Ausgabeordner bleibt unverändert |
| Ergebnis | Dateien, **Ordner öffnen**, **Anleitung kopieren** und die Schritte für Intune als Karten mit Kopieren-Schaltflächen (App-Name, Installations- und Deinstallationsbefehl mit `-TrustedSigner`, Anforderungsskript, Erkennungsskript, Fingerabdrücke, ASR-Dateiliste) |

![Fenster des Paketassistenten: Seite Support mit aufgeklappter Erklärung](../images/selfx-wizard-support-help-de.png)

![Fenster des Paketassistenten: Seite Branding mit Logo-Vorschau und Firmenfarbe](../images/selfx-wizard-branding-de.png)

- Jeder Wert wird schon beim Tippen geprüft, mit denselben Regeln wie in der Konsole; der Fehler steht am Feld, und **Weiter** bleibt
  auf der Seite, bis die markierten Felder stimmen.
- **Antworten laden** liest eine Antwortdatei mit beliebigem Namen (`*.json`, auch die `selfx-answers.json` eines älteren Laufs; eine
  Antwort mit unbekanntem Namen wird abgelehnt), **Antworten speichern** schreibt eine und schlägt den Namen `selfx-answers-<Version>.json` vor (die
  Version des Pakets, wie bei den anderen Dateien eines Laufs). Die Datei enthält nie ein Kennwort oder einen Schlüssel.
- Der Bau läuft im Hintergrund: Das Fenster bleibt bedienbar. Das Ergebnis ist dasselbe wie mit `New-SelfXPackage.ps1` und denselben
  Antworten.
- Tastatur: Tab wechselt zwischen den Feldern, Enter ist **Weiter**, die unterstrichenen Buchstaben gehen mit Alt. Screenreader lesen
  Name, Empfehlung und Fehler jedes Feldes vor.
- Das Fenster folgt dem hellen oder dunklen Modus von Windows und verwendet Farben und Stile von SelfX. Den Akzent nimmt es wie SelfX: eine gültige Firmenfarbe, sonst die Farbvariante (standardmäßig *Pink*, *Blau* mit nachtblauen dunklen Flächen). Die Farben beider Varianten kommen aus der gemeinsamen Datei `SelfX_Styles.xaml` im Code-Ordner. Im Kontrastmodus von Windows nimmt das Fenster die Systemfarben, wie SelfX; Firmenfarbe und Variante zählen dann nicht, und der Hinweis unter der Vorschau sagt das. Ist die gemeinsame Datei nicht nutzbar, zeigt das Fenster die frühere Standardfarbe, und der Hinweis sagt, dass die Farben von SelfX nicht verfügbar sind.
- Jede Seite beginnt mit einem Satz, der sagt, wofür die Eingabe da ist und was empfohlen wird. Fachbegriffe (Terminalserver, Codesignatur-Zertifikat, Hash, Zeitstempel, Erkennungsskript) haben oben auf ihrer Seite eine aufklappbare Erklärung; sie ist reiner Text und startet zugeklappt.
- **Erklärungen zu den Feldern:** Unter der Empfehlung jedes Feldes öffnet **Was trage ich hier ein?** eine Erklärung (**Erklärung ausblenden** schließt sie). F1 im Feld öffnet und schließt sie, und der Schalter **Alle Erklärungen einblenden** im Seitenkopf öffnet oder schließt alle. Der Schalter wird nicht gespeichert: Er gilt nur für diese Sitzung des Fensters. Auf jeder Seite, auch bei den Build- und Signatur-Einstellungen, hat die Erklärung vier Teile (wofür, wo es erscheint, ein Beispiel, was passiert, wenn du es leer lässt). Jedes Feld zeigt außerdem, in welche Datei und in welche Einstellungen die Antwort geschrieben wird (oder dass sie nur beim Bauen zählt), den Standard und den Abschnitt in [Konfiguration](Configuration.md) mit mehr Einzelheiten. Die Texte sind feste Texte des Assistenten; nichts wird geöffnet, gestartet oder aus einer Datei gelesen.
- Das Kennwort einer PFX-Datei wird einmal zum Öffnen verwendet, danach wird das Feld geleert; es wird nie angezeigt, gespeichert oder
  in die Antwortdatei geschrieben. Das Zertifikat wird nicht in einen Speicher importiert.
- Netzwerkziele: Die Liste funktioniert wie die Organisationen auf der Seite *Ticket*: **Ziel hinzufügen**, **Entfernen**, der Fehler steht am Feld. Ein Host mit `https://`, Pfad oder Port, ein Port außerhalb von 1 bis 65535, eine unbekannte Gruppe, eine Art außerhalb der Gruppe *Firma* (`Company`) und ein doppelter Name werden abgelehnt. Höchstens 12 Ziele sind in der Datei möglich; vier werden mitgeliefert, du kannst also 8 hinzufügen. Gruppe und Art stehen als lesbare Texte da (zum Beispiel *Firma* und *VPN*); die Antwortdatei und die Konfiguration behalten die englischen Werte (`Company`, `Vpn`). Die Paketart wird ebenso angezeigt.

![Fenster des Paketassistenten: Seite Signatur mit PFX-Datei (Beispielzertifikat)](../images/selfx-wizard-signing-de.png)

![Fenster des Paketassistenten: Seite Zusammenfassung mit den Antworten und dem Ausgabeordner](../images/selfx-wizard-summary-de.png)

![Fenster des Paketassistenten: Bau mit Fortschrittsliste](../images/selfx-wizard-build-de.png)

![Fenster des Paketassistenten: Ergebnis mit den Schritten für Intune und Kopieren-Schaltflächen](../images/selfx-wizard-result-de.png)

Die Konsolenfassung unten bleibt für die Automatisierung (Antwortdatei).

## Aufruf

Am besten startest du mit dem **Nutzlast-Archiv** eines Release (`SelfX-Service-<Version>-payload.zip`, siehe
[Installationsanleitung](Installation.md#schritt-2-paket-erstellen)). Entpacke es in einen leeren Ordner und starte den Assistenten
von dort; das .NET SDK ist **nicht** nötig, denn das Archiv enthält die Programme. Die Dateien werden zuerst gegen
`App\SelfX.Code.json` geprüft: Eine geänderte oder hinzugefügte Datei beendet den Lauf.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\New-SelfXPackage.ps1
```

Im Repository arbeitet der Assistent mit dem Paketordner `SelfX Service` und braucht den Ordner `Bin` (`-BuildBinaries` baut ihn, mit
dem .NET SDK 10). Außerdem brauchst du `IntuneWinAppUtil.exe`, außer für ein Paket für Windows Server (es hat keine `.intunewin`-Datei). Die Datei lädst du von Microsoft herunter:
<https://github.com/microsoft/Microsoft-Win32-Content-Prep-Tool> (Datei `IntuneWinAppUtil.exe` im Repository, am besten
vom neuesten Release-Tag). Der Assistent fragt nach dem Pfad der Datei und prüft die Microsoft-Signatur.

Wichtige Parameter:

| Parameter | Bedeutung |
|---|---|
| `-Language de` | Sprache des Assistenten (`de`, `en`). Ohne Angabe fragt der Assistent zuerst auf Englisch; Englisch ist vorgewählt, die anderen Sprachen stehen in einer Nummernliste. |
| `-AnswerFile <Datei>` | Verwendet gespeicherte Antworten, stellt keine Fragen (für Updates und Automatisierung). |
| `-OutputFolder <Ordner>` | Standard: `build\SelfX-Guided` im Repository, `SelfX-Guided` neben dem entpackten Nutzlast-Archiv. Der Ordner muss neu, leer oder das Ergebnis eines früheren Laufs sein. |
| `-ToolPath <Datei>` | Pfad von `IntuneWinAppUtil.exe`. Für ein Paket für Windows Server nicht nötig und nicht gefragt. |
| `-PayloadFolder <Ordner>` | Ein Ordner im Aufbau des entpackten Nutzlast-Archivs. Standard: das entpackte Archiv, das `tools` enthält, sonst das Repository. |
| `-BuildBinaries` | Nur im Repository: baut den Ordner `Bin`, wenn er fehlt. |
| `-ConfigureOnly` | Schreibt nur Konfiguration, Skripte und Anleitung; es wird nichts verpackt oder signiert. |
| `-CertificateThumbprint <Fingerabdruck>` | Vertrauensmodus Signatur: signiert mit diesem Codesignatur-Zertifikat aus dem Zertifikatspeicher. |
| `-PfxPath <Datei>` | Vertrauensmodus Signatur: signiert mit einer PFX-Datei. Der Assistent fragt das Kennwort ab (verdeckt, wird nie gespeichert). |
| `-TimestampServer <Adresse>` | Zeitstempeldienst (`http` oder `https`, ohne Benutzernamen, höchstens 300 Zeichen) für die Signaturen. Nur beim Bauen verwendet; wird in der Antwortdatei gespeichert und von dort genommen, wenn der Parameter fehlt. Eine Testsignatur prüft den Dienst vorab. |
| `-NoTimestamp` | Ohne Zeitstempel signieren (nur für Tests). Ein signierter Lauf braucht einen Zeitstempeldienst oder diesen Schalter; im Dialog fragt der Assistent. |
| `-AdditionalSigner <Fingerabdruck>` | Zertifikatswechsel: weitere Fingerabdrücke für `-TrustedSigner` im Installationsbefehl (damit wird nichts signiert; höchstens 9). |

## Die Fragen

In der Konsole gibst du bei einer Frage `?` ein und drückst die Eingabetaste: Du siehst die Erklärung (dieselben vier Teile und Fakten wie im Fenster), danach wird die Frage erneut gestellt. In einer Antwortdatei wird `?` bei Auswahl-, Zahl- und Ja/Nein-Fragen abgelehnt.

1. **Grundlagen:** Standardsprache, Sprachwahl durch Nutzer, Name der Organisation, Name des Werkzeugs, für welches Windows das Paket ist (`Windows11` für PCs und Notebooks, `WindowsServer` für einen Terminalserver mit Windows Server 2022 oder 2025; SelfX erkennt den Modus selbst an Windows, siehe [Konfiguration](Configuration.md#terminalserver-windows-server)) und bei Windows Server, wer den Gerätestatus sieht (`TerminalServer_Health`) und ob die Fernhilfe erscheint (`TerminalServer_RemoteHelp`, `Off` oder `On`) und ob das Statussymbol in den Sitzungen startet (`TerminalServer_Tray`, `Off` oder `On`; Standard `Off`, das Symbol braucht zusätzlich `Show_Tray_Icon` = `True`), und der Herausgeber, der im Hilfe- und Info-Fenster als *Bereitgestellt von …* steht (`ProviderName`, höchstens 60 Zeichen, und optional `ProviderUrl`, nur `https://`; leer = nicht angezeigt).
2. **Support-Kontakte:** Funktionspostfach, Telefon, Servicezeiten, Webseite, Agent-ID des [Support-Agenten](Configuration.md#support-agent) (optional, nur für Windows 11); bei Windows Server zusätzlich die feste Support-Adresse des Terminalservers (`TerminalServer_Support_Mail`, Pflicht).
3. **Branding:** Logo (wird kopiert), die Farbvariante (`UiAccent`: `Pink`, der Standard, oder `Blue`; wird als `Ui_Accent` geschrieben) und eine optionale Firmenfarbe (`AccentColor`, `#RRGGBB`; wird als `Brand_Accent_Color` und `Brand_TitleBar_Color` geschrieben). Beides ist getrennt: Ohne Firmenfarbe färbt die Variante das Fenster und das Statussymbol; mit Firmenfarbe hat das Fenster sie, und die Variante färbt nur das Statussymbol. Eine Antwortdatei ohne `UiAccent` schreibt `Pink`; der Assistent schreibt `Ui_Accent` immer. `Tool_Color` bleibt in der mitgelieferten `Tool_Config.xml` leer und wird vom Assistenten nicht geschrieben; wer es von Hand setzt, sieht eine andere Fensterfarbe als in der Vorschau.
4. **Ticket per E-Mail:** Ticket-Funktion an oder aus, Standard-Empfänger, Betreff-Kennzeichen.
   Müssen **andere Organisationen oder Standorte** an andere Postfächer gehen, legst du **Zuordnungen** an,
   höchstens 200. Jede Zeile hat
   - **Art:** *Group Tag* für Geräte mit Entra Join (Autopilot) oder *OU* für Geräte mit Hybrid Join,
   - **Wert:** genau ein Group Tag oder eine OU wie `OU=Berlin` oder `OU=Berlin,OU=Standorte` (ganze
     Bestandteile, `OU=` oder `CN=`, kein `DC=`-Teil),
   - optional eine **Kategorie:** nur zur Verfeinerung, zum Beispiel für die Kiosk-Geräte eines Standorts,
   - **Support-Mail** (Pflicht) und optional Cc, **Telefonnummer** und **Servicezeiten** (leer = nicht angezeigt).

   Eine Kategorie allein ist keine Zuordnung. **Eine Zuordnung mit Kategorie gewinnt vor derselben ohne.**
   Dieselbe Zuordnung doppelt ist ein Fehler. Bei eingeschaltetem Ticket zeigt das Hilfe-Fenster eines passenden
   Geräts Adresse, Telefon und Zeiten seiner Zuordnung (siehe [Konfiguration](Configuration.md#hilfe-fenster)). Die
   Zusammenfassung listet die Zuordnungen in der Reihenfolge, in der SelfX sie prüft. In einer Antwortdatei heißt
   der Schlüssel `Assignments` (Objekte mit `Kind`, `Value`, `Category`, `Mail`, `Cc`, `Phone`, `Hours`); eine
   Antwortdatei mit dem älteren `Units` wird abgelehnt.

   SelfX läuft nur unter Windows 11. **Smartphones (iOS, Android) kann SelfX nicht abdecken.**
5. **Verbindungstest:** ein oder aus (Standard aus), die mitgelieferten Microsoft-Ziele, die Prüfung der Dateiserver der [Netzlaufwerke](Configuration.md#network-drives) (Standard aus, braucht ausgehend TCP 445), Hostnamen im Bericht und eigene Ziele (eine Fragenschleife: Name, Host, Port, Gruppe, Art). Die Antworten heißen `NetworkEnabled`, `NetworkMicrosoft`, `NetworkDrives`, `NetworkHostNames` und `NetworkTargets`; ein Ziel ohne `NetworkEnabled` wird abgelehnt, nicht ignoriert. Der Assistent schreibt sie in `Network_Test_Config.xml` und lässt die Kommentare und die vier Microsoft-Ziele stehen. Unabhängig vom Test zeigt `NetworkDrivePaths` (Standard Nein) die Netzwerkpfade der Netzlaufwerke in den Systeminformationen.
6. **Copilot Chat und Firmen-Wiki:** Copilot nur anbieten, wenn du es lizenziert hast (bei `WindowsServer`
   nicht gefragt: Auf einem Terminalserver bietet SelfX Copilot Chat nie an); Zielgruppe der
   Antwort, Zwischenablage leeren. Optional eine Wiki-Schaltfläche mit `https://`-Adresse und Namen.
7. **Verhalten auf dem Gerät:** Statussymbol, Hinweis vor störenden Aktionen (`Disturb_Warning`), Verknüpfungen. Im Expertenmodus: Protokoll-Aufbewahrung,
   Dateiprüfung (`Enforce` oder `Audit`) und Rechte des Dienstes. Ohne Expertenmodus bleiben die sicheren Standardwerte.
   Überwachung (beides Standard nein): *Intune-Remediations* legt `Detect-SelfXHealth.ps1` in den Ausgabeordner (nur Windows 11; im
   Vertrauensmodus Signatur signiert); *Inventardatei* schaltet `Inventory` in `Health_Config.xml` ein und legt die
   Beispiel-Datensammlungsregel `SelfX-Inventory-DCR.json` in den Ausgabeordner. Die Anleitung bekommt dafür einen Schritt. Siehe
   [Überwachung](Monitoring.md).
   Prüfungen des Gerätestatus (Standard ja; der Intune-Dienst ist bei `WindowsServer` nein): Intune-Dienst, Defender, BitLocker.
   *Nein* schreibt `Enabled="false"` in `Health_Config.xml` (und legt das Element an, wenn es fehlt): Die Zeile entfällt, und das
   Statussymbol zählt sie nicht. Der Assistent überschreibt die Werte der Datei; eine Antwortdatei ohne die Antwort nimmt den
   Standard. Siehe [Gerätestatus](Configuration.md#gerätestatus).
8. **AppLocker und App Control:** ob AppLocker-Regeln erzeugt werden (Standard ja) und, wenn du App Control for Business (WDAC)
   einsetzen, die ID deiner Basisrichtlinie. Ohne ID entsteht keine App-Control-Datei. Die Regelskripte brauchen Windows PowerShell 5.1;
   AppLocker zusätzlich die AppLocker-Cmdlets, App Control das Modul ConfigCI. Fehlen sie, endet der Lauf mit einem klaren Text:
   Antworte *nein* oder erzeuge die Dateien auf einem anderen PC (`tools\New-SelfXAppLockerRules.ps1`,
   `tools\New-SelfXWdacPolicy.ps1`).
9. **Bau:** Ausgabeordner und Pfad von `IntuneWinAppUtil.exe` (für ein Paket für Windows Server nicht gefragt).

Jede Eingabe wird geprüft (Adressen, https-Links, Farben, Längen, Zeichen). Eine ungültige Eingabe
wird sofort abgelehnt. Die Werte werden als Text in die XML-Dateien geschrieben und dabei maskiert. Das Logo muss eine `png`-, `jpg`- oder
`ico`-Datei von höchstens 2 MB sein; der Assistent prüft die **ersten Bytes der Datei**, nicht nur die Endung, und speichert sie als
`logo.<Typ>`. Die Antworten enthalten nie ein Kennwort oder einen Schlüssel: Ein Name, der keine Frage ist, wird abgelehnt.

## Paket signieren (Vertrauensmodus Signatur)

Wie du ein geeignetes Zertifikat bekommst, wie die Geräte ihm vertrauen und wie du es wechselst: [Codesignatur-Zertifikat](Zertifikat.md).

Ohne Zertifikat entsteht das Paket im Vertrauensmodus **Hash** (keine Signatur; `SelfX.Code.json` ist die Datei des Release). Mit
`-CertificateThumbprint` oder `-PfxPath` baut der Assistent ein **signiertes** Paket in der Reihenfolge, die die Dateilisten verlangen: Er
signiert jedes Programm und jedes Skript, schreibt `Bin\SelfX.Binaries.json` und `App\SelfX.Code.json` mit den neuen Hashes neu, erzeugt
den signierten Katalog `SelfX.Code.cat` über alles außerhalb von `Config` und schreibt danach `Config\SelfX.Config.json` und den
signierten Katalog `Config\SelfX.Config.cat`. Auch das Erkennungsskript für Intune wird signiert, die AppLocker-Regeln sind je
Regelsammlung eine Herausgeberregel, und die Anleitung zeigt den Installationsbefehl mit `-TrustedSigner <Fingerabdruck>`. Einzelheiten
und den Weg zurück: [Einmal einrichten statt je Version](Installation.md#einmal-einrichten-statt-je-version).

Ein signierter Lauf braucht ein Zertifikat, das für Codesignatur gültig ist, einen privaten Schlüssel hat und auf dem Build-PC als
vertrauenswürdig gilt. Das Kennwort einer PFX-Datei wird als sichere Zeichenfolge gelesen, einmal benutzt und nie in eine Datei, ein
Protokoll, die Antwortdatei oder eine Fehlermeldung geschrieben. Schütze das Zertifikat: Wer es hat, kann Dateien signieren, die
SelfX annimmt.

## Ergebnis

Im Ausgabeordner:

| Datei | Wofür |
|---|---|
| `SelfX-Service-<Version>.intunewin` | Das Paket für Intune. Für ein Paket für Windows Server wird sie nicht gebaut: Dessen Installation ist der Ordner `package`. |
| `SelfX-Service-<Version>.Detection.ps1` | Das Erkennungsskript. Lade **diese** Datei hoch. |
| `SelfX-Config-<Version>.intunewin`, `SelfX-Config-<Version>.Detection.ps1` | Statt der beiden Dateien darüber, wenn du das Konfigurationspaket baust (Zusammenfassung: *Konfigurationspaket*, Konsole: `-ConfigPackage`). Es enthält nur `Install.ps1`, `Detection.ps1` und `Config` und wird mit `Install.ps1 -ConfigOnly` installiert: [zweites Paket für die Konfiguration](Installation.md#zweites-intune-paket-nur-die-konfiguration). |
| `Set-SelfXGroupTag-*.ps1`, `Set-SelfXCategory-*.ps1` | Plattformskripte für die Ticket-Zuordnung: je Group Tag eins und je Kategorie eins; jedes setzt nur seinen eigenen Wert. Eine OU braucht keins. Die Anleitung nennt je Skript die Regel der dynamischen Gerätegruppe. |
| `SelfX-Intune-Guide.<Sprache>.txt` | Kurzanleitung für Intune. Bei einem Paket für Windows Server: `SelfX-Server-Guide.<Sprache>.txt` (Installation von Hand oder mit Configuration Manager; Intune kann auf Windows Server keine Apps installieren). |
| `selfx-answers-<Version>.json` | Deine Antworten für den nächsten Lauf, mit der Version des Pakets im Namen. **Enthält Postfachadressen: nicht in Git einchecken.** Ein Lauf in den Ausgabeordner eines älteren Laufs (mit `selfx-answers.json`) ersetzt diesen Ordner wie bisher. |
| `SelfX.AppLocker.xml` | AppLocker-Regeln (Hash-Regeln, bei einem signierten Paket eine Herausgeberregel). Nur bei der Antwort *ja*. |
| `AppControl\` | Die ergänzende App-Control-Richtlinie (WDAC) als `.xml` und `.cip`. Nur mit einer ID der Basisrichtlinie. |
| `package\` | Das konfigurierte Paket (Eingabe der Paketierung). |

Die Nutzlast und die Dateien im Repository werden **nicht** verändert. Für ein Update entpacke das Nutzlast-Archiv des neuen Release
und starten den Assistenten mit `-AnswerFile`. Im Vertrauensmodus Hash ist `App\SelfX.Code.json` im Ergebnis Lauf für Lauf die Datei der
Nutzlast.

## Welches Paket: vollständig oder nur Konfiguration

Auf der Seite Zusammenfassung (Konsole: Schalter) wählst du, was der Lauf baut:

- **Vollständiges Paket** (Standard): alles, wie bisher.
- **Vollständiges Paket mit getrenntem Konfigurationspaket** (`-SeparateConfig`): dasselbe Paket; sein Erkennungsskript vergleicht die Konfiguration nicht. Wähle es, wenn du auch das Konfigurationspaket nutzt.
- **Konfigurationspaket** (`-ConfigPackage`): nur `Install.ps1`, `Detection.ps1`, `Config` und die Lizenztexte in `Licenses` (werden nicht installiert). Keine Programme, keine AppLocker- oder App-Control-Dateien. Braucht ein installiertes SelfX desselben oder eines neueren Release.

Baue beide Pakete aus demselben Release mit denselben Antworten. Warum und wie du sie in Intune verteilst (Abhängigkeit, Ablösung): [zweites Paket für die Konfiguration](Installation.md#zweites-intune-paket-nur-die-konfiguration).

## Was du in Intune tust

Die Kurzanleitung steht am Ende des Laufs und in `SelfX-Intune-Guide.<Sprache>.txt`. Die Einzelheiten
stehen in der [Installationsanleitung](Installation.md#schritt-3-in-intune-einrichten). Der Schritt vor dem Test behandelt auch die
Defender-ASR-Regel für ausführbare Dateien (blockierte SelfX-Datei finden, höchstens fünf Dateien ausschließen):
[Defender ASR: Regel für ausführbare Dateien](Installation.md#defender-asr-regel-für-ausführbare-dateien).

## Weitere Sprache für den Assistenten

Kopiere `tools\Wizard\Wizard.en.xml` nach `Wizard.<Kultur>.xml`, setze `Culture` und `Name` und
übersetze die Texte. Fehlende Texte erscheinen auf Englisch.
`tools\Test-SelfXPackageWizard.ps1` prüft Ids und Platzhalter.
