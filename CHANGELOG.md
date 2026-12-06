# Änderungsprotokoll

[English](CHANGELOG.en.md) | **Deutsch**

Was sich von einer Version von SelfX Service zur nächsten ändert. Den Verlauf jeder Datei findest du in ihrem
Kopf.

Die Version ist die eine Zeile von `SelfX Service\Version.txt`. `Detection.ps1` muss denselben Wert enthalten,
sonst erkennt Intune das Update nicht (das Paketieren prüft das). Ein Release bekommt das Tag `v<Version>`; der
Release-Workflow prüft, dass Tag und `Version.txt` übereinstimmen.

## 3.1.2 (unveröffentlicht)

### Dienst und Sicherheit

- Der Datenordner `%ProgramData%\SelfX` wird in einem Schritt vom Löschhelfer des Pakets vorbereitet (`SelfXService.exe /securedata:`),
  über ein Handle des Ordners, das keinem Link folgt; so kann dazwischen kein Link untergeschoben werden. Ein fehlender Ordner wird gleich
  mit seinem endgültigen Besitzer (Administratoren) und seinen Rechten angelegt (SYSTEM und Administratoren Vollzugriff, nicht geerbt).
  Ein vorhandener Ordner bleibt nur, wenn er ein echter Ordner ist, den SYSTEM, die Administratoren oder TrustedInstaller besitzen und
  den kein anderes Konto ändern darf; dann werden zuerst Besitzer und Rechte gesetzt und erst danach wird der Inhalt bereinigt (Links und
  Einträge anderer Besitzer werden gelöscht, `Logs\Users` bleibt). Vorher wurde der Ordner bereinigt, während Benutzer noch darin
  schreiben konnten; so konnte ein Ordner, den ein Benutzer dort angelegt hatte (zum Beispiel `Reports`), die Installation überstehen,
  und SYSTEM arbeitete später darin.
- Geändertes Verhalten: Ein Datenordner, der ein Link oder eine Datei ist, den ein anderes Konto besitzt (auch das eigene Konto eines
  Administrators, zum Beispiel nach einer Besitzübernahme) oder den ein anderes Konto ändern darf, wird mit seinem Inhalt (Protokolle,
  Berichte, Cache, Inventar) gelöscht und neu angelegt. Ist ein solcher Ordner von einem anderen Programm geöffnet, bricht die
  Installation mit einem Fehler ab.
- SYSTEM nutzt `ProgramData\SelfX`, `Logs`, `Reports` und den Berichtsordner eines Benutzers nur, wenn er ein echter Ordner ist, den
  SYSTEM, die Administratoren oder das eigene Konto besitzen und den kein anderes Konto ändern darf. Sonst schreiben die Protokolle von
  SYSTEM und von erhöhten Administratoren (`SelfXLog.ps1`) nichts, die Erkennung (`Detection.ps1`) schreibt keine Protokollzeile, und
  der Bericht mit den Geräteprotokollen endet mit einem Fehler. Das Aufräumen alter Berichte lässt einen solchen Ordner eines anderen
  Benutzers in Ruhe. Nicht auf einem Gerät ausprobiert: Installation und Update über einem Datenordner eines anderen Besitzers oder
  über einem geöffneten Ordner, und die Prüfungen von `Test-InstallBinaries.ps1`, die Administratorrechte brauchen (die Tests ohne
  Administratorrechte liefen durch).
- `Uninstall.ps1 -RemoveLogs` löscht `%ProgramData%\SelfX` mit dem Lösch-Helfer des Dienstes, bevor der Installationsordner
  entfernt wird, und nicht mehr am Ende über den Pfad. Ein Benutzer kann diesen Ordner anlegen (zum Beispiel erneut vor dem nächsten
  Versuch nach Exitcode 1618) und konnte beim Löschen einen Ordner darin gegen eine Junction tauschen. Ohne den Helfer
  (Installationsordner schon entfernt) bleibt der Ordner. `Uninstall.log` endet dann, bevor der Ordner gelöscht wird.
- Der Dienst liest und startet nur eine private Kopie der Installation, `%ProgramFiles%\SelfX\System\App` und `System\Config`, die nur
  SYSTEM und Administratoren öffnen können. Bisher konnte jeder Benutzer die Dateien lesen, die der Dienst prüft und startet. Ein
  Benutzer konnte eine davon so öffnen, dass niemand sonst sie lesen konnte (oder einen Teil davon sperren), und dann startete für
  keinen Benutzer mehr eine SYSTEM-Aktion. `Install.ps1` schreibt die Kopie vom ersten Moment an mit ihren endgültigen Rechten und
  prüft sie mit denselben Listen wie `App` und `Config`; der Dienst prüft vor jedem Start, dass kein anderes Konto darin etwas öffnen
  kann (sonst Ereignis 4005).
