# Überwachung

SelfX Service prüft den Gerätestatus auf jedem Gerät (siehe [Gerätestatus](Configuration.md#gerätestatus)). Zwei
optionale Wege zeigen diesen Status zentral. Beide lesen nur, was der SelfX-Dienst ohnehin auf dem Gerät schreibt.
SelfX selbst sendet nichts; Intune und Log Analytics holen die Daten ab.

| Weg | Systeme | Was du brauchst |
|---|---|---|
| [Intune-Remediations](#intune-remediations-windows-11) | Windows 11 | Intune und eine Lizenz für Remediations (zum Beispiel Windows Enterprise E3 oder E5) |
| [Log Analytics](#log-analytics-mit-dem-azure-monitor-agent) | Windows 11 und Windows Server | Die [Inventardatei](#inventardatei), den Azure Monitor Agent, eine Datensammlungsregel und einen Log-Analytics-Arbeitsbereich |

Der Paketassistent bietet beides auf der Seite *Weitere Einstellungen* an und legt die Dateien in den
Ausgabeordner (`Detect-SelfXHealth.ps1`, `SelfX-Inventory-DCR.json`). Für ein Paket für Windows Server bietet er
nur die Inventardatei an: Intune verwaltet Windows Server nicht.

## Inhalt

- [Intune-Remediations (Windows 11)](#intune-remediations-windows-11)
- [Inventardatei](#inventardatei)
- [Log Analytics mit dem Azure Monitor Agent](#log-analytics-mit-dem-azure-monitor-agent)
- [Beispielabfragen (KQL)](#beispielabfragen-kql)
- [Was nicht getestet wurde](#was-nicht-getestet-wurde)

## Intune-Remediations (Windows 11)

`tools\Intune\Detect-SelfXHealth.ps1` ist ein Erkennungsskript für Intune-Remediations. Es läuft als SYSTEM in
Windows PowerShell 5.1, liest den Status-Cache des Dienstes und ändert nichts. Ein Wartungsskript ist nicht nötig.

**Was es zuerst prüft.** Der Cache `%ProgramData%\SelfXService\Cache\Health.json` wird nur verwendet, wenn:

- Windows ein Windows 11 ist und SelfX installiert ist (`%ProgramFiles%\SelfXService\Config` existiert),
- weder `%ProgramData%\SelfXService` noch der Ordner `Cache` noch die Datei ein Link ist,
- die Datei SYSTEM oder der Gruppe Administratoren gehört (per SID geprüft),
- die Datei 1 bis 60000 Byte groß und gültiges JSON ist,
- die Datei jünger als zwei Intervalle der Hintergrundprüfung ist (`IntervalMinutes` in `Health_Config.xml`,
  Standard 15, also 30 Minuten).

**Ausgabe.** Genau eine Zeile mit höchstens 2000 Zeichen (Intune behält höchstens 2048):

```text
SelfX Error | IME=OK; Defender=OK; Compliance=Pending; Applications=Error; Disk=OK; BitLocker=OK; SecureBoot=OK; PendingReboot=OK; Updates=Pending; SearchIndex=OK | FailedApps=0a1b2c3d-0000-4000-8000-00000000000a:0x87D1041C
```

Je Prüfungsart der schlechteste Status ihrer Zeilen (`Error`, `Pending`, `Unknown`, `OK`), danach höchstens 20
fehlgeschlagene Apps mit Fehlercode (`Stalled` für einen Download ohne Fortschritt). Die Zeile enthält keine Namen,
keine Detailtexte, keine Benutzernamen und keine Pfade. Sie enthält auch keine Uhrzeit und ändert sich deshalb nur,
wenn sich der Status ändert.

Die Sätze, die das Fenster auf den Statuskarten zeigt, gehören nicht zu dieser Zeile, zum Status-Cache oder zum
Protokoll: Das Fenster baut sie aus dem technischen Detail in der Sprache des Nutzers.

Die Prüfungsarten stehen in der Reihenfolge des Prüfskripts: `IME`, `Defender`, `Compliance`, `Applications`, `Disk`,
`BitLocker`, `SecureBoot`, `PendingReboot`, `Updates`, `SearchIndex`. `Service` (eigene Dienste) und `Custom` (eigene Prüfungen) folgen,
aber nur, wenn `Health_Config.xml` welche aufführt; das Beispiel oben hat keine. Eine Art ohne Zeile steht nicht in der Zeile,
zum Beispiel `SearchIndex`, `IME`, `Defender`, `BitLocker` oder `SecureBoot`, wenn die Prüfung mit `Enabled="false"` abgeschaltet ist. `FailedApps` erscheint nur, wenn
mindestens eine App fehlgeschlagen ist oder stockt; ohne eine solche App endet die Zeile nach der letzten Prüfungsart.

| Exitcode | Bedeutung | Intune zeigt |
|---|---|---|
| `0` | Keine Zeile ist `Error` (`Pending` und `Unknown` sind Warnungen) | Ohne Probleme |
| `1` | Eine Zeile ist `Error`, oder der Cache kann nicht verwendet werden (`SelfX Unavailable \| <Grund>`) | Mit Problemen |

**Skriptpaket anlegen.** Im Intune Admin Center: *Geräte* > *Geräte verwalten* > *Skripts und Wartungen* >
*Skriptpaket erstellen*.

1. *Erkennungsskriptdatei*: `Detect-SelfXHealth.ps1` aus dem Ausgabeordner des Assistenten. Kein Wartungsskript.
2. *Dieses Skript mit den Anmeldeinformationen des angemeldeten Benutzers ausführen*: **Nein** (SYSTEM).
3. *Skriptsignaturprüfung erzwingen*: **Nein**. Ja nur, wenn der Assistent das Skript signiert hat
   (Vertrauensmodus Signatur) und das Signaturzertifikat auf den Geräten vertrauenswürdig ist.
4. *Skript in 64-Bit-PowerShell ausführen*: **Ja**.
5. Denselben Gerätegruppen wie SelfX zuweisen, mit einem Zeitplan wie täglich.

Das Ergebnis steht im Paket unter *Gerätestatus*, Spalte *Erkennungsausgabe vor der Wartung*.

**Gut zu wissen.**

- Im Akkubetrieb pausiert die Hintergrundprüfung (`PauseOnBattery`), und mit `Background Enabled="false"` wird der
  Cache nur aktualisiert, wenn jemand SelfX öffnet. Der Cache wird dann älter als zwei Intervalle, und die Zeile
  lautet `SelfX Unavailable | status cache is older than ...` (Exitcode 1).
- Verweigert der Dienst jeden Start, laufen auch die Hintergrundprüfungen nicht, und die Zeile lautet genauso. Den
  Grund nennt das Ereignisprotokoll SelfX (siehe [Windows-Ereignisprotokoll](Installation.md#windows-ereignisprotokoll)),
  zum Beispiel Ereignis 4005, wenn normale Nutzer die Installation ändern oder ihre private Kopie `System` öffnen dürfen, 4006 oder 4007.
- Eine Aktion als SYSTEM schreibt 4010 und danach 4011 oder 4012. Seit Protokoll 1.3.0 ist das letzte Feld dieser drei
  Ereignisse die Vorgangsnummer des Laufs (Feld 5 von 4010, Feld 7 von 4011 und 4012; die älteren Felder behalten ihren
  Platz). Dieselbe Nummer steht in `SelfXService.log`, in jeder Zeile des Skriptlogs (`[Run <Vorgangsnummer>]`, siehe
  [Architektur](Architecture.md)) und im Ticket des Nutzers, so führt eine fehlgeschlagene Aktion im
  Ereignisprotokoll zu ihren Logzeilen (siehe [Vorgangsnummer](Configuration.md#vorgangsnummer)). Feldliste: [Felder für ein SIEM](Installation.md#felder-für-ein-siem).
  Exit-Code 3 einer System-Aktion bedeutet „nichts zu tun“ (zum Beispiel fehlt der Intune-Dienst): Das Fenster zeigt bei einer
  Lösung aus der Liste, beim Knopf *Beheben* an der Zeile Intune-Dienst und bei *Erneut versuchen* an der Karte Firmen-Apps
  (`SelfX_Apps_RetryInstall.ps1` ohne Intune Management Extension) *Nicht mehr nötig*, das Ereignis bleibt 4012 mit Exit-Code 3
  und der Vorgangsnummer.
- Windows-Updates und Secure Boot: 4024 nennt ein Update, das mindestens zweimal gescheitert ist (KB-Nummer, Fehlercode, Versuche),
  4025 ein Gerät, dessen Secure-Boot-Zertifikate von 2023 noch fehlen. Beide kommen aus der Hintergrundprüfung, im Akkubetrieb und mit
  `Background Enabled="false"` also nur, wenn jemand SelfX öffnet, und auf einem Terminalserver nicht, solange der Gerätestatus dort aus ist.
  Windows schreibt eigene Ereignisse ins Protokoll *System*: [20 (WindowsUpdateClient)](https://learn.microsoft.com/troubleshoot/windows-server/installing-updates-features-roles/troubleshoot-windows-update-error-0x80070002#symptom-4-cumulative-update-rollback)
  bei jeder gescheiterten Installation und [1801, 1795, 1796 und 1808 (TPM-WMI)](https://support.microsoft.com/kb/5016061) zu den Zertifikaten.
- Debug-Modus des Dienstes (siehe [Debug-Modus](Configuration.md#debug-mode)): 4016, wenn er eingeschaltet wird (Feld 2 die
  Endzeit in UTC), 4017, wenn er endet (Feld 2 `Expired`, `Removed`, `Invalid` oder `Unsafe`), 4018, wenn ein normales Konto
  den Schlüssel `HKLM\SOFTWARE\SelfX\Diagnostics` ändern darf. Eine SIEM-Regel auf 4018 findet einen manipulierten Schlüssel;
  4016 auf vielen Geräten zugleich heißt, dass ein Debug-Skript zu breit zugewiesen wurde.
- Richtlinienschlüssel nicht geschützt (siehe [Richtlinien](Policies.md)): 4019, wenn ein anderes Konto als SYSTEM und
  Administratoren `HKLM\SOFTWARE\Policies\SelfX` ändern darf; dann gilt keine Richtlinie, auch keine Sperre (gesperrte Aktionen
  sind wieder erlaubt wie ohne Richtlinie). Eine SIEM-Regel auf 4019 findet einen manipulierten Schlüssel. Hat die Drosselung der
  Sicherheitsereignisse 4019 weggelassen, schreibt der Dienst es später erneut.
- Viele abgelehnte Anfragen in kurzer Zeit (4002) werden begrenzt: Nach 10 Einträgen in 10 Minuten schreibt der Dienst
  4099 mit der Ereignis-ID und der Zahl der ausgelassenen, etwa 15 Sekunden nach dem Ende des Zeitfensters und
  auch beim Stoppen des Dienstes. Jede abgelehnte Anfrage zählt, auch eine, deren Zeile `SelfXService.Requests.log` auslässt
  (das Log hält höchstens 20 abgelehnte Anfragen je Minute fest und nennt den Rest in einer Zeile
  `Rate limit: n further rejected request(s) ...`, spätestens etwa 15 Sekunden nach dieser Minute und beim Stoppen des
  Dienstes). Eine SIEM-Regel auf 4002 sollte deshalb auch Feld 3 von 4099 mit Feld 2 = `4002` zählen. Ein Nutzer, der in einer
  Stunde mehr als 20 Aktionen als SYSTEM startet, bekommt `BUSY` (R39), auch nach einem Neustart des Geräts, und ein Aufrufer,
  dessen SID nicht lesbar ist, bekommt `ERROR Action is not allowed` (R36); beide schreiben 4002. Eine Datei der Prüfung
  vor einem Start, die ein anderes Programm offen hält, ist R40 (eine Zeile in `SelfXService.Requests.log`, kein eigenes Ereignis;
  4005 oder 4007 der Prüfung wie bisher). Die Start- und Endzeilen der Aktionen bleiben in `SelfXService.log` (siehe
  [Zwei Dienstprotokolle](Architecture.md#two-service-logs)).
- Die Datei ist reines ASCII; Intune liest sie deshalb auch mit erzwungener Signaturprüfung als UTF-8.
- Microsoft Learn: [Remediations](https://learn.microsoft.com/intune/device-management/tools/deploy-remediations)
  (Lizenzen, Einstellungen, die Grenze von 2048 Zeichen).

## Inventardatei

Mit `<Inventory Enabled="true" />` in `Health_Config.xml` (oder der Frage im Assistenten) hängt der Dienst nach
jeder vollständigen Prüfung eine Zeile an `%ProgramFiles%\SelfXService.Inventory\SelfX.Inventory.json` an. Standard: aus.
Der Ort ist auf jedem Gerät derselbe, auch wenn die Installation einen Ausweich-Datenordner nehmen musste (siehe [Installation](Installation.md)).

**Nach einem Update von 3.1.4 oder älter:** Die Datei lag in `%ProgramData%\SelfXService\Inventory`. Ändere das Dateimuster einer
vorhandenen Datensammlungsregel auf den neuen Pfad, sonst sammelt sie keine neuen Zeilen. Die Datei am früheren Ort wird nicht mehr
geschrieben; sie verschwindet mit der Deinstallation.

- Format: JSON Lines (ein JSON-Objekt je Zeile), UTF-8 ohne Byte-Order-Mark, festes Schema.
- Rechte: Nur SYSTEM und Administratoren können den Ordner und die Datei öffnen; der Ordner bekommt diese Rechte schon beim Anlegen.
  Der Dienst schreibt nicht über einen Link.
- Größe: `MaxSizeKB` (64 bis 10240, Standard 1024). Eine größere Datei wird in `SelfX.Inventory.json.old`
  umbenannt; eine ältere `.old` wird gelöscht. Der Name `.old` passt nicht zum Dateimuster des Sammlers, so wird
  keine Zeile doppelt gelesen.
- Windows Server: Es wird nichts geschrieben, solange `TerminalServer_Health` auf `Off` steht (Standard). Mit
  `AdminOnly` wird die Datei geschrieben.
- Die Deinstallation entfernt den Ordner.
- Vertrauen: Der Agent liest die Datei über ihren Pfad und prüft nicht, wer sie geschrieben hat. Der Ordner liegt unter
  `%ProgramFiles%`, wo ein Standardnutzer nichts anlegen kann, auch auf einem Gerät, auf dem SelfX nie installiert war. Ein
  Administrator des Geräts kann weiterhin Zeilen seiner Wahl schreiben.

**Schemaversion 1** (jedes Feld in jeder Zeile, in dieser Reihenfolge):

| Feld | Typ | Werte |
|---|---|---|
| `SchemaVersion` | int | `1` |
| `TimeGenerated` | datetime | Zeit der Prüfung in UTC, ISO 8601 |
| `Mode` | string | `Client` (Windows 11) oder `TerminalServer` (Windows Server) |
| `Overall` | string | Schlechtester Status aller Zeilen: `OK`, `Unknown`, `Pending`, `Error` |
| `IME`, `Defender`, `Compliance`, `Applications`, `Disk`, `BitLocker`, `SecureBoot`, `PendingReboot`, `Updates`, `SearchIndex`, `Service`, `Custom` | string | Schlechtester Status der Zeilen dieser Art; leer = nicht geprüft |
| `FailedApps` | string | `<App-ID>:<Fehlercode>` (oder `:Stalled`, `:-` ohne gültigen Code), getrennt durch `;`, höchstens 20 |

Beispiel:

```json
{"SchemaVersion":1,"TimeGenerated":"2026-11-28T08:00:00Z","Mode":"Client","Overall":"Error","IME":"OK","Defender":"OK","Compliance":"Pending","Applications":"Error","Disk":"OK","BitLocker":"OK","SecureBoot":"OK","PendingReboot":"OK","Updates":"Pending","SearchIndex":"OK","Service":"","Custom":"","FailedApps":"0a1b2c3d-0000-4000-8000-00000000000a:0x87D1041C"}
```

Die Datei enthält keine Namen, keine Detailtexte und keine Benutzernamen. Den Gerätenamen ergänzt der Sammler
(Spalte `Computer`), nicht SelfX.

## Log Analytics mit dem Azure Monitor Agent

Die Schritte folgen Microsoft Learn (geprüft am 28.11.2026). Sie wurden mit SelfX **nicht ausprobiert**; siehe
[Was nicht getestet wurde](#was-nicht-getestet-wurde).

1. **Arbeitsbereich.** Ein Log-Analytics-Arbeitsbereich in der Region der Datensammlungsregel.
2. **Tabelle.** Die benutzerdefinierte Tabelle `SelfXInventory_CL` vor der Regel anlegen. Microsoft Learn nennt
   dafür einen REST-Aufruf; die Spalten sind die des Schemas plus `Computer` und `FilePath`:

   ```powershell
   $columns = @(
       @{ name = 'TimeGenerated'; type = 'dateTime' }, @{ name = 'Computer'; type = 'string' }, @{ name = 'FilePath'; type = 'string' },
       @{ name = 'SchemaVersion'; type = 'int' }, @{ name = 'Mode'; type = 'string' }, @{ name = 'Overall'; type = 'string' }
   ) + @('IME', 'Defender', 'Compliance', 'Applications', 'Disk', 'BitLocker', 'SecureBoot', 'PendingReboot', 'Updates', 'SearchIndex', 'Service', 'Custom', 'FailedApps' |
       ForEach-Object { @{ name = $_; type = 'string' } })
   $body = @{ properties = @{ schema = @{ name = 'SelfXInventory_CL'; columns = $columns } } } | ConvertTo-Json -Depth 5
   Invoke-AzRestMethod -Method PUT -Payload $body -Path '/subscriptions/<subscription-id>/resourcegroups/<resource-group>/providers/microsoft.operationalinsights/workspaces/<workspace-name>/tables/SelfXInventory_CL?api-version=2021-12-01-preview'
   ```

   Eine Tabelle aus der Zeit vor 3.2.0 hat keine Spalte `SecureBoot`: Ergänze sie in der Tabelle (string), bevor du die neue Regeldatei
   verwendest. Eine ältere Regel übergeht das neue Feld.

3. **Agent.**
   - **Windows 11:** der Client-Installer des Azure Monitor Agent (MSI). Das Gerät muss in Microsoft Entra
     eingebunden oder hybrid eingebunden sein. Regeln werden einem *überwachten Objekt* des Mandanten zugeordnet und
     gelten dann für **alle** Windows-Clients des Mandanten mit diesem Agent; eine feinere Zuordnung ist nicht
     möglich. Microsoft beschreibt den Client-Installer als gedacht für ständig verbundene Geräte; für Laptops im
     Akkubetrieb ist er nicht optimiert.
   - **Windows Server:** außerhalb von Azure als Server mit Azure Arc, in Azure als virtuelle Maschine mit der
     Agent-Erweiterung. Die Regel wird den Maschinen direkt zugeordnet.
4. **Datensammlungsregel.** Von `SelfX-Inventory-DCR.json` ausgehen (Ausgabeordner des Assistenten oder
   `tools\Intune`) und die Werte in spitzen Klammern ersetzen: Region, Abonnement, Ressourcengruppe, Arbeitsbereich
   und den Datensammlungsendpunkt (die Beispiele von Microsoft Learn für JSON-Dateien enthalten
   `dataCollectionEndpointId`). Die Datenquelle ist `logFiles` mit `format` `json` und dem genauen Dateimuster
   `C:\Program Files\SelfXService.Inventory\SelfX.Inventory.json`. Im Portal: Datenquelle *Benutzerdefinierte JSON-Protokolle*,
   Tabelle `SelfXInventory_CL`, Transformation: `transformKql` aus der Datei übernehmen. Sie verwirft Zeilen mit einem anderen
   Schema (Schemaversion, Modus, Statuswerte, Länge von `FailedApps`) und setzt eine Zeit in der Zukunft auf die Zeit der
   Aufnahme; `Computer` bleibt, wie der Agent es schreibt. Die Transformation `source` früherer Versionen übernimmt jede Zeile
   unverändert.
5. **Zuordnung.** Windows Server: die Regel den Maschinen zuordnen. Windows 11: die Regel dem überwachten Objekt des
   Mandanten zuordnen.
6. **Kontrolle.** Die Tabelle `Heartbeat` zeigt den Agent; nach der nächsten vollständigen Prüfung von SelfX
   (Standard alle 15 Minuten) bekommt die Tabelle `SelfXInventory_CL` eine Zeile je Gerät.

Microsoft Learn:
[JSON-Datei sammeln](https://learn.microsoft.com/azure/azure-monitor/vm/data-collection-log-json),
[DCR-Beispiele](https://learn.microsoft.com/azure/azure-monitor/data-collection/data-collection-rule-samples#json-logs),
[Azure Monitor Agent auf Windows-Clients](https://learn.microsoft.com/azure/azure-monitor/agents/azure-monitor-agent-windows-client).

## Beispielabfragen (KQL)

Letzter Status je Gerät:

```kusto
SelfXInventory_CL
| summarize arg_max(TimeGenerated, *) by Computer
| project Computer, TimeGenerated, Mode, Overall, IME, Defender, Compliance, Applications, Disk, BitLocker, SecureBoot, PendingReboot, Updates, SearchIndex, FailedApps
```

Geräte, deren letzter Status ein Fehler ist:

```kusto
SelfXInventory_CL
| where TimeGenerated > ago(1d)
| summarize arg_max(TimeGenerated, *) by Computer
| where Overall == "Error"
```

Fehlgeschlagene Apps nach App-ID und Fehlercode:

```kusto
SelfXInventory_CL
| where TimeGenerated > ago(1d)
| summarize arg_max(TimeGenerated, FailedApps) by Computer
| where isnotempty(FailedApps)
| mv-expand App = split(FailedApps, ";") to typeof(string)
| extend AppId = tostring(split(App, ":")[0]), Code = tostring(split(App, ":")[1])
| summarize Devices = dcount(Computer) by AppId, Code
| order by Devices desc
```

Geräte ohne Zeile seit zwei Tagen:

```kusto
SelfXInventory_CL
| summarize Last = max(TimeGenerated) by Computer
| where Last < ago(2d)
```

## Was nicht getestet wurde

Mit den Testskripten geprüft (mit Mocks, auf dem Entwicklungs-PC): das Erkennungsskript mit fehlendem, altem,
kaputtem, leerem, zu großem oder fremdem Cache, einem Cache hinter einem Link, die Länge der Zeile und dass kein Name
und kein Detailtext erscheint; die Inventarzeile, die Rotation, Links, `TerminalServer_Health` `Off` und der Schalter in
`Health_Config.xml`; der Assistent (Fragen, Dateien, Anleitung).

**Nicht auf einem Gerät ausprobiert:**

- das Skriptpaket in Intune (Hochladen, Zeitplan, die Spalte der Erkennungsausgabe, die Signaturprüfung mit einem
  signierten Skript),
- der Azure Monitor Agent auf Windows 11 (Client-Installer, überwachtes Objekt) und auf Windows Server (Azure Arc),
- die Datensammlungsregel `SelfX-Inventory-DCR.json`, die benutzerdefinierte Tabelle, die Transformation und die
  Abfragen,
- ob der Agent die Datei an ihrem Ort unter `Program Files` liest,
- ob der Agent die Datei nach der Rotation nach `.old` wieder richtig liest,
- ob für JSON-Dateien in deiner Umgebung noch ein Datensammlungsendpunkt nötig ist.
