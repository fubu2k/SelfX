# Änderungsprotokoll

[English](CHANGELOG.en.md) | **Deutsch**

Was sich von einer Version von SelfX Service zur nächsten ändert. Den Verlauf jeder Datei findest du in ihrem
Kopf.

Die Version ist die eine Zeile von `SelfX Service\Version.txt`. `Detection.ps1` muss denselben Wert enthalten,
sonst erkennt Intune das Update nicht (das Paketieren prüft das). Ein Release bekommt das Tag `v<Version>`; der
Release-Workflow prüft, dass Tag und `Version.txt` übereinstimmen.

## 3.2.1 (28.12.2026)

### Vor dem Update

1. **Das neue Erkennungsskript hochladen.** `SelfX-Service-3.2.1.Detection.ps1` aus dem Release (oder aus dem eigenen Build) zusammen mit
   dem Paket verwenden.
2. **SIEM:** Geräte, deren Secure-Boot-Zertifikate noch nicht erneuert sind, schreiben nach dem Update einmal das Ereignis 4025.
3. **Nur für die neue Richtlinie `Health_SecureBoot`:** Die administrativen Vorlagen aus diesem Release verwenden
   (`SelfX-Service-3.2.1-admx.zip`). Ohne die Richtlinie behältst du deine Vorlagen.
   - Gruppenrichtlinie: Ersetze die Dateien im zentralen Speicher. Vorhandene Richtlinien gelten weiter.
   - Intune: Eine importierte Vorlage lässt sich dort nicht ersetzen. Notiere die Einstellungen deiner SelfX-Profile, lösche die Profile und
     die alte Vorlage, importiere die neue und lege die Profile neu an. Bis dahin gilt keine SelfX-Richtlinie aus Intune, auch keine
     gesperrte Aktion ([Richtlinien](docs/de/Policies.md#intune-vorlage-importieren)).

### Ereignisprotokoll

- **Neues Ereignis 4024:** Windows konnte ein Update mindestens zweimal nicht installieren. Das Ereignis nennt KB-Nummer, Fehlercode, Zahl
  der Versuche und Update-ID.
- **Neues Ereignis 4025:** Die Secure-Boot-Zertifikate von 2023 fehlen auf dem Gerät. Das Ereignis nennt Status und Fehlercode.
- Beide sind Warnungen im Ereignisprotokoll *SelfX* und kommen aus der Hintergrundprüfung, also auch ohne geöffnetes Fenster. Der Dienst
  schreibt sie nur, wenn sich etwas ändert, und erneut nach einem Start, wenn seine letzte Prüfung mehr als 24 Stunden zurückliegt
  ([Installation](docs/de/Installation.md#windows-ereignisprotokoll)).
- Gerätestatus und Fenster sehen aus wie bisher.

### Richtlinien

- **Neu:** `Health_SecureBoot` schaltet die Prüfung der Secure-Boot-Zertifikate per Gruppenrichtlinie oder Intune ab. Die Zeile
  verschwindet dann aus dem Gerätestatus, und der Dienst schreibt kein Ereignis 4025. Bisher ging das nur in `Health_Config.xml` des
  Pakets. Die Richtlinie hat Vorrang vor der Datei ([Richtlinien](docs/de/Policies.md)).

### Nicht auf einem Gerät ausprobiert

- Die Ereignisse mit einem wirklich mehrmals gescheiterten Update und mit noch nicht erneuerten Secure-Boot-Zertifikaten. Beides ist mit
  simulierten Werten getestet.
- Die neue Richtlinie, gesetzt per Gruppenrichtlinie oder Intune.

## 3.2.0 (28.12.2026)

### Vor dem Update

1. **Das neue Erkennungsskript hochladen.** `SelfX-Service-3.2.0.Detection.ps1` aus dem Release (oder aus dem eigenen Build) zusammen mit
   dem Paket verwenden.
2. **Intune-Remediations:** Das Erkennungsskript durch das neue `tools\Intune\Detect-SelfXHealth.ps1` ersetzen. Es kennt die neue Zeile
   *Secure-Boot-Zertifikate*.
3. **Log Analytics:** Die Spalte `SecureBoot` in der Tabelle ergänzen, bevor du die neue `tools\Intune\SelfX-Inventory-DCR.json`
   verwendest ([Überwachung](docs/de/Monitoring.md)).
4. **Eigene Texte prüfen:** 35 Einträge des Katalogs haben keine eigene Zeile mehr, das Fenster zeigt nur noch ihren Namen. Hat deine Firma
   bei einem davon die Erklärung oder die Bestätigung in `Config\Texts` geändert, übertrage den Text auf die einfache Lösung, zum Beispiel
   von `D_Teams_Camera` auf `Q_Teams`.

### Fenster

- **Geändert:** Die Liste der Lösungen ist kürzer: eine Zeile je Lösung. Bisher starteten 20 Einträge dieselbe Teams-Reparatur, und auch
  bei OneDrive und Intune gab es mehrere Einträge für eine Reparatur. 35 Einträge gehören jetzt zur einfachen Lösung mit demselben Skript.
- Die Suche findet dieselben Probleme wie bisher. Bei der Lösung steht dann **Auch für:** mit dem passenden Problem, zum Beispiel dem
  eingefrorenen Kamerabild in Teams. *Was macht diese Lösung?* zeigt alle.
- Jede Aktions-Id bleibt gültig, auch in der Richtlinie `BlockedActions`. Ein eigener Katalog deiner Firma sieht aus
  wie bisher. Das neue optionale Element heißt `Part_Of` ([Konfiguration](docs/de/Configuration.md#aktionen-fehlerbehebung)).

### Lösungen

- **Neu: „Hat das geholfen?“** Hat eine Lösung geklappt, fragt SelfX, ob das Problem weg ist. Nach *Nein* nennt es die nächste passende
  Lösung, zum Beispiel den Namenszwischenspeicher (DNS) leeren nach einer Teams-Reparatur. Der Nutzer bestätigt sie wie immer. Gibt es keine weitere Lösung, ist das
  Ticket der nächste Schritt. Die Antworten bleiben im Fenster und sind nach dem Schließen weg; nur das Log des Nutzers auf dem Gerät hat eine
  Zeile dazu ([Benutzerhandbuch](docs/de/User-Manual.md)).
- Neue Lösung *Teams, Outlook oder OneDrive fragen ständig nach der Anmeldung*. SelfX prüft die Anmeldung des Firmenkontos in Windows. Wurde
  sie seit mehr als vier Stunden nicht erneuert, bittet SelfX den Nutzer, den PC zu sperren und zu entsperren. Hilft das nicht, repariert ein
  zweiter Start das Anmeldepaket von Windows. Dateien, Kennwort, PIN und Passkeys bleiben unverändert
  ([Konfiguration](docs/de/Configuration.md#anmeldung-reparieren)).
- Die Lösung läuft mit den Rechten des Nutzers. Es gibt sie nur auf Geräten, die mit Microsoft Entra ID verbunden sind, auch hybrid, und
  nicht auf einem Terminalserver.
- Zum Sperren `D_Account_SignInPrompts` in der Richtlinie *Gesperrte Aktionen* eintragen.

### Gerätestatus

- **Zu installierende Updates** zeigt jetzt auch, wenn Windows ein offenes Update mehrmals nicht installieren konnte: KB-Nummer, Zahl der
  Versuche, Zeitpunkt des letzten Versuchs und Fehlercode. Dieselben Angaben stehen in den Systeminformationen und im Ticket. SelfX liest
  sie aus dem lokalen Updateverlauf von Windows und ändert nichts. Der Status bleibt *Bald erledigen*.
- **Neu:** Die Zeile *Secure-Boot-Zertifikate* zeigt, ob Windows die Secure-Boot-Zertifikate von 2011, die zwischen Juni und Oktober 2026
  abgelaufen sind, durch die von 2023 ersetzt hat. Wenn nicht oder wenn die Erneuerung fehlgeschlagen ist, steht die Zeile auf
  *Bald erledigen*, und der Nutzer meldet es dem Support. Geräte, deren Zertifikate noch nicht erneuert sind, zeigen nach dem Update also
  eine Warnung. Die Prüfung liest nur und bietet keine Reparatur an. Abschalten geht mit `<SecureBoot Enabled="false" />` in
  `Health_Config.xml` ([Konfiguration](docs/de/Configuration.md#secure-boot-zertifikate-secureboot)).
- Intune-Remediations und die Inventardatei haben die neue Art `SecureBoot`.

### Ticket

- **Neu: Das Ticket listet auf, was schon versucht wurde**, seit das Fenster geöffnet ist: Uhrzeit, Lösung, Ergebnis, die Antwort *Nein* und
  die Vorgangsnummer. Der Nutzer sieht die Liste im Ticket-Dialog und kann sie abschalten ([Konfiguration](docs/de/Configuration.md)).

### Nicht auf einem Gerät ausprobiert

- Die kürzere Liste in einem installierten SelfX und die 22 maschinell übersetzten Texte für *Auch für*.
- Die Frage, die nächste Lösung und das Ticket mit der Liste im installierten Fenster sowie die E-Mail im klassischen und neuen Outlook.
- Die neue Lösung auf einem Gerät, das mit Microsoft Entra ID verbunden ist: das echte Token, die Erneuerung durch Sperren und Entsperren und
  die Reparatur des Anmeldepakets.
- Die Meldung über ein mehrmals gescheitertes Update auf einem Gerät, auf dem das wirklich passiert ist.
- Die Zustände *nicht begonnen*, *läuft* und *fehlgeschlagen* der Zeile *Secure-Boot-Zertifikate* sind nur mit simulierten Werten getestet.

## 3.1.6 (26.12.2026)

### Vor dem Update

1. **Das neue Erkennungsskript hochladen.** `SelfX-Service-3.1.6.Detection.ps1` aus dem Release (oder aus dem eigenen Build) zusammen mit
   dem Paket verwenden.

Der Fund hinter dieser Version wurde mit Claude Security gefunden und behoben.

### Dienst

- Ein angemeldeter Benutzer kann die SelfX-Aktionen eines Geräts nicht mehr stoppen, indem er `pwsh.exe` oder eine andere Datei von
  PowerShell 7 sperrt. Der Dienst hält diese Dateien jetzt zum Lesen offen, solange er läuft, und Windows lehnt eine solche Sperre ab.
  Was bleibt: Eine Datei, die schon vor dem Start des Dienstes gesperrt war, ist erst wieder frei, wenn das andere Programm sie schließt
  ([Architektur](docs/de/Architecture.md#bekannte-grenzen-dateien-die-jeder-benutzer-lesen-darf)).
- **Geändert:** Ein Update von PowerShell 7 mit seinem MSI stoppt den SelfX-Dienst kurz und startet ihn wieder. Windows muss dafür nicht
  neu starten. Eine SelfX-Aktion, die in diesem Moment als SYSTEM läuft, endet. Im Test unter Windows 11 25H2 lief der Dienst nach rund
  25 Sekunden wieder. Das Fenster und das Statussymbol bleiben offen und nutzen die alte PowerShell 7, bis sie neu geöffnet werden oder der
  Benutzer sich neu anmeldet.
- **Geändert:** Einstellungen von PowerShell 7 für das ganze Gerät in `powershell.config.json` (zum Beispiel `Set-ExecutionPolicy -Scope
  LocalMachine`) lassen sich nur schreiben, solange der SelfX-Dienst gestoppt ist. Gruppenrichtlinien wirken wie bisher
  ([Installation](docs/de/Installation.md#32-powershell-7-als-eigene-win32-app)).

### Nicht auf einem Gerät geprüft

- Das Update von PowerShell 7 bei laufendem SelfX-Dienst (7.6.10 auf 7.6.11, MSI still als SYSTEM installiert) wurde auf virtuellen
  Maschinen mit Windows 11 25H2 für ARM und Windows Server 2025 (x64) geprüft, ohne Fehler und ohne Neustart von Windows. Nicht geprüft:
  Windows 11 auf x64, das Update über Intune oder Microsoft Update und die Bedienung eines Fensters, das während des Updates offen blieb.

## 3.1.5 (25.12.2026)

### Vor dem Update

1. **Das neue Erkennungsskript hochladen.** `SelfX-Service-3.1.5.Detection.ps1` aus dem Release (oder aus dem eigenen Build) zusammen mit
   dem Paket verwenden.
2. **Intune Remediations:** das Erkennungsskript durch das neue `tools\Intune\Detect-SelfXHealth.ps1` ersetzen.
3. **Inventardatei für Log Analytics** (standardmäßig aus): Die Datei liegt jetzt unter
   `C:\Program Files\SelfXService.Inventory\SelfX.Inventory.json`. Das Dateimuster der Datensammlungsregel auf diesen Pfad ändern oder die
   neue `tools\Intune\SelfX-Inventory-DCR.json` verwenden. Bis dahin sammelt die Regel keine neuen Zeilen.
4. **`Uninstall.ps1 -RemoveLogs`** endet mit 1618 statt mit 0, wenn eine Datei im Datenordner in Benutzung bleibt. Der nächste Lauf
   beendet die Arbeit.

Die Sicherheitskorrekturen dieser Version wurden mit Claude Security gefunden und behoben.

### Dienst

- Ein angemeldeter Benutzer kann den Dienst nicht mehr warten lassen, indem er eine Datei oder einen Ordner, den jeder lesen darf
  (`pwsh.exe`, die Ordner darüber, `App`, `Config`), mit einem Oplock festhält. Der Dienst öffnet sie und liest ihre Rechte, ohne zu warten.
- Die Rechteprüfung der Ordner über der Installation und über PowerShell 7 lehnt auch ein Konto ab, das so einen Ordner löschen darf oder
  generischen Vollzugriff hat.
- Das tägliche Aufräumen alter Dateien löscht eine Datei nur, wenn niemand sonst sie offen hat, und bricht ein Löschen ab, das länger als
  2 Sekunden wartet.
- Ein Prüfungsname mit Steuerzeichen oder Zeilenumbrüchen wird abgelehnt. *Erneut prüfen* nimmt den letzten vollständigen Status nur, wenn
  in der letzten Minute eine vollständige Prüfung lief; vorher zählte auch die Prüfung einer einzelnen Zeile.
- **Geändert:** Die Inventardatei liegt in einem Ordner unter `Program Files`. Vorher konnte ein Standardnutzer auf einem Gerät ohne SelfX
  den Ordner in `ProgramData` anlegen und Zeilen schreiben, die der Sammler übernahm.

### Installation und Deinstallation

- `Install.ps1` prüft vor dem Stoppen des Dienstes, dass kein anderes Programm die Programmdatei der installierten Version festhält. Sonst
  endet es mit 1618, und die installierte Version läuft weiter.
- Die Arbeitsordner eines Updates geben Benutzern kein Recht. Ihre Leserechte bekommen sie erst nach dem Austausch und nach der Prüfung der
  Dateien.
- Der Rückweg startet den früheren Dienst auch dann, wenn sich seine Anmeldung nicht schreiben lässt; der nächste Lauf beendet den Rückweg.
- Die Verknüpfung wird in einem privaten Ordner geschrieben und dann an ihren Platz verschoben.
- **Geändert:** Nur SYSTEM und Administratoren können in das Ereignisprotokoll *SelfX* schreiben oder es leeren. Vorher konnte jeder
  angemeldete Benutzer Ereignisse unter dem Namen von SelfX schreiben.
- `Uninstall.ps1` nimmt das Löschwerkzeug aus der privaten Kopie und hat ein Zeitlimit für das Entfernen des Programmordners. Mit
  `-RemoveLogs` schützt und leert es den Datenordner auch dann, wenn ein Benutzer eine Datei darin festhält.

### Fenster und Statussymbol

- **Geändert:** Ein Fenster mit Administratorrechten öffnet Links, Seiten der Einstellungen-App und die E-Mail an den Support nur mit den
  normalen Rechten des angemeldeten Benutzers. Geht das nicht, öffnen sie sich nicht.
- **Geändert:** Das Statussymbol beendet sich sofort, wenn es mit Administratorrechten gestartet wird, die der Desktop nicht hat. Ein Fenster
  mit erhöhten Rechten startet es nicht mehr.
- Ein Fenster oder Statussymbol mit Administratorrechten lädt PowerShell-Module nur aus Ordnern, die nur Administratoren ändern können.
- Der Bericht der Geräteverwaltung kommt in einen Ordner, den nur dieser Benutzer und Administratoren öffnen können, und entsteht ohne
  `cmd.exe`.
- Der Bericht für den Support wird nur aus einem Ordner und einer Datei genommen, die SYSTEM oder Administratoren gehören, und nie über einen
  Link.
- Systeminformationen: Benutzername und Passwort in einer Proxy-Adresse werden ausgeblendet, egal welche Zeichen das Passwort enthält. Der
  CSV-Export macht auch eine Formel nach einem Trennzeichen innerhalb eines Werts zu reinem Text.

### Geräteprotokolle und Logs

- Der Sammler liest Protokolldateien und Absturzberichte mit einem Zeitlimit, Absturzberichte nur bis 64 KB und nie über einen Link. Eine
  festgehaltene oder vorbereitete Datei in `C:\Windows\Temp` stoppt den Bericht nicht mehr und bekommt ihn auch nicht.
- Der Bericht eines Benutzers führt nur die Sitzungen dieses Benutzers auf, verglichen über die SID.
- Der Benutzer darf den eigenen Berichtsordner erst lesen, wenn der Bericht fertig ist.
- Ein Protokoll des Geräts nimmt höchstens 10 MB am Tag auf; die letzte Zeile sagt es.

### Paket- und Intune-Werkzeuge

- `IntuneWinAppUtil.exe` läuft als private Kopie, deren Signatur direkt vor dem Start geprüft wird. Dateien neben dem Original, etwa eine
  `.config`-Datei, haben keine Wirkung.
- Der Paketassistent verschiebt sein Ergebnis nicht mehr in einen Ordner, den jemand anderes am Ausgabeort angelegt hat. Er bricht ab.
- `Detect-SelfXHealth.ps1` liest sein Intervall nur aus der privaten Kopie der Konfiguration.

### Tests und bekannte Grenzen

- Die Änderungen haben Tests in den Skripten des Repositorys. Die CI installiert, aktualisiert und entfernt SelfX auf einem Windows-Server-Runner
  und prüft dort jetzt auch die Rechte der installierten Ordner und des Ereignisprotokolls.
- **Nicht auf einem Gerät ausprobiert:** ein echter Standardnutzer, der bei einem Update oder einer Statusprüfung Dateien festhält, Links und
  E-Mail aus einem Fenster mit erhöhten Rechten, der Azure Monitor Agent mit dem neuen Pfad der Inventardatei.
- Weiter offen: Ein Benutzer, der `pwsh.exe` ohne Lesefreigabe offen hält, stoppt jede System-Aktion, und ein Benutzer, der eine Datei in
  `App` oder `Config` offen hält, stoppt das Update (1618). Siehe
  [Architektur](docs/de/Architecture.md#bekannte-grenzen-dateien-die-jeder-benutzer-lesen-darf).

## 3.1.4 (20.12.2026)

### Vor dem Update

1. **Das neue Erkennungsskript hochladen.** `SelfX-Service-3.1.4.Detection.ps1` aus dem Release (oder aus dem eigenen Build) zusammen mit
   dem Paket verwenden. Die Erkennung von 3.1.3 kennt den Ausweich-Datenordner nicht und liest die Dateilisten ohne Zeitlimit.
2. **Intune Remediations:** das Erkennungsskript durch das neue `tools\Intune\Detect-SelfXHealth.ps1` ersetzen. Es findet auch einen
   Ausweich-Datenordner.
3. **Fenster mit erhöhten Rechten:** Benutzer-Aktionen laufen nicht mehr mit Administratorrechten. Mit UAC aus, mit dem eingebauten
   Administrator ohne Administratorbestätigungsmodus oder als anderer Administrator als der angemeldete Benutzer starten sie nicht. SelfX
   dann ohne "Als Administrator ausführen" starten.
4. **`Uninstall.ps1 -RemoveLogs`** endet jetzt mit 1, wenn es den Datenordner nicht schützen kann, zum Beispiel wenn der Ordner einem
   anderen Konto gehört oder SelfX vorher ohne `-RemoveLogs` deinstalliert wurde.

Die Sicherheitskorrekturen dieser Version (die Abschnitte *Deinstallation* bis *Geräteprotokolle*) wurden mit Claude Security gefunden
und behoben.

### Abwesenheitsnotiz

- Neue Lösung *Abwesenheitsnotiz einrichten* (Kategorie Outlook): Sie öffnet die Seite für die automatischen Antworten des Postfachs im
  Browser des Nutzers. Der Nutzer meldet sich dort an und schaltet die Antwort ein; SelfX sieht weder die Anmeldung noch den Text. Die
  Bestätigung nennt auch *Datei* > *Automatische Antworten* im klassischen Outlook. Sie läuft als Nutzer, ohne den Dienst, und wird auch
  auf einem Terminalserver angeboten.
- Die Adresse ist die neue Einstellung `Link_OutOfOffice` in `Tool_Config.xml`. Sie ist **standardmäßig leer, die Lösung wird also nicht
  angezeigt**, bis du die https-Adresse deiner Seite einträgst (Exchange Online oder eigener Exchange-Server). So findest du sie:
  [Konfiguration](docs/de/Configuration.md#out-of-office). Die Adresse wird wie bei den anderen Link-Aktionen geprüft: nur https, kein
  Benutzername, keine Leerzeichen, höchstens 2000 Zeichen; alles andere blendet die Lösung mit einer Warnung im Protokoll aus.
- Eine Richtlinie kann die Adresse nicht setzen. Um die Lösung zu sperren, trage `D_Outlook_OutOfOffice` in die Richtlinie *Gesperrte
  Aktionen* ein.
- **Geändert für jeden Link von SelfX** (Support-Website, Herausgeber, Wiki, Link-Aktionen, Mailadressen des Hilfe-Fensters): Eine Adresse
  mit einem unsichtbaren, Format- oder Steuerzeichen oder einem Leerzeichen anderer Art (zum Beispiel einem geschützten Leerzeichen,
  einem Leerzeichen ohne Breite oder einem Zeichen, das die Leserichtung ändert) wird abgelehnt, auch im Hostnamen. Ein solcher Link wird
  nicht angezeigt. Vorher blieben einige dieser Zeichen im Hostnamen der geöffneten Adresse stehen.
- Firewall: ausgehend TCP 443 von den Geräten zum Mailserver oder zu Exchange Online (die Seite öffnet der Browser).
- Die Suche findet sie mit Wörtern wie *Abwesenheitsnotiz*, *Abwesenheitsassistent*, *automatische Antwort* und *Urlaub* in allen
  24 Sprachen. Ohne Adresse passt keine andere Lösung mit allen Wörtern zu einem dieser Begriffe; eine Suche mit mehreren Wörtern kann
  aber Lösungen zeigen, die zu einigen davon passen.
- Der Paket-Assistent fragt keine Link-Adressen ab (auch die beiden bisherigen nicht); trage die Adresse wie die anderen `Link_`-Werte
  in `Tool_Config.xml` ein.
- Getestet mit `Test-SupportLinks.ps1`, `Test-Policy.ps1`, `Test-Catalog.ps1`, `Test-GuidedStart.ps1`, `Test-LanguageFiles.ps1` und `Test-Disturb.ps1`.
  Nicht auf einem Gerät ausprobiert: das Öffnen einer echten Seite von Exchange Online oder eines eigenen Exchange-Servers, die Lösung auf
  einem Terminalserver.

### Tastaturlayout

- Neue Lösung *Die Tastatur schreibt falsche Zeichen* (zum Beispiel Y und Z vertauscht): SelfX stellt die Tastatur des Nutzers wieder auf
  das Layout der Windows-Anzeigesprache. Sie läuft als Nutzer, ohne den Dienst, und ändert nur das eigene Profil; es gibt sie auch auf
  dem Terminalserver.
- Ziel ist das erste Layout des Eintrags der Sprachliste, der zur Anzeigesprache gehört, egal welche Tastatur es ist (Deutsch (Schweiz)
  bleibt Deutsch (Schweiz), Englisch mit deutscher Tastatur bleibt deutsche Tastatur), sonst das Standardlayout der Sprache aus einer
  festen Tabelle. Layouts anderer Sprachen bleiben installiert. Steht schon alles richtig, ändert SelfX nichts.
- Nach der Änderung macht das Fenster das Layout zum aktiven der Sitzung, solange es vorne ist, für ein Layout wie `0407:00000407`
  (Sprache und Tastatur mit derselben ID). Gelingt das nicht, sagt das Ergebnis, dass die Einstellung geändert ist und Windows+Leertaste
  die Tastatur wechselt. Ein schon offenes Programm übernimmt das Layout eventuell erst nach einem Wechsel in sein Fenster.
- Das Modul International kommt nur aus dem Systemordner, und jeder genutzte Befehl muss das Cmdlet von Windows sein; ein Modul gleichen
  Namens in einem Modulordner des Nutzers wird nicht benutzt.
- Hat die IT die Spracheinstellungen festgelegt (Richtlinie *Sprachgruppenoptionen ausblenden*) oder lehnt Windows die Änderung ab, ändert
  SelfX nichts und sagt das. Ohne Anzeigesprache oder ohne Layout, das sich setzen lässt (zum Beispiel ein Eingabemethoden-Editor), ändert
  es ebenfalls nichts. Scheitert ein Schritt, setzt SelfX die Einstellungen von vorher wieder; gelingt auch das nicht, ist das Ergebnis
  ein Fehler und das Nutzerlog sagt es.
- Die Suche findet sie mit Wörtern wie *Tastatur falsch*, *Y und Z vertauscht* und *Tastaturlayout* in allen 24 Sprachen. Eine Suche nach
  einer Tastatur, die gar nicht geht, zeigt sie nicht zuerst.
- Zum Sperren `D_Device_KeyboardLayout` in der Richtlinie *Gesperrte Aktionen* eintragen.
- Getestet mit `Test-KeyboardLayout.ps1` (neu), `Test-NativeLoad.ps1`, `Test-GuidedRun.ps1`, `Test-GuidedStart.ps1` und `Test-Catalog.ps1`,
  mit einer simulierten Sprachliste; der Test des Moduls International liest in eigenen Prozessen nur die Sprachliste. Nicht auf einem
  Gerät ausprobiert: die Umstellung in einer echten Sitzung, ein Ersatzlayout (Dvorak), schon offene Programme, eine Richtlinie der IT,
  eine Terminalserver-Sitzung.
- Das Fenster liest die Sprachliste Eintrag für Eintrag. Windows gibt die Liste als ein Objekt zurück; bisher nahm das Fenster dieses
  ganze Objekt als ersten Eintrag, sodass eine erste Sprache ohne Layout das Layout der nächsten Sprache bekommen konnte. Auch der Test
  des Moduls International liest die Liste nach Einträgen und besteht mit mehr als einer Sprache.

### Deinstallation

- `Uninstall.ps1 -RemoveLogs` löscht `%ProgramData%\SelfXService` nicht mehr selbst, um den Ordner in einem zweiten Schritt neu anzulegen.
  Dazwischen konnte ein Standardnutzer den Ordner anlegen, offen halten und besitzen, und der Lauf endete trotzdem mit 0. Jetzt bleibt der
  Ordner bestehen: Er bekommt zuerst seinen endgültigen Besitzer und seine Rechte (nur SYSTEM und die Administratoren), dann wird alles darin
  gelöscht. Das Ergebnis ist wie bisher ein leerer Ordner, den nur SYSTEM und die Administratoren öffnen können.
- **Geändertes Verhalten:** Lässt sich der Ordner nicht schützen (zum Beispiel weil er einem anderen Konto gehört und in Benutzung ist), wird
  er nicht geleert, die Ausgabe nennt ihn und der Lauf endet mit 1 (bisher 0). Ein Eintrag, der im geschützten Ordner in Benutzung bleibt,
  wird wie bisher genannt; der Exitcode ändert sich dadurch nicht.
- Getestet mit `Test-Uninstall.ps1` (mit einem Ersatz für den Lösch-Helfer) und `Test-SafeDelete.ps1`. Nicht auf einem Gerät ausprobiert:
  `-RemoveLogs` unter Intune, von Hand als Administrator und mit einem Nutzer, der den Ordner während der Deinstallation anlegt. In der
  Windows Sandbox als SYSTEM ausprobiert: `-RemoveLogs` bei installiertem SelfX und ohne nutzbare .NET-Laufzeit.
- `-RemoveLogs` nach einer Deinstallation ohne diesen Schalter: Der Löschhelfer ist mit dem Programmordner weg, deshalb bleibt der Datenordner
  unangetastet. Die Ausgabe sagt jetzt, dass der Helfer fehlt und wie sich der Ordner leeren lässt (erneut installieren und mit `-RemoveLogs`
  deinstallieren oder als Administrator löschen). Bisher sprach sie von einem Problem mit Besitzer und Rechten des Ordners. Der Exitcode bleibt 1.

### Erkennung

- Ein angemeldeter Nutzer kann das Ergebnis der Erkennung (`Detection.ps1`) nicht mehr bestimmen. Jeder Nutzer darf `App\SelfX.Code.json`
  und `Config\SelfX.Config.json` lesen und konnte daher eine der beiden Listen offen halten, sperren oder ein Oplock darauf setzen. Die
  Erkennung meldete SelfX dann als nicht installiert (Intune oder Configuration Manager installierten es immer wieder neu) oder wartete ohne
  Ende. Jetzt liest sie diese beiden Listen mit einer Zeitgrenze von 10 Sekunden. Eine Liste, die nach 3 Versuchen noch belegt ist oder
  nicht rechtzeitig gelesen wird, wird über ihre private Kopie in `System` beurteilt, die Nutzer nicht öffnen können und die dann dieselbe
  Größe haben muss. Die privaten Kopien und jeder andere Lesefehler werden wie bisher behandelt.
- Geändertes Verhalten: Eine Liste in `App` oder `Config`, die ein anderes Programm belegt oder deren Lesen länger als 10 Sekunden dauert,
  bedeutet nicht mehr „nicht installiert“, wenn ihre private Kopie in Ordnung ist und dieselbe Größe hat; die Erkennung schreibt dazu eine
  Zeile in ihr Protokoll. Ein Lauf der Erkennung dauert etwas länger, weil die beiden Listen in einem eigenen Runspace gelesen werden. Die
  Korrektur wirkt nur mit dem neuen Erkennungsskript: Lade `SelfX-Service-<Version>.Detection.ps1` aus dem Build zusammen mit dem Update hoch.
- Neue Prüfungen in `Test-Detection.ps1`: eine Liste ohne Lesefreigabe offen gehalten, mit gesperrtem Bereich und unter einem Oplock, das
  nie freigegeben wird; eine belegte private Kopie; eine Liste ohne Leserecht. Nicht auf einem Gerät ausprobiert: eine Sperre oder ein
  Oplock eines Standardnutzers während eines echten Laufs der Erkennung durch Intune oder Configuration Manager.

### Dienst und Sicherheit

- Das tägliche Aufräumen alter Geräteprotokoll-Berichte (`%ProgramData%\SelfXService\Reports`, Berichte älter als 7 Tage) läuft nicht mehr
  im Thread der Zustandsprüfung im Hintergrund, und der Dienst wartet auf jeden Ordner eines Nutzers höchstens 60 Sekunden. Vorher konnte ein
  Nutzer, der einen eigenen alten Bericht so offen hielt, dass sein Löschen warten musste (ein Oplock, den das Programm nie freigibt), diesen
  Thread bis zum Neustart des Dienstes anhalten: keine Zustandsprüfung im Hintergrund, keine Prüfung der Rechte des Datenordners und der
  .NET-Laufzeit, kein Aufräumen von Protokollen und Lauf-Dateien und kein Neustart für ein .NET-Update. Ein Nutzer, der seinen Berichtsordner
  ohne Freigabe offen hielt, beendete das Aufräumen aller Ordner danach, jeden Tag, solange er den Ordner hielt.
- Jetzt bleibt ein solcher Ordner liegen, und die anderen Ordner werden aufgeräumt. Solange das Aufräumen dieses Ordners noch wartet, lassen
  spätere Läufe nur diesen Ordner aus; gibt das Programm den Bericht frei, wird das wartende Aufräumen fertig. Blieben Ordner liegen, bekommt
  `SelfXService.log` je Lauf eine Zeile mit ihrer Zahl. Ein Bericht oder Ordner, der ohne ein solches Warten in Gebrauch ist (zum Beispiel in
  einem Programm offen, das ihn nicht freigibt), bleibt ebenfalls bis zu einem späteren Tag liegen.
- Geändert: Das Aufräumen öffnet die Ordner und Berichte über Handles, ohne einem Link zu folgen, wie die anderen Aufräumarbeiten des Dienstes.
  Ein schreibgeschützter Bericht bleibt wie bisher liegen.
- Getestet mit `Test-ServicePipe.ps1` (ein Bericht mit einem Read-Handle-Oplock, ein Ordner ohne Freigabe offen, ein schreibgeschützter
  Bericht) und `Test-SafeDelete.ps1`. Nicht auf einem Gerät ausprobiert.

### Teams

- *Teams funktioniert nicht richtig* (`SelfX_Teams_ResetCache.ps1`) und der Neustart von Teams (`SelfX_Teams_Reboot.ps1`) starten das
  klassische Teams nur noch aus seinem eigenen Programm neu: `Microsoft\Teams\current\Teams.exe` unter Programme (Program Files) oder im
  Profil (`%LOCALAPPDATA%`). Vorher starteten sie jedes Programm neu, das in der Sitzung unter dem Namen Teams lief, und jedes Konto, das
  dort ein Programm starten kann, kann seinem Programm diesen Namen geben. Ein solches Programm wird jetzt geschlossen, aber nicht neu
  gestartet (eine Warnung im Nutzerprotokoll); stattdessen startet das neue Teams über seine App-ID, wenn es installiert ist.
- **Geändert:** Läuft das Fenster mit erhöhten Rechten (zum Beispiel ein Administrator, der in der Sitzung eines Nutzers hilft), wird das
  klassische Teams des Profils geschlossen, aber nicht neu gestartet, denn das Konto kann diese Datei ohne erhöhte Rechte ändern. Ein
  klassisches Teams unter Programme wird weiter neu gestartet. Das neue Teams ist nicht betroffen.
- Getestet mit `Test-OfficeHelper.ps1` und `Test-Scripts.ps1`. Nicht auf einem Gerät ausprobiert: ein echtes klassisches Teams, ein Fenster
  mit erhöhten Rechten in der Sitzung eines anderen Nutzers.

### Weitere Korrekturen aus der Sicherheitsprüfung

- **Update der Dienstregistrierung:** `Install.ps1` löscht den Dienst `SelfXService` nicht mehr und legt ihn neu an, wenn Pfad, Konto oder
  Typ abweichen. Der Dienst wird angehalten und an Ort und Stelle geändert (`Win32_Service.Change`); bei der Einstellung `Default` wird
  `RequiredPrivileges` entfernt, und vor dem Start wird die Registrierung noch einmal gelesen. Bisher konnte ein Standardbenutzer mit
  einem offenen Handle auf den Dienst diesen "zum Löschen markiert" halten; Update und Rückweg scheiterten dann ohne startfähigen Dienst.
  **Geändert:** Schlägt die Änderung fehl, bleibt der alte Dienst registriert und nutzbar; die Logzeile lautet "changed in place" statt
  "registered".
- **Neuaufbau des Suchindex:** Die Zeile *Suchindex* des Gerätestatus und `SelfX_Search_ResetIndex.ps1` messen nur noch den
  `SearchIndexer.exe`, den der Dienst `WSearch` ausführt (Prozess-ID vom Dienststeuerungs-Manager, Sitzung 0). Bisher konnte ein Benutzer
  ein eigenes Programm namens SearchIndexer starten und SYSTEM den Index neu aufbauen lassen. Ist der Dienstprozess nicht zu finden, ist
  der Wert *Unbekannt*.
- **Bericht der Geräteprotokolle als SYSTEM:** Kann die Berichtsdatei nicht angelegt werden, hört der Sammler an dieser Stelle auf. Er setzt
  keine Rechte mehr über den Namen auf eine Datei oder einen Link in `C:\Windows\Temp`, die ein Benutzer dort abgelegt haben kann; die
  Rechte eines neuen Berichts werden beim Anlegen und noch einmal über dasselbe Handle gesetzt.
- **Aufräumen alter Berichte in der Aktion Geräteprotokolle:** Ein alter Bericht oder Berichtsordner, den ein Benutzer offen hält, lässt
  die Aktion nicht mehr für alle anderen Benutzer scheitern. Der Eintrag wird übersprungen und gezählt; die Sammlung läuft weiter.
- Getestet mit `Test-InstallBinaries.ps1`, `Test-HealthStatus.ps1`, `Test-Scripts.ps1`, `Test-CollectorOutput.ps1` und
  `Test-DeviceLogs.ps1` (mit Ersatzfunktionen). Nicht auf einem Gerät ausprobiert: ein Update, während ein
  Benutzer ein Handle auf den Dienst hält, ein echtes `Win32_Service.Change`.

### Benutzer-Aktionen laufen nie mit erhöhten Rechten

- Startet ein Administrator SelfX mit "Als Administrator ausführen", laufen Benutzer-Aktionen (Katalogeinträge mit `Context` = `User`,
  zum Beispiel die Aktionen für Browser und Teams) und der Benutzerteil von
  *Speicher freigeben* jetzt mit den normalen, nicht erhöhten Rechten desselben Benutzers. Bisher liefen sie mit Administratorrechten. Diese
  Skripte arbeiten auf Pfaden, die nicht erhöhte Programme desselben Kontos ändern können (Umgebungsvariablen wie `TEMP` und
  `LOCALAPPDATA` in `HKCU\Environment`, Links im Profil); ein solches Programm konnte einen erhöhten Lauf also etwas löschen oder starten
  lassen, an das es selbst nicht herankam.
- Das Fenster nutzt dafür das Token der Desktop-Shell (Explorer) desselben Benutzers und derselben Sitzung. **Geändertes Verhalten:**
  Geht das nicht, startet die Benutzer-Aktion nicht (Ergebnis *nicht gestartet*, eine Warnung im Benutzerprotokoll). Das passiert, wenn
  SelfX erhöht als anderer Administrator als der angemeldete Benutzer läuft, wenn UAC aus ist oder beim eingebauten Administrator ohne
  Administratorgenehmigungsmodus, und wenn keine Desktop-Shell läuft. Starte SelfX dann ohne "Als Administrator ausführen". Ein nicht
  erhöhtes Fenster startet Benutzer-Aktionen wie bisher. System-Aktionen sind nicht betroffen.
- Getestet mit `Test-UI.ps1` (statische Prüfungen und ein Ersatz für die Prüfung der Erhöhung). Nicht auf einem Gerät ausprobiert: ein
  erhöhtes Fenster mit einer echten Benutzer-Aktion, UAC aus, das Fenster eines anderen Administrators in der Sitzung eines Benutzers.

### Installation und Deinstallation unter der Installationssperre

- Ein angemeldeter Benutzer kann `Install.ps1` und `Uninstall.ps1` nicht mehr endlos warten lassen. Beide halten während des Laufs die
  Installationssperre; ein Lauf, der wartet, blockiert also jede weitere Installation, jedes Update und jede Deinstallation.
- Der Lösch-Helfer von `SelfXService.exe` (`/securedata:`, `/cleandata:`, `/removetree:`) beendet sich nach 5 Minuten selbst. Bisher hielt
  ihn ein eigener Bericht in `Reports\<SID>`, auf dem der Benutzer einen Oplock hielt und nie freigab, dauerhaft auf. **Geändert:** Passiert
  das bei der Vorbereitung des Datenordners, endet `Install.ps1` mit 1618 (Intune versucht es später erneut), statt zu warten. Gibt ein
  Programm die Datei rechtzeitig frei, ändert sich nichts.
- `Install.ps1 -ConfigOnly` und das Update nehmen den Lösch-Helfer und seine Liste aus der privaten Kopie `System\App`, `Uninstall.ps1`
  liest `Tool_Config.xml` zuerst aus `System\Config`. Benutzer können diese Kopien nicht öffnen und also auch nicht festhalten.
- Ein Ordner `Reports\<SID>`, den sein Benutzer nur lesen darf und ohne Freigabe offen hält, stoppt nicht mehr jede Installation und jedes
  Update. Er bleibt und wird genannt, wie ein Ordner, den ein Benutzer ändern darf.
- Getestet mit `Test-ExitCodes.ps1` (ein Ersatz für den Helfer) und `Test-SafeDelete.ps1` (ein ohne Freigabe gehaltener Ordner; braucht
  den gebauten Helfer). In der Windows Sandbox als SYSTEM ausprobiert: ein Update, während ein Standardbenutzer einen eigenen Bericht mit
  einem Read-Handle-Oplock hielt (Exitcode 0, der Bericht blieb). Nicht auf einem Gerät ausprobiert: ein echter Oplock eines Benutzers
  während einer Installation durch Intune.

### Datenordner, den ein anderes Konto hält

- Ein Standardbenutzer konnte `%ProgramData%\SelfXService` vor der Installation anlegen und damit jede Installation und den Umzug aus
  den alten Ordnern scheitern lassen: indem er den Ordner offen hielt, ihm Regeln gab, die SYSTEM aussperren, oder ihn mit einem zu tiefen
  Baum füllte. Jetzt lässt `Install.ps1` so einen Ordner in Ruhe und legt seinen Datenordner als `%ProgramData%\SelfXService.<32 Zeichen>`
  an (ein zufälliger Name, den niemand vorher kennen kann). Den Namen vermerkt es in `HKLM\SOFTWARE\SelfX\Service` (Wert `DataFolder`,
  nur SYSTEM und Administratoren können ihn ändern).
- Der Dienst, die Skripte, die Erkennung (`Detection.ps1`), die Aktion Geräteprotokolle und das Erkennungsskript für Intune Remediations
  (`tools\Intune\Detect-SelfXHealth.ps1`) nehmen den Ordner aus diesem Wert, und zwar nur, solange der Schlüssel geschützt ist und der
  Name genau diese Form hat. Sonst nutzen sie wie bisher `%ProgramData%\SelfXService`. Ein späteres Update bleibt beim gewählten Ordner.
- **Geändertes Verhalten:** Auf so einem Gerät liegen Protokolle, Cache, Berichte und Inventardatei im anderen Ordner; die
  Datensammlungsregel `SelfX-Inventory-DCR.json` sammelt die Inventardatei dort nicht. Lade das neue
  `SelfX-Service-<Version>.Detection.ps1` und das neue `Detect-SelfXHealth.ps1` hoch. `Uninstall.ps1` lässt den Ordner wie bisher stehen (mit
  `-RemoveLogs` leer und geschützt) und behält den Schlüssel nur mit dem Wert `DataFolder`, solange der Ordner existiert. So nutzt eine
  neue Installation diesen Ordner wieder, statt ihn verwaist liegen zu lassen.
- Getestet mit `Test-Detection.ps1` (derselbe Block in allen Lesern) und `Test-InstallBinaries.ps1` (Veröffentlichen in einem
  Testschlüssel). In der Windows Sandbox als SYSTEM ausprobiert: eine Installation, während ein Standardbenutzer `%ProgramData%\SelfXService`
  hielt (Ausweichordner, Dienst, Pipe und Erkennung), ein Update und eine Neuinstallation, die denselben Ordner nutzen. Nicht auf einem
  Gerät ausprobiert: die Aktionsskripte im Ausweichordner.

### Geräteprotokolle: Teams-Installationsprotokolle mit Zeitlimit

- Der Abschnitt der Teams-Installationsprotokolle im Bericht der Geräteprotokolle (`Collect-DeviceLogs.ps1`, läuft als SYSTEM) durchsucht
  `C:\Windows\Temp` und andere Ordner, in denen Benutzer Dateien anlegen oder lesen können. Hielt ein Benutzer so eine Datei mit einem
  Oplock fest, den er nie freigab, wartete die Sammlung und mit ihr der einzige Aktionsplatz des Dienstes bis zum Zeitlimit der Aktion
  (30 Minuten). Jetzt läuft dieser Abschnitt für sich und wird nach 120 Sekunden mit einer Zeile im Bericht ausgelassen; der Rest des
  Berichts wird wie bisher gesammelt.
- Getestet mit `Test-UserView.ps1` (statische Prüfungen). Nicht auf einem Gerät ausprobiert: ein echter Oplock während einer Sammlung.

### Statussymbol nach der Installation

- Die Installation wartet nicht mehr auf das Statussymbol. Install.ps1 startet das Statussymbol in den Sitzungen der angemeldeten
  Benutzer. Bisher hielten das Statussymbol und seine PowerShell die Ausgabedatei oder Pipe des aufrufenden Skripts offen (zum
  Beispiel das Protokoll eines Intune- oder SCCM-Wrappers). Ein Wrapper, der auf das Ende dieser Ausgabe wartet, wartete dann, bis das
  Statussymbol geschlossen wurde, und seine Protokolldatei blieb in Benutzung. Das Statussymbol startet jetzt ohne die
  Standard-Handles des Installers.
- Getestet mit `Test-InstallBinaries.ps1` und mit einer Installation als SYSTEM in der Windows Sandbox (Wrapper mit einer Datei und
  mit einer Pipe für die Ausgabe). Nicht auf einem Gerät ausprobiert: eine echte Installation über Intune oder SCCM.

### Bekannte Grenzen

- Zwei Grenzen der Verfügbarkeit, die jeder Benutzer auslösen kann, sind beschrieben und noch nicht geschlossen: Ein Benutzer, der
  `pwsh.exe` von PowerShell 7 ohne Lesefreigabe offen hält, stoppt jede System-Aktion, und ein Benutzer, der eine Datei in `App` oder
  `Config` offen hält, stoppt das Update (1618) und kann dessen Rückweg stoppen. Siehe
  [Architektur](docs/de/Architecture.md#bekannte-grenzen-dateien-die-jeder-benutzer-lesen-darf).

## 3.1.3 (09.12.2026)

### Vor dem Update

1. **Erst die .NET 10 Runtime, dann SelfX.** Die Programme bringen keine .NET-Laufzeit mehr mit. Die Geräte brauchen die .NET 10 Runtime (x64), 10.0.16
   oder einen neueren 10.0-Patch, maschinenweit. Verteile sie als eigene Win32-App und als Abhängigkeit von SelfX
   ([Installation, 3.3](docs/de/Installation.md#33-net-10-runtime-als-eigene-win32-app)) und schalte Microsoft Update oder WSUS dafür ein. Ohne sie ändert das
   Update nichts (Exitcode 1618), und die installierte Version läuft weiter. App Control und AppLocker mit DLL-Regeln müssen die von Microsoft
   signierten Dateien der Laufzeit zulassen.
2. **`Support_Teams` entfällt.** SelfX öffnet keinen Teams-Chat mehr. Entferne die Einstellung aus deiner `Tool_Config.xml`. Ein Wert,
   der dort bleibt, wird ignoriert, mit einer Warnung je Start im Nutzerlog.
3. **Antwortdateien des Paket-Assistenten:** Lösche die Zeile `SupportTeams`, wenn sie einen Wert hat; der Assistent bricht bei einer
   solchen Datei ab. Eine leere Zeile überspringt er.
4. **Richtlinie *Support in Teams*:** Setze sie auf *Nicht konfiguriert*, bevor du die administrativen Vorlagen (`SelfX.admx`,
   `SelfX.adml`) tauschst. Sonst bleibt der Wert in `HKLM\SOFTWARE\Policies\SelfX` stehen. SelfX ignoriert ihn und nennt ihn im Log.
5. **Regeln mit dem alten Pfad.** Das Programm zieht von `%ProgramFiles%\SelfX` nach `%ProgramFiles%\SelfXService` um, die Daten von
   `%ProgramData%\SelfX` nach `%ProgramData%\SelfXService`. Stelle jede Regel, die den alten Pfad nennt, vor dem Rollout dieser Version auf
   den neuen um: ASR-Ausnahmen, Pfadregeln in AppLocker und App Control, die veröffentlichte Anwendung auf Terminalservern, die
   Datensammlungsregel des Inventars und das Erkennungsskript für Intune Remediations. Eine Regel mit dem alten Pfad kann SelfX nach dem
   Update blockieren. Angeheftete Verknüpfungen in der Taskleiste müssen Nutzer neu anheften. Zurück auf eine ältere Version geht nur nach
   einer Deinstallation mit dem neuen `Uninstall.ps1`.

### .NET-Laufzeit

- `SelfXService.exe` und `SelfX.exe` nutzen die .NET 10 Runtime des Geräts. Ein Sicherheitsupdate von .NET kommt über Microsoft Update oder WSUS und braucht kein
  neues SelfX-Paket. SelfX lädt die Laufzeit nicht herunter und installiert sie nicht. In den Programmen steckt nur noch der native
  Starter von .NET; er wird mit einer neuen SelfX-Version erneuert.
- `Install.ps1` prüft die Laufzeit, bevor es etwas ändert: Version, Standardordner, Rechte (nur SYSTEM, Administratoren und TrustedInstaller dürfen sie
  ändern), kein Link, und ein Start des geprüften Programms damit. Fehlend oder zu alt: Exitcode 1618. Unsicher, in einem anderen Ordner
  oder nicht nutzbar: Exitcode 1. `-ConfigOnly` prüft dasselbe.
- `Detection.ps1` meldet SelfX als nicht installiert, solange die Laufzeit fehlt; Intune installiert es dann zusammen mit seiner Abhängigkeit neu.
- `Uninstall.ps1` läuft auch ohne die Laufzeit: Dienst, Registrierung und Programm werden entfernt, `%ProgramData%\SelfXService` bleibt mit seinen Rechten stehen
  (Exitcode 0). Die Laufzeit entfernt es nie.
- Der Dienst nennt seine Laufzeit in `SelfXService.log`. Ist ein neuerer 10.0-Patch installiert, startet er sich selbst neu, sobald nichts läuft und niemand
  wartet, höchstens einmal je Version und Tag. Ein Fenster, das auf seinen Platz wartet, versucht es von selbst erneut.
- Variablen, die ein .NET-Programm beeinflussen (`DOTNET_*`, `CORECLR_*`, `COMPlus_*`, `COREHOST_*`), erreichen weder den Helfer noch die Skripte, die der Dienst startet.
- `SelfX.exe` zeigt kein Fehlerfenster, wenn die Laufzeit fehlt; es endet sofort.
- Der Dienst prüft die Rechte der Laufzeit, mit der er läuft, beim Start und alle 5 Minuten. Solange Nutzer sie ändern dürfen, startet er keine Aktion und
  keine Prüfung als SYSTEM (Grundcode R43, Ereignis 4021). Auch ein Ordner über der Laufzeit, den Nutzer löschen dürfen, gilt als unsicher.
- Eine Maschinenvariable `DOTNET_ROLL_FORWARD`, `DOTNET_ROLL_FORWARD_TO_PRERELEASE` oder `DOTNET_ROLL_FORWARD_ON_NO_CANDIDATE_FX` mit einem anderen Wert
  als `LatestPatch` beendet `Install.ps1` mit Exitcode 1, und der Dienst startet sich für einen neuen Patch nicht selbst neu, solange sie gesetzt ist. Ein
  Start mit einer Laufzeit, die der Dienst nicht annimmt, schreibt Ereignis 4023.
- Ändert der Neustart für einen neuen Patch nichts (eine Installation hält die Sperre), ist der Dienst sofort wieder frei und versucht es später. Startet
  der Dienst nach dem Neustart nicht wieder, wird Ereignis 4022 geschrieben. Eine Sperrdatei, die ein Stromausfall hinterlassen hat, hält den Neustart
  nicht mehr auf.
- `Uninstall.ps1` nimmt die Sperre von `Install.ps1`: Während eine Installation oder ein Neustart des Dienstes läuft, ändert es nichts und endet mit
  1618. Ohne Laufzeit entfernt es einen Arbeitsordner eines unterbrochenen Updates nur, wenn jeder Eintrag darin so ist, wie die Installation ihn
  anlegt; ein Eintrag in Benutzung beendet den Lauf mit 1618.
- Hält `Install.ps1` an, weil die Laufzeit fehlt, steht die Zeile auch in `Install.log`, aber nur, solange `%ProgramData%\SelfXService` geschützt ist.
- Die Dokumentation installiert PowerShell 7 mit `USE_MU=1`; Microsoft Update oder WSUS aktualisiert es dann ebenfalls. Geräte mit `USE_MU=0` brauchen dafür eine
  neue Installation.
- Getestet mit `Test-DotNetRuntime.ps1`, `Test-ServicePipe.ps1` und auf einem Windows-Server-Runner der CI mit dem echten Dienst und dem echten `Install.ps1` dieses Builds (nur die Kopie von 3.1.2 liest den Desktop des Servers unter seinem echten Namen): dem Update von 3.1.2, dem Rückweg, einem
  neueren Patch (Kopie des Laufzeitordners) und der Deinstallation ohne die Laufzeit. Nicht auf einem Gerät probiert: Windows 11 ohne .NET über Intune,
  Autopilot, ein echtes .NET-Update über Microsoft Update oder WSUS, App Control und AppLocker, ARM64. Der CI-Job prüft auch eine Laufzeit, die Nutzer
  ändern dürfen (Ereignis 4021), und eine Deinstallation bei gehaltener Sperre; nicht auf einem Gerät probiert: beides, Ereignis 4022 und Ereignis 4023.

### Fenster

- Das Hilfe-Fenster öffnet keinen Teams-Chat mehr. Die Reparaturaktionen für Teams bleiben, wie sie sind.
- Neu: Das Hilfe-Fenster kann einen Support-Agenten öffnen, einen automatischen Assistenten in Microsoft 365 Copilot (*Agent öffnen*).
  Der Agent nimmt das Anliegen auf und gibt es an die Admingruppe weiter, und ein Admin meldet sich beim Nutzer. Das wird im Agenten
  eingerichtet. SelfX öffnet ihn nur und sendet keinen Text und keine Gerätedaten.
- `Support_Agent` nimmt nur die Agent-ID; den Link baut SelfX selbst. Standard ist aus. Ohne gültige ID gibt es keine Zeile. Auf einem
  Terminalserver wird der Agent nie angeboten.
- Klick und Fehlstart stehen im Nutzerlog, ohne die Agent-ID und den Link. Lässt sich der Agent nicht öffnen, sagt das die Zeile.
- Getestet mit `Test-SupportLinks.ps1`, `Test-UI.ps1` und `Test-LanguageFiles.ps1`. Nicht auf einem Gerät probiert: ein echter Agent
  (Browser und Copilot-App), ein nicht freigegebener Agent, die Zeile mit Narrator und bei 200 % Textgröße, ein Terminalserver.
- *Systeminformationen*, Zeile *Netzlaufwerke*: Zu den Buchstaben gehören jetzt auch gemerkte Laufwerke, die nicht verbunden sind; sie
  sind mit *nicht verbunden* gekennzeichnet (nicht, wenn SelfX als Administrator läuft). Neue
  Einstellung `SystemInfo_Drive_Paths` (Standard aus): Die Zeile zeigt auch den Netzwerkpfad, auch bei Laufwerken aus einer
  Gruppenrichtlinie.
- Neue optionale Stufe im Verbindungstest, Standard aus (`Drives` in `Network_Test_Config.xml`): SelfX prüft für jedes Netzlaufwerk, ob
  sein Dateiserver auf TCP 445 erreichbar ist. Es baut die Verbindung nur auf und schließt sie: keine Anmeldung, kein NTLM, keine
  SMB-Sitzung, kein Zugriff auf eine Freigabe oder Datei. Die Firewall muss ausgehend TCP 445 zu den Dateiservern erlauben.
- Die Stufe spricht WebDAV-Laufwerke (`@` im Servernamen oder Ordner `DavWWWRoot`) und Pfade der eigenen Domäne (DFS) nie an. Einen
  DFS-Pfad zeigt sie als *nicht geprüft*, nicht als Fehler. Sie hält das Zeitlimit des ganzen Laufs ein.
- Gespeicherte Zeilen mit Servernamen erscheinen nicht mehr, wenn ihre Einstellung ausgeschaltet wurde.
- Das Ticket nennt diese Server nur als `<server 1>`, `<server 2>`. Bei Laufwerken von SSHFS-Win und Pfaden mit einem `@` hinter dem
  Server zeigt es nur den Buchstaben. SSHFS-Win-Laufwerke spricht SelfX nie an. Der Text für Copilot Chat enthält keine Netzlaufwerke; der Name eines
  dieser Server in der Beschreibung wird zu `<server n>`, ein Netzwerkpfad zu `<share>`, auch mit Umlauten im Servernamen. Ein Alltagswort wie `mail` bleibt stehen, wenn ein Server so heißt. Auf einem Terminalserver gibt es Pfade und Prüfung nur für Administratoren mit
  erhöhten Rechten.
- `SelfXNative.dll` hat einen weiteren Aufruf, `GetDriveRemoteName` (`WNetGetConnectionW`): Er liest Zustand und Pfad eines
  Laufwerksbuchstabens aus Windows. Gebaut mit `Build-SelfXBinaries.ps1` und getestet mit `Test-NativeLoad.ps1`, `Test-ServicePipe.ps1`,
  `Test-SafeDelete.ps1` und `Test-InstallBinaries.ps1`.
- Getestet mit `Test-NetworkMeasure.ps1`, `Test-HealthStatus.ps1`, `Test-CopilotPrompt.ps1`, `Test-GuidedRun.ps1`, `Test-NativeLoad.ps1` und
  `Test-LanguageFiles.ps1`. Nicht auf einem Gerät probiert: Laufwerke aus einer Gruppenrichtlinie, ein echter Dateiserver in einer Domäne
  und über ein VPN, ein DFS-Pfad mit laufendem und ausgeschaltetem Zielserver, die neue Stufe mit Narrator und bei 200 % Textgröße, ein
  Terminalserver, ein Laufwerk von SSHFS-Win. Ebenfalls nicht probiert: ob Windows selbst das Netz nutzt, wenn SelfX Liste und Pfade der Laufwerke liest (verbunden,
  getrennt, WebDAV mit dem Dienst WebClient); ein Netzwerk-Mitschnitt gehört zu den manuellen Tests.
- Der Platzhalter der Suche (mit *Strg+F*) und der Name des Knopfs, der die Suche leert, erschienen in 22 Sprachen auf Englisch. Sie
  kommen jetzt aus der Sprachdatei. Getestet mit `Test-LanguageFiles.ps1` und `Test-UI.ps1`.
- Geändertes Verhalten: Lässt sich der Gerätestatus nicht lesen (der Dienst antwortet nicht), zeigt das Fenster nur noch „Der SelfX-Dienst
  läuft nicht“ und darunter nicht mehr den technischen Fehlertext von .NET. Der Fehlertext steht im Nutzerlog, beim minütlichen Lesen des
  Status einmal je Text. Getestet mit `Test-HealthStatus.ps1`; vor der Änderung auf einem Gerät gesehen.
- *Dein Gerät ist langsam* nannte mehr freigegebenen Platz, als das Laufwerk gewann. Eine Datei in `TEMP`, die ein laufendes Programm offen hält,
  wird gelöscht, aber Windows gibt ihren Platz erst frei, wenn das Programm sie schließt. Eine solche Datei zählt nicht mehr mit. Getestet mit
  `Test-Scripts.ps1`; die Ursache wurde auf einem Gerät gemessen (400 MB gezählt, nichts frei, bis das Programm die Datei schloss).
- Die Zeit der gespeicherten Systeminformationen und das Ende der Pause nach dem Neuaufbau der Suche nennen jetzt immer das Datum. Vorher lasen
  sich Spanisch, Italienisch, Portugiesisch, Französisch und Türkisch falsch, weil ihre Wörter nur zu einer Uhrzeit oder nur zu einem Datum
  passten. Zeiten folgen wie bisher dem Regionsformat von Windows. Getestet mit `Test-HealthStatus.ps1` und `Test-LanguageFiles.ps1`.

### Druckerwarteschlange

- Neue Lösung *Der Drucker druckt nicht oder ein Druckauftrag hängt*: SelfX stoppt den Druckdienst, löscht die wartenden Druckaufträge des
  Geräts und startet den Dienst wieder. Alle wartenden Aufträge gehen verloren, auch die anderer Nutzer; das sagt die Bestätigung.
- Ein normaler Nutzer kann sie nicht starten, solange ein anderer Nutzer angemeldet ist (aktive oder getrennte Sitzung). Auf einem
  Terminalserver gibt es sie nicht.
- Ist der Druckdienst deaktiviert oder nicht vorhanden, ändert SelfX nichts und sagt *Gerade nicht möglich*. Bei einem anderen Spool-Ordner
  startet es nur den Dienst neu. Ein Dienst, der nicht anhält, wird nie hart beendet.
- Gelöscht werden nur Auftragsdateien direkt im Spool-Ordner von Windows, durch den neuen Modus `/cleanspool` von `SelfXService.exe`: ohne
  Pfadargument, über Handles und ohne einem Link zu folgen. Das Protokoll enthält nur Zahlen und Zustände.
- Ein Programm, das eine Auftragsdatei hält, kann das Löschen höchstens 75 Sekunden aufhalten. Danach startet der Druckdienst wieder, einzelne
  Aufträge können bleiben.
- Beendet das Zeitlimit die Aktion, sagt das Fenster, dass der Druckdienst einen Neustart des Geräts brauchen kann, und bietet einen neuen Versuch an.
- Die Suche findet sie mit Wörtern wie *Drucker druckt nicht*, *Druckauftrag hängt* und *Druckerwarteschlange*. In zehn Sprachen heißt das
  häufige Problem zum Drucker jetzt nur noch *Drucker* und zeigt damit diese Lösung und die Aktualisierung der Firmeneinstellungen.
- Zum Sperren `D_Device_PrinterQueue` in der Richtlinie *Gesperrte Aktionen* eintragen.
- Getestet mit `Test-PrinterQueue.ps1` (neu), `Test-SafeDelete.ps1`, `Test-ServicePipe.ps1`, `Test-GuidedRun.ps1` und `Test-GuidedStart.ps1`, mit
  simulierten Diensten. Nicht auf einem Gerät ausprobiert: echte hängende Druckaufträge, ein deaktivierter Druckdienst, ein zweiter
  angemeldeter Nutzer, ein Druckdienst, der nicht anhält.

### Seiten der Windows-Einstellungen

- Sechs neue Lösungen öffnen eine Seite der Windows-Einstellungen und sagen in zwei, drei Sätzen, was dort zu tun ist: *Das Mikrofon geht
  nicht*, *Die Kamera geht in Apps oder im Browser nicht*, *Ein Bluetooth-Gerät verbindet sich nicht*, *Der Scanner fehlt oder wird nicht
  gefunden*, *Ein zweiter Monitor wird nicht erkannt* und *PIN vergessen, Fingerabdruck oder Gesicht geht nicht*. SelfX ändert selbst nichts.
- Neuer `Context` = `Settings` in `Issues_List.xml` mit dem Element `Settings`: Name einer Seite aus einer festen Liste im Code
  (`privacy-microphone`, `privacy-webcam`, `bluetooth`, `printers`, `display`, `signinoptions`). SelfX baut die Adresse selbst; der Katalog
  kann keine Adresse, kein Protokoll, keinen Parameter und kein Programm nennen. Jeder andere Wert blendet die Aktion aus, mit einer Warnung
  im Nutzerlog. `Script`, `Link`, `TimeoutSeconds`, `OtherSessions`, `Disruptive`, `Post_Action` und `Environment` sind dort nicht erlaubt.
- Die Seite öffnet sich nach der Bestätigung für den angemeldeten Nutzer, ohne Schritte und ohne Dienst. Das Ergebnis sagt *Seite geöffnet*,
  nie, dass das Problem gelöst ist. Lässt sich die Seite nicht öffnen, sagt das die Zeile.
- Eine Firma kann Seiten der Einstellungen-App sperren (*Sichtbarkeit der Einstellungsseiten*). Windows zeigt dann die Startseite; das
  Ergebnis sagt dem Nutzer, was zu tun ist, wenn die Seite fehlt (Hilfe und Support öffnen). SelfX liest diese Richtlinie nicht.
- Die Seite des Gerätestatus bleibt allein *Nach Updates suchen*. Die Kamera in Teams und *Kein Ton* behalten ihre Lösungen; die Suche
  zeigt sie zuerst.
- Auf einem Terminalserver nicht angeboten. Zum Sperren die Id in der Richtlinie *Gesperrte Aktionen* eintragen.
- Eine ältere Version von SelfX zeigt diese Lösungen mit einem von Hand kopierten Katalog an, aber *Starten* tut dort nichts. Ein
  Konfigurationspaket des Assistenten wird auf einer älteren Version abgelehnt, also auf einem Gerät, dessen installierter Code eine
  kleinere Versionsnummer hat als das Paket (`MinCodeVersion`).
- Getestet mit `Test-Catalog.ps1`, `Test-GuidedRun.ps1`, `Test-GuidedStart.ps1`, `Test-Policy.ps1`, `Test-ServicePipe.ps1` und
  `Test-LanguageFiles.ps1`. Noch nicht auf einem Gerät ausprobiert: die sechs Seiten auf Windows 11 25H2 und 26H2, eine per Richtlinie gesperrte
  Seite, Tastatur, Deutsch und Englisch. Die Texte der übrigen 22 Sprachen sind maschinell übersetzt.

### Speicherplatz freigeben

- Behoben: Ein Programm, das eine Datei in `Windows\Temp` auf bestimmte Weise hielt (Oplock), konnte *Speicherplatz freigeben* bis zum
  Zeitlimit von einer Stunde warten lassen. So lange konnte keine andere Systemaktion laufen. Eine solche Datei bleibt
  jetzt liegen oder hält das Löschen höchstens 300 Sekunden auf.
- Das Löschen alter Dateien hat je Ordner eine Zeitgrenze: Nach 240 Sekunden bleibt der Rest für den nächsten Lauf. Wartet das Löschen
  selbst auf ein anderes Programm, wird es nach 300 Sekunden beendet, und der nächste Ordner folgt.
- Getestet mit `Test-SafeDelete.ps1` (gehaltene Dateien und Ordner in einem temporären Ordner) und `Test-Scripts.ps1`. Auf einem Gerät
  ausprobiert: der Löschhelfer allein, während ein normaler Nutzer eine Datei in `Windows\Temp` offen hält (er endet nach wenigen Sekunden,
  die gehaltene Datei bleibt). Nicht auf einem Gerät ausprobiert: die ganze Aktion mit einer gehaltenen Datei in `Windows\Temp`.

### Eigene Texte der Firma

- Eine eigene Textdatei der Firma (`Texts\<Sprache>.xml`) darf jetzt 512 KB statt 256 KB groß sein, weil zwei gelieferte Sprachdateien nah an der
  bisherigen Grenze liegen.

### Richtlinien und Paket-Assistent

- Neue Richtlinie *Kein Support-Agent* (`Support_Agent`): Sie kann den Agenten nur ausschalten. Die Agent-ID kommt nur aus dem Paket. Die
  Richtlinie *Support in Teams* ist entfernt. Getestet mit `Test-Policy.ps1`. Nicht auf einem Gerät probiert: die geänderten Vorlagen in
  einer Gruppenrichtlinie und in Intune.
- Neue Richtlinien *Keine Netzwerkpfade der Netzlaufwerke* (`SystemInfo_Drive_Paths`) und *Keine Prüfung der Netzlaufwerke*
  (`Network_Drives`): Sie können die beiden Funktionen nur ausschalten. Getestet mit `Test-Policy.ps1`; nicht auf einem Gerät probiert.
- Paket-Assistent, Seite *Verbindungstest*: zwei neue Schalter, *Netzlaufwerke prüfen* und *Pfade der Netzlaufwerke*, beide Standard aus.
  Eine Antwortdatei ohne sie lässt beide aus.
- Paket-Assistent: Das Feld *Support-Agent (Agent-ID)* ersetzt den Teams-Kontakt, nur für Windows 11. Getestet mit
  `Test-SelfXPackageWizard.ps1` und `Test-SelfXWizardGui.ps1`.
- Geändertes Verhalten: Die Release-Datei mit den administrativen Vorlagen heißt jetzt `SelfX-Service-<Version>-admx.zip` (vorher
  `-policy.zip`). Ihr Inhalt ist gleich. Getestet mit `Test-SelfXRelease.ps1`; der Release-Workflow läuft mit dem nächsten Release.
- Die Release-Notes sind kürzer: Die Tabelle der Downloads kommt direkt nach dem, was das Gerät braucht, dann die Schritte *Before you
  update*, die Themen der Version und ein Link auf beide Changelogs für die Details, am Ende die Prüfung der Dateien. Getestet mit
  `Test-SelfXRelease.ps1`; der Release-Workflow läuft mit dem nächsten Release.
- Das Fenster des Paket-Assistenten (`Start-SelfXPackageWizard.cmd`) lässt kein leeres Konsolenfenster mehr daneben offen: Die
  Startdatei übergibt das Fenster an PowerShell mit verborgener Konsole und endet sofort. Getestet mit `Test-SelfXWizardGui.ps1`.

### Installation

- Windows Server 2022 und 2025 mit Desktopdarstellung werden wieder erkannt. `Install.ps1` las den Wert `ServerGuiShell` unter
  `ServerLevels`, Windows schreibt aber `Server-Gui-Shell`. Deshalb brach die Installation auf jedem Server mit „Server Core is not
  supported“ ab (auch 3.1.2). Jetzt zählen beide Namen. Server Core und die minimale Serveroberfläche werden weiter abgelehnt. Getestet auf
  den Runnern mit Windows Server 2022 und 2025 von GitHub; nicht auf einem Terminalserver einer Firma probiert.
- SelfX hat eigene Ordner: Das Programm liegt in `%ProgramFiles%\SelfXService`, die Daten (Protokolle, Berichte, Status-Cache, Inventar)
  liegen in `%ProgramData%\SelfXService`. Vorher hießen beide `SelfX`. Dienst, Pipe, Ereignisprotokoll, Registry-Schlüssel, Richtlinien
  und die Ordner im Profil eines Nutzers behalten ihre Namen.
- Das Update zieht eine Installation von 3.1.0 bis 3.1.2 selbst um. Die bisherige Version behält ihre Dateien, bis die neue vollständig ist.
  Schlägt ein Schritt fehl oder fällt der Strom aus, werden ihr Dienst, ihre Verknüpfungen, ihr Statussymbol und ihr Eintrag unter
  „Installierte Apps“ wieder eingetragen.
- Am Ende entfernt das Update `App`, `Config` und `System` aus `%ProgramFiles%\SelfX`, nur mit den Dateilisten von SelfX; jede andere Datei
  dort bleibt. Aus `%ProgramData%\SelfX` entfernt es `Reports`, `Cache` und `Inventory`, nur solange der Ordner die Rechte hat, die SelfX
  ihm gegeben hat. Die bisherigen Protokolle bleiben; `Uninstall.ps1 -RemoveLogs` entfernt sie.
- Geändertes Verhalten: Regeln, die den Pfad nennen, brauchen den neuen (ASR-Ausnahmen, Pfadregeln in AppLocker oder App Control, die
  veröffentlichte Anwendung auf einem Terminalserver, die Datensammlungsregel des Inventars, das Erkennungsskript für Intune
  Remediations). Eine Verknüpfung, die ein Nutzer an die Taskleiste geheftet hat, muss neu angeheftet werden.
- Das Statussymbol hat eine neue GUID, weil Windows die GUID an den Pfad des Programms bindet. Ob ein Nutzer es in den
  Taskleisten-Einstellungen ein- oder ausgeblendet hat, beginnt neu.
- Ein Konfigurationspaket (`-ConfigOnly`) schreibt sein Protokoll nur in einen Datenordner mit den Rechten von SelfX. Sonst hält es an,
  bevor es etwas ändert; installiere dann zuerst das vollständige Paket.
- `Uninstall.ps1` entfernt auch eine Version in den bisherigen Ordnern. Ist eine Datei davon in Benutzung, endet es mit 1618 (erneut
  versuchen).
- Behoben: Nach einer Deinstallation, die wegen einer Datei in Benutzung mit 1618 endete, endeten jede weitere Deinstallation und jede
  Neuinstallation mit 1. `Uninstall.ps1` löscht `App\SelfXService.exe` jetzt zuletzt; so erkennt der nächste Lauf den Ordner und kann
  fertig werden. Ein Ordner mit anderen Dateien wird weiterhin abgelehnt. Scheitert eine Neuinstallation auf einem solchen Rest, wird
  daraus kein Dienst eingetragen. Auf einem Gerät mit Windows 11 ausprobiert, mit einer von einem normalen Nutzer offen gehaltenen Datei.
  Nicht ausprobiert: der neue Versuch über Intune.
- Getestet mit `Test-InstallBinaries.ps1`, `Test-Uninstall.ps1`, `Test-ExitCodes.ps1`, `Test-Detection.ps1` und `Test-TrayPin.ps1` und auf
  einem Gerät mit Windows 11: der Umzug von 3.1.2, ein gescheiterter und ein abgebrochener Umzug, das Statussymbol, das
  Konfigurationspaket und die Deinstallation. Nicht auf einem Gerät ausprobiert: der Umzug über Intune und Autopilot, von 3.1.0 und 3.1.1
  und auf einem Terminalserver.

### Programme

- .NET 10.0.16 statt 10.0.15 (Sicherheitsupdate vom Dezember 2026) in `SelfXService.exe` und `SelfX.exe`. Der Build braucht ein .NET
  SDK mit dieser Version, zum Beispiel 10.0.405. Die Workflows des Repositorys installieren jetzt genau dieses SDK, statt das des Runners zu
  nutzen.

### Dienst und Sicherheit

- Der Dienst prüft seinen Datenordner jetzt so streng wie die Skripte: Darf ein anderes Konto als SYSTEM und die Administratoren
  `%ProgramData%\SelfXService`, `Logs`, `Cache` oder `Inventory` ändern, schreibt er dort kein Protokoll und keinen Status und startet keine
  Zustandsprüfung (Ereignis 4004). Vorher zählten nur ein Link oder ein fremder Besitzer. Die Installation setzt ein solches Recht nie. Leserechte
  spielen keine Rolle. Hast du dort einem anderen Konto Schreibrechte gegeben, entferne sie vor dem Update. Getestet mit
  `Test-ServicePipe.ps1`; nicht auf einem Gerät ausprobiert.
- Der Dienst prüft diese Rechte beim Start, jede Minute und vor jeder Aktion und Prüfung (vorher: beim Start und einmal am Tag). Ein später
  gegebenes Recht stoppt die Protokolle innerhalb einer Minute, und nach der Reparatur schreibt der Dienst ohne Neustart wieder. Getestet mit
  `Test-ServicePipe.ps1`; nicht auf einem Gerät ausprobiert. Mit der bisherigen Prüfung blieb auf einem Gerät ein Recht unbemerkt, das bei laufendem
  Dienst gegeben wurde.
- Zusätzlich prüft jede Protokollzeile und jedes Lesen des gespeicherten Status den Datenordner unmittelbar davor. Ein Recht, das zwischen zwei
  Prüfungen gegeben wird, stoppt beides sofort und nicht erst bis zu einer Minute später (Ereignis 4004). Auf einem Gerät waren in dieser Minute
  noch ein Status aus dem Speicher und eine Zeile in `SelfXService.Requests.log` möglich. Getestet mit `Test-ServicePipe.ps1`; nach der Änderung nicht auf
  einem Gerät ausprobiert.

## 3.1.2 (07.12.2026)

Diese Version behebt Sicherheitsfunde im Dienst, in der Installation, der Erkennung, der Deinstallation, den Berichten und im
Paket-Assistenten. Sie wurden mit Claude Security gefunden und behoben. Der Abschnitt *Dienst und Sicherheit* beschreibt die
Änderungen.

### Vor dem Update

1. **Installiere das vollständige Paket.** Ein Konfigurationspaket (`-ConfigOnly`) bricht auf einer Installation vor 3.1.2 ohne
   Änderung ab.
2. **Lade das neue Erkennungsskript** zusammen mit der neuen `.intunewin` hoch. Die Installation belegt etwa doppelt so viel Platz.
3. **Passe Regeln im Helpdesk an**, die den Betreff einer E-Mail vergleichen: Der Betreff der E-Mail mit den
   Geräteprotokollen beginnt mit `[SelfX]`. Der Sitzungsbericht eines Terminalservers hat bei eingeschaltetem Ticket den Betreff eines
   Tickets (`[<Ticket_Tag> Sitzungsprotokolle] <Server>`), sonst beginnt auch er mit `[SelfX]`. Der Betreff eines Tickets kann den
   Group Tag oder die OU nennen.
4. **Ändere eine vorhandene Datensammlungsregel von Hand**, wenn du das Beispiel `SelfX-Inventory-DCR.json` nutzt.
5. **Beginne mit einer Pilotgruppe.** Die Punkte, die unten als nicht auf einem Gerät ausprobiert markiert sind, haben nur die
   automatischen Tests geprüft.

### Dokumentation

- README und Benutzerhandbuch haben jetzt einen Abschnitt zur Barrierefreiheit: Kontrastmodus, Textgröße, Skalierung,
  Tastatur, Namen für Bildschirmleser und Status ohne Farbe. Er sagt, was auf einem Gerät geprüft ist und was noch nicht.

### Dienst und Sicherheit

- Die Logzeile einer Zeile des Gerätestatus im Maschinenlog (`%ProgramData%\SelfX\Logs`) nennt Laufwerk oder Dienst in Klammern,
  zum Beispiel `Disk (C:): OK - ...`. Vorher folgte auf den Laufwerksbuchstaben der Doppelpunkt der Zeile (`Disk C:: ...`). Nur der
  Logtext ist geändert; Detail, Status-Cache, Inventar und das Erkennungsskript für Intune-Remediations bleiben gleich. Getestet mit
  `Test-HealthStatus.ps1`; im Log eines installierten Geräts nicht angesehen.
- Richtlinien: `Tool_Color`, `Brand_TitleBar_Color`, `Brand_Run_Button_Color` und `Brand_Info_Button_Color` stehen auf der Liste
  der Einstellungen, die eine Richtlinie nie setzt; die Prüfung in `Test-Policy.ps1` erfasst sie. `TerminalServer_Tray` ist keine
  Richtlinie; das sagen Hilfetext und Richtliniendoku jetzt ausdrücklich. Nur Doku und Namensliste haben sich geändert, nicht das Verhalten.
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
- Auf einem Gerät ausprobiert mit der privaten Kopie (Kurztest von 3.1.2): Installation, Update von 3.1.1, `-ConfigOnly` und
  Deinstallation. Nicht auf einem Gerät ausprobiert: Autopilot und die Sperre eines zweiten angemeldeten Benutzers auf einer Datei von
  `App` oder `Config`, während eine Aktion startet (die Tests ohne Administratorrechte liefen durch, der Sperrtest mit dem Konto des Tests).
- Eine Reparatur mit `When="NotOK"` startet für einen normalen Nutzer nur, solange die Zeile, die das Problem zeigt, selbst in den
  letzten 60 Minuten geprüft wurde (ihre eigene Zeit im Status-Cache). Vorher entschied die Schreibzeit des ganzen Status-Caches: Eine
  Prüfung einer einzelnen anderen Zeile gibt der Datei eine neue Zeit, behält aber die alten Zeilen; so konnte eine Zeile, die vor
  Stunden nicht in Ordnung war, ihre Reparatur weiter freigeben.
- Geändertes Verhalten: Eine Zeile, die nicht in Ordnung ist und älter als 60 Minuten ist, gibt ihre Reparatur nicht mehr frei, auch
  wenn der Status-Cache selbst neu ist; eine Zeile ohne lesbare Zeit gilt als alt. Das Fenster sagt dann, dass die Reparatur gerade
  nicht nötig ist und die Prüfung erneut laufen soll; eine neue Prüfung der Zeile bietet die Reparatur wieder an, solange das Problem
  noch besteht. Administratoren mit erhöhten Rechten sind nicht eingeschränkt. Nicht auf einem Gerät ausprobiert: eine Reparatur nach
  der Prüfung einer einzelnen anderen Zeile auf einem Gerät im Akkubetrieb.
- Bericht mit den Geräteprotokollen eines normalen Benutzers: Der Abschnitt `Win32Apps state of the analyzed apps` zeigt nur noch die
  Schlüssel des Geräts und des anfragenden Benutzers. Die Intune Management Extension benennt die Schlüssel eines Benutzers nach seiner
  Entra-Objekt-ID, nicht nach der SID; deshalb standen die Schlüssel anderer Benutzer (mit ihren Objekt-IDs, App-Zuständen und
  Fehlercodes) bisher im Bericht. Die eigene Objekt-ID wird auf dem Gerät aus der eigenen Entra-SID (`S-1-12-1-...`) berechnet, ohne
  Abfrage; ein Schlüssel jeder anderen Form bleibt weg, und die Anzahl der Schlüssel zählt nur die eigenen und die des Geräts.
- Geändertes Verhalten: Für ein lokales oder ein Domänenkonto (auch auf einem hybrid eingebundenen Gerät) ist die Objekt-ID auf dem
  Gerät nicht bekannt; der Bericht dieses Benutzers zeigt in diesem Abschnitt dann nur die Schlüssel des Geräts und Schlüssel mit der
  eigenen SID im Namen. Administratoren bekommen weiter alle Schlüssel. Nicht auf einem Gerät ausprobiert: ein geteiltes Gerät mit
  mehreren Entra-Benutzern und ein hybrid eingebundenes Gerät (die Tests nutzen erfundene Schlüssel).
- Das Fenster und das Statussymbol senden `PING`, `STATUS` und `HEALTH` nur noch, wenn der Pipe-Server als der laufende
  `SelfXService` bestätigt ist, wie es für Aktionen schon galt. Vorher wurden diese Anfragen trotzdem gesendet, wenn sich die Prüfung
  nicht ausführen ließ (`SelfXNative.dll` nicht geladen, der Dienst lässt sich nicht abfragen): Ein lokaler Benutzer, der den
  Pipe-Namen anlegte, während der Dienst gestoppt war, konnte einem anderen Benutzer einen falschen Gerätestatus mit eigenem Text zeigen.
- Geändertes Verhalten: Lässt sich die Prüfung nicht ausführen, zeigt SelfX den Dienst als nicht verfügbar und keinen Gerätestatus
  (vorher wurde der Status gelesen, nur Aktionen waren gesperrt). Nicht auf einem Gerät ausprobiert: ein Fenster oder Statussymbol
  ohne `SelfXNative.dll`.
- Der Pipe-Name `SelfX.Service` kann nicht mehr von einem anderen Benutzer blockiert werden. Windows schützt Pipe-Namen nicht; jeder
  Benutzer konnte darunter eine Pipe anlegen, solange der Dienst gestoppt war (Update, Neustart, Absturz), und der Dienst nahm dann für
  alle Benutzer keine Verbindung mehr an, bis diese Pipe weg war. Jetzt lauscht der Dienst stattdessen auf einem Ersatznamen
  (`SelfX.Service.` und 32 zufällige hexadezimale Zeichen, mit denselben Rechten angelegt und nie einer Pipe eines anderen Prozesses
  beigetreten) und veröffentlicht ihn im neuen Schlüssel `HKLM\SOFTWARE\SelfX\Service` (Wert `PipeName`). `Install.ps1` legt den
  Schlüssel mit den Rechten des Vertrauensankers an (Besitzer Administratoren, SYSTEM und Administratoren Vollzugriff, Benutzer lesen);
  `Uninstall.ps1` entfernt ihn. Der Dienst schreibt nur in diesen Schlüssel und nur, solange er geschützt ist; Fenster und Status-Symbol
  lesen ihn nur dann und nehmen nur die genaue Form eines Ersatznamens an. Auf einem veröffentlichten Namen senden Fenster und
  Status-Symbol eine Anfrage nur, wenn der Pipe-Server als der laufende Dienst bestätigt ist, auch für den Status; scheitert das, bevor
  etwas gesendet wurde, versuchen sie einmal den festen Namen. Keine Anfrage, keine Datei und keine Umgebungsvariable kann den Namen
  wählen.
- Der Dienst legt jetzt auch jede weitere Instanz seiner Pipe an, solange noch eine eigene Instanz besteht; so ist der Name zwischen zwei
  Verbindungen nie frei.
- Beim Stoppen beendet der Dienst sein Warten auf eine Verbindung mit einer Verbindung, die nur das anonyme Token erlaubt
  (Identitätsstufe `Anonymous`), und nur zu seinem eigenen aktuellen Namen. Vorher erlaubte diese Verbindung volle Identitätsübernahme;
  eine Pipe eines anderen Prozesses unter dem Namen hätte so mit dem Konto des Dienstes handeln können.
- Geändertes Verhalten: Hält ein anderer Prozess den festen Namen, sagt Ereignis 4001, dass der Dienst Verbindungen auf einem
  Ersatznamen annimmt (vorher: keine Verbindungen, bis der Name frei ist). Neues Ereignis 4020 (Warnung): Der Schlüssel
  `HKLM\SOFTWARE\SelfX\Service` ist nicht geschützt oder lässt sich nicht schreiben; der Name wird nicht veröffentlicht. Fenster und
  Status-Symbole, die schon vor dem Update liefen, nutzen den festen Namen, bis sie neu gestartet werden (ab- und wieder anmelden oder
  das Gerät neu starten); solange ein anderer Prozess den festen Namen hält, erreichen sie den Dienst nicht. Ist der Dienst gestoppt und
  hat er einen Ersatznamen veröffentlicht, wartet ein Fenster bis zur doppelten Verbindungszeit, bevor es meldet, dass der Dienst nicht
  verfügbar ist.
- Nicht auf einem Gerät ausprobiert: ein zweiter angemeldeter Benutzer, der während eines Updates den Pipe-Namen hält, die
  Veröffentlichung in `HKLM` unter dem Dienststeuerungs-Manager, und Fenster und Status-Symbol auf einem Ersatznamen (die Tests nutzen
  eine Test-Pipe und einen Testschlüssel unter `HKCU`).
- Der Dienst schreibt zwei Protokolle in `%ProgramData%\SelfX\Logs`. `SelfXService.log` ist die Prüfspur: Zeilen des Dienstes, die
  Start- und Endzeile jeder Aktion als SYSTEM (mit der SID des Aufrufers und der Vorgangsnummer) und die Probleme der Prüfungen vor
  einem Start. Das neue `SelfXService.Requests.log` nimmt alles auf, was eine Anfrage auslösen kann: jede Ablehnung, auch *busy* (R19),
  Fehler einer Anfrage (R31), Verbindungs- und Listener-Fehler, die Statusprüfungen des Fensters (`HEALTH`), den Trace des Debug-Modus
  und die ganze Ausgabe jeder Aktion. Vorher wurden eine *busy*-Ablehnung, ein Anfragefehler und ein Verbindungsfehler ohne Grenze
  geschrieben; so konnte ein Benutzer, dessen eigene Aktion den Aktionsplatz belegte, `SelfXService.log` in Minuten füllen und rotieren
  und die Start- und Endzeilen der eigenen Aktionen daraus verdrängen.
- Alle Zeilen von Anfragen teilen sich die Grenze von 20 Zeilen je Minute; der Rest wird in einer Summenzeile gezählt. Ein Problem der
  Prüfungen vor einem Start (Grundcodes R21 bis R30, R32 und R42) kommt höchstens einmal je Grundcode und Stunde in die Prüfspur, gleich wer
  es ausgelöst hat (eine Aktion, eine Statusprüfung des Fensters, die Hintergrundprüfung) und gleich mit welchem Text; jede weitere Zeile
  dieses Codes in der Stunde kommt ins Anfrageprotokoll. Vorher schrieb jeder Versuch seine Zeile in `SelfXService.log`.
- Neuer Grundcode R40: Eine installierte Datei, die die Prüfung vor einem Start lesen muss, ist von einem anderen Programm belegt (jeder
  Benutzer, der die Datei lesen darf, kann sie so öffnen, dass niemand sonst sie lesen kann). Eine Zeile mit festem Text ohne Dateinamen
  kommt ins Anfrageprotokoll (gedrosselt, kein eigenes Ereignis; die Ereignisse 4005 und 4007 der Prüfung werden wie bisher
  geschrieben). Vorher galt eine solche Datei als nicht lesbar, und ihre Zeile (R30, im Vertrauensmodus Signatur R29) kam bei jedem Versuch
  in die Prüfspur. Der Start wird wie bisher abgelehnt (mit `Service_FileCheck` = `Audit` startet eine gelistete Datei wie bisher
  trotzdem). Solange ein Benutzer eine Datei belegt, startet keine Aktion als SYSTEM und keine Statusprüfung; das war vorher genauso.
- Neue Grenze: Eine Aufrufer-SID kann in einer gleitenden Stunde höchstens 20 Aktionen als SYSTEM starten (`RUN` und *Erneut versuchen*
  einer App zusammen). Eine weitere Anfrage bekommt *busy* (Grundcode R39, Ereignis 4002). Ein Aufrufer, dessen SID nicht lesbar ist,
  bekommt nur `PING` und `STATUS` (R36, siehe unten); keine Grenze je Benutzer weicht auf den Benutzernamen aus.
- Beide Stundengrenzen gelten über einen Neustart des Dienstes oder des Geräts hinweg: Der Dienst schreibt die Startzeiten je
  Aufrufer-SID und die Zeit jeder Zeile eines Prüfproblems in der Prüfspur nach `%ProgramData%\SelfX\Cache\AuditLimits.json` (nur SYSTEM
  und Administratoren; SIDs, Grundcodes und Zeiten, sonst nichts) und liest die Datei einmal beim Start. Eine Datei, die nicht lesbar ist
  oder nicht die Form hat, die der Dienst schreibt, wird nicht verwendet: Beide Grenzen beginnen leer, und eine Zeile der Prüfspur nennt
  das.
- Die Rechnung: Eine Aktion fügt der Prüfspur etwa 1 KB hinzu (etwa 1,5 KB mit Ausgabe außerhalb von ASCII), höchstens 20 je Stunde und
  Benutzer, also etwa 20 KB je Stunde (30 KB). Die Prüfprobleme fügen für alle Benutzer zusammen höchstens 12 Zeilen je Stunde hinzu,
  etwa 7,5 KB (etwa 22 KB mit Text außerhalb von ASCII); Statusprüfungen, Ablehnungen und Fehler fügen nichts hinzu. Das sind höchstens etwa
  28 KB je Stunde oder 670 KB am Tag. Beide Protokolle rotieren bei 5 MB und behalten drei ältere Dateien (`.old`, `.2.old`, `.3.old`),
  auf der Platte höchstens 40 MB. Eine Zeile der Prüfspur wird erst nach mindestens 15 MB späterer Zeilen verdrängt: Ein Benutzer, der
  ohne Pause Anfragen sendet, braucht dafür etwa 23 Tage (etwa 12 Tage mit Text außerhalb von ASCII). Ein Neustart des Geräts fügt etwa
  1 KB Start- und Stoppzeilen des Dienstes hinzu und dauert etwa eine Minute: Ein Benutzer, der zusätzlich das Gerät ohne Pause neu
  startet, braucht etwa 7 Tage (etwa 6 Tage). `Log_Retention_Days` (Standard 90) löscht ältere Dateien wie bisher.
- *Protokolle an den Support senden* liest beide Protokolle und alle ihre älteren Dateien. Die eigenen Aktionen eines Benutzers werden
  weiter nur über die SID zugeordnet; die ganze Ausgabe einer eigenen Aktion kommt aus dem Anfrageprotokoll. Der Bericht eines
  Administrators enthält immer `SelfXService.Requests.log` und die älteren Dateien beider Protokolle.
- Geändertes Verhalten: Die Endzeile einer Aktion in `SelfXService.log` behält höchstens 8 Zeilen und 256 Zeichen der Ausgabe, dann folgt
  die Zeile `[output shortened; the whole output of run <Vorgangsnummer> is in SelfXService.Requests.log]`. Ablehnungen, die Zeilen von
  `HEALTH` und der Trace stehen nicht mehr in `SelfXService.log`. Ein abgelehnter ungültiger Name (R11) zeigt 64 Zeichen der Anfrage und
  ihre Länge (vorher bis zu 600 Zeichen). *Busy*, Anfrage-, Verbindungs- und Listener-Fehler werden über 20 Zeilen je Minute ausgelassen
  (weiter gezählt). Auch ein erhöhter Administrator ist auf 20 Aktionen je Stunde begrenzt. Der Debug-Modus macht das Protokoll nicht
  mehr größer (vorher 16 MB je Datei); die älteren Dateien `.2.old` und `.3.old` bleiben jetzt bis `Log_Retention_Days` statt 14 Tage
  nach dem Debug-Modus. Der Text der Ereignisse 4002 und 4008 nennt `SelfXService.Requests.log`. Antworten, die das Fenster vergleicht,
  Ereignis-IDs und die Bedeutung der Grundcodes sind unverändert.
- Geändertes Verhalten: Ein Benutzer, der in der letzten Stunde 20 Aktionen als SYSTEM gestartet hat, bekommt *busy* (R39), bis der
  älteste Start eine Stunde alt ist, auch nach einem Neustart des Dienstes oder des Geräts; vorher gab es diese Grenze nicht. Ein Prüfproblem desselben Grundcodes steht nur einmal je Stunde in `SelfXService.log` (auch für Aktionen und nach
  einem Neustart); seine weiteren Zeilen stehen in `SelfXService.Requests.log`, das höchstens 20 Zeilen je Minute behält. Eine von einem
  anderen Programm belegte Datei wird als R40 statt R30 oder R29 protokolliert, nur in `SelfXService.Requests.log`. Der Dienst schreibt die
  neue Datei `Cache\AuditLimits.json`.
- Nicht auf einem Gerät ausprobiert: eine Flut von Anfragen gegen den installierten Dienst, die Stundengrenze mit dem Fenster eines
  normalen Benutzers (das Fenster zeigt *busy* und versucht es erneut wie bei R18 und R19), die Stundengrenze über einen echten Neustart
  des Geräts, ein Aufrufer, dessen Token keine SID liefert, eine installierte Datei, die ein anderes Programm offen hält (R40), und
  *Protokolle an den Support senden* mit beiden Protokollen nach einer Rotation. Die Tests von `Test-ServicePipe.ps1`,
  `Test-OwnRuns.ps1`, `Test-DeviceLogs.ps1` und `Test-HealthStatus.ps1` liefen durch.
- Ein Nutzer kann den Dienst nicht mehr für sich behalten, indem er die nächste lange Aktion (zum Beispiel die Schnellprüfung) gleich
  nach der letzten startet. System-Aktionen, App-Wiederholungen und Prüfungen des Gerätestatus warten jetzt in einer Warteschlange, in
  der Reihenfolge, in der sie gefragt haben: ein Platz je Nutzer, höchstens 16 Nutzer. Endet die laufende Aktion oder Prüfung, hat der
  Erste der Warteschlange 20 Sekunden Zeit zu starten; jede andere Anfrage bekommt dann *beschäftigt* (Logcode `R37`) und stellt sich
  hinten an. Wer gerade dran war, kommt nach allen, die warten. Ein Platz in der Warteschlange endet, wenn sein Nutzer nicht innerhalb
  von 20 Sekunden erneut fragt. Die Hintergrundprüfung stellt sich an, nachdem sie den Dienst dreimal in Folge beschäftigt vorfand; sie
  wartet nicht mehr auf eine niedrige Prozessorlast, wenn sie an der Reihe ist oder fünfmal in Folge wegen der Last verschoben wurde.
- Eine Reparatur startet weiterhin, während eine Prüfung des Gerätestatus läuft, wie bisher, wenn niemand auf eine System-Aktion wartet.
  Nur solange ein anderer Nutzer vor ihr auf eine System-Aktion wartet, wartet sie, bis sie an der Reihe ist (Logcode `R38`); so bekommt
  der wartende Nutzer den freien Platz und nicht der, der am schnellsten erneut fragt. Nutzer, die auf eine Prüfung warten, halten keine
  Reparatur auf.
- Die Logzeile einer System-Aktion oder App-Wiederholung, die abgelehnt wird, weil eine andere Aktion läuft (Logcode `R19`), zählt jetzt
  wie jede andere Ablehnung zur Grenze von 20 abgelehnten Anfragen je Minute; der Rest wird in einer Zeile gezählt. Vorher wurde sie
  jedes Mal geschrieben, sodass ein Fenster, das alle 5 Sekunden erneut fragt, `SelfXService.log` füllen konnte.
- Geändertes Verhalten: Fenster und Statussymbol warten, bis sie an der Reihe sind. Solange eine System-Aktion, eine App-Wiederholung oder
  eine Prüfung des Gerätestatus wartet, zeigt das Fenster „Auf diesem Gerät läuft gerade etwas anderes. Deine Anfrage wartet, bis sie an
  der Reihe ist, und startet dann von selbst. Bitte lass dieses Fenster offen.“ und das Statussymbol „Auf diesem Gerät läuft gerade etwas
  anderes. Deine Anfrage wartet, bis sie an der Reihe ist, und startet dann von selbst.“ (beide in allen 24 Sprachen). Beide fragen den
  Dienst alle 5 Sekunden erneut, höchstens 130 Minuten lang; erst danach erscheint *beschäftigt*. *Alle Probleme beheben* wartet ebenso,
  statt anzuhalten. Auch eine Prüfung kann auf Aktionen anderer Nutzer warten müssen; solange sie wartet, kann das Fenster keine
  Reparatur starten, und der angezeigte Status wird nicht aufgefrischt.
- Eine Anfrage an den Dienst von einem Programm, dessen Benutzer nicht erkannt werden kann (Pipe-Client mit der Identitätsstufe
  `Anonymous`), bekommt nur `PING` und `STATUS`; jede andere Anfrage wird abgelehnt (Logcode `R36`, Ereignis 4002). Vorher wurde ein solcher
  Aufrufer über einen Namen statt über eine SID gezählt. Fenster und Statussymbol werden wie bisher erkannt.
- Nicht auf einem Gerät ausprobiert: zwei gleichzeitig angemeldete Nutzer (schneller Benutzerwechsel oder ein Terminalserver), von denen
  einer lange Aktionen nacheinander startet und der andere wartet; der Wartetext in Fenster und Statussymbol; die Hintergrundprüfung bei
  hoher Prozessorlast.
- Ein anderes Programm kann die Pipe des Dienstes nicht mehr übernehmen, während der Dienst läuft. Vorher schloss der Dienst seine
  einzige wartende Pipe-Instanz und pausierte eine Sekunde, wenn ein Programm sich verband und sofort wieder trennte, und er schloss
  eine abgelehnte Verbindung, bevor er die nächste Instanz anlegte. In diesem Moment konnte jedes Programm eines angemeldeten Nutzers
  eine eigene Pipe unter dem Namen `SelfX.Service` anlegen, und der Dienst blieb für alle Nutzer unerreichbar, ohne Ereignis 4001.
  Jetzt hält der Dienst immer eine eigene Pipe-Instanz: Die nächste besteht, bevor eine Verbindung bearbeitet, abgelehnt oder
  geschlossen wird, und eine Instanz, deren Programm sich vor der Annahme schon getrennt hat, wartet sofort wieder, ohne Pause.
  Geändertes Verhalten: Eine solche Verbindung bekommt die Protokollzeile `A connection was closed by its client before the service
  accepted it; the pipe waits again.` (zusammen mit den abgelehnten Anfragen begrenzt, kein Ereignis) statt einer Zeile
  `Listener error`. Ein Programm, das sich in einer Schleife verbindet und trennt, hält das Fenster und das Statussymbol nicht mehr
  vom Dienst fern. Ereignis 4001 bedeutet weiterhin, dass der Name belegt war, bevor der Dienst seine erste Instanz anlegen konnte.
  Nicht auf einem Gerät ausprobiert (die automatischen Tests liefen).
- Eine Reparatur des Gerätestatus als SYSTEM startet nicht mehr, solange ihre Prüfung abgeschaltet ist. Vorher konnte ein Nutzer
  die Reparatur der Prüfung IME, Defender oder BitLocker über den Dienst starten, obwohl die Richtlinie (`Health_IME`,
  `Health_Defender`, `Health_BitLocker` = 0) oder `Enabled="false"` in `Health_Config.xml` die Prüfung abgeschaltet hatte und das
  Fenster keine Reparatur zeigte. Der Dienst nutzt jetzt dieselbe Regel wie das Fenster: zuerst die Richtlinie, dann die Datei.
  Geändertes Verhalten: Ein gesetzter, aber ungültiger Wert dieser drei Richtlinien oder ein Richtlinienschlüssel, der nicht gelesen
  werden kann, schaltet die Prüfung für den Dienst ab (sicherer Ausfall); ein Skript, das der Katalog auch als System-Aktion führt,
  ist nicht betroffen.
- Die Erkennung (`Detection.ps1`) schreibt ihre Protokollzeile nur, solange der Installationsordner besteht. Sie öffnet zuerst die
  Protokolldatei, prüft dann `ProgramData\SelfX` und `Logs` erneut und liest den Besitzer der geöffneten Datei, bevor sie schreibt.
  Vorher blieb ein Ordner unbemerkt, der zwischen Prüfung und Schreiben ausgetauscht wurde. Geändertes Verhalten: Vor der ersten
  Installation und nach einer Deinstallation schreibt die Erkennung kein Protokoll.
- `Uninstall.ps1` schreibt `Uninstall.log` nur, wenn `ProgramData\SelfX` und `Logs` echte Ordner sind, die nur SYSTEM und die
  Administratoren ändern können. Mit `-RemoveLogs` wird der Datenordner auch bei einem Lauf gelöscht, der mit 1618 endet; vor dem
  nächsten Versuch konnte ein Standardnutzer `Logs` anlegen und zu einer Verknüpfung machen, der das Transkript von SYSTEM folgte.
  Geändertes Verhalten: Ein solcher Lauf schreibt kein `Uninstall.log`.
- *Protokolle an den Support senden* liest die Protokolle eines Nutzers aus `Logs\Users\<SID>` nur, wenn dieser Nutzer den Ordner
  besitzt (dieselbe Regel wie beim Schreiben), und prüft den Besitzer jeder Protokolldatei an der geöffneten Datei, bevor es sie liest.
  Vorher konnte ein anderer lokaler Nutzer den Ordner einer SID zuerst anlegen und Dateien seiner Wahl in den Bericht dieses Nutzers
  bringen.
- Paket-Assistent: Der Arbeitsordner eines Builds wird mit Rechten nur für das eigene Konto, SYSTEM und die Administratoren angelegt.
  Arbeitsordner, früherer Ausgabeordner und temporäre Nutzlast werden gelöscht, ohne einer Verknüpfung zu folgen, und nur, wenn kein
  anderes Konto sie ändern kann. Vorher folgte Windows PowerShell 5.1 einer Junction, die ein anderer Nutzer der Build-Maschine im
  Ausgabeordner angelegt hatte, und löschte Dateien außerhalb davon. Geändertes Verhalten: Ein Ausgabeordner einer früheren Version,
  den andere Konten ändern können, wird nicht gelöscht; er wird neben dem Ausgabeordner in `.selfx-old-<id>` umbenannt, und eine
  Warnung nennt ihn, damit er von Hand geprüft und gelöscht wird. Einen neuen Ausgabeordner können nur das eigene Konto, SYSTEM und
  die Administratoren öffnen.
- Nicht auf einem Gerät ausprobiert: Erkennung und Deinstallation unter Intune, ein erneuter Versuch der Deinstallation nach 1618 mit
  einem vorbereiteten Ordner, ein Bericht auf einem Gerät mit zwei Nutzern und der Assistent auf einer gemeinsam genutzten
  Build-Maschine (die automatischen Tests liefen, in Windows PowerShell 5.1 und PowerShell 7).
- Eine gesperrte Aktion (`BlockedActions` der Richtlinie) bleibt gesperrt, während die Gruppenrichtlinie die Liste neu schreibt. Die
  Gruppenrichtlinie löscht die Werte der Liste und schreibt sie neu, jedes Mal wenn sie die Richtlinie anwendet, mit `gpupdate /force`
  auch ohne Änderung; eine Anfrage in diesem Moment fand keine Sperre, und der Dienst startete die gesperrte Aktion als SYSTEM. Jetzt
  nimmt der Dienst ein Lesen der Liste erst dann als endgültig, wenn die Liste zuletzt vor mindestens 60 Sekunden geschrieben wurde,
  und eine fehlende Liste oder einen fehlenden Richtlinienschlüssel erst, wenn er sie 60 Sekunden lang ohne Unterbrechung fehlend
  gefunden hat. Bis dahin bleibt jede ID gesperrt, die der Dienst vorher in der Liste gelesen hat, auch solange die Liste leer, erst zum
  Teil geschrieben, nicht vorhanden oder nicht lesbar ist. Eine solche Anfrage wird für jeden Nutzer abgelehnt, mit dem Grundcode `R41`
  in `SelfXService.Requests.log`.
- Geändertes Verhalten: Eine ID, die ein Administrator aus `BlockedActions` entfernt, ist erlaubt, sobald die Liste 60 Sekunden lang
  nicht geschrieben wurde, oder höchstens etwa anderthalb Minuten, nachdem die ganze Liste oder der Richtlinienschlüssel entfernt wurde
  (vorher sofort); solange die Gruppenrichtlinie die Liste weiter schreibt oder der Schlüssel nicht lesbar ist, bleibt sie gesperrt. Wird die Uhr des Geräts zurückgestellt, liegt die Zeit des letzten Schreibens in der Zukunft, und die IDs bleiben
  gesperrt, bis die Uhr sie um 60 Sekunden überschritten hat. Ein ungeschützter Richtlinienschlüssel (Ereignis 4019) hebt weiter jede
  Sperre sofort auf. Nicht auf einem Gerät ausprobiert: eine Sperre während `gpupdate /force` mit einer echten Gruppenrichtlinie; die
  Tests bauen die Zustände der Liste in einem Testschlüssel nach.

- Ein Bericht, den ein Nutzer in einem Programm offen hält (oder ein Ordner von ihm in `ProgramData\SelfX\Reports`), stoppt die
  Installation und jedes Update nicht mehr. Vorher verlangte das Aufräumen des Datenordners für jeden Eintrag das Recht zum Löschen,
  auch für Einträge, die es behält, und eine Datei, die ohne Freigabe zum Löschen offen war, beendete die Installation mit Exit-Code 1.
  Jetzt wird ein Eintrag von SYSTEM oder den Administratoren ohne dieses Recht geprüft; ein zu entfernender Eintrag, der in einem
  Ordner in Benutzung ist, den sein Nutzer ohnehin ändern darf, bleibt und wird im Protokoll der Installation genannt
  (`SELFX-SAFEDELETE-INUSE`), der Rest wird entfernt. Anderswo bleibt ein Eintrag in Benutzung ein Fehler. Nicht geändert: Ein
  `ProgramData\SelfX`, den ein Standardnutzer vor der ersten Installation angelegt hat und offen hält, stoppt die Installation weiterhin
  (als Administrator löschen oder diesen Nutzer abmelden).
- *Protokolle an den Support senden* und das Ticket nutzen den Ordner in *Downloads* nur, wenn *Downloads* im Profil des Nutzers liegt,
  ohne Verknüpfung zwischen Profil und *Downloads*, und nur, solange kein anderes Konto ein Recht auf den Ordner hat. Ein neuer Ordner
  wird mit Rechten nur für den Nutzer, SYSTEM und die Administratoren angelegt. Vorher bestand ein auf ein anderes Laufwerk verschobener
  *Downloads*-Ordner (zum Beispiel `D:\Downloads`) die Prüfungen, und die Berichte dort erbten die Rechte dieses Laufwerks, mit denen
  andere Nutzer sie oft lesen konnten. Geändertes Verhalten: Ein solcher *Downloads*-Ordner wird nicht genutzt; SelfX nimmt
  `%LOCALAPPDATA%\SelfX\Reports` (mit denselben Prüfungen). Dateien, die eine frühere Version dort geschrieben hat, bleiben; lösche sie von
  Hand, wenn andere Konten den Ordner lesen können.
- `Uninstall.ps1 -RemoveLogs` lässt einen leeren `%ProgramData%\SelfX` zurück, den nur SYSTEM und die Administratoren öffnen können.
  Vorher konnte ein Standardnutzer den Ordner nach der Deinstallation anlegen und eine Inventardatei schreiben, die eine
  Datensammlungsregel übernahm. Die Beispielregel `SelfX-Inventory-DCR.json` verwirft jetzt Zeilen mit einem anderen Schema und setzt
  eine Zeit in der Zukunft auf die Zeit der Aufnahme; `docs/de/Monitoring.md` empfiehlt, die Regel nur Geräten mit installiertem SelfX
  zuzuordnen. Zeilen eines Geräts, auf dem SelfX nie installiert war, bleiben nicht vertrauenswürdig. Die Transformation einer
  bestehenden Regel von Hand ändern.
- Das Protokoll der SelfX-Teile, die als SYSTEM oder als Administrator laufen (`%ProgramData%\SelfX\Logs`), prüft jede Zeile an der
  offenen Datei: Datenordner und `Logs` werden vor und nach dem Öffnen geprüft (keine Verknüpfung, Besitzer SYSTEM oder die
  Administratoren, kein anderes Konto darf sie ändern), dazu Besitzer und Rechte der offenen Datei selbst. Schlägt eine Prüfung fehl,
  wird die Zeile nicht geschrieben. Vorher wurden die Ordner einmal beim Start über ihren Pfad geprüft.
- SYSTEM-Aktionen starten nur mit einem von Microsoft signierten PowerShell 7. Vor jedem Start prüft der Dienst jetzt die Signatur
  von `pwsh.exe` so, wie `Install.ps1` es tut: eine gültige Signatur, eines der zwei Microsoft-Stammzertifikate und den Signierer
  Microsoft Corporation. Die Datei bleibt bis zum Ende des Skripts gegen Änderungen gesperrt. Sonst startet nichts: Die Antwort ist
  `ERROR PowerShell 7 is not trusted`, der Grundcode R42, das Ereignis 4003. Die Prüfung arbeitet offline und prüft daher nicht, ob
  ein Zertifikat gesperrt wurde. Das Ereignis 4003 kommt auch, wenn sich `pwsh.exe` für die Prüfung nicht öffnen lässt, zum Beispiel
  weil ein anderes Programm es hält. Vorher wurde ein so gehaltenes `pwsh.exe` als zu alt gemeldet (R25), ohne Ereignis.
- Eine SYSTEM-Aktion, die der Stopp des Dienstes beendet, meldet jetzt Ereignis 4012 mit dem Ergebnis `ServiceStopped` und ohne
  Exitcode. Vorher zeigte es den Exitcode 1, den Windows beim Beenden des Prozesses setzt.
- `Install.ps1` läuft nur einmal gleichzeitig. Ein zweiter Lauf, zum Beispiel Intune und ein Lauf von Hand, ändert nichts, solange
  der erste noch läuft, und endet mit Exitcode 1618, damit Intune es später erneut versucht. Die Sperre ist die Datei
  `<Installationsordner>.InstallLock` neben dem Installationsordner. Sie verschwindet, wenn der Lauf endet.
- Der Dienst hält das Job-Objekt eines Laufs in einem Handle-Typ, den Windows genau einmal schließt. Am Verhalten ändert sich nichts.
- Auf einem Gerät ausprobiert (Kurztest von 3.1.2): ein Stopp des Dienstes während einer Aktion (Ereignis 4012) und ein zweiter
  `Install.ps1`, von Hand gestartet, während einer läuft (1618). Nicht auf einem Gerät ausprobiert: ein Update von PowerShell 7 während
  der Dienst läuft und zwei gleichzeitige Läufe von `Install.ps1` unter Intune (die automatischen Tests liefen).
- Der Bericht der Geräteprotokolle liest die eigenen Nutzerprotokolle mit derselben Prüfung wie der Sitzungsbericht: nur unter
  den eigenen Protokollordnern, kein Ordner und kein Link, und an der geöffneten Datei eine einfache Datei des Nutzers. Vorher
  wurde an der geöffneten Datei nur der Eigentümer geprüft.
- Der Sitzungsbericht arbeitet nur in PowerShell 7, wie das Fenster. Die Zweige für Windows PowerShell 5.1 wurden entfernt.
- Mit eingeschaltetem Ticket geht die E-Mail des Sitzungsberichts auf einem Terminalserver den Weg eines Tickets: an die
  Ticket-Adresse des Geräts mit ihrem Cc, mit dem Betreff eines Tickets (`[<Ticket_Tag> Sitzungsprotokolle] <Server>`) und den
  festen Feldern eines Tickets über dem Text. Mit ausgeschaltetem Ticket geht sie wie bisher an `Support_Mail`; ihr Betreff
  beginnt jetzt mit `[SelfX]`, damit man die E-Mail erkennt und filtern kann. Neuer Text
  `SessionReport_Ticket_Kind` in allen 24 Sprachen.
- Der Betreff der E-Mail mit den Geräteprotokollen beginnt jetzt auch mit `[SelfX]` (zum Beispiel
  `[SelfX] Geräteprotokolle von PC-0815`). Eine Regel im Helpdesk, die auf den alten Betreff prüft, muss angepasst werden.
- Die Texte des Sitzungsberichts wurden in allen 24 Sprachen gegengelesen. Deutsch: „Mit dem klassischen Outlook wird der
  Bericht gleich angehängt“ (auch in den Texten der Geräteprotokolle und des Tickets).
- Nicht auf einem Gerät ausprobiert: die E-Mail des Sitzungsberichts mit eingeschaltetem Ticket und Ticket-Zuordnung auf einem
  Terminalserver (die automatischen Tests liefen).
- Auf einem Gerät ausprobiert (Kurztest von 3.1.2): ein Update, während der Nutzer den eigenen Gerätebericht offen hält. Nicht auf
  einem Gerät ausprobiert: ein verschobener *Downloads*-Ordner auf einem zweiten Laufwerk, `-RemoveLogs` unter Intune und die neue Transformation in einem Log-Analytics-Arbeitsbereich (die automatischen Tests liefen).

### Für Nutzer

- Auf Arabisch, Persisch und Urdu stehen Titel mit einem lateinischen Teil in Klammern in den Karten des Gerätestatus und in der
  Lösungsliste in der richtigen Reihenfolge, zum Beispiel ein Laufwerk (`(C:)`) oder ein Programmname (`(chkdsk)`). Vorher konnten der
  Doppelpunkt oder eine Klammer auf der falschen Seite stehen. Screenreader, Logs und Berichte behalten den Text ohne Zusatzzeichen.
  Getestet mit `Test-UI.ps1`, der auch die gezeichnete Reihenfolge der Zeichen misst; im Fenster eines installierten Geräts nicht angesehen.
- In Französisch, Spanisch und Italienisch spricht SelfX den Nutzer in der Sie-Form an, wie es die Regel für diese Sprachen vorsieht.
  Sieben Texte hatten noch die vertraute Form: der Ticket-Hinweis (`Ticket_Row_Text`) in Französisch und Spanisch sowie einzelne
  Sätze in Spanisch und Italienisch. Die Bedeutung bleibt gleich.
- Die Suche mit mehreren Wörtern sucht nach einem der Wörter, wenn keine Lösung zu allen passt. Gibt es Lösungen, die zu allen Wörtern
  passen, zeigt sie weiterhin nur diese. Sonst listet sie die Lösungen, die zu mindestens einem Wort passen, und ein Hinweis sagt, dass
  keine Lösung zu allen Wörtern passt; er bietet auch *Hilfe und Support* an. Ein Wort, das zu mehr als der Hälfte der angebotenen
  Lösungen passt (zum Beispiel *nicht*), zählt ab 10 Lösungen nicht. Lösungen mit mehr Treffer-Wörtern stehen zuerst, dann die mit
  selteneren Wörtern. Ein Verweis auf den Gerätestatus steht über dem Hinweis. Eine Suche mit einem Wort, eine Suche ganz ohne Treffer
  und eine leere Suche arbeiten wie bisher. Neuer Text `Search_Partial_Text` in allen 24 Sprachdateien.
- Geändertes Verhalten: Ein Wort ohne Buchstabe oder Ziffer (ein Zeichen wie `-` oder ein unsichtbares Zeichen) zählt in keiner Suche
  mehr. Vorher passte ein solches Wort zu jeder Lösung: Allein zeigte es den ganzen Katalog, neben einem Wort ohne Treffer alles. Eine
  Suche nur aus solchen Wörtern zeigt jetzt die normale Liste. Der Verweis auf den Gerätestatus steht jetzt auch über dem Text „Dazu habe
  ich keine Lösung gefunden“.
- Neue Suchwörter in allen 24 Sprachen: Outlook, Word, Excel, WLAN, Internet und Computer langsam, E-Mail-Programm hängt, E-Mail geht
  nicht, kein Ton im Headset, Programm oder Software fehlt. Auf Deutsch und Englisch auch andere Wörter für Computer und Passwort,
  Schreibweisen von E-Mail und Alltagswörter.
- Getestet mit `Test-GuidedStart.ps1` (Suchen im ausgelieferten Katalog auf Deutsch und Englisch, die Regel für häufige Wörter, die
  Reihenfolge, Zeichen und unsichtbare Zeichen, eine gesperrte Aktion) und `Test-UI.ps1` (der Hinweis bei 200 % Textgröße auf Deutsch
  und Französisch); im Fenster eines installierten Geräts nicht ausprobiert, mit der Sprachausgabe nicht ausprobiert.

### Für die IT

- Der Betreff eines Tickets nennt nach dem Gerätenamen die Zuordnung, die beim Routing gegriffen hat: den Group Tag des Geräts oder
  den ersten `OU=`-Teil seiner OU (zum Beispiel `[SelfX Störung] PC-0815 – DE-IT1-BER`). Ohne passende Regel aus
  `Ticket_Config.xml` (Standard-Empfänger, am Gerät gesetzte Adresse, Adresse aus der Richtlinie) wird nichts angehängt. Verwendet
  wird nur ein einfacher Name mit höchstens 64 Zeichen; ein OU-Name mit anderen Zeichen wird weggelassen. Der Betreff nennt weder die
  Aktion noch die Vorgangsnummer.
- Geändertes Verhalten: Filter eines Ticketsystems, die den ganzen Betreff vergleichen, müssen den neuen Teil zulassen.
- Nicht auf einem Gerät getestet: der Ticket-Entwurf in einem Mailprogramm mit Group Tag, mit OU und ohne Treffer (die automatischen
  Tests liefen durch).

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
- Der Quelltext des Dienstes ist jetzt der Ordner `Service\SelfXService`: eine Klasse in mehreren Dateien, nach Aufgaben geteilt (Pipe,
  Anfragen, Regeln, Dateiprüfung, Vertrauen, Skriptstart, Job, Ereignisse, Aufräumen, Debug-Modus, Richtlinien), dazu `SafeTree.cs`,
  `SelfXTrust.cs` und `Program.cs`. Der Dienst tut dasselbe wie vorher: dieselben Typen, Methoden, Konstanten und Grenzwerte; ein Vergleich
  der gebauten Programme fand in jeder Methode denselben Code (nur die Reihenfolge unabhängiger Zuweisungen der statischen Felder ist anders). `SelfX.Binaries.json` nennt jede Datei des Ordners. `Install.ps1`, der
  Paketbau und der Paket-Assistent lehnen ein Paket mit einer geänderten, fehlenden oder zusätzlichen Datei in diesem Ordner, einem
  Unterordner, einer anderen Datei oder einem Link dort ab. Nicht auf einem Gerät ausprobiert: Installation und Update mit so gebautem
  Paket (die Prüfungen liefen in den Tests).
- Während einer Anfrage liest der Dienst `Issues_List.xml`, `Health_Config.xml` und `Tool_Config.xml` höchstens einmal (vorher las ein `RUN`
  eines normalen Nutzers den Katalog und `Health_Config.xml` je zweimal und `Tool_Config.xml` bis zu zweimal). Alle Prüfungen der Anfrage
  sehen denselben Stand einer Datei und entscheiden wie vorher, in derselben Reihenfolge. Eine neue Konfiguration gilt ab der nächsten
  Anfrage: Eine laufende Anfrage behält die Werte aus `Tool_Config.xml`, die sie zu ihrem Beginn gelesen hat. Die Dateiprüfung vor einem
  Start liest die Dateien von der Platte, und die zwei Einstellungen, die nach dieser Prüfung gebraucht werden, werden dann neu aus der Datei
  gelesen (`Service_FileCheck`, und `TerminalServer_Health` für die Inventardatei). Außerhalb einer Anfrage (Hintergrundprüfung, Aufräumen)
  liest jeder Leser die Datei selbst, wie bisher.
- Ereignis 4013 meldet bekannte Fehler nach einem Neustart des Dienstes nicht mehr erneut. Nach jeder Prüfung hält der Dienst die gemeldeten Zeilen in
  `ProgramData\SelfX\Cache\Health.reported.json` fest (Art, Name und Status) und übernimmt die Datei beim nächsten Start, wenn sie höchstens 24 Stunden
  alt ist; gemeldet werden nur Zeilen, die sich seitdem geändert haben. Ein Fehler, der nie gemeldet wurde (der Dienst endete zwischen Prüfung und
  Ereignis, oder die Drosselung hat das Ereignis ausgelassen), wird nach dem Neustart weiter gemeldet. Ereignis 4014 arbeitet genauso: Der
  Dienst hält den letzten Zustand je Intune-App in `ProgramData\SelfX\Cache\Apps.reported.json` fest (nur App-ID und Zustand), eine weiter
  fehlgeschlagene App wird nach einem Neustart nicht erneut gemeldet, und eine App, deren Ereignis ausgelassen wurde, meldet die nächste Prüfung. Eine App, die der
  Cache nicht mehr führt, vergisst der Dienst; die Grenze von 200 Apps hält so keine neue App auf. Die Hintergrundprüfung schreibt nach dem Start einmal eine
  Zeile, wenn sie noch nicht läuft, weil die letzte volle Prüfung jünger als das Intervall ist (nach dem ersten Lauf der Hintergrundprüfung nicht mehr;
  `StartDelaySeconds` ist der früheste Zeitpunkt der ersten Prüfung, fällig ist sie ein Intervall nach der letzten vollen Prüfung, jetzt in
  `Health_Config.xml` und der Konfigurationsanleitung beschrieben), mit dem Zeitpunkt der nächsten Prüfung. Eine Einzelprüfung einer Zeile durch einen
  Nutzer verschiebt die Hintergrundprüfung nicht mehr: Das Intervall zählt ab der letzten Hintergrundprüfung oder vollen Prüfung eines Nutzers, nach dem
  Start des Dienstes ab der Zeit des letzten Status. Nicht auf einem Gerät ausprobiert.

- Eine `HEALTH`-Anfrage belegt nicht mehr den Platz von `RUN`. Vorher konnten wiederholte `HEALTH <Id>`-Anfragen mehrerer
  Nutzer den Platz so lange besetzen, dass eine Reparatur eines anderen Nutzers `BUSY` bekam. `HEALTH` hat jetzt einen
  eigenen Platz; eine Anfrage darf auf eine laufende Prüfung warten, jede weitere bekommt sofort `BUSY` (Logcode `R34`,
  Grenze `MaxWaitingHealthRequests`). Eine laufende Reparatur hält `HEALTH` weiterhin fern. Ein gefiltertes `HEALTH` kommt
  nie aus dem Cache, der Status nach einer Reparatur bleibt also frisch. Jeder Nutzer hat höchstens eine `HEALTH`-Anfrage in Arbeit
  (laufend oder wartend, Grenze `MaxHealthRequestsPerUser`); eine weitere Anfrage desselben Nutzers bekommt sofort `BUSY` (Logcode
  `R05`, Ereignis 4002), ein Konto kann also nicht die laufende Prüfung und den Warteplatz zugleich halten. Eine Anfrage, die gewartet hat,
  wird abgelehnt (`R06`), wenn während ihrer Wartezeit eine Reparatur gestartet ist. Nicht mit zwei
  angemeldeten Nutzern auf einem Gerät ausprobiert.

- Der Bericht eines normalen Nutzers enthält jetzt die eigenen Aktionen des Nutzers (`Own-Actions.txt`) und einen Problembericht
  (`SelfX-Problembericht.md`). Eine Aktion gehört einem Nutzer nur über die SID, die der Dienst geschrieben hat: im Kopf einer Lauf-Datei
  des Debug-Modus oder in Start-, End- und Ablehnungszeile von `SelfXService.log`. Andere Nutzer, Hintergrundläufe und Statusprüfungen
  erscheinen nie. Ein Datenschutzfilter (`SelfXPrivacy.ps1`), den auch der Text für Copilot Chat nutzt, ersetzt Profilpfade, Konten, SIDs
  (*User-1*, *User-2*), IP- und MAC-Adressen, den Server eines UNC-Pfads, Hostnamen der eigenen Domäne und Geheimnisse; er hat je Bericht
  ein Zeitlimit von 30 Sekunden. Der Filter ist nicht vollständig; die Anleitungen nennen, was stehen bleiben kann. Neues Issue-Formular
  `bug_report.yml`; SelfX erstellt selbst nie ein Issue.
- Geändertes Verhalten: Start-, End- und Ablehnungszeile einer Aktion in `SelfXService.log` nennen die SID des Aufrufers vor dem
  Kontonamen (`for <SID>`, `from <SID>`). Werkzeuge, die diese Zeilen lesen, müssen die neue Form nehmen. Zeilen eines älteren Dienstes
  haben keine SID und werden nie einem Nutzer zugeordnet.
- Geändertes Verhalten: *Protokolle an den Support senden* gibt einem erhöhten Administrator auch `SelfXService.log.2.old`, `.3.old`, die
  Lauf-Dateien aus `Logs\Runs` (ungefiltert, innerhalb der 30 MB) und den Problembericht des eigenen Kontos. `Logs` und `Logs\Runs` werden
  nur gelesen, wenn nur SYSTEM und Administratoren sie ändern können. Der Problembericht nimmt die SelfX-Version aus `SelfX.Code.json` und
  nennt die Regel, nach der die Aktion gewählt wurde. Sein Feld „Mode“ zeigt jetzt `Client` oder `TerminalServer`; vorher stand dort immer `unknown`.
- Auf einem Gerät mit Windows 11 und einem Konto geprüft: der Bericht mit und ohne Debug-Modus, der Bericht eines erhöhten
  Administrators und die neuen Logzeilen des Dienstes. Noch nicht auf einem Gerät geprüft: zwei Konten auf einem Gerät (auch zwei
  Konten mit gleichem Namen), `DeviceLogs_Compress` = `False`, ein Terminalserver.
- Geändertes Verhalten: *App-Installationen erneut versuchen* und *Defender-Schnellscan* nennen nichts mehr von anderen Nutzern. Die
  Ausgabe der App-Wiederholung nennt nur die Anzahl der Apps; ihr Protokoll nennt die App-ID, die Art des Schlüssels (Gerät oder Nutzer),
  den Zustand und den Fehlercode, keinen App-Namen und keine Nutzer-Objekt-ID. Der Schnellscan nennt die Anzahl der Bedrohungen und
  verweist auf die Windows-Sicherheit; sein Protokoll nennt nur die Anzahl, keinen Bedrohungsnamen. Fehler
  nennen nur den Typ der Ausnahme, nie ihren Text (einen Registrypfad, einen Dateipfad). Die Exitcodes ändern sich nicht. Der Text
  *Nicht mehr nötig* der App-Wiederholung bleibt gleich. Zeilen, die eine ältere Version ins Skriptprotokoll geschrieben hat, können noch
  Namen enthalten; sie bleiben (gefiltert) im Bericht des Nutzers, der die Aktion gestartet hat, bis `DeviceLogs_Days` vergangen ist.
- Geändertes Verhalten: Die Zeile *Firmen-Apps* des Gerätestatus nennt nur Apps des Geräts und Apps, die `Health_Config.xml` benennt.
  Jede andere App eines Nutzerkontos wird als *App of a user account* mit ihrem Fehlercode gezählt und wird nicht mehr für den Neuversuch
  einer einzelnen App angeboten (*Alle Probleme beheben* versucht weiterhin alle fehlgeschlagenen Apps). Vorher nannte die Zeile auch Apps
  anderer Nutzer. Dasselbe gilt für den Text für Copilot Chat. Ein Schlüssel des Intune-Caches, den SelfX nicht erkennt, oder ein Cache,
  der nicht gelesen werden kann, ergibt jetzt einen festen Text in der Zeile statt des Schlüsselpfads.
- Zusätzlich noch nicht auf einem Gerät geprüft: die App-Wiederholung mit einer fehlgeschlagenen App (auch im Cache eines zweiten Kontos),
  der Neuversuch einer App aus der Statuszeile, der Defender-Schnellscan mit einer Testdatei im Profil eines zweiten Kontos, der Bericht
  nach diesen Aktionen, die Zeile *Firmen-Apps* mit einer App eines zweiten Kontos.
- Der Dienst startet nur Skripte, die im installierten Katalog als Systemaktion stehen. Nutzer können nie einen
  Pfad, Code oder Argumente übergeben.
- Vor jedem Skriptstart prüft der Dienst die Rechte der Installation und die installierten Dateien gegen die
  Dateilisten. Code und Konfiguration liegen in zwei Ordnern (`App` und `Config`) mit eigenen Dateilisten.
- Vertrauen per Hash oder per Signatur; AppLocker-Herausgeberregeln und App Control for Business (WDAC) werden
  unterstützt.
- Die Pipe nimmt nur lokale Nutzer an, begrenzt die Verbindungen je Nutzer und gibt jeder Anfrage eine Frist. Das
  Fenster prüft, dass es mit dem echten Dienst spricht, und schickt Aktionen nur an einen bestätigten Dienst.
- Mehrere Nutzer auf einem Gerät: Störende Aktionen sind gesperrt, solange ein anderer Nutzer angemeldet ist (auch
  in einer getrennten Sitzung); der Bericht mit den Geräteprotokollen enthält nur die eigenen Daten des anfragenden
  Nutzers.
- Der Lösch-Helfer folgt nie Junctions, auch nicht, wenn ein Ordner getauscht wird, während er offen ist.
- Der Dienst behält `SeLoadDriverPrivilege` nur für den Neustart der Netzwerkadapter: Direkt nach jedem Start
  entfernt er das Recht aus jedem anderen Skript, das er ausführt; ein Skript, das es noch hat, wird beendet
  (Ereignis 4012 mit dem Ergebnis `PrivilegeError`).
- *Netzwerkverbindung neu starten* startet die physischen Adapter neu, die verbunden oder getrennt sind (Kabel und
  WLAN, keine abgeschalteten, VPN- oder Hyper-V-Adapter), wartet bis zu 60 Sekunden, bis die vorher verbundenen
  wieder verbunden sind, und meldet nur Erfolg, wenn mindestens ein Adapter wieder verbunden ist. Die Bestätigung
  nennt die Adapter des Geräts (Kabel und WLAN) statt aller Adapter.
- Eigenes Windows-Ereignisprotokoll *SelfX* mit Vorgangsnummer, Gründen und Zeiten für Aktionen als SYSTEM, für
  Defender for Endpoint oder ein SIEM.
- Begrenzte Ereignisse: 4099 mit der Zahl der ausgelassenen Einträge wird etwa 15 Sekunden nach dem Ende des
  Zeitfensters geschrieben, auch wenn kein weiteres Ereignis dieser ID folgt, und für jede offene Zahl sofort, wenn
  der Dienst stoppt oder Windows herunterfährt. Vorher kam die Zahl erst mit dem nächsten Ereignis derselben ID und
  ging beim Stoppen verloren. Grenzen und Ereignis-IDs bleiben gleich. Noch nicht auf einem Gerät geprüft: der
  Zeitgeber, der Neustart des Dienstes und das Herunterfahren von Windows.
- Abgelehnte Anfragen im Monitoring: 4099 zählt jede abgelehnte Anfrage, auch die, die `SelfXService.log` wegen seiner
  Grenze von 20 Zeilen je Minute nicht einzeln schreibt (25 abgelehnte Anfragen ergeben 10× 4002 und ein 4099 mit 15
  statt 10). Die Zeile `Rate limit: n further rejected request(s) ...` im Log kommt spätestens etwa 15 Sekunden nach
  dem Ende der Minute und beim Stoppen des Dienstes, nicht erst mit der nächsten Ablehnung, und geht beim Neustart
  nicht mehr verloren. Grenzen, Ereignis-IDs, Texte und Antworten bleiben gleich; das Ereignisprotokoll bekommt nicht
  mehr Einträge als vorher. Noch nicht auf einem Gerät mit installiertem Paket geprüft.
- `SelfXService.log` ist lesbar: Der Dienst startet jede PowerShell mit `NO_COLOR=1` und ohne geerbtes `TERM`, `COLORTERM`,
  `FORCE_COLOR` oder `CLICOLOR_FORCE`; Fehler und Ausgabe von PowerShell stehen als Klartext im Protokoll und nicht mehr als
  `?[31;1m` und `?[0m`. Ein Programm, das ein Skript startet, erbt `NO_COLOR` ebenfalls; eines, das es ignoriert, kann weiter
  Farbcodes schreiben, die als `?[...` erscheinen. Ein Escape-Zeichen in der Ausgabe eines Skripts wird weiterhin durch `?` ersetzt. Noch nicht auf einem Gerät geprüft: eine fehlschlagende Aktion (zum Beispiel Neustart des Intune-Dienstes) im
  Protokoll eines installierten Dienstes.
- Die Vorgangsnummer steht auch in den Skriptlogs: Jedes Skript, das der Dienst startet, bekommt sie in `SELFX_RUN_ID`,
  und jede Zeile eines Skriptlogs, das `Write-SelfXLog` in `%ProgramData%\SelfX\Logs` schreibt, beginnt die Meldung mit
  `[Run <Vorgangsnummer>]`, auch bei *Protokolle an den Support senden*. Nur der Sammler `Collect-DeviceLogs.ps1`, den diese
  Aktion als Unterprozess startet, schreibt kein eigenes Log; sein Bericht trägt keine Nummer. Ein Skriptlog gehört damit
  ohne Uhrzeitvergleich zu seinem Lauf. Der Dienst entfernt vorher jede `SELFX_*`-Variable aus
  seiner eigenen Umgebung, damit nur seine eigenen Werte ein Skript erreichen; ein Wert in anderer Form wird mit einer
  Warnzeile ignoriert. Nutzerlogs bleiben, wie sie sind. Noch nicht auf einem Gerät geprüft: eine Aktion und die
  Hintergrundprüfung mit installiertem Dienst.
- Eine Meldung ist ein Eintrag in den Logs des Fensters, des Statussymbols und der Skripte (`Write-SelfXLog`). Wie in
  `SelfXService.log` werden ESC, jedes andere Steuerzeichen, U+0085, U+2028 und U+2029 durch `?` ersetzt. Ein Text mit
  einem davon kann dadurch keinen Eintrag mehr zerreißen oder einen eigenen vortäuschen (vorher konnte ein Anzeigeprogramm
  ihn als neue Zeile mit eigener Uhrzeit zeigen). Ein Zeilenumbruch (auch ein einzelnes CR, das vorher weggelassen wurde)
  geht weiter in einer eingerückten Zeile. Der Tabulator bleibt, die Länge wird nicht gekürzt. Eine Funktion erledigt das
  für alle. Noch nicht auf einem Gerät geprüft: das Fenster und ein installierter Dienst mit einer Meldung, die solche
  Zeichen enthält (zum Beispiel der französische Neustart-Hinweis).
- Lizenztexte auf jedem Gerät in `App\Licenses`. Die .NET-Laufzeit in den beiden Single-File-Programmen steht unter der
  Microsoft .NET Library License; ihr Text wird mitgeliefert, und die Hinweisdateien erklären, welche Teile MIT sind und welche
  unter den Bedingungen von Microsoft stehen. `THIRD-PARTY-NOTICES.txt` im Repository enthält die Lizenzen der Teile anderer
  Hersteller mit ihren Texten. Sie wird nach `App\Licenses` installiert und liegt im Nutzlast-Archiv. Wer SelfX Service herunterlädt, installiert, nutzt oder weitergibt, erkennt sie an.
- Jedes Paket enthält die Lizenztexte: das vollständige Paket in `App\Licenses`, das Konfigurationspaket in `Licenses`
  (wird nicht installiert; auf dem Gerät bleiben die Texte des vollständigen Pakets). Der Paket-Assistent baut kein Paket aus
  einer Nutzlast ohne sie, und der Release-Build stoppt, wenn einer fehlt.
- Auch die Dateien, die einzeln weitergegeben werden, nennen ihre Lizenz: Die Release-Datei mit den administrativen Vorlagen
  enthält `LICENSE.md`, und das Erkennungsskript sowie `tools\Intune\Detect-SelfXHealth.ps1` nennen im Kopf die MIT-Lizenz und
  das Quell-Repository.
- Keine fremde DLL und keine Windows-SDK-Projektion auf dem Gerät. Die NuGet-Pakete des Builds kommen nur von
  nuget.org mit Pflicht-Signatur des Repositorys.
- Debug-Modus auf Zeit. Ein Administrator schaltet ihn mit `DebugUntilUtc` in `HKLM\SOFTWARE\SelfX\Diagnostics`
  ein (ein Zeitpunkt in UTC, zum Beispiel per Intune-Skript). Die Installation legt diesen Schlüssel mit den Rechten des
  Vertrauensankers an (eine Reparatur unsicherer Rechte löscht auch den Wert) und die Deinstallation entfernt ihn; es muss also
  nur der Wert gesetzt werden. Der Dienst nutzt den
  Schlüssel nur, wenn ausschließlich SYSTEM und Administratoren ihn ändern dürfen, und höchstens 72 Stunden nach seiner
  letzten Änderung; danach endet er von selbst. Solange er an ist, bekommt jede Aktion als SYSTEM eine Lauf-Datei in
  `Logs\Runs` (Ausgabe, Exitcode, Aufrufer, Zeiten; 1 MB, 200 Dateien für alle Läufe, 14 Tage; nur SYSTEM und
  Administratoren können sie lesen), jede Anfrage an den Dienst eine Trace-Zeile ohne ihren Text (20 pro Minute), und
  `SelfXService.log` hält 16 MB mit drei älteren Dateien (die zwei zusätzlichen werden 14 Tage nach dem Debug-Modus gelöscht).
  Der Dienst setzt `SELFX_DEBUG` = `1`, und `Write-SelfXLog` kennt die Stufe `Debug`; die mitgelieferten Skripte schreiben
  noch keine Zeilen dieser Stufe, eigene Skripte der Firma können sie nutzen. Ereignisse 4016 (ein), 4017 (aus) und 4018
  (Schlüssel nicht geschützt). Keine Anfrage an den Dienst kann ihn schalten, und an dem, was erlaubt ist, ändert sich nichts.
  *Protokolle an den Support senden* sammelt die zusätzlichen Protokolldateien und die Lauf-Dateien nicht; Administratoren
  lesen sie in `%ProgramData%\SelfX\Logs`. Noch nicht auf einem Gerät geprüft: das Einschalten per Intune-Skript, eine
  fehlschlagende Aktion mit ihrer Lauf-Datei, das Ende nach Ablauf der Zeit, der Schlüssel nach Installation, Update und
  Deinstallation.
- Ausführliche Protokolle für Nutzer. In den *Einstellungen* kann jeder Nutzer *Ausführlich protokollieren (24 Stunden)*
  einschalten. Dann schreiben Fenster und Statussymbol Zeilen der Stufe `Debug` in die eigenen Protokolle des Nutzers: jede
  Anfrage an den Dienst (Art, Skript einer Aktion, Art der Antwort, Exitcode, Dauer, nie ihre Werte oder der Text der Antwort),
  den Wechsel einer Seite und die Antwort einer Aktion. Der Schalter liegt in `HKCU\Software\SelfX`, endet nach 24 Stunden von
  selbst und schaltet nie den Dienst. Noch nicht auf einem Gerät geprüft: der Schalter als normaler Nutzer und auf einem
  Terminalserver, das Ende nach 24 Stunden in einem offenen Fenster.
- Die Statusmeldung des Fensters und des Tray-Symbols (Fehlertext des Statusjobs) ersetzt U+0080 bis U+009F wie die übrigen Steuerzeichen. Vorher ging alles außer U+0085 durch. Normaler Text bleibt unverändert.
- Prozesse, die eine System-Aktion direkt startet, überleben ihren Lauf nicht mehr. Jeder Lauf (Aktion, erneute
  App-Installation, Prüfung, Hintergrundprüfung) hat ein eigenes Job-Objekt; Prozesse, die ein Skript direkt startet (und ihre
  Nachfahren), gehören dazu, und ein Start mit `CREATE_BREAKAWAY_FROM_JOB` scheitert darin. Bei einer Zeitüberschreitung und
  beim Stoppen des Dienstes beendet der Dienst den Job und damit jeden Prozess des Laufs, auch einen, dessen Elternprozess
  schon beendet ist (vorher fand `taskkill` nur Prozesse unter einem noch laufenden Elternprozess). Geändertes Verhalten:
  Prozesse des Laufs, die 500 ms nach dem Ende von PowerShell noch laufen, werden beendet; die Logzeile hat den Grundcode
  `R33` und die Vorgangsnummer, die Endzeile endet mit `, R33: <n> processes ended`, das Ergebnis bleibt der Exitcode. Ein
  Prozess, der innerhalb der 500 ms von selbst endet, wird nicht gemeldet; mit Rest dauert der Lauf bis zu 500 ms länger. Ein
  Lauf, den der Stopp beendet, bekommt die Logzeile `[R21] Run <Vorgangsnummer> ... was ended because the service is
  stopping.` (Antwort und Ereignis unverändert). Ein Dienst, den ein Skript neu startet, eine geplante Aufgabe und ein Prozess,
  den WMI oder eine andere Komponente für das Skript startet, sind nicht im Job und laufen weiter. Ein Lauf, dessen Job-Objekt
  sich nicht anlegen lässt, startet nicht (`R32`, Antwort *Process control is not available*). Der Dienst startet `taskkill`
  nicht mehr (`HealthStatus.ps1` beendet eine Prüfung über ihrem Zeitlimit weiter damit). Details:
  [Architektur](docs/de/Architecture.md#job-objekt-je-lauf). Mit dem installierten Paket auf einem Gerät geprüft, außer
  *Speicher freigeben* mit kurzem Zeitlimit.
- Die eigenen Aktionen im Bericht der Geräteprotokolle zeigen `R33: <n> processes ended`, wenn der Dienst nach dem Ende von
  PowerShell Prozesse einer Aktion beendet hat (aus der Endzeile des Dienstprotokolls und aus der Lauf-Datei). Eine Lauf-Datei mit
  dieser Zeile wird übernommen; ohne diese Änderung wäre sie übersprungen worden. Mit dem installierten Paket auf einem Gerät
  geprüft.

### Installation und Betrieb

- Richtlinien: Eine Gruppenrichtlinie oder Intune kann Einstellungen von SelfX ohne neues Paket setzen. Neue administrative Vorlage
  `SelfX.admx` mit `en-US` und `de-DE` (Release-Datei `SelfX-Service-<Version>-policy.zip`, auch im Nutzlast-Archiv). Die Werte
  liegen unter `HKLM\SOFTWARE\Policies\SelfX` (nur Computer) und gelten vor den Konfigurationsdateien: Support-Kontakt und
  -Zeiten, Telefonnummern an oder aus (neue Einstellung `Show_Support_Phone`, auch in `Tool_Config.xml` und im Paket-Assistenten),
  Ticket an oder aus und seine Adressen, eine eigene Support-Adresse je Organisation (`Ticket_Org_Mail`, `Ticket_Org_Cc`: je
  Organisationseinheit eine Gruppenrichtlinie oder je Gerätegruppe ein Intune-Profil; nach einer am Gerät gesetzten Adresse, vor
  den Zuordnungen aus `Ticket_Config.xml`), die Seiten und Schalter des Fensters, Sprache, Design und Akzent (Pink oder Blau), das
  Statussymbol, Copilot Chat mit seiner Adresse, das Firmen-Wiki, die Prüfungen von Intune Management Extension, BitLocker und
  Defender, das Inventar, die Netzwerkmessungen, die Aufbewahrung der Protokolle, die Geräteprotokolle, die SID in den Ereignissen,
  ausführliche Protokolle der Nutzer an oder aus, der Debug-Modus des Dienstes und eine Liste gesperrter Aktionen. Jeder Wert wird
  wie der Wert der Datei geprüft; ein ungültiger Wert wird verworfen. Der Schlüssel zählt nur, wenn ausschließlich SYSTEM und
  Administratoren ihn besitzen oder ändern dürfen (die Prüfung des Vertrauensankers); sonst gilt keine Richtlinie, und der Dienst
  schreibt das neue Ereignis 4019. Eine Richtlinie fügt nie ein Skript, einen Pfad oder eine Aktion hinzu: Eine gesperrte Aktion
  blendet das Fenster aus, und der Dienst lehnt sie für jeden Nutzer ab, auch für Administratoren (Logcode `R35`);
  Terminalserver-Einstellungen gehen nur auf `Off`. Der Debug-Modus einer Richtlinie gilt höchstens 72 Stunden ab dem ersten Mal,
  an dem der Dienst den Wert sieht (`ProgramData\SelfX\Cache\Policy.debug.txt`). Das Fenster zeigt in den Einstellungen *Einige
  Einstellungen werden von deiner Organisation verwaltet*. Siehe [Richtlinien](docs/de/Policies.md).
- Richtlinien, Nacharbeit: Eine Reparatur des Gerätestatus, deren Skript oder Nutzerteil gesperrt ist, wird nicht mehr angeboten
  (kein Knopf, nicht in *Alle Probleme beheben*, nicht gezählt). Sperrbar sind nur Aktionen des Katalogs; im gelieferten Paket hat
  keine Reparatur einen Katalogeintrag, `BlockedActions` sperrt also keine davon (eine ganze Prüfung schaltest du mit `Health_IME`,
  `Health_BitLocker` oder `Health_Defender` ab). IDs in `BlockedActions` werden ohne Groß- und Kleinschreibung verglichen, im
  Fenster und im Dienst; eine ID, die kein Katalogeintrag trägt, sperrt nichts und steht einmal in den Protokollen. Der Hinweis
  *Einige Einstellungen werden von deiner Organisation verwaltet* erscheint jetzt bei jedem Wert der Richtlinie (auch Prüfungen,
  Netzwerk, Adresse der Organisation und Debug-Modus); Sprache, Design, Farbe und Statussymbol bleiben Vorgaben, die Nutzer ändern
  können. Die *Einstellungen* stehen immer in der Navigation, auch wenn Darstellung, Statussymbol und Info abgeschaltet sind
  (vorher waren der Schalter *Ausführliche Protokolle* und die Sprache dann nicht erreichbar). Ein Eintrag des ersten Sehens von
  `DebugUntilUtc`, der da, aber nicht lesbar oder nicht in seiner festen Form ist, hält den Debug-Modus der Richtlinie aus; vorher
  wurde er ersetzt, und die 72 Stunden begannen neu. Ereignis 4019, das die Drosselung der Sicherheitsereignisse weggelassen hat,
  wird bei einer späteren Prüfung geschrieben.
- Richtlinien, zweite Nacharbeit. Geändertes Verhalten: Ist *Designauswahl für Nutzer* (`Show_Theme_Button`) deaktiviert, gelten nur
  `Tool_Theme` und `Ui_Accent`, im Fenster und im Statussymbol; ein vorher gespeichertes Design oder eine Farbe eines Nutzers wird
  ignoriert (nicht gelöscht). Geändertes Verhalten: Ist *Seite Gerätestatus* (`Show_Status_Page`) deaktiviert, zeigt auch das
  Statussymbol keinen Gerätestatus (neutrales Symbol, nur der Name, kein Status im Menü, keine Statusabfrage, keine Benachrichtigungen
  über Probleme); ein Doppelklick und ein Klick auf eine Benachrichtigung öffnen die Startseite; der Hinweis nach einem Update bleibt.
  Die vier Zahlenfelder der Vorlage bieten den Wert des Pakets an (90, 7, 60 und 180). Die Hilfetexte sagen, was *Deaktiviert* und
  *Nicht konfiguriert* bewirken, nennen andere Einstellungen mit ihrem Anzeigenamen, sagen, welche Farben des Pakets bleiben, und
  beschreiben den Start des Statussymbols richtig. Ein leerer Eintrag des ersten Mals von `DebugUntilUtc` gilt als fehlend: Der
  Dienst schreibt einen neuen, und die 72 Stunden beginnen dann. Der Dienst liest den Katalog für unbekannte IDs von `BlockedActions`
  nur nach einer Änderung der Liste oder der Datei neu; die Dateien gemeldeter Zustände liegen auf dem Datenträger, bevor sie
  umbenannt werden. Eine Prüfung von IME, Defender oder BitLocker, die eine Richtlinie oder `Health_Config.xml` ausschaltet, verschwindet
  sofort aus Fenster und Statussymbol: Ihre Zeilen fallen auch aus dem gespeicherten Status weg (vorher blieben sie bis zur nächsten
  vollständigen Prüfung, bis zu 15 Minuten, und zählten als Fehler).
- Die mitgelieferte Sprache ist `Auto` (die Anzeigesprache von Windows des Nutzers); vorher war es `de`.
- `Install.ps1` und `Uninstall.ps1` enden jetzt mit einem klaren Exitcode für Intune: 0 für Erfolg, 1618 für einen vorübergehenden Fehler und 1 für
  jeden anderen Fehler. Vorübergehend sind nur ein Ordner, der sich nicht umbenennen lässt, weil eine Datei darin offen ist oder der Zugriff
  verweigert wird (ein fehlender Ordner oder ein vorhandenes Ziel nicht), ein Dienst, der bei der Installation nicht binnen 60 Sekunden stoppt oder nicht verschwindet,
  und Dateien, die andere Programme bei der Deinstallation noch halten. Intune behandelt 1618 als *Wiederholen* (drei Versuche im Abstand von fünf
  Minuten). Ein abgelehntes Paket, eine falsche Signatur oder ein falscher Hash, ein nicht unterstütztes Windows, unsichere Rechte eines Ordners, ein
  Dienst, den `sc.exe` bei der Deinstallation nicht löschen kann, und ein Rückweg, der im selben Lauf scheitert, sind nie vorübergehend; eine
  erforderliche App, die mit 1 scheiterte, bietet Intune innerhalb von etwa 24 Stunden erneut an. Setzt ein späterer Lauf ein unterbrochenes Update
  fort und sein Rückweg scheitert an einem Ordner oder Dienst in Benutzung, endet er mit 1618, und der nächste Versuch setzt fort. Fehlt PowerShell 7,
  bleibt die Installation in Windows PowerShell 5.1 mit Exitcode 0. Die Ausgabe des Builds, die Anleitung des Paketassistenten und die
  Installationsanleitung nennen die Codes; die Anleitung sagt auch, wo der Grund eines Fehlers steht (die Prüfungen vor dem Start des Protokolls
  schreiben kein Log). Nicht auf einem Gerät ausprobiert: der erneute Versuch in Intune nach einem gesperrten Ordner, ein Update und eine
  Deinstallation mit offener Datei.

- **PowerShell 7 zuerst.** `Install.ps1`, `Uninstall.ps1` und `Collect-DeviceLogs.ps1` werden weiter mit Windows PowerShell 5.1
  gestartet, laufen aber in PowerShell 7 weiter, wenn es da ist: einmal, am festen Pfad `%ProgramFiles%\PowerShell\7\pwsh.exe`,
  nur mit Mindestversion, sicheren Rechten, ohne Link und mit gültiger Signatur des Signierers Microsoft Corporation unter einer
  von zwei Microsoft-Wurzeln, und nur wenn es in einer kurzen Probe direkt davor startet und antwortet (`-Version`, 30 Sekunden),
  mit fester Befehlszeile, in `System32` und mit dem Exitcode von PowerShell 7 für Intune. Ein Pfad-Parameter (`-InstallFolder`,
  `-OutputPath`) wird nur als vollständiger Pfad weitergegeben. Eine 32-Bit-Windows-PowerShell startet PowerShell 7 nie. Ohne nutzbares PowerShell 7 bleibt der Lauf mit einer Warnung in Windows PowerShell 5.1; ein
  unsicheres PowerShell 7 stoppt die Installation weiterhin. `Install.log`, `Uninstall.log` und der Bericht der Geräteprotokolle
  nennen die PowerShell des Laufs. Der Installationsbefehl in Intune bleibt gleich.
- **Installation von Hand aus einem PowerShell-7-Fenster.** Windows PowerShell 5.1, aus PowerShell 7 über `Start-Process` oder
  `cmd.exe` gestartet, erbt die Modulordner von PowerShell 7; der Installer brach dann mit „Get-FileHash … nicht erkannt“ ab.
  Die Skripte berechnen SHA256 jetzt über .NET und laden `Microsoft.PowerShell.Security` aus dem Ordner von Windows PowerShell
  selbst, damit klappt es. Die CI lässt die Installer-Tests auch in dieser Lage laufen.
- Das Windows-Ereignisprotokoll *SelfX* wird über .NET angelegt und entfernt (PowerShell 7 hat kein `New-EventLog`); die
  Registrierung ist dieselbe wie bisher (Nachrichtendatei von .NET Framework).
- `Uninstall.ps1`, aus dem Installationsordner gestartet (`%ProgramFiles%\SelfX\App`), verlässt den Ordner, bevor es in
  PowerShell 7 weiterläuft; so lässt sich der Ordner löschen. `Install.ps1` beendet die wartende Windows PowerShell 5.1 nicht mehr,
  wenn das Paket unterhalb des Installationsordners liegt.
- Neue Option in der Anleitung: Der Installationsbefehl kann `pwsh.exe` direkt starten (mit PowerShell 7 als Abhängigkeit);
  Standard bleibt `powershell.exe`.
- `Install.ps1` und `Uninstall.ps1` brechen ab, wenn `-InstallFolder` kein vollständiger Pfad ist (zum Beispiel `.` oder `SelfX`).
  Vorher las `Uninstall.ps1` einen solchen Pfad im Windows-Ordner und löschte dort.
- `Install.ps1` und `Uninstall.ps1` brechen außerdem vor jeder Änderung ab, wenn `-InstallFolder` eine Laufwerks- oder Freigabewurzel,
  den Windows-Ordner oder einen Ordner darunter, Programme, Programme (x86), ProgramData, einen Pfad mit `.`- oder `..`-Abschnitten, `/`
  oder Gerätepräfix oder einen vorhandenen Ordner mit anderem Inhalt als SelfX nennt. Vorher löschte die Deinstallation einen solchen
  Ordner, und ein Update verschob seinen ganzen Inhalt und löschte ihn. Angenommen wird ein Ordner, der nicht existiert, leer ist, SelfX
  enthält, einen Arbeitsordner eines Updates neben sich hat oder unter „Apps & Features“ genannt ist.

- **Update mit Rückweg.** Ein Update kopiert und prüft die neue Version zuerst neben der installierten; erst dann stoppt der
  Dienst, und die Dateien werden durch Umbenennen getauscht. Scheitert ein späterer Schritt, kommt die Version von vorher mit ihrem
  Dienst und Statussymbol zurück, und die Installation endet mit Exitcode 1. Ein Lauf, der mittendrin stoppte (Strom weg), wird
  beim nächsten Lauf zurückgenommen oder fertiggestellt; solange er nicht fertig ist, meldet die Erkennung „nicht installiert“. Der
  Pfad von `SelfX.exe` bleibt gleich, damit bleiben der Taskleisten-Eintrag des Statussymbols und „immer anzeigen“. Der Dienst
  bleibt angemeldet, wenn sein Pfad gleich ist und er als LocalSystem in einem eigenen Prozess läuft; ein anderes Konto oder ein
  anderer Typ legt ihn neu an. Ein Rückweg, der stoppt (zum Beispiel am Dienst), setzt der nächste Lauf fort, ohne die alten
  Dateien für neue zu halten; eine nicht lesbare Zustandsdatei gilt nie als „keine Installation“. Das Update gilt als vollständig,
  sobald der geschützte Ordner `SelfX.UpdateDone` existiert. Nach einem abgebrochenen Update wird das Paket mit dem Vertrauensmodus
  verglichen, zu dem das Gerät zurückkehrt. Jede Prüfung, die nichts ändert, läuft, bevor `%ProgramData%\SelfX` vorbereitet wird.
  Ein Konfigurationspaket wird abgelehnt, solange ein Update nicht fertig ist. Die Deinstallation entfernt die Arbeitsordner.
- Das Statussymbol zeigt keinen Hinweis „aktualisiert“, wenn die installierte Version älter ist als die, die der Nutzer zuletzt
  gesehen hat (ein älteres Paket oder die Version von vorher nach einem gescheiterten Update).
- Das Konfigurationspaket setzt die Rechte nur noch für den Ordner `Config` zurück, nicht mehr für alles darunter.

- Die Erkennungsprüfung der Paket-Testsuite wird auf einem Gerät mit installiertem SelfX als übersprungen gemeldet; die übrigen Prüfungen laufen weiter. Ohne Installation bleibt die Prüfung aktiv.

- Dienst und Starter sind .NET-10-Programme (eigenständig). Sie werden einmal mit `tools\Build-SelfXBinaries.ps1`
  gebaut und bei der Installation per Hash geprüft.
- **Mehrere Organisationen:** Tickets gehen per Autopilot-Group-Tag oder OU an das richtige Team, wahlweise
  eingegrenzt durch eine Intune-Gerätekategorie. Jede Zuordnung hat ihr eigenes Postfach, Cc, Telefon und ihre
  Servicezeiten. Der Assistent schreibt die Konfiguration und je Group Tag und je Kategorie ein
  Intune-Plattformskript.
- **Terminalserver (Vorschau):** Windows Server 2022 und 2025 als Sitzungshost. SelfX übernimmt den Modus von
  Windows, bietet nur Aktionen für die eigene Sitzung an und kann eine feste Support-Adresse nutzen. Installation
  ohne Intune.
- **Terminalserver: Protokolle der eigenen Sitzung.** Die Geräteprotokolle (*Protokolle an den Support senden* als
  Systemaktion) bleiben auf einem Terminalserver ausgeblendet, und der Dienst lehnt sie ab. Eine neue Nutzeraktion
  *Protokolle deiner Sitzung an den Support senden* baut ein Paket nur aus dem eigenen Konto und der eigenen Sitzung: der
  Name des Servers, die Systeminformationen der Sitzung ohne die übrigen Server-Zeilen, die eigenen SelfX-Protokolle, die
  SelfX-Version und der Modus. Keine Protokolle der Maschine, keine Ereignisprotokolle, nichts von anderen Nutzern, kein
  Aufruf des Dienstes. Auf einem Terminalserver öffnen der Knopf und die Kachel *Protokolle an Support senden* diese
  Aktion und sagen das in ihrem Tooltip. Der Datenschutz-Filter läuft über jede Zeile, die neuesten Protokolle zuerst; er
  ersetzt Benutzernamen, Adressen und erkennbare Geheimnisse, lässt den Namen des Servers stehen und arbeitet mit
  Mustern, findet also nicht alles (zum Beispiel den Namen einer Person in einem Text). Grenzen: 1 MB je Protokoll, 10 MB
  insgesamt, die 40 neuesten Dateien und 30 Sekunden Filterzeit für das ganze Paket; auf einem Test-PC waren die 30
  Sekunden nach etwa 1 MB Protokolltext erreicht, die neuesten Protokolle kommen also vollständig, ältere gekürzt.
  `Notes.txt` im Paket nennt jede erreichte Grenze und jedes ausgelassene Protokoll (zum Beispiel eines, das sich beim
  Lesen geändert hat). Das Paket wird wie die anderen Berichte in *Downloads › SelfX-Berichte* gespeichert (Aufbewahrung
  14 Tage) und wie bisher per E-Mail übergeben; ohne nutzbaren Ordner sagt das Ergebnis das. Das Ticket trägt das Paket
  nicht. Neues optionales Katalogelement `Environment` (`TerminalServer`): Ein solcher Eintrag wird auf einem PC nie
  angeboten. Texte in allen 24 Sprachen. Neuer Test `Test-SessionLogs.ps1`. Nicht auf einem Terminalserver mit zwei
  Sitzungen geprüft.
- **Terminalserver: Statussymbol standardmäßig aus, Nutzerprotokoll im Profil (geändertes Verhalten).** Auf Windows Server startet das
  Statussymbol nicht mehr von selbst: kein Run-Eintrag `SelfXTray`, kein automatischer Start aus dem Fenster, und `SelfX_Tray.ps1` beendet sich sofort. Die neue
  Einstellung `TerminalServer_Tray` = `On` in `Tool_Config.xml` bringt das Symbol wie bisher zurück; der Paket-Assistent fragt sie in einem Paket für
  Windows Server ab (Standard `Off`). Das Statussymbol eines PCs bleibt unverändert. Nach einem Update wird der Run-Eintrag eines Terminalservers entfernt,
  außer die Einstellung ist `On`; ein Update beendet laufende Symbole in allen Sitzungen, und ohne `On` starten sie nicht wieder. Ebenfalls auf dem Terminalserver geht das Nutzerprotokoll (Fenster, Statussymbol, Aktionen des
  Nutzers) nach `%LOCALAPPDATA%\SelfX\Logs` des Nutzers, damit Citrix Profile Management und FSLogix es mitnehmen können; auf einem PC bleibt es in
  `ProgramData\SelfX\Logs\Users\<SID>`. Eine Funktion legt die Reihenfolge für den Schreiber und beide Berichte fest; einen Link an der Stelle des
  Ordners oder an der Stelle von `SelfX` darüber lehnen der Schreiber und beide Berichte ab, und SYSTEM liest oder löscht nie im Profil. Eine Sitzung des
  Nutzers löscht alte Protokolle (nach `Log_Retention_Days`) auch am anderen Ort, zum Beispiel die einer früheren Version in `Logs\Users\<SID>`, nur wenn
  der Ordner existiert und dieselben Prüfungen besteht; dort wird nichts angelegt und keinem Link gefolgt. Auch auf einem PC geändert: Der Gerätebericht
  nimmt die eigenen Protokolle aus `%LOCALAPPDATA%\SelfX\Logs`, wenn `Logs\Users\<SID>` im Zeitraum kein Protokoll hat. Ist der Text des Modus
  unerwartet, behandelt SelfX ihn wie einen Terminalserver (fail closed). Neue Tests
  `Test-TrayDefault.ps1` und `Test-UserLogPlace.ps1`. Dokumentation (Deutsch und Englisch): die Einstellung, der Logort, veröffentlichte Anwendungen
  und ein Abschnitt zu Citrix Profile Management und FSLogix mit den Aussagen der Herstellerdokumentation. Nicht auf einem Sitzungshost getestet: Es gibt
  keine Messwerte von einem Sitzungshost, keine veröffentlichte Anwendung, kein Citrix Profile Management und keine FSLogix-Sitzung; auch die Frage des
  Assistenten und das Aufräumen des anderen Orts wurden nicht auf einem Sitzungshost probiert.
- `tools\New-SelfXDefaultIcon.ps1` und sein Test laden `PresentationFramework`: Ohne die Assembly scheiterte das Lesen von `SelfX_Styles.xaml`,
  wenn kein anderer Teil des Prozesses sie geladen hatte, und das Werkzeug endete mit einem Fehler.
- Gerätestatus in Intune-Remediations (`tools\Intune\Detect-SelfXHealth.ps1`) und eine Inventardatei für Log
  Analytics.
- Die Prüfungen Intune-Dienst (IME), Defender und BitLocker lassen sich in `Health_Config.xml` abschalten
  (`<IME Enabled="false" />` usw.). Der Paket-Assistent fragt danach (Standard an; bei einem Paket für Windows Server ist
  der Intune-Dienst standardmäßig aus) und legt ein fehlendes Element an. Eine abgeschaltete Prüfung hat keine Zeile im
  Gerätestatus und keinen Reparatur-Knopf, das Statussymbol zählt sie nicht, ihr Feld in der Inventardatei bleibt leer,
  und das Erkennungsskript lässt ihre Art weg. Vorher hatten Geräte ohne Intune Management Extension, ohne
  BitLocker-Pflicht oder mit dem Virenschutz eines anderen Herstellers dauerhaft ein rotes Statussymbol. Ein fehlender oder
  ungültiger Wert oder ein doppeltes Element lässt die Prüfung an (mit einer Warnung im Log). Die Zeile Firmenregeln prüft
  Registrierung, BitLocker und Defender selbst und bleibt auf *Bald erledigen*, bis `$Require` in `Check-Compliance.ps1`
  passt. Eine erneute Prüfung einer Zeile, deren Prüfung inzwischen abgeschaltet ist, startet nach der kurzen Pause des
  Dienstes eine vollständige Prüfung, damit sie nicht abgelehnt wird. Noch nicht auf einem Gerät probiert: das
  Statussymbol *OK* und *Warnung* mit einem Konfigurationspaket, das die Prüfungen abschaltet (nur automatische Tests).
- Update und Deinstallation schließen vorher die offenen Fenster und Statussymbole; die Deinstallation entfernt alle
  Verknüpfungen von SelfX.
- Nach einem Update zeigt das Statussymbol jedem Nutzer einen kurzen Hinweis: *SelfX Service wurde aktualisiert. Öffne es
  bei Bedarf erneut.* (B55). Ein Update beendet ein offenes Fenster und öffnet es nicht wieder. Das Symbol vergleicht seine
  Version mit der, die der Nutzer zuletzt gesehen hat (`HKCU\Software\SelfX\LastSeenVersion`), und zeigt den Hinweis etwa
  eine halbe Minute nach dem Start, einmal pro Update. Ist für den Nutzer nichts gespeichert (Nutzer, der SelfX nie benutzt
  hat, oder erster Start einer Version, die den Wert kennt), kommt keiner; ein Gerät, das von einer Version ohne diesen Wert
  aktualisiert wird, zeigt den Hinweis also beim ersten Mal nicht. Die Deinstallation lässt die Einstellungen der Nutzer
  stehen, der Hinweis kann daher auch nach einer Deinstallation und Neuinstallation einer anderen Version kommen. Bei
  ausgeschalteten Benachrichtigungen kommt keiner (die Version wird trotzdem gemerkt). Bei ausgeblendetem Symbol
  (`TrayIcon` = `0`) wird nichts gemerkt, der Hinweis kommt verspätet, wenn das Symbol wieder eingeblendet wird.
  Das Fenster wird nicht geöffnet. Neuer Text `Tray_Updated_Text` in allen 24 Sprachdateien. Bei einer manuellen
  Installation als Administrator startet das Symbol bei der nächsten Anmeldung und zeigt den Hinweis dann. Nicht auf einem
  Gerät geprüft: das Update als SYSTEM bei offenem Fenster (Gerätetest des Schritts), die Verteilung eines Updates über
  Intune, der Hinweis mit mehreren angemeldeten Nutzern und in anderen Sprachen.
- Releases baut der Release-Workflow mit `tools\SelfXRelease.Common.ps1`: das Nutzlast-Archiv
  `SelfX-Service-<Version>-payload.zip`, `SHA256SUMS.txt` und die Versionshinweise aus dem englischen
  Änderungsprotokoll.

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