- Geändertes Verhalten: Die Installation belegt etwa doppelt so viel Platz (jede Datei liegt zweimal da). Fenster, Statussymbol und
  Benutzer nutzen weiter `App` und `Config`. Ein Konfigurationspaket (`-ConfigOnly`) tauscht auch `System\Config`; auf einer
  Installation ohne `System` (vor 3.1.2) endet es ohne Änderung: Installiere zuerst das vollständige Paket. Die Erkennung meldet SelfX
  als nicht installiert, wenn die private Kopie fehlt oder eine andere Version enthält, dann installiert Intune das vollständige Paket
  erneut. `Uninstall.ps1` entfernt auch die neuen Arbeitsordner `SelfX.SystemConfigStage` und `SelfX.SystemConfigOld`.
- Nicht auf einem Gerät ausprobiert: Installation, Update von 3.1.1, `-ConfigOnly`, Deinstallation und Autopilot mit der privaten
  Kopie, und die Sperre eines zweiten angemeldeten Benutzers auf einer Datei von `App` oder `Config`, während eine Aktion startet (die
  Tests ohne Administratorrechte liefen durch, der Sperrtest mit dem Konto des Tests).

## 3.1.1 (05.12.2026)

Das erste Release von SelfX Service als eigenständiges Produkt: ein ruhiges, geführtes Fenster für Nutzer, ein
Paket-Assistent, der jedes Feld erklärt, ein gehärteter lokaler Dienst und ein Intune-Paket. SelfX läuft on-premises mit
Intune-Anbindung. Terminalserver werden als Vorschau unterstützt.

### Vor der ersten Verteilung

1. **Windows 11 25H2** (Build 26200) oder neuer. Auf älteren Versionen bricht der Installer ohne Änderung ab. Leg in
   Intune die Voraussetzungsregel an.
2. **PowerShell 7 als MSI** (7.6 LTS; ab 7.7 veröffentlicht Microsoft kein MSI mehr), maschinenweit im Standardordner,
   als eigene Win32-App und als Abhängigkeit von SelfX. Nicht die MSIX- oder Store-Variante. Ohne PowerShell 7 wird SelfX
   trotzdem installiert, Autopilot ist also nicht betroffen, aber es startet kein Skript. Details:
   [Installation](docs/de/Installation.md#voraussetzungen).
3. **Bau dein Paket** mit dem Paket-Assistenten aus `SelfX-Service-<Version>-payload.zip`. Du brauchst kein .NET SDK;
   auf den Geräten wird nichts kompiliert.
4. **Lade** die `.intunewin` und das Erkennungsskript hoch, die der Assistent schreibt.
5. **AppLocker oder App Control:** Gib die Programme mit den Hash-Regeln des Builds frei oder mit Herausgeberregeln für
   ein signiertes Paket.

Standardwerte, die du kennen solltest: Die Sprache folgt Windows (`Tool_Language` = `Auto`), die Farbe ist *Pink*
(`Ui_Accent`), der Hinweis vor störenden Aktionen ist an (`Disturb_Warning`), Ticket, Copilot Chat und Firmen-Wiki sind
aus. Verknüpfung und Eintrag unter Apps & Features heißen *SelfX Service*.

### Für Nutzer

- **Ruhiges, geführtes Fenster** mit abgerundeten Karten, hellem und dunklem Design und den Farben *Pink* oder *Blau*.
  Die Startseite sagt, wie es dem Gerät geht; eine Suche findet häufige Probleme.
- **Erst bestätigen:** Jede Lösung sagt in ihrer Zeile, was passiert, was bleibt, was verloren gehen kann und wie lange
  es dauert. Ohne *Ja* läuft nichts. Das Ergebnis bleibt in der Zeile, mit dem nächsten Schritt: *Ticket erstellen*,
  *Noch einmal versuchen* oder *Copilot fragen*.
- **Mehr als 60 Lösungen**, darunter Defender-Schnellscan, Office-Lizenz zurücksetzen, Outlook-Autovervollständigen löschen,
  kein Ton, ein Fenster außerhalb des Bildschirms, eine zweite Excel-Instanz, Citrix Workspace neu starten,
  Gruppenrichtlinien aktualisieren sowie Kennwort zurücksetzen und Sicherheitsinfos als Links. Eine Aktion für
  eine App, die nicht auf dem Gerät ist, meldet *Nicht mehr nötig* und ändert nichts.
- **Gerätestatus** in einfachen Worten, mit der Schaltfläche **Beheben**, wo es eine Reparatur gibt, *Alle Probleme
  beheben* mit einer Bestätigung, *Speicherplatz freigeben* mit der frei gewordenen Größe, *Suche neu aufbauen* und dem
  erneuten Versuch für eine einzelne Firmen-App.
- **Systeminformationen** mit der Verbindungskette und, wo Windows sie setzt, der VLAN-ID des Netzwerkadapters.
- **Hilfe-Fenster:** Support-Kontakte, Ticket per E-Mail, Copilot Chat in drei geführten Schritten, Remote Help oder
  Quick Assist. Der Nutzer sieht jede E-Mail und sendet sie selbst; SelfX schickt nichts von allein.
- **Ticket und Geräteprotokolle:** in der Sprache des Fensters, mit der Vorgangsnummer einer fehlgeschlagenen
  System-Aktion. Ohne klassisches Outlook sagen die Texte, dass der Nutzer die Datei selbst anhängt. Die Dateien liegen
  unter *Downloads › SelfX-Berichte* und werden nach 14 Tagen entfernt.
- **Statussymbol** neben der Uhr mit eigenem Eintrag *SelfX Service* in den Taskleisten-Einstellungen; ein kurzer Hinweis
  nach einem Update.
- **Barrierearm:** Tastatur, Sprachausgabe, Textgröße, Kontrastdesigns und Anzeigeskalierung; 24 Sprachen
  (maschinelle Übersetzungen außer Deutsch und Englisch). *Ausführlich protokollieren (24 Stunden)* kann jeder Nutzer
  einschalten.

### Für die IT

- **Paket-Assistent** (Fenster und Konsole): baut `.intunewin`, Erkennungsskript und eine kurze Anleitung für Intune oder
  einen Server in einem Lauf. Jedes Feld hat eine Erklärung. Wahlweise ein zweites Paket nur mit der Konfiguration
  (`Install.ps1 -ConfigOnly`).
- **Richtlinien:** Gruppenrichtlinie oder Intune setzen Einstellungen ohne neues Paket (`SelfX.admx` mit `en-US` und
  `de-DE`, Release-Datei `SelfX-Service-<Version>-policy.zip`): Support-Kontakte, Ticket, Seiten, Design, Prüfungen,
  Protokolle und eine Liste gesperrter Aktionen. Eine Richtlinie fügt nie ein Skript, einen Pfad oder eine Aktion hinzu.
  Siehe [Richtlinien](docs/de/Policies.md).
- **Tickets ans richtige Team:** Eine Zuordnung ist genau eine OU oder genau ein Autopilot-Group-Tag, wahlweise mit
  Intune-Gerätekategorie, und hat ein eigenes Postfach. Siehe
  [Mehrere Organisationen](docs/de/Configuration.md#mehrere-organisationen).
- **Überwachung:** Gerätestatus in Intune-Korrekturen (`tools\Intune\Detect-SelfXHealth.ps1`), eine Inventardatei für
  Log Analytics und das Windows-Ereignisprotokoll *SelfX* mit Vorgangsnummern und Grundcodes. Siehe
  [Überwachung](docs/de/Monitoring.md).
- **Debug-Modus** für begrenzte Zeit (höchstens 72 Stunden), eingeschaltet von einem Administrator über einen geschützten
  Registrierungsschlüssel oder eine Richtlinie. Siehe [Debug-Modus](docs/de/Configuration.md#debug-modus).
- **Prüfungen abschaltbar:** Intune-Dienst, Defender und BitLocker in `Health_Config.xml`, für Geräte, die sie nicht
  brauchen.
- **Terminalserver (Vorschau):** Windows Server 2022 und 2025 als Sitzungshost. SelfX bietet nur Aktionen für die eigene
  Sitzung an, das Statussymbol ist standardmäßig aus, und Nutzer senden die Protokolle ihrer eigenen Sitzung. Das
  Nutzerprotokoll bleibt im Profil, für Citrix-Profilverwaltung und FSLogix. Installation ohne Intune.

### Installation und Update

- **PowerShell 7 zuerst:** `Install.ps1`, `Uninstall.ps1` und `Collect-DeviceLogs.ps1` starten in Windows PowerShell 5.1
  und laufen nach einer Prüfung von Pfad, Rechten, Version und Microsoft-Signatur in PowerShell 7 weiter. Ohne
  nutzbares PowerShell 7 bleiben sie in Windows PowerShell 5.1. Der Installationsbefehl in Intune ändert sich nicht.
- **Update mit Rückweg:** Die neue Version wird erst kopiert und geprüft, dann durch Umbenennen getauscht. Schlägt ein
  Schritt fehl, kommt die Version von vorher zurück; ein unterbrochenes Update schließt der nächste Lauf ab oder macht
  es rückgängig.
- **Klare Exit-Codes für Intune:** 0 Erfolg, 1618 vorübergehender Fehler (Intune versucht es erneut), 1 jeder andere
  Fehler.
- Der Installer bricht vor jeder Änderung ab, wenn `-InstallFolder` kein vollständiger Pfad ist, einen Systemordner nennt
  oder einen Ordner mit fremdem Inhalt.
- Update und Deinstallation schließen offene Fenster und Statussymbole zuerst.
- Releases baut der Release-Workflow mit `tools\SelfXRelease.Common.ps1`: Nutzlast-Archiv
  `SelfX-Service-<Version>-payload.zip`, das Richtlinien-Archiv, eine SBOM und `SHA256SUMS.txt`.

### Dienst und Sicherheit

- Der Dienst startet nur Skripte, die im installierten Katalog als System-Aktion stehen. Nutzer übergeben nie einen
  Pfad, Code oder Argumente.
- Vor jedem Start prüft der Dienst die Rechte der Installation und die Dateien gegen ihre Listen. Code (`App`) und
  Konfiguration (`Config`) haben eigene Dateilisten. Vertrauen per Hash oder per Signatur; AppLocker und App Control for
  Business (WDAC) werden unterstützt.
- Die Pipe nimmt nur lokale Nutzer an, begrenzt Verbindungen und Anfragen pro Nutzer und gibt jeder Anfrage eine Frist.
  Statusprüfungen haben einen eigenen Platz und blockieren keine Reparatur.
- **Ein Auftragsobjekt (Job Object) pro Lauf:** Prozesse, die ein System-Skript zurücklässt, werden mit dem Lauf beendet.
- **Mehrere Nutzer auf einem Gerät:** Störende Aktionen sind gesperrt, solange ein anderer Nutzer angemeldet ist, auch in
  einer getrennten Sitzung. Der Bericht mit den Geräteprotokollen enthält nur die eigenen Daten und eigenen Aktionen des
  Nutzers; ein Datenschutzfilter ersetzt Namen, Adressen und Geheimnisse.
- `SeLoadDriverPrivilege` bleibt nur für den Neustart der Netzwerkadapter.
- Keine Fremd-DLL auf dem Gerät. Die Programme werden einmal gebaut (.NET 10, eigenständig) und per Hash geprüft;
  NuGet-Pakete kommen nur von nuget.org mit Signaturpflicht.
- Jedes Paket enthält die Lizenztexte (`App\Licenses`, `Licenses` im Konfigurationspaket).

### Dokumentation

- README, Installation, Konfiguration, Paket-Assistent, Richtlinien, Überwachung, Code-Signatur, Architektur und
  Benutzerhandbuch in Englisch und Deutsch, mit Bildschirmfotos.
- Neue Abschnitte zur Vorgangsnummer, zum Debug-Modus, zu mehreren Organisationen, zu Terminalservern mit Citrix und
  FSLogix und zur Voraussetzung PowerShell 7.

### Bekannte Grenzen

- **Terminalserver** sind eine Vorschau, bis sie auf einem Server getestet sind (Windows Server, Citrix VDA, FSLogix,
  Citrix-Profilverwaltung).
- **Noch nicht auf einem Gerät geprüft:** der Import von `SelfX.admx` in Intune und eine Gruppenrichtlinie einer Domäne,
  die Verteilung eines Updates über Intune, Autopilot / ESP mit dem Neustart in PowerShell 7, zwei angemeldete Nutzer auf
  einem Gerät und die Sprachausgabe auf jeder Seite.
- Die Übersetzungen außer Deutsch und Englisch sind maschinell und nicht von Muttersprachlern geprüft.
- Der Taskleisten-Knopf des Fensters zeigt das pinke Standardsymbol, auch mit der Farbe *Blau* (Windows nimmt das
  Programmsymbol). Titelleiste und Alt+Tab folgen der Farbe.
- Die OU einer Ticket-Zuordnung ist so aktuell wie der letzte Gruppenrichtlinienlauf mit Kontakt zu einem Domänencontroller.
  Ein Wert, den ein Zuordnungsskript gesetzt hat, bleibt, wenn ein Gerät seinen Group Tag oder seine Kategorie verliert.
- Der Text für Copilot Chat ersetzt keine Namen, die der Nutzer in die Beschreibung tippt.
- Eine App gilt als installiert, wenn ihr Programm- oder Datenordner existiert. Ein neues Teams, das nie gestartet wurde,
  erscheint als nicht installiert.
- Das PowerShell 7, das Microsoft als MSIX-Paket mit Windows ausliefern will, nutzt SelfX nicht.

### Herkunft

SelfX wurde von Damien Van Robaeys entwickelt; Wolfgang Baeck hat darauf SelfX Service aufgebaut
([wbaeck/SelfX](https://github.com/wbaeck/SelfX)). Siehe die [README](README.de.md#herkunft-und-dank).
