# Architektur: Code, Konfiguration und Vertrauen

[English](../Architecture.md) | **Deutsch**

Dieses Dokument beschreibt, wie die Dateien von **SelfX Service** in Klassen eingeteilt sind,
welche Listen sie erfassen, wie ein Gerät entscheidet, ihnen zu vertrauen, und wo die Grenzen
dieses Vertrauens liegen. Es ist für Administratoren und Prüfer geschrieben.

> **Stand.** Abschnitte mit **Heute** beschreiben das Umgesetzte: Die Dateien sind auf die Listen
> `SelfX.Code.json` und `SelfX.Config.json` aufgeteilt (siehe
> [Installation](Installation.md#die-dateilisten-selfxcodejson-und-selfxconfigjson)). Abschnitte
> mit **Ziel** beschreiben die geplante Struktur mit zwei Vertrauensmodi. Die Version steht in der
> Code-Liste, und die Ordner `App` und `Config` trennen die Dateien auf dem Gerät (beides **Heute**). Sie wird in mehreren Schritten eingeführt; bis dahin gilt das als
> **Heute** beschriebene Verhalten.

## Inhalt

1. [Überblick](#überblick)
2. [Die drei Dateiklassen](#die-drei-dateiklassen)
3. [Zuordnung jeder Datei](#zuordnung-jeder-datei)
4. [Die zwei Listen](#die-zwei-listen)
5. [Vertrauensmodi: Hash und Signatur](#vertrauensmodi-hash-und-signatur)
6. [Der Vertrauensanker](#der-vertrauensanker)
7. [Die Signaturbibliothek](#die-signaturbibliothek)
8. [Die Grenze: lokaler Administrator](#die-grenze-lokaler-administrator)
9. [Wer prüft was](#wer-prüft-was)
10. [Pipe-Protokoll](#pipe-protokoll)
11. [Oberfläche](#oberfläche)
12. [Dateien mit offener Klasse](#dateien-mit-offener-klasse)
13. [Ordneraufbau](#ordneraufbau)

## Überblick

- Jede Datei des Pakets gehört zu **genau einer Klasse**: *Code*, *Konfiguration* oder
  *eigener Code der Firma*.
- **Code** baut das Projekt, er ist für jede Firma gleich. **Konfiguration** legt der
  Administrator der Firma fest, sie kann sich jederzeit ändern. **Eigener Code der Firma** ist ein
  Skript, das die Firma selbst hinzufügt.
- Zwei Listen erfassen die Dateien: `SelfX.Code.json` (Code) und `SelfX.Config.json`
  (Konfiguration und eigener Code der Firma). Ein neues Logo oder eine neue Support-Nummer ändert
  nur die zweite Liste.
- Zwei Vertrauensmodi bestimmen, wie die Listen belegt werden: **Hash** (kein Zertifikat nötig)
  und **Signatur** (Authenticode, empfohlen, wenn die Firma ein Zertifikat zur Codesignatur hat).
- Der **Vertrauensanker** (welche Signierer erlaubt sind) ist nicht Teil des Pakets. Er kommt aus
  der Intune-Befehlszeile.
- Die Prüfungen schützen vor Unfällen und vor Änderungen durch normale Nutzer. Sie schützen nicht
  vor einem **lokalen Administrator** (siehe
  [Die Grenze](#die-grenze-lokaler-administrator)).

## Die drei Dateiklassen

| Klasse | Inhalt | Geändert von | Ändert sich | Erfasst in |
|---|---|---|---|---|
| **Code** | `SelfXService.exe`, `SelfX.exe`, alle DLLs, alle `*.ps1` des Projekts (`Install.ps1`, `Uninstall.ps1`, `Sources\*.ps1`, `Scripts_to_run`, `HealthChecks`), die mitgelieferten Sprachdateien, die Standardbilder | dem Projekt (Release) | bei einem Programm-Update (ein .NET-Sicherheitsupdate braucht keins) | `SelfX.Code.json` |
| **Konfiguration** | `Tool_Config.xml`, `Issues_List.xml`, `Health_Config.xml`, `Ticket_Config.xml`, `Network_Test_Config.xml`, `Branding\*`, Text-Überschreibungen | dem Administrator der Firma (Paketassistent) | jederzeit, ohne neues Release | `SelfX.Config.json` |
| **Eigener Code der Firma** | eigene Skripte in `Scripts_to_run` oder `HealthChecks`, die der Katalog oder `Health_Config.xml` nennt | dem Administrator der Firma | selten | `SelfX.Config.json`, geprüft wie Code |

Regeln (**Ziel**):

1. Eine Datei gehört zu genau einer Klasse.
2. Die Zuordnung ist an **einer Stelle** festgelegt (Funktion `Get-SelfXFileClass` in
   `tools\SelfXPackage.Common.ps1`). Paketbau, `Install.ps1`, Tests und der Dienst wenden dieselbe
   Regel an.
3. Eine Datei, die keine Regel kennt, ist ein **Fehler** (fail closed), keine Standardklasse.
4. Konfiguration enthält keinen ausführbaren Code. Sie wählt nur aus, welches gelistete Skript
   läuft. Der Dienst startet ein Skript als SYSTEM nur, wenn `Issues_List.xml`
   (`Context="System"`) oder `Health_Config.xml` es nennt und die Datei gelistet und unverändert
   ist.

Folge: Ein anderes Logo, eine andere Adresse oder ein geänderter Katalog ändert nur
Konfigurationsdateien. Die Code-Liste bleibt byte-identisch, ebenso die AppLocker- und
App-Control-Regeln, die darauf beruhen.

<a id="exception-policies"></a>
### Ausnahme: Richtlinien

Die Regel „Konfiguration steht nur in `Config`“ hat eine benannte Ausnahme: den Richtlinienschlüssel
`HKLM\SOFTWARE\Policies\SelfX`, geschrieben von einer Gruppenrichtlinie oder Intune ([Richtlinien](Policies.md)). Er gilt vor
den Dateien. Warum das sicher ist:

- **Werte sind Daten.** Der Schlüssel enthält nur Einstellungen einer festen Liste (`$Script:SelfXPolicyDefinitions` in
  `Sources\SelfXPolicy.ps1`, dieselbe Liste wie `tools\Policy\SelfX.admx`). Jeder Wert wird wie der Wert der Datei geprüft; ein
  ungültiger oder unbekannter Wert wird verworfen. Eine Richtlinie nennt nie ein Skript, einen Pfad, ein Bild, Code oder einen
  Katalogeintrag. Sie kann Aktionen nur sperren (auch für Administratoren, `R35`) und Terminalserver-Einstellungen,
  `Support_Agent`, `SystemInfo_Drive_Paths` und `Network_Drives` nur auf `Off` setzen.
- **Gleicher Schutz wie der Vertrauensanker.** Dienst, Fenster und Statussymbol nutzen den Schlüssel nur, wenn ausschließlich
  SYSTEM und Administratoren ihn besitzen oder ändern dürfen (`IsKeyProtected` im Dienst, `Get-SelfXPolicyKeyProblem` in
  PowerShell); ebenso den Unterschlüssel `BlockedActions`. Sonst gilt keine Richtlinie, und der Dienst schreibt Ereignis 4019.
- **Was der Dienst liest.** `BlockedActions`, `Log_Retention_Days`, `EventLog_CallerSid`, `Health_Inventory`,
  `TerminalServer_Health` (nur `Off`) und `DebugUntilUtc` (72 Stunden ab dem ersten Sehen des Werts, `Cache\Policy.debug.txt`).
  Fenster und Statussymbol schreiben die übrigen Werte in das geladene Konfigurationsdokument, nur im Speicher; die Dateien auf
  der Platte bleiben, wie das Paket sie geliefert hat.
- **Kein neuer Weg für normale Nutzer.** Den Schlüssel zu schreiben braucht Administratorrechte, und die liegen ohnehin außerhalb
  des Schutzes von SelfX ([Die Grenze](#die-grenze-lokaler-administrator)).

## Zuordnung jeder Datei

Die Tabellen zeigen das Paket **SelfX Service**, wie `tools\New-SelfXIntuneWin.ps1` es heute baut;
die Regel, die jeder Datei ihre Klasse gibt, ist die Funktion `Get-SelfXFileClass` in
`tools\SelfXPackage.Common.ps1`. Pfade gelten relativ zum Ordner `SelfX Service` des
Repositorys. „Installiert als“ ist der Pfad im Code-Ordner (`%ProgramFiles%\SelfXService\App`); Dateien
der Klasse Konfiguration werden mit demselben relativen Namen nach `%ProgramFiles%\SelfXService\Config`
installiert (siehe [Ordneraufbau](#ordneraufbau)).

**Heute** enthalten die zwei Listen zusammen: jede Datei unter `Sources` (105 Dateien), `Uninstall.ps1`, die
neun Lizenztexte von `App\Licenses` (als `Licenses/<Name>`), `Bin\Audio\SelfXAudio.dll` (als
`Audio/SelfXAudio.dll`), `Bin\Disturb\SelfXDisturb.dll` (als `Disturb/SelfXDisturb.dll`), `Bin\Native\SelfXNative.dll` (als `Native/SelfXNative.dll`), `Bin\Search\SelfXSearch.dll` (als `Search/SelfXSearch.dll`) und die Programme `SelfXService.exe` und `SelfX.exe` aus `Bin`. Dateien
mit dem Namen `Test-*.ps1` und der Ordner `Service\Projects` werden vor dem Verpacken aus dem
Zwischenordner entfernt und nicht ausgeliefert.

### Programme und Bibliotheken (gebaut von `tools\Build-SelfXBinaries.ps1`)

| Paketpfad | Installiert als | Klasse |
|---|---|---|
| `Bin\SelfXService.exe` | `SelfXService.exe` | Code |
| `Bin\SelfX.exe` | `SelfX.exe` | Code |
| `Bin\Audio\SelfXAudio.dll` | `Audio/SelfXAudio.dll` | Code |
| `Bin\Disturb\SelfXDisturb.dll` | `Disturb/SelfXDisturb.dll` | Code |
| `Bin\Native\SelfXNative.dll` | `Native/SelfXNative.dll` | Code |
| `Bin\Search\SelfXSearch.dll` | `Search/SelfXSearch.dll` | Code |

Jeder Bibliotheksordner enthält genau die eine Bibliothek aus den Quellen dieses Repositorys; der Build bricht ab, wenn die
Ausgabe von `dotnet publish` eine weitere DLL enthält. Einen Ordner `Bin\WinRT` gibt es nicht mehr: `Install.ps1` und die
Paketwerkzeuge lehnen ein Paket ab, das ihn noch hat.

### Lizenztexte (Ordner `App\Licenses`)

| Quelle | Installiert als | Klasse |
|---|---|---|
| `Bin\Licenses\dotnet-runtime.LICENSE.TXT`, `dotnet-runtime.THIRD-PARTY-NOTICES.TXT` (Lizenz und Hinweise der .NET-Laufzeit, vom Build aus dem Paket des nativen Starters `Microsoft.NETCore.App.Host.win-x64` kopiert) | `Licenses/<Name>` | Code |
| `Bin\Licenses\dotnet-library.LICENSE.txt` (Microsoft .NET Library License des nativen Starters in den Programmen, vom Build aus `tools\Licenses` kopiert) | `Licenses/<Name>` | Code |
| `Bin\Licenses\System.Diagnostics.EventLog.LICENSE.txt`, `System.ServiceProcess.ServiceController.LICENSE.txt` (vom Build geschrieben: ID, Version, Lizenz und Copyright aus dem nuspec, danach der MIT-Text der .NET-Laufzeit) | `Licenses/<Name>` | Code |
| `LICENSE.md`, `NOTICE.md`, `NOTICE.en.md`, `THIRD-PARTY-NOTICES.txt` aus dem Stamm des Repositorys | `Licenses/<Name>` | Code |

`Bin\SelfX.Binaries.json` listet die Texte aus `Bin\Licenses` mit ihrem SHA256 (`Licenses`). Die Paketierung prüft sie, verschiebt
sie zusammen mit den drei Dateien aus dem Repository-Stamm nach `Licenses` und entfernt `Bin\Licenses` (`Add-SelfXLicenseFolder`).
Die Namen sind eine feste Liste (`$script:SelfXLicenseFileNames`); ein neues Paket in einer Lock-Datei stoppt die Paketierung, bis
sein Text dort eingetragen ist. Das Nutzlast-Archiv muss alle in `App/Licenses` enthalten (sonst stoppt der Release-Build), und der
Paket-Assistent lehnt eine Nutzlast ab, deren `SelfX.Code.json` nicht jeden davon auflistet. Das Konfigurationspaket trägt dieselben
Texte in `Licenses` ganz oben (`Convert-SelfXPackageToConfigOnly`); `Install.ps1 -ConfigOnly` akzeptiert dort nur diese Namen und
installiert nichts aus dem Ordner. Ein neuer Lizenztext braucht seinen Namen auch in der Liste von `Test-SelfXConfigPackageLayout` in
`Install.ps1` (`Test-SelfXPackageWizard.ps1` vergleicht beide Listen).

### Ordner `Sources` (unverändert in den Installationsordner kopiert)

| Paketpfad | Klasse |
|---|---|
| `Sources\Branding.ps1`, `CopilotClipboard.ps1`, `CopilotFacts.ps1`, `CopilotPrompt.ps1`, `HealthStatus.ps1`, `Localization.ps1`, `SelfXAudio.ps1`, `SelfXDefender.ps1`, `SelfXDeviceSecurity.ps1`, `SelfXDisturb.ps1`, `SelfXEnvironment.ps1`, `SelfXFlow.ps1`, `SelfXLog.ps1`, `SelfXNative.ps1`, `SelfXNetwork.ps1`, `SelfXOffice.ps1`, `SelfXOwnRuns.ps1`, `SelfXPaths.ps1`, `SelfXPolicy.ps1`, `SelfXPrivacy.ps1`, `SelfXSearch.ps1`, `SelfXServiceClient.ps1`, `SelfXWindows.ps1`, `SelfX_Tray.ps1`, `Self_X.ps1`, `SessionReport.ps1`, `SupportLinks.ps1`, `SupportReport.ps1`, `SystemInfo.ps1`, `TicketMail.ps1`, `TicketSend.ps1` (31 Dateien) | Code |
| `Sources\Tool_Config.xml` | Konfiguration |
| `Sources\Issues_List.xml` (Aktionskatalog) | Konfiguration |
| `Sources\Health_Config.xml` | Konfiguration |
| `Sources\Ticket_Config.xml` | Konfiguration |
| `Sources\Network_Test_Config.xml` | Konfiguration |
| `Sources\Branding\company_logo.png` (Platzhalter, der Assistent ersetzt ihn durch das Firmenlogo) | Konfiguration |
| `Sources\Languages\ar.xml`, `bn.xml`, `de.xml`, `en.xml`, `es.xml`, `fa.xml`, `fr.xml`, `hi.xml`, `id.xml`, `it.xml`, `ja.xml`, `ko.xml`, `nl.xml`, `pl.xml`, `pt.xml`, `ru.xml`, `sw.xml`, `th.xml`, `tr.xml`, `uk.xml`, `ur.xml`, `vi.xml`, `zh-Hans.xml`, `zh-Hant.xml` (24 Dateien) | Code |
| `Sources\HealthChecks\Check-Compliance.ps1` | Code. Die `$Require`-Einstellungen wandern in die Konfiguration (**Ziel**); bis dahin passt eine bearbeitete Kopie nicht mehr zur Code-Liste |
| `Sources\Repair.ico`, `Sources\icon_systray.ico`, `Sources\logo.png` | Code (Standardbilder). `Repair.ico` und `icon_systray.ico` (dieselbe Datei: pinke Kachel mit weißem Schlüssel, 16 bis 256 Pixel) erzeugt `tools\New-SelfXDefaultIcon.ps1`; `Test-DefaultIcon.ps1` prüft, dass sie seiner Ausgabe entsprechen. Firmenbilder gehören nach `Sources\Branding\`; ein Standardbild an Ort und Stelle durch ein Firmenbild zu ersetzen ist nicht vorgesehen |
| `Sources\SelfX_Styles.xaml` (Akzente Pink und Blau, Farben und Formen des Statussymbols; geladen von `Branding.ps1` vom festen Pfad daneben) | Code. Eine gleichnamige Datei unter `Branding` ist Konfiguration und wird nie geladen |
| `Sources\Scripts_to_run\Collect-DeviceLogs.ps1`, `SelfX_Account_RepairSignIn.ps1`, `SelfX_Apps_RetryInstall.ps1`, `SelfX_Audio_Restore.ps1`, `SelfX_Browser_ClearChromeCache.ps1`, `SelfX_Browser_ClearEdgeCache.ps1`, `SelfX_Browser_ClearFirefoxCache.ps1`, `SelfX_Citrix_RestartWorkspace.ps1`, `SelfX_Defender_QuickScan.ps1`, `SelfX_Defender_UpdateSignature.ps1`, `SelfX_Device_AirePlaneMode.ps1`, `SelfX_Device_BringWindowsBack.ps1`, `SelfX_Device_ClearCache.ps1`, `SelfX_Device_CollectLogs.ps1`, `SelfX_Device_CollectSessionLogs.ps1`, `SelfX_Device_DeviceSlow.ps1`, `SelfX_Device_FreeSpace.ps1`, `SelfX_Device_FreeSpaceUser.ps1`, `SelfX_Device_GpUpdate.ps1`, `SelfX_Device_Restart.ps1`, `SelfX_Device_SyncTime.ps1`, `SelfX_Excel_NewInstance.ps1`, `SelfX_Excel_Reboot.ps1`, `SelfX_Intune_RestartService.ps1`, `SelfX_Keyboard_ResetLayout.ps1`, `SelfX_Office_ResetLicence.ps1`, `SelfX_OneDrive_CHKDSK.ps1`, `SelfX_OneDrive_Reboot.ps1`, `SelfX_OneDrive_Reset.ps1`, `SelfX_OneDrive_Run.ps1`, `SelfX_Outlook_CleanAutoComplete.ps1`, `SelfX_Outlook_Reboot.ps1`, `SelfX_Outlook_TeamsAddIn.ps1`, `SelfX_Poste_WSReset.ps1`, `SelfX_Printer_ClearQueue.ps1`, `SelfX_Search_ResetIndex.ps1`, `SelfX_Teams_Reboot.ps1`, `SelfX_Teams_ResetCache.ps1`, `SelfX_Word_Reboot.ps1` (38 Dateien) | Code |

Die 105 Dateien unter `Sources` ergeben sich aus den Zeilen oben: 31 + 5 + 1 + 24 + 1 + 3 + 1 + 39.

### Weitere Dateien des Pakets

| Paketpfad | Installiert | Klasse |
|---|---|---|
| `Uninstall.ps1` | ja, gelistet | Code |
| `Install.ps1` | nein | Code, nicht gelistet, **offen** (Punkt 1) |
| `Detection.ps1` | nein (wird getrennt nach Intune hochgeladen) | Code-Vorlage, nicht gelistet, **offen** (Punkt 1) |
| `README.md`, `README.en.md` | nein | kein Code, nicht gelistet, **offen** (Punkt 1) |
| `Service\SelfXService\*.cs`, `Service\SelfXLauncher.cs`, `SelfXSessionStarter.cs`, `SelfXAudio.cs`, `SelfXDisturb.cs`, `SelfXNative.cs`, `SelfXSearch.cs` | nein | Code (Quelltext der Programme), nicht gelistet, **offen** (Punkt 1) |
| `Bin\SelfXSessionStarter.dll` | nein (wird nur von `Install.ps1` geladen) | Code, nicht gelistet, **offen** (Punkt 1) |
| `Bin\SelfX.Binaries.json` | nein | Bauprotokoll der Programme, nicht gelistet, **offen** (Punkt 1) |
| `SelfX.Code.json`, `SelfX.Config.json` | ja (beim Bau geschrieben) | die zwei Listen selbst; sie listen jede andere installierte Datei, nicht sich selbst |

## Die zwei Listen

### Heute: `SelfX.Code.json` und `SelfX.Config.json`

Jede Liste ist ein JSON-Objekt mit `ManifestVersion` (1) und `Files`; `SelfX.Code.json` hat außerdem
`ToolVersion`, `SelfX.Config.json` außerdem `ConfigRevision` (UTC-Zeit des Paketlaufs). Die Code-Liste hat keine Bauzeit, derselbe
Code ergibt also immer dieselben Bytes. `Files`
ordnet dem relativen Namen jeder Datei (Schrägstriche) ihren SHA256 zu. Ein Name besteht aus
Buchstaben, Ziffern, `_`, Leerzeichen, `.`, `(`, `)` und `-`, und jeder Abschnitt beginnt mit
einem Buchstaben, einer Ziffer oder `_`; ein Abschnitt ist nie `.` oder `..`. Der Paketbau
schreibt beide Listen, `Install.ps1` kopiert sie in den Installationsordner, und ihre zwei
Digests stecken in der `Detection.ps1`, die nach Intune hochgeladen wird.

**Zu welcher Liste eine Datei gehört.** `Get-SelfXFileClass` kennt die Dateien des Projekts nach
Namen. Konfiguration sind die fünf Einstellungsdateien, alles unter `Branding` sowie jedes
andere Skript in `Scripts_to_run` und `HealthChecks` und jede andere Sprachdatei in `Languages`,
die nicht auf der Liste des Projekts steht (eigene Aktionen, eigene Prüfungen, eine eigene
Sprache), und jede Datei `Texts\<Kultur>.xml` (Text-Überschreibung, siehe
[Konfiguration](Configuration.md#einzelne-texte-ändern-text-überschreibungen)). Jede Datei, die keine Regel kennt, stoppt den Bau (fail closed). `Install.ps1` und der
Dienst kennen die Namensliste nicht; sie prüfen nur, dass keine Datei in beiden Listen oder in
keiner steht, dass die Code-Liste keine Einstellungsdatei und keine Datei aus `Branding` enthält
und dass die Konfigurationsliste nur Einstellungsdateien, `Branding`-Dateien, eigene Skripte,
eigene Sprachdateien und `Texts\<Kultur>.xml` enthält; unter `Texts` darf nichts in der Code-Liste
stehen. So lässt sich kein Programm, keine Bibliothek, kein
`Uninstall.ps1` und kein Skript des Projekts in die Liste verschieben, die die Dateien der Firma
trägt. Der Test `Test-FileManifest.ps1` hält die Namensliste gleich den Dateien des Repositorys:
Eine neue Projektdatei muss in `$script:SelfXCodeFileNames` ergänzt werden, sonst schlägt der
Test fehl.

**Das Konfigurationspaket.** `Install.ps1 -ConfigOnly` installiert ein Paket mit nur `Install.ps1`, `Config`, `Detection.ps1` und `Licenses` (das Erkennungsskript und die Lizenztexte werden weder ausgeführt noch installiert; `Licenses` darf nur Dateien mit den Namen der Lizenztexte enthalten). Seine `SelfX.Config.json` hat `MinCodeVersion`, die Code-Version, für die die Konfiguration gemacht ist. Der Modus nimmt den Vertrauensmodus aus dem Anker des Geräts (nie aus dem Paket oder der Befehlszeile), macht für `Config` dieselben Prüfungen wie die vollständige Installation, lehnt ab, wenn der installierte Code älter als `MinCodeVersion` ist oder Einstellungen abweichen, die nur die vollständige Installation anwendet, und tauscht den Ordner `Config` durch Umbenennen mit Rückweg. Dienst, Programme und Anker bleiben unberührt. Sein `Detection.ps1` hat `$PackageKind = 'ConfigOnly'` und vergleicht nur den Konfigurations-Digest; das Erkennungsskript des vollständigen Pakets einer solchen Umgebung hat `FullWithoutConfig`. Nutzung: [Installation](Installation.md#zweites-intune-paket-nur-die-konfiguration).

**Digest einer Liste:** SHA256 über die Zeilen `<Name>=<SHA256 in Großbuchstaben>`, nach Namen
sortiert (ordinal), mit LF verbunden, UTF-8 ohne BOM. `Detection.ps1` und der Bau verwenden
dieselbe Funktion.

### Ziel: `SelfX.Code.json` und `SelfX.Config.json`

| | `SelfX.Code.json` | `SelfX.Config.json` |
|---|---|---|
| Listet | alle Dateien der Klasse *Code* | alle Dateien der Klassen *Konfiguration* und *eigener Code der Firma* |
| Felder | `ManifestVersion`, `ToolVersion`, `Files` (keine Bauzeit, damit die Datei reproduzierbar ist) | `ManifestVersion`, `ConfigRevision` (UTC-Zeit des Assistentenlaufs), `MinCodeVersion` (nur in einem Paket, das allein die Konfiguration ersetzt), `Files` |
| `Files` | relativer Name → SHA256, gleiche Namensregeln wie heute | gleich |
| Geschrieben von | dem Release-Build (GitHub Actions); für jede Firma identisch | dem Paketassistenten, automatisch; niemand bearbeitet sie von Hand |
| Ändert sich, wenn | sich der Code ändert | sich die Konfiguration ändert |
| Modus Signatur | vom Assistenten neu geschrieben, nachdem die Firma die Code-Dateien signiert hat | zusätzlich durch den signierten Katalog `SelfX.Config.cat` abgedeckt |

- Jede Datei steht in **genau einer** Liste. Eine Datei in beiden Listen oder in keiner ist ein
  Fehler.
- `Install.ps1` enthält keinen Hash. Es liest beide Listen, prüft das Paket, bevor es etwas
  ändert, und prüft nach dem Kopieren den installierten Ordner.
- Der Dienst liest beide Listen und prüft sie vor jedem Start.
- `Detection.ps1` bekommt vom Assistenten zwei Werte: die Code-Version und den Digest der
  Konfigurationsliste. Ein neues Logo ändert nur den zweiten Wert.
- `SelfX.Binaries.json` bleibt. Sie bindet die Programme an die C#-Quelltexte, aus denen sie
  gebaut wurden: beim Dienst an jede `.cs`-Datei des Ordners `Service\SelfXService` (eine Klasse in mehreren Dateien).
  `Install.ps1` lehnt ein Paket mit einer geänderten, fehlenden oder zusätzlichen Datei in diesem Ordner, einem Unterordner
  oder einem Link dort ab.
- Die Version des Codes ist `ToolVersion` in `SelfX.Code.json`. Der Bau füllt sie aus der Datei
  `SelfX Service\Version.txt` (eine Zeile). `Detection.ps1`, `Install.ps1`, das Fenster, der
  Release-Workflow und der Paketbau lesen die Version von dort; `Tool_Config.xml` enthält sie nicht
  mehr (ein altes Element `Tool_Version` wird ignoriert). Die Konfiguration hat eine eigene Marke,
  `ConfigRevision` in `SelfX.Config.json`; sie ist nicht Teil des Digests, den `Detection.ps1`
  vergleicht. Eine neue Version ändert keine Konfigurationsdatei, und eine geänderte Konfiguration
  ändert die Version nicht.

## Vertrauensmodi: Hash und Signatur

Der Assistent lässt den Administrator den Modus wählen (**Ziel**).

| | Modus **Hash** (kein Zertifikat) | Modus **Signatur** (empfohlen mit Zertifikat) |
|---|---|---|
| Code | `SelfX.Code.json` aus dem Release, unverändert | Authenticode-Signatur in jeder `.exe`, `.dll` und `.ps1` und der signierte Katalog `SelfX.Code.cat` für alles außerhalb von `Config` (er deckt auch `SelfX.Code.json`, die Sprachdateien und die Bilder ab, die keine eingebettete Signatur tragen können); `Install.ps1` prüft Signatur und Signierer heute, der Dienst in einer späteren Version |
| Konfiguration | `SelfX.Config.json`, vom Assistenten geschrieben | zusätzlich der signierte Katalog `SelfX.Config.cat` (XML- und PNG-Dateien können keine eingebettete Signatur tragen) |
| AppLocker / App Control | Hashregeln, vom Assistenten erzeugt | **eine** Herausgeberregel bzw. Signer-Regel; sie bleibt für alle Versionen gleich |
| Aufwand je Update | automatisch, aber neue Regeln müssen verteilt werden | keiner |
| Belegt | das Paket wurde nach dem Bau nicht verändert | das Paket stammt von einem erlaubten Signierer |

Ein Hash belegt die Unversehrtheit, nicht die Herkunft: Wer die Liste schreiben kann, kann
passende Hashes schreiben. Eine Signatur bindet die Dateien an einen Signierer, den das Gerät
akzeptiert.

Warum ein Katalog (`.cat`) und keine eigene Signaturdatei: `New-FileCatalog` und
`Test-FileCatalog` gibt es in Windows PowerShell 5.1 und in PowerShell 7, ein Katalog lässt sich
mit jedem Authenticode-Werkzeug signieren (Zertifikatsspeicher, PFX-Datei, Smartcard oder HSM,
Azure Artifact Signing), und Windows prüft ihn mit derselben Funktion (`WinVerifyTrust`) wie
Programme.

## Der Vertrauensanker

Der Anker legt fest, welche Signierer ein Gerät akzeptiert. `Install.ps1` schreibt ihn (siehe
nächster Abschnitt); der Dienst liest ihn vor jedem Start (siehe „Der Modus Signatur im Dienst“).

- Er stammt **nicht** aus dem Paket, denn ein Paket mit eigenem Anker belegt nur sich selbst. Er
  kommt aus der Intune-Befehlszeile: `Install.ps1 -TrustedSigner <Fingerabdruck>[,<Fingerabdruck>]`
  (SHA1-Fingerabdrücke, 40 Hexadezimalzeichen; alles andere bricht die Installation ab). Der
  Assistent schreibt die Zeile zum Kopieren.
- `Install.ps1` speichert den Anker unter `HKLM\SOFTWARE\SelfX\Trust`: `Mode` (`Hash` oder
  `Signature`) und `Signers` (`REG_MULTI_SZ`). SYSTEM (`S-1-5-18`) und Administratoren
  (`S-1-5-32-544`) haben Vollzugriff, Benutzer dürfen nur lesen. Der Dienst liest den Anker von
  dort und startet nichts, wenn Nicht-Administratoren den Schlüssel beschreiben können.
- Es ist eine **Liste** von Signierern, kein einzelner Fingerabdruck: Ein neues Zertifikat kann vor
  dem Wechsel schon erlaubt werden, sodass eine Erneuerung den Rollout nicht stoppt.
- Eine Signatur zählt nur, wenn ihr Status `Valid` ist (die Zertifikatskette ist auf dem Gerät
  vertrauenswürdig) **und** der Fingerabdruck des Signierers in der Liste steht. „Irgendeine
  gültige Signatur“ genügt nicht.
- Ohne `-TrustedSigner` gilt der Modus Hash wie heute. Der Wechsel von Signatur zurück zu Hash bei
  einem Update braucht den ausdrücklichen Schalter `-AllowHashMode`.
- Ein Zeitstempel (RFC 3161) hält eine Signatur nach Ablauf des Zertifikats gültig. Der Assistent
  fragt nach einem Zeitstempeldienst; abgeschottete Netze können einen internen verwenden.
- Eine ungültige Signatur oder ein Signierer, der nicht in der Liste steht, ist ein harter Abbruch
  **vor** jeder Änderung am Gerät. Das gilt auch bei Autopilot.

### Der Modus Signatur in `Install.ps1`

`Install.ps1 -TrustedSigner <Fingerabdruck>[,<Fingerabdruck>]` installiert im Modus Signatur. Vor jeder
Änderung am Gerät (auch bevor der Datenordner vorbereitet wird) wird das ganze Paket geprüft:

1. Im Paket liegt keine Verknüpfung (Junction, symbolischer Link).
2. Jede `.exe`, `.dll`, `.ps1`, `.psm1` und `.psd1` des Pakets trägt eine Authenticode-Signatur mit
   dem Status `Valid` eines Signierers der Liste. Das gilt auch für `Install.ps1` selbst und für
   Bibliotheken anderer Herausgeber in `Bin` (zum Beispiel `Microsoft.Windows.SDK.NET.dll`): Das
   Unternehmen signiert auch diese. Einzige Ausnahme ist `Detection.ps1` oben im Paket (genau dieser
   Pfad, keine Regel nach Name oder Endung): `Install.ps1` führt sie nie aus und installiert sie
   nicht, und Intune bekommt das Erkennungsskript getrennt hochgeladen (diese Kopie signiert der
   Paketassistent). Sie bleibt durch `SelfX.Code.cat` abgedeckt (Schritt 4). Eine `Detection.ps1` in
   einem anderen Ordner muss wie jedes Skript signiert sein.
3. `Config\SelfX.Config.cat` ist von einem Signierer der Liste signiert, verwendet SHA256 und passt
   genau zum Ordner `Config` (keine geänderte, fehlende oder zusätzliche Datei).
4. `SelfX.Code.cat` oben im Paket ist von einem Signierer der Liste signiert, verwendet SHA256 und
   passt genau zu allem anderen im Paket: `App` (mit `SelfX.Code.json`, den Sprachdateien und den
   Bildern), `Bin` (mit `SelfX.Binaries.json`), den Quellen in `Service` und den Skripten oben im
   Paket. Damit ist keine Datei des Pakets ohne Signatur eines erlaubten Signierers, und ein älteres
   signiertes Skript lässt sich nicht zusammen mit einer umgeschriebenen `SelfX.Code.json` ins Paket
   legen.

Danach folgen unverändert die Prüfungen des Modus Hash (`SelfX.Binaries.json`, `SelfX.Code.json`,
`SelfX.Config.json`), und nach dem Kopieren müssen die installierten Listen Byte für Byte die Listen
sein, die die Kataloge abgedeckt haben, und die installierten Kataloge Byte für Byte die geprüften
Kataloge. Jede Abweichung bricht die Installation ab.

| Thema | Verhalten |
|---|---|
| Liste der Signierer | SHA1-Fingerabdrücke mit 40 Hexadezimalzeichen, durch Kommas getrennt, höchstens 10. Ein leerer Eintrag, ein anderes Zeichen oder ein angegebener, aber leerer Parameter bricht die Installation ab; das bedeutet nie „alles ist erlaubt“. Parameter werden nur über ihren Namen gebunden. |
| Anker | Wird geschrieben, nachdem die installierten Dateien geprüft wurden und bevor der Dienst registriert wird: `Mode` (`REG_SZ`) und im Modus Signatur `Signers` (`REG_MULTI_SZ`); im Modus Hash wird `Signers` entfernt. Besitzer Administratoren, Rechte nicht vererbt, alle Konten per SID. Der Anker wird zurückgelesen und seine Rechte werden geprüft. |
| Herabstufung | Steht im Anker des Geräts `Signature` (oder lässt er sich nicht deuten) und fehlt `-TrustedSigner`, bricht die Installation ab. Der ausdrückliche Schalter `-AllowHashMode` erlaubt den Wechsel in den Modus Hash. `-AllowHashMode` zusammen mit `-TrustedSigner` ist ein Fehler. |
| Signiertes Paket ohne `-TrustedSigner` | Wird abgelehnt (der Katalog in `Config` steht in keiner Liste), mit Hinweis auf den Parameter. |
| Kataloge auf dem Gerät | Im Modus Signatur werden beide Kataloge neben ihren Listen installiert: `SelfX.Code.cat` (oben im Paket) nach `App`, `Config\SelfX.Config.cat` nach `Config`. Der Dienst prüft die Listen vor jedem Start gegen sie. Im Modus Hash wird kein Katalog installiert. |
| `Detection.ps1` | Der Anker muss mit `Mode` = `Hash` oder `Signature` vorhanden sein; der Modus selbst wird nicht bewertet. Eine Installation ohne Anker wird nicht erkannt und erneut installiert. |
| `Uninstall.ps1` | Entfernt `HKLM\SOFTWARE\SelfX\Trust` (und `HKLM\SOFTWARE\SelfX\Diagnostics`, den Schlüssel des [Debug-Modus](#debug-mode-service), und `HKLM\SOFTWARE\SelfX\Service`, den Schlüssel des [Pipe-Namens](#pipe-protokoll)). |
| Meldung bei Ablehnung | Die Signaturprüfung läuft, bevor der Protokollordner vorbereitet wird; ihre Meldung steht deshalb nicht in `Install.log`. Sie geht in den Fehlerstrom; zum Lesen den Installationsbefehl in einer Konsole mit erhöhten Rechten ausführen. |

**Sperrprüfung.** `Install.ps1` verwendet die Prüfung von Windows (`Get-AuthenticodeSignature`). Die
Adresse der Sperrliste steht im Zertifikat (Sperrlisten-Verteilungspunkt) und wird von der
Zertifizierungsstelle festgelegt; SelfX kann sie nicht ändern. In der Standardeinstellung von Windows
macht eine nicht erreichbare Sperrliste eine Signatur nicht ungültig, Windows wartet aber
möglicherweise auf die Adresse. Für Geräte außerhalb des Firmennetzes sollte die Zertifizierungsstelle
die Liste unter einer aus dem Internet erreichbaren HTTP-Adresse veröffentlichen und diese im
Zertifikat an erster Stelle nennen. `tools\Measure-SelfXRevocationDelay.ps1` misst die Wartezeit auf
einem Gerät (Zertifikat ohne Adresse, Adresse mit unbekanntem Hostnamen, Adresse, die nicht antwortet).
Ein kompromittiertes Zertifikat lässt sich auch aus `-TrustedSigner` entfernen; das hängt nicht von der
Sperrliste ab.

**Noch nicht Teil der Paketwerkzeuge:** das Signieren der Dateien, das erneute Schreiben von
`SelfX.Code.json` und `SelfX.Binaries.json` nach dem Signieren (eine Signatur ändert den Hash einer
Datei) und das Erzeugen der beiden Kataloge. `SelfX.Code.cat` wird aus dem Paket erzeugt, bevor der
Ordner `Config` hinzukommt.

### Der Modus Signatur im Dienst

Vor **jedem** Start eines Skripts (Aktion, Gesundheitsprüfung, Hintergrundprüfung) liest
`SelfXService.exe` den Anker `HKLM\SOFTWARE\SelfX\Trust` (64-Bit-Sicht der Registrierung).

| Anker | Verhalten des Dienstes |
|---|---|
| Der Schlüssel fehlt; `Mode` ist nicht der Text `Hash` oder `Signature`; im Modus Signatur fehlt `Signers` oder ist keine Liste von 1 bis 10 SHA1-Fingerabdrücken | Nichts wird gestartet, Ereignis 4006. |
| Der Schlüssel gehört einer anderen Identität als SYSTEM (`S-1-5-18`) oder Administratoren (`S-1-5-32-544`), oder eine andere Identität darf einen Wert setzen, einen Unterschlüssel oder eine Verknüpfung anlegen, den Schlüssel löschen, seine Rechte ändern oder den Besitz übernehmen | Nichts wird gestartet, Ereignis 4006. |
| `Mode` = `Hash` | Die Dateiprüfung mit beiden Listen wie bisher (Ereignis 4005, `Service_FileCheck`). Ein Katalog in `App` oder `Config` ist dann eine Datei ohne Eintrag. |
| `Mode` = `Signature` | Die hier beschriebene Signaturprüfung (Ereignis 4007). |

Im Modus Signatur tut der Dienst vor jedem Start Folgendes:

1. Er öffnet die zwei Listen, die zwei Kataloge (`App\SelfX.Code.cat`, `Config\SelfX.Config.cat`) und
   jede gelistete Datei **einmal**: Andere Prozesse können die Datei lesen, aber niemand kann sie
   schreiben, ersetzen, umbenennen oder löschen, solange das Handle offen ist. SHA256 und Signatur
   werden von diesen Handles gelesen, und die Handles bleiben offen, bis das gestartete Skript beendet
   ist. Der geprüfte Inhalt ist damit der Inhalt, den PowerShell liest; es gibt keinen zweiten Blick
   auf eine Datei über ihren Pfad, der einen anderen Inhalt finden könnte.
2. `SelfX.Code.json` muss Mitglied des signierten Katalogs `SelfX.Code.cat` sein, `SelfX.Config.json`
   Mitglied des signierten Katalogs `SelfX.Config.cat`. Die Namen in `SelfX.Code.cat` sind Pfade des
   Pakets (`App\...`, `Bin\...`), deshalb wird die Liste über ihren Hash gefunden; die Liste bindet
   dann jeden installierten Namen an seinen SHA256.
3. Die Dateiprüfung mit beiden Listen wie im Modus Hash: jede gelistete Datei mit ihrem SHA256, keine
   Datei ohne Eintrag, keine Verknüpfung.
4. Jede gelistete `.ps1`, `.psm1`, `.psd1` und `.dll` muss eine eingebettete Authenticode-Signatur
   tragen: das Skript, das gestartet wird, die Skripte, die es lädt, die Bibliotheken und die eigenen
   Skripte der Firma in `Config`.
5. Jede Einstellungsdatei in `Config` (`Issues_List.xml`, `Health_Config.xml`, `Tool_Config.xml`,
   `Ticket_Config.xml`, `Network_Test_Config.xml`) muss Mitglied von `SelfX.Config.cat` sein.

Eine Signatur zählt, wenn Windows sie akzeptiert (`WinVerifyTrust`: Inhalt unverändert,
Zertifikatskette auf dem Gerät vertrauenswürdig, nicht ohne Zeitstempel abgelaufen, nicht als gesperrt
bekannt) **und** der Fingerabdruck des Signierers in `Signers` des Ankers steht. Schlägt Schritt 2, 4
oder 5 fehl, wird nichts gestartet und Ereignis 4007 geschrieben, auch mit `Service_FileCheck` =
`Audit`. `Audit` gilt nur für eine Abweichung aus Schritt 3, die kein Signaturproblem ist (zum
Beispiel eine Datei ohne Eintrag), wie im Modus Hash.

| Thema | Verhalten |
|---|---|
| Sperrprüfung | Geprüft wird die Zertifikatskette ohne die Wurzel, nur aus dem lokalen Zwischenspeicher von Windows. Der Dienst fragt nie im Netz nach einer Sperrliste, er wartet also auf einem Gerät ohne Netz nicht. Ein Zertifikat, das der Zwischenspeicher als gesperrt kennt, wird abgelehnt; eine Sperrliste, die nicht im Zwischenspeicher liegt, macht eine Signatur nicht ungültig. `Install.ps1` fragt bei der Installation online (siehe oben). |
| Zwischenspeicher | Ein positives Ergebnis wird je Datei 60 Minuten behalten. Es wird nur verwendet, wenn Pfad, Schreibzeit, Größe und der vom offenen Handle gelesene SHA256 gleich sind; bei einem Katalogmitglied gehört der SHA256 des Katalogs dazu. Gespeichert wird der Fingerabdruck des Signierers: Ob dieser Signierer erlaubt ist, entscheidet bei jedem Start der Anker. Negative Ergebnisse werden nie behalten. Die 60 Minuten begrenzen, was sich ändern kann, ohne dass sich die Datei ändert (ein Zertifikat läuft ab, wird gesperrt oder ist nicht mehr vertrauenswürdig). |
| Programme | `SelfXService.exe` und `SelfX.exe` sind über ihren SHA256 in der signierten `SelfX.Code.json` gebunden; ihre eingebettete Signatur prüft der Dienst nicht bei jedem Start (ein ausgetauschter Dienst würde sich nicht selbst prüfen). AppLocker oder App Control prüfen die Signatur von Programmen beim Start. |
| PowerShell 7 | `pwsh.exe` ist nicht von der Firma signiert. Wie bisher prüft der Dienst vor jedem Start, dass nur SYSTEM, Administratoren und TrustedInstaller es ändern dürfen. In jedem Vertrauensmodus prüft er danach die Signatur von Microsoft wie `Install.ps1`: eine gültige eingebettete Signatur, eine Kette, die in einer der zwei Microsoft-Wurzeln endet, und den Signierer Microsoft Corporation. Die Datei bleibt bis zum Ende des Skripts ohne Freigabe zum Schreiben und Löschen offen. Es gibt keine Sperrlistenprüfung, damit der Dienst auch offline arbeitet. Sonst startet nichts (R42, Ereignis 4003). |
| Reihenfolge | Der Dienst entscheidet anhand von `Issues_List.xml`, ob ein Skript eine erlaubte Aktion ist, und prüft danach die Installation. Eine geänderte Katalog-XML führt deshalb nie zu einem Start: Die Prüfung lehnt sie ab. |

`tools\Measure-SelfXTrustCheck.ps1` (mit der Testklasse `tools\SelfXTrustProbe.cs`) ist der Versuch
hinter dieser Prüfung: Es führt die zwei Aufrufe von Windows gegen bekannte Fälle aus (Dateien von
Windows, ein Testsignierer, geänderte und unsignierte Dateien, geänderte, unsignierte und fehlende
Kataloge) und misst die Zeit je Prüfung auf einem Gerät.

## Die Signaturbibliothek

`tools\SelfXSigning.ps1` enthält die Funktionen, mit denen die Dateien eines Pakets signiert und Signaturen geprüft werden. Sie
läuft in Windows PowerShell 5.1 und in PowerShell 7, definiert nur Funktionen und gehört nicht zum Paket (auf einem Gerät wird
nichts davon installiert). `Install.ps1` hat eine eigene Kopie der Prüfung (`Test-SelfXFileSignature`,
`Test-SelfXPackageCatalog`; `Test-InstallBinaries.ps1` prüft, dass beide gleich antworten). Der Dienst prüft
Signaturen direkt mit den Funktionen von Windows (`WinVerifyTrust`, Klasse `SelfXTrust` in `Service\SelfXService\SelfXTrust.cs`), weil er offene
Handles prüft und nicht im Netz nachfragen darf.

| Funktion | Zweck |
|---|---|
| `Get-SelfXSigningCertificate` | findet ein Zertifikat in `Cert:\CurrentUser\My` und `Cert:\LocalMachine\My` (auch per Fingerabdruck) oder öffnet eine PFX-Datei |
| `Set-SelfXCodeSignature` | signiert Dateien (SHA256, Kette ohne Stamm, optionaler Zeitstempeldienst) und liest jede Datei zurück |
| `New-SelfXSignedCatalog` | schreibt einen Katalog (`New-FileCatalog`, Version 2) über einen Ordner und signiert ihn |
| `Test-SelfXSignature` | eine Signatur zählt nur, wenn ihr Status `Valid` ist **und** der Signierer in der Liste erlaubter Fingerabdrücke steht |
| `Test-SelfXSignedCatalog` | der Katalog stammt von einem erlaubten Signierer **und** der Ordner passt dazu; nennt geänderte, fehlende und zusätzliche Dateien |

Regeln der Funktionen:

- **Zertifikat:** privater Schlüssel, Schlüsselverwendung *Codesignatur* (und *Digitale Signatur*, wenn die Verwendung
  eingeschränkt ist) und ein gültiger Zeitraum. Andere Zertifikate werden nicht zurückgegeben. Eine PFX-Datei braucht ein
  Kennwort (`SecureString`); ein ungeeignetes Zertifikat darin beendet die Funktion mit einem Fehler.
- **Signieren:** Vor der ersten Signatur wird die gesamte Eingabe geprüft (Zertifikat, Adresse, jeder Pfad). Dateien müssen
  existieren, dürfen keine Links sein und müssen vom Typ `.exe`, `.dll`, `.ps1`, `.psm1`, `.psd1` oder `.cat` sein; andere Dateien
  (XML, PNG) gehören in einen Katalog. Ein Skript mit Zeichen außerhalb von ASCII braucht eine Byte-Order-Mark, weil Windows
  PowerShell 5.1 und PowerShell 7 eine Datei ohne sie unterschiedlich lesen. Der Zeitstempeldienst ist eine absolute
  `http`- oder `https`-Adresse (keine Benutzerangaben, kein anderes Schema). Ein Dienst, der nicht erreichbar ist, ist ein Fehler;
  keine Datei wird stillschweigend ohne Zeitstempel signiert. Nach dem Signieren wird jede Datei zurückgelesen: Status `Valid`,
  Signierer ist das angegebene Zertifikat, Zeitstempel vorhanden, wenn einer verlangt war.
- **Katalog:** Die Katalogdatei muss außerhalb des Ordners liegen (sie wird danach in den Ordner kopiert;
  `Test-SelfXSignedCatalog` akzeptiert beide Orte). Ein Ordner mit einem Link oder ohne Datei wird abgelehnt. Schlägt das
  Signieren fehl, wird der unsignierte Katalog gelöscht.
- **Prüfung:** Eine leere Liste erlaubter Signierer oder ein Fingerabdruck, der nicht aus 40 Hexadezimalzeichen besteht, ist ein
  Fehler, nie „alles erlaubt“. `Test-SelfXSignature` nennt den Grund: `Ok`, `FileMissing`, `NotSigned`, `HashMismatch`,
  `NotSupported`, `NotTrusted`, `SignerNotAllowed` oder `Error`. Jeder unerwartete Zustand ergibt `IsValid = $false`.
- **Kennwort:** ein `SecureString` vom Parameter bis zum Zertifikat; es wird nie in eine Klartext-Zeichenfolge umgewandelt und nie
  in ein Protokoll, die Ausgabe, eine Antwortdatei oder eine Fehlermeldung geschrieben. Eine PFX-Datei wird nicht in einen
  Zertifikatspeicher importiert; das Zertifikat liegt im Arbeitsspeicher mit einem temporären Schlüssel, der entfernt wird, wenn der
  Aufrufer das Objekt freigibt (`.Dispose()`).

Nicht von der Bibliothek abgedeckt: das Verhalten der Sperrprüfung ohne Netz (siehe „Der Modus Signatur in `Install.ps1`“), welche
Art Zeitstempel die jeweilige PowerShell-Edition schreibt und die Prüfung eines Katalogs durch den Dienst mit `WinVerifyTrust`.

Tests: `tools\Test-SelfXSigning.ps1`. Teil 1 läuft überall. Teil 2 (Windows) erzeugt selbstsignierte Zertifikate in
`Cert:\CurrentUser\My`, vertraut ihren öffentlichen Teil in `Cert:\CurrentUser\Root` und entfernt beides am Ende; er läuft auf
GitHub Actions (Job *Signing library*, beide PowerShell-Editionen) oder mit `SELFX_TEST_ALLOW_ROOT_IMPORT=1`. `SELFX_TEST_SLOW=1`
ergänzt die Tests mit einem Zertifikat, das während des Tests abläuft, `SELFX_TEST_TIMESTAMP_URL` den Test mit Zeitstempel.

## Die Grenze: lokaler Administrator

Eine Prüfung durch den Dienst schützt **nicht** vor einem lokalen Administrator. Ein Administrator
kann `SelfXService.exe` austauschen oder den Anker in `HKLM` ändern; er hat ohnehin
SYSTEM-Rechte.

Wovor die Prüfungen schützen:

- falsche Ordnerrechte, die ein normaler Nutzer ausnutzen könnte,
- Pakete, die auf dem Weg zum Gerät verändert wurden,
- vertauschte oder veraltete Versionen,
- Bedienfehler (defektes oder halbes Update).

Die Rechteprüfung der Installation schließt eine Lücke des Vertrauensmodus Hash: Ein Skript und die
Liste, die es bindet (`SelfX.Code.json`, `SelfX.Config.json`), liegen in denselben Ordnern. Wer beides
ändern darf, könnte beides zusammen austauschen, und die Dateiprüfung würde das Paar annehmen. Deshalb
startet der Dienst nichts, solange eine andere Identität als SYSTEM, Administratoren und
TrustedInstaller die Installation ändern darf, egal wodurch die Rechte aufgeweicht wurden (andere
Software, ein Skript, eine Richtlinie). Was bleibt: Die Rechte werden vor der Dateiprüfung gelesen,
PowerShell liest das Skript danach; eine Änderung dazwischen sieht erst der nächste Start. Im Modus
Hash bleiben die Dateien in dieser Zeit nicht geöffnet, im Modus Signatur schon. Der Eigentümer eines
Ordners wird nicht verglichen.

Schutz vor einem Administrator bietet nur **App Control for Business (WDAC)** im Enforce-Modus.
Genau dort hilft die Signatur am meisten: Eine Signer-Regel ersetzt die Hashregeln jeder Version.
Siehe [Installation](Installation.md#app-control-for-business-wdac).

## Bekannte Grenzen: Dateien, die jeder Benutzer lesen darf

Zwei Grenzen der Verfügbarkeit sind bekannt. Keine von beiden verschafft einem Benutzer Rechte; jede lässt einen angemeldeten Benutzer
etwas für alle Benutzer stoppen, solange er ein Handle offen hält. Die erste ist bis auf kurze Momente geschlossen.

- **PowerShell 7 festgehalten.** Jeder Benutzer darf `%ProgramFiles%\PowerShell\7\pwsh.exe` lesen. Öffnet ein Benutzer die Datei ohne
  Lesefreigabe, würde das jede System-Aktion, jede App-Wiederholung und jede Statusprüfung des Dienstes stoppen, bis das Handle geschlossen
  ist (`R42`, Ereignis 4003 einmal pro Stunde; es nennt das Konto nicht). Dasselbe gilt für eine Bibliothek daneben. Der Dienst öffnet
  deshalb beim Start jede Datei und jeden Ordner unter `PowerShell\7` zum Lesen, mit einer geteilten Sperre auf den Bytes jeder Datei, und
  behält die Handles, bis er stoppt; Windows lehnt dann ein Öffnen ohne Lesefreigabe und eine exklusive Sperre auf Bytes ab. Neue
  Dateien kommen innerhalb von zwei Minuten dazu. Was bleibt: Sperrt ein Benutzer eine Datei, während der Dienst nicht läuft (bevor er mit
  Windows startet oder während eines Neustarts des Dienstes), bleibt sie gesperrt, bis dieses Handle geschlossen ist. Der Dienst schreibt eine Zeile in `SelfXService.log`, versucht es jede Minute wieder und hält die Datei ab dann selbst
  offen. Den Prozess findest du als Administrator mit einem Handle-Werkzeug; beende ihn.
  Ein Update von PowerShell 7 mit seinem MSI (auch über Microsoft Update) findet den Dienst als Benutzer der Dateien: Windows Installer
  stoppt den Dienst, tauscht die Dateien aus und startet ihn wieder, ohne Neustart von Windows. Eine laufende System-Aktion endet mit
  diesem Stopp. Wer Dateien von Hand über den Ordner kopiert oder `powershell.config.json` ändert, stoppt vorher den Dienst. Startet der
  Dienst, während Windows Installer arbeitet, wartet er bis zu 5 Minuten auf dessen Ende, bevor er die Dateien nimmt.
- **Dateien in `App` oder `Config` festgehalten.** Jeder Benutzer darf den Installationsordner lesen. Ein Handle auf eine Datei oder einen
  Ordner unter `App` oder `Config` (auch ein Konsolenfenster, dessen Arbeitsordner dort liegt) stoppt das Umbenennen beim Update und bei
  `-ConfigOnly`: Der Lauf endet mit 1618, und Intune versucht es erneut. Eine festgehaltene Programmdatei des Dienstes fällt auf, bevor der
  Dienst stoppt; die installierte Version läuft dann weiter. Wird ein anderes Handle geöffnet, während der Austausch läuft, kann auch
  der Rückweg stehen bleiben; der nächste Lauf setzt ihn fort, und der Dienst läuft bis dahin unter Umständen nicht. Um das zu schließen,
  braucht es einen Austausch, der keine Ordner umbenennt, die Benutzer öffnen dürfen. Die private Kopie `System` (die Dateien, die der
  Dienst prüft und startet) können Benutzer nicht festhalten.

## Wer prüft was

| Komponente | Läuft als | Heute | Ziel |
|---|---|---|---|
| `Install.ps1` | SYSTEM, von Intune mit Windows PowerShell 5.1 gestartet, läuft in PowerShell 7 weiter ([PowerShell 7 zuerst](#powershell-7-zuerst)) | vergleicht das Paket vor dem Kopieren und den installierten Ordner nach dem Kopieren mit beiden Listen; setzt die Rechte des Installationsordners, von `App` und `Config` neu (Regeln anderer Identitäten von früher werden entfernt); schreibt die private Kopie `System` (nur SYSTEM und Administratoren) und prüft sie mit denselben Listen | dasselbe mit beiden Listen; im Modus Signatur zusätzlich die Signaturen und der Signierer |
| `SelfXService.exe` | SYSTEM | prüft vor jedem Start, dass nur SYSTEM, Administratoren und TrustedInstaller den Installationsordner, `App`, `Config` und jede Datei und jeden Ordner darunter ändern dürfen dass niemand sonst einen Ordner darüber entfernen oder übernehmen darf und dass niemand sonst etwas in der privaten Kopie `System` öffnen darf (Ereignis 4005, auch mit `Service_FileCheck` = `Audit`); vergleicht danach `System\App` mit `SelfX.Code.json` und `System\Config` mit `SelfX.Config.json` und liest und startet nur von dort; keine Datei ohne Eintrag, keine Datei neben den zwei Ordnern und keine Verknüpfung darf im Weg sein (Ereignis 4005); ein eigenes Skript unter `Config` nur mit Eintrag und aktuellem SHA256 | liest vor jedem Start den Vertrauensanker (Ereignis 4006). Modus Signatur: Listen gegen die signierten Kataloge, eingebettete Signatur jedes gelisteten Skripts und jeder Bibliothek, Einstellungsdateien gegen `SelfX.Config.cat`, alles über Handles, die während des Laufs offen bleiben (Ereignis 4007) |
| `Detection.ps1` | Intune, Windows PowerShell 5.1 | Version und die Digests beider Listen, in `App` / `Config` und in der privaten Kopie `System` | Code-Version und Konfigurations-Digest, getrennt |
| SelfX-Fenster, Statussymbol | der angemeldete Nutzer | nur lesend | nur lesend |

Nutzer können dem Dienst weder Pfad noch Befehl, Argument oder Code übergeben. Der Dienst startet
nur Skripte, die der installierte Katalog mit `Context="System"` führt (oder `Health_Config.xml` als
Reparatur nennt), aus `App\Scripts_to_run` oder, für ein in `SelfX.Config.json` gelistetes eigenes
Skript, aus `Config\Scripts_to_run`.

`Tool_Config.xml` enthält zwei Einstellungen, die diese Prüfungen beeinflussen: `Service_FileCheck`
(`Enforce` oder `Audit`, vom Dienst gelesen) und `Service_Privileges` (von `Install.ps1`
gelesen). Der Dienst akzeptiert `Audit` nur, wenn die Dateiliste intakt ist, `Tool_Config.xml`
nicht zu den Abweichungen gehört und die Prüfung nicht an ihrer Grenze von 20 Problemen
abgebrochen wurde.

Mit `Service_Privileges` = `Restricted` behält der Dienst zehn Rechte (Liste unter
[Installation](Installation.md#rechte-des-dienstes)). Eines davon, `SeLoadDriverPrivilege`, braucht nur
der Neustart der Netzwerkadapter (`MSFT_NetAdapter.Restart` läuft über Plug and Play). Direkt nach
jedem Start entfernt der Dienst es dauerhaft aus dem Token des neuen PowerShell-Prozesses
(`AdjustTokenPrivileges` mit `SE_PRIVILEGE_REMOVED`, danach zurückgelesen), außer bei einem
Aktionslauf von `SelfX_Device_AirePlaneMode.ps1`. Der neue Prozess kommt zuerst ins Job-Objekt seines
Laufs; ein Prozess, der das Recht danach noch hat, wird mit diesem Job beendet, und der Lauf scheitert
(Ereignis 4012 mit dem Ergebnis `PrivilegeError`; `StartError`, wenn PowerShell schon beendet war). Prüfläufe behalten es nie. Im
Token des Dienstes ist das Recht vorhanden, aber nicht aktiviert (Attribute 0), und so ist es auch
in einem neuen Prozess bis zum Entfernen; so früh läuft noch keine Zeile des geprüften Skripts.

### PowerShell 7 zuerst

`Install.ps1`, `Uninstall.ps1` und `Collect-DeviceLogs.ps1` werden von Intune, Autopilot oder von Hand mit Windows PowerShell 5.1
gestartet. Jedes entscheidet zuerst, bevor es etwas ändert, ob der Lauf in PowerShell 7 weitergeht (`Get-SelfXPowerShell7Restart`,
derselbe Text in allen drei Dateien; `Test-InstallBinaries.ps1` vergleicht sie):

| Prüfung | Regel |
|---|---|
| Edition | Nur eine 64-Bit-Windows-PowerShell 5.1 (Edition `Desktop`) startet PowerShell 7 (eine 32-Bit-PowerShell fände den Ordner der 32-Bit-Programme). PowerShell 7 startet sich nie erneut, also keine Schleife und kein zweiter Lauf; die Edition kommt vom laufenden Interpreter, kein Aufrufer kann sie vorgeben. |
| Pfad | Nur `%ProgramFiles%\PowerShell\7\pwsh.exe` (Ordner über `[Environment]::GetFolderPath`, keine Suche über `PATH`, nichts aus der Umgebung). |
| Programm | `Test-SelfXPowerShell7` (Mindestversion, Rechte der Datei und der Ordner darüber, wie beim Dienst), Datei und Ordner sind keine Links, gültige Authenticode-Signatur des Signierers *Microsoft Corporation* (Name und Organisation des Zertifikats, exakt verglichen), deren Kette bei *Microsoft Root Certificate Authority 2010* oder *2011* endet (feste Fingerabdrücke). |
| Probe | Letzter Schritt vor dem Neustart (`Test-SelfXPowerShell7Start`): `pwsh.exe -NoProfile -NonInteractive -Version` mit der Umgebung und dem Ordner des Neustarts muss innerhalb von 30 Sekunden mit Exitcode 0 enden; sonst bleibt der Lauf in 5.1. Die Probe zeigt nur, dass `pwsh.exe` startet: Ein Fehler beim Lesen des Skripts kommt als Exitcode von PowerShell 7 zurück. |
| Befehlszeile | `-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "<eigener Pfad>"` und die gebundenen Parameter aus einer festen Liste je Skript (Schalter, Text, Pfad, Zahl, SID; ein Pfad nur vollständig). Ein Wert mit Anführungszeichen, Steuerzeichen, führendem `-` oder abschließendem `\` wird nicht weitergegeben; der Lauf bleibt dann in 5.1. Nie `-Command`. |
| Umgebung | Die Umgebung des Aufrufers, Arbeitsordner `System32`. Der Installer setzt `PSModulePath` auf `%ProgramFiles%\PowerShell\Modules`, den Modulordner von PowerShell 7 und den von Windows; PowerShell 7 setzt beim Start den Modulordner des laufenden Kontos davor (`Documents\PowerShell\Modules`; als SYSTEM den des Systemprofils, nur für Administratoren beschreibbar). |
| Ergebnis | Der Exitcode von PowerShell 7 unverändert. Scheitert der Start, bevor der Prozess existiert, bleibt der Lauf in 5.1. Die wartende Windows PowerShell 5.1 wird nicht beendet, wenn `Install.ps1` die SelfX-Prozesse schließt; `Uninstall.ps1` verlässt den Installationsordner vor dem Neustart. |
| Exitcodes | 0 Erfolg, 1618 vorübergehender Fehler (Ordner oder Dienst in Benutzung; Intune *Wiederholen*), 1 jeder andere Fehler. Benannte Konstanten, derselbe Block in `Install.ps1`, `Uninstall.ps1` und `tools\SelfXPackage.Common.ps1` (`Test-ExitCodes.ps1` vergleicht sie). Nur die Stellen, die `Register-SelfXTransientFailure` aufrufen, sind vorübergehend, dazu ein zweiter Lauf, während ein anderer Lauf die Sperre `InstallFolder.InstallLock` hält (er ändert nichts); ein Sicherheits- oder Prüffehler und ein gescheiterter Rückweg nie. Der Neustart in PowerShell 7 reicht den Code des Kindes unverändert durch. [Rückgabecodes in Intune](Installation.md#31-app-einstellungen) |

Pflegestelle: Der Name des Signierers und die zwei Fingerabdrücke der Wurzeln stehen fest in `Test-SelfXPowerShell7Signature`. Signiert
Microsoft PowerShell 7 mit einem anderen Signierer oder unter einer anderen Wurzel, bleiben die Läufe mit einer Warnzeile in Windows
PowerShell 5.1, bis die Liste nachgezogen ist.

Ohne nutzbares PowerShell 7 bleibt der Lauf mit einer Warnung in Windows PowerShell 5.1; ein unsicheres PowerShell 7 stoppt
`Install.ps1` weiterhin (Autopilot ohne PowerShell 7 läuft weiter). In beiden Editionen laden die Skripte
`Microsoft.PowerShell.Security` aus `$PSHOME` und berechnen SHA256 über .NET; so läuft auch ein Windows PowerShell 5.1, das den
Modulpfad von PowerShell 7 geerbt hat. Das Ereignisprotokoll wird mit `[System.Diagnostics.EventLog]` und der Nachrichtendatei
von .NET Framework angelegt und entfernt (wie mit Windows PowerShell 5.1). `Detection.ps1` bleibt in Windows PowerShell 5.1:
Intune bietet für Erkennungsskripte kein PowerShell 7.

### Die .NET Runtime des Geräts

`SelfXService.exe` und `SelfX.exe` enthalten nur ihren eigenen Code, die beiden NuGet-Pakete (Dienst) und den nativen Starter von .NET. Sie nutzen
die .NET 10 Runtime in `%ProgramFiles%\dotnet`; deren Dateien stehen also **nicht** in `SelfX.Code.json`. Geschützt sind sie wie `pwsh.exe`: durch
Ort und Rechte.

| Wer | Was geprüft wird |
|---|---|
| Build | Inhalt beider Programme (feste Dateiliste, keine Laufzeit), Mindestversion 10.0.16, nur Patches von 10.0 (`LatestPatch`), Startup-Hooks aus, Suche nur am registrierten Ort oder Standardort (`AppHostDotNetSearch=Global`: `DOTNET_ROOT` zählt nicht) |
| `Install.ps1`, vor jeder Änderung und vor der ersten Nutzung seines Helfers; auch `-ConfigOnly` | Registrierter Ort = Standardort (32-Bit-Sicht der Registry), ein stabiles 10.0.x ab der Mindestversion, `host\fxr`; nur SYSTEM, Administratoren und TrustedInstaller dürfen Ordner und Dateien besitzen oder ändern; kein Link; danach die Probe `SelfXService.exe /runtimeprobe` mit Zeitlimit |
| `Uninstall.ps1` | Dasselbe, bevor es seinen Helfer nutzt; sonst bleibt der Datenordner stehen |
| `Detection.ps1` | Nur Ort und Version |
| Dienst beim Start | Seine eigene Version ist ein stabiles 10.0.x ab der Mindestversion, sonst endet er (Exitcode 3) |
| Dienst beim Start und alle 5 Minuten | Rechte der Laufzeit, mit der er läuft, wie oben (ist ihr Versionsordner weg: die Ordner darüber). Ungeschützt oder nicht lesbar: keine Aktion und keine Prüfung als SYSTEM (R43, Ereignis 4021), bis sie wieder geschützt ist |
| Dienst alle 5 Minuten | Neuerer Patch oder eigener Ordner weg, 5 Minuten unverändert, kein `DOTNET_ROLL_FORWARD*` der Maschine oder des Dienstes außer `LatestPatch`, Rechte wie oben, Probe |

**Variablen.** `DOTNET_*`, `CORECLR_*`, `COMPlus_*` und `COREHOST_*` können eine andere Laufzeit wählen oder Code in ein .NET-Programm laden.
`Install.ps1` und `Uninstall.ps1` entfernen sie aus dem eigenen Prozess, solange der Helfer läuft, und setzen sie danach wieder; der Dienst entfernt
sie aus jedem Prozess, den er startet, auch aus `pwsh.exe`.

**Neustart für einen neuen Patch.** Der Dienst nimmt beide Laufplätze in einem Schritt, und nur, wenn sie frei und für niemanden reserviert sind und
niemand wartet. Ab dann bekommen neue Anfragen `BUSY`. Er schreibt Version und Zeit in `Cache\Runtime.restart.txt` (höchstens ein Neustart je Version in
24 Stunden) und startet `SelfXService.exe /restartservice`. Dieser Helfer hält die Sperre von `Install.ps1`, prüft, dass der registrierte Dienst sein
eigenes Programm ist, und stoppt und startet den Dienst über die Dienststeuerung. Ein geordneter Stopp ist kein Fehler: Die Neustarts nach einem
Fehler werden nicht verbraucht. Der Dienst wartet auf den Stopp oder auf das Ende des Helfers. Hat der Helfer nichts geändert (Exitcode 2: eine
Installation oder Deinstallation hält die Sperre, oder der registrierte Dienst ist ein anderes Programm), gibt der Dienst beide Laufplätze sofort frei,
entfernt den Eintrag und versucht es bei der nächsten Prüfung erneut. Eine Sperrdatei, die ein Stromausfall hinterlassen hat, löscht der Helfer
einmal, wie `Install.ps1`; einen Ordner oder Link mit diesem Namen öffnet er nie. Startet der gestoppte Dienst nicht wieder, schreibt der Helfer
Ereignis 4022. Ein Start mit einer Laufzeit, die das Programm nicht annimmt, schreibt Ereignis 4023. Keine Anfrage löst ihn aus, und ein normaler Nutzer kann es nicht: Der Helfer endet dann ohne Änderung. Beim Start lädt der Dienst alle Assemblys, die er
brauchen kann, denn ein .NET-Update kann den Ordner des alten Patches entfernen, während der Dienst läuft. Das Statussymbol macht dasselbe und
wird nicht neu gestartet.

**Grenzen.** Der native Starter in den Programmen wird nur mit einer neuen SelfX-Version erneuert. Wer `%ProgramFiles%\dotnet` ändern kann, ist schon
Administrator. Die Prüfung der laufenden Laufzeit erkennt geöffnete Rechte, nicht bereits geladenen Code: Eine Änderung zwischen zwei Prüfungen
(höchstens 5 Minuten) kann den Dienst erreichen. Ein Nutzer, der den Dienst ohne Pause beschäftigt, kann den Neustart bis zum nächsten Neustart des Geräts verzögern.

### Job-Objekt je Lauf

Jeder Lauf (`RUN`, `APPRETRY`, `HEALTH`, Hintergrundprüfung) bekommt ein eigenes Job-Objekt ohne Namen. Der Dienst legt es
an, bevor PowerShell startet; lehnt Windows das ab, startet nichts (`R32`). Direkt nach dem Start, vor allem anderen, kommt
der neue PowerShell-Prozess in den Job; ein Prozess, der nicht hineinkommt, wird beendet, und der Lauf scheitert (`R32`,
Ereignis 4012 mit `StartError`; `R21`, wenn der Stopp den Job vorher beendet hat). Jeder Prozess, den das Skript direkt
startet (`CreateProcess`, auch über `Start-Process` oder `&`), und jeder, den diese starten, gehört zum selben Job. Der Job
erlaubt kein Verlassen (`JOB_OBJECT_LIMIT_BREAKAWAY_OK` und `JOB_OBJECT_LIMIT_SILENT_BREAKAWAY_OK` sind nicht gesetzt): Ein
Start mit `CREATE_BREAKAWAY_FROM_JOB` scheitert in einem Lauf (gemessen: `ERROR_ACCESS_DENIED`, 5), auch über einen eigenen
Job darunter. Ein Werkzeug, das Breakaway verlangt, kann sein Kind in einem Lauf deshalb nicht starten. Seine einzige
Grenze ist `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`: Endet der Dienstprozess aus irgendeinem Grund, beendet Windows alle Prozesse
der offenen Jobs.

In drei Fällen beendet der Dienst den ganzen Job und damit jeden Prozess des Laufs:

| Fall | Was der Dienst tut | Ergebnis und Log |
|---|---|---|
| Zeitüberschreitung | beendet den Job | `TIMEOUT <Vorgangsnummer>`, Ereignis 4012 `Timeout` (unverändert) |
| PowerShell beendet, Prozesse des Laufs laufen noch | zählt alle 50 ms neu, höchstens 500 ms lang (`DescendantSettleMs`, `DescendantSettleStepMs`); beendet den Job, wenn danach noch Prozesse laufen | Ergebnis bleibt der Exitcode (4011 oder 4012 unverändert); Logzeile `[R33] Run <Vorgangsnummer> of '<Skript>': <n> process(es) of the run still ran after PowerShell had ended; the service ended them (job object).`; die Endzeile (bzw. die Zusammenfassung der Hintergrundprüfung) endet mit `, R33: <n> processes ended)`; im Debug-Modus zusätzlich die Zeile `Processes ended: <n> (R33, ...)` in der Lauf-Datei |
| Dienst stoppt | beendet die Jobs aller laufenden Läufe; neue Läufe werden abgelehnt (`R21`) | Antwort `DONE 1 <Vorgangsnummer>` (der Job beendet seine Prozesse mit Exitcode 1); Ereignis 4012 mit dem Ergebnis `ServiceStopped` ohne Exitcode; Logzeile `[R21] Run <Vorgangsnummer> of '<Skript>' was ended because the service is stopping.` |

Die Wartezeit hat zwei Folgen. Ein Prozess, der innerhalb von 500 ms nach PowerShell von selbst endet (zum Beispiel ein
kurzes Werkzeug, auf das das Skript nicht gewartet hat), wird weder beendet noch gemeldet. Bleiben Prozesse übrig, dauert der
Lauf bis zu 500 ms länger, und der Platz für die nächste Aktion bleibt so lange belegt. Ist die erste Zählung 0, wartet der
Dienst nicht: Gemessen unter Windows 11 (Build 26300, 400 Läufe eines leeren Skripts, 200 im Leerlauf und 200 mit einem voll
ausgelasteten Kern) zählte der Job direkt nach dem Ende von PowerShell in jedem Lauf 0 Prozesse.

Ein Dienst, den ein Skript neu startet (`Restart-Service`), oder eine geplante Aufgabe gehört zum Dienststeuerungs-Manager
bzw. zur Aufgabenplanung, nicht zum Job; er läuft weiter. Ein eigenes Skript der Firma, das nach seinem Ende einen eigenen
Prozess als SYSTEM weiterlaufen lassen will, muss ihn auf diesem Weg starten; sonst beendet der Dienst ihn (`R33`).
`HealthStatus.ps1` beendet eine eigene Prüfung nach ihrem Zeitlimit selbst (mit `taskkill`); was davon übrig bleibt, beendet
der Job am Ende des `HEALTH`-Laufs (`R33`).

**Grenzen.** Im Job sind die Prozesse, die das Skript direkt startet, und ihre Nachfahren. Nicht im Job sind: Prozesse, die
eine andere Komponente für das Skript startet (`Win32_Process.Create` von WMI, die Aufgabenplanung, Dienste, COM-Server
außerhalb des Prozesses), ein Prozess mit fremdem Elternprozess (`PROC_THREAD_ATTRIBUTE_PARENT_PROCESS`) und was PowerShell
vor der Aufnahme in den Job gestartet hätte (siehe unten). Ein Prozess, den WMI für ein Skript startet, läuft nach dem Lauf
weiter (getestet). Der Job räumt hinter den geprüften Skripten des Katalogs auf; er ist keine Sicherheitsgrenze gegen Code,
der schon als SYSTEM läuft. Quellen: [Job Objects](https://learn.microsoft.com/windows/win32/procthread/job-objects),
[UpdateProcThreadAttribute](https://learn.microsoft.com/windows/win32/api/processthreadsapi/nf-processthreadsapi-updateprocthreadattribute),
[Process Creation Flags](https://learn.microsoft.com/windows/win32/procthread/process-creation-flags).

Windows verschachtelt Jobs seit Windows 8 und Windows Server 2012. Der Job funktioniert deshalb auch, wenn der Dienst selbst
in einem Job läuft, solange dieser Job keine Oberflächen-Grenzen setzt (sonst scheitert die Aufnahme, und keine System-Aktion
startet, `R32`). Ein Skript darf einen eigenen Job darunter nutzen (`Start-Process -Wait` von PowerShell 7 tut das;
getestet). Quellen:
[AssignProcessToJobObject](https://learn.microsoft.com/windows/win32/api/jobapi2/nf-jobapi2-assignprocesstojobobject),
[Nested Jobs](https://learn.microsoft.com/windows/win32/procthread/nested-jobs),
[JOBOBJECT_BASIC_LIMIT_INFORMATION](https://learn.microsoft.com/windows/win32/api/winnt/ns-winnt-jobobject_basic_limit_information).

**Zeit bis zur Aufnahme in den Job.** .NET startet den Prozess ohne `CREATE_SUSPENDED`; PowerShell läuft also kurz außerhalb
des Jobs. Ein Prozess, den PowerShell in dieser Zeit startet, wäre nicht darin. Gemessen unter Windows 11 (Build 26300,
PowerShell 7.6, je 20 Starts): Die Aufnahme kommt 0,1 bis 5,4 ms nach dem Start (die 5,4 ms beim ersten Aufruf); die erste
Zeile eines Skripts läuft 240 bis 277 ms nach dem Anlegen des Prozesses. PowerShell startet keinen eigenen Prozess: Fünf
Läufe eines leeren Skripts in einem Job, der PowerShell vom Anlegen an enthielt, zählten je zwei Prozesse, PowerShell und den
Konsolenhost (`conhost.exe`), den Windows für jedes Konsolenprogramm startet und der mit ihm endet. Die Lücke ist damit etwa
45-mal kürzer als der früheste Zeitpunkt, an dem ein Skript einen Prozess starten könnte. Ein Start mit
`PROC_THREAD_ATTRIBUTE_JOB_LIST` würde sie ganz schließen, braucht aber ein eigenes `CreateProcess` mit eigener Behandlung der
Ausgabe-Pipes statt `System.Diagnostics.Process`; das ist nicht umgesetzt.

## Pipe-Protokoll

Fenster und Status-Symbol sprechen mit dem Dienst über die lokale Named Pipe `\\.\pipe\SelfX.Service` (Netzwerkzugriff
verweigert). Eine Anfrage ist eine Zeile mit höchstens 512 Zeichen; der Dienst antwortet mit einer Zeile.
Protokollversion **1.3.0** (`PING` antwortet `PONG 1.3.0`).

| Anfrage | Antwort |
|---|---|
| `PING` | `PONG <Protokollversion>` |
| `STATUS` | `STATUS <Zeit UTC oder NONE> <Intervall Minuten> <Zustand> <base64-JSON oder ->`; `UNAVAILABLE TerminalServer`, wenn der Gerätestatus aus ist |
| `HEALTH [<Id> [<base64-Name>]]` | `HEALTH <base64-JSON>`, `BUSY`, `ERROR <Grund>` oder `UNAVAILABLE TerminalServer` |
| `RUN <Skript>.ps1` | `DONE <Exitcode> <Vorgangsnummer>`, `TIMEOUT <Vorgangsnummer>`, `BUSY` oder `ERROR <Grund>` |
| `APPRETRY <App-ID>` | wie `RUN` |

**Pipe-Name.** Windows schützt Pipe-Namen nicht: Solange der Dienst gestoppt ist (Update, Neustart, Absturz), kann jeder angemeldete
Nutzer eine Pipe mit dem Namen `SelfX.Service` anlegen. Der Dienst tritt einer solchen Pipe nie bei: Seine erste Instanz legt er immer mit
`FirstPipeInstance` an, jede weitere nur, solange noch eine Instanz des Dienstes besteht. Hält ein anderer Prozess den festen Namen, lauscht
der Dienst stattdessen auf einem Ersatznamen: `SelfX.Service.` und 32 hexadezimale Kleinbuchstaben und Ziffern (128 Bit aus dem
kryptografischen Zufallszahlengenerator von .NET), angelegt mit `FirstPipeInstance` und denselben Rechten; ein Name, der ebenfalls belegt
ist, wird durch einen neuen ersetzt. Er schreibt die Logzeile und Ereignis 4001 (der feste Text nennt den Ersatznamen als Vorgang, nicht den
Namen selbst). Erst wenn die Instanz besteht, veröffentlicht der Dienst ihren Namen im Wert `PipeName` von `HKLM\SOFTWARE\SelfX\Service`
(auf dem festen Namen veröffentlicht er den festen Namen). `Install.ps1` legt diesen Schlüssel mit den Rechten des Vertrauensankers an
(Besitzer Administratoren; SYSTEM und Administratoren Vollzugriff, Benutzer lesen; nicht vererbt; alles per SID); `Uninstall.ps1` entfernt
ihn. Der Dienst legt den Schlüssel nie an und schreibt nur, solange er geschützt ist (die Regel des Vertrauensankers); sonst veröffentlicht er
nichts, schreibt den Grund ins Log und Ereignis 4020 (begrenzt). Fenster und Status-Symbol (`SelfXServiceClient.ps1`) lesen den Wert nur,
wenn der Schlüssel geschützt ist, und nur genau in der Form eines Ersatznamens; alles andere bedeutet den festen Namen. Auf einem
veröffentlichten Namen muss der Pipe-Server für jede Anfrage als der laufende Dienst bestätigt sein, auch für `PING`, `STATUS` und `HEALTH`;
scheitert das, bevor etwas gesendet wurde, versucht der Client einmal den festen Namen, mit seiner üblichen Prüfung. Keine Anfrage, keine
Datei, keine Umgebungsvariable und kein Ort, den ein Nutzer schreiben kann, beeinflusst den Namen. Fenster und Status-Symbole, die vor einem
Update mit dieser Änderung gestartet wurden, kennen nur den festen Namen, bis sie neu gestartet werden. Um beim Stoppen sein Warten auf eine
Verbindung zu beenden, verbindet sich der Dienst mit seinem eigenen aktuellen Namen mit der Identitätsstufe `Anonymous`; eine Pipe eines
anderen Prozesses unter diesem Namen könnte so nie mit dem Token des Dienstes handeln.

**HEALTH neben RUN.** `HEALTH` hat einen eigenen Platz und einen Warteplatz; eine weitere Anfrage bekommt sofort `BUSY` (R34), und jeder
Nutzer hat höchstens eine `HEALTH`-Anfrage laufend oder wartend (R05). Während eine Reparatur läuft, wird `HEALTH` abgelehnt (R06), auch eine
Anfrage, die auf den Prüfplatz gewartet hat und bei ihrem Zug eine laufende Reparatur vorfindet. Eine
Reparatur, die während einer Prüfung startet, wird nicht aufgehalten und läuft neben ihr, jede mit eigenem Job-Objekt. Eine Prüfung mitten in
einer Reparatur kann deshalb kurz einen Stand von vor der Reparatur zeigen; das Fenster fragt die Zeile nach der Reparatur neu ab. Die eine
Ausnahme: Solange ein anderer Aufrufer vor ihr in der Warteschlange auf eine Aktion wartet, wartet die Reparatur, bis sie an der Reihe ist
(R38, [Ein Platz mit Warteschlange](#pipe-protokoll)). Die
Prüfungen selbst laufen weiter nacheinander (`healthLock`, auch die Hintergrundprüfung), der Status-Cache `Health.json`,
`Health.reported.json`, `Apps.reported.json`, `Windows.reported.json` und die Inventardatei haben also immer nur einen Schreiber.

**Ein Platz mit Warteschlange.** Es läuft immer nur eine System-Aktion (`RUN`, `APPRETRY`) oder eine Prüfung (`HEALTH`,
Hintergrundprüfung): `RUN` und `APPRETRY` bekommen `BUSY`, während eine Aktion läuft (R19), `HEALTH`, während eine Aktion läuft (R06);
hinter einer laufenden Prüfung darf eine `HEALTH`-Anfrage auf dem Warteplatz warten. Während eine Prüfung läuft, läuft eine Aktion wie bisher
neben ihr; sie bekommt `BUSY` (R38) nur, solange ein anderer Aufrufer vor ihr in der Warteschlange auf eine Aktion (`RUN`, `APPRETRY`)
wartet, weil der freie Aktionsplatz sonst an den Aufrufer ginge, der am schnellsten erneut fragt. Aufrufer, die auf eine Prüfung warten,
halten keine Aktion auf. Damit ein Nutzer den Platz
nicht behalten kann, indem er die nächste lange Aktion gleich nach der letzten startet, kommt ein Aufrufer, der `BUSY` bekommt, weil der
Platz belegt ist, ans Ende einer Warteschlange (Schlüssel: die SID seines Tokens, ein Eintrag je SID, höchstens 16 Aufrufer,
`TurnQueueMaxLength`); die Antwort bleibt `BUSY`. Wer die Warteschlange voll vorfindet, wird wie bisher abgelehnt, mit einem Hinweis in der
Logzeile. Ein Eintrag endet, wenn sein Aufrufer nicht innerhalb von 20 Sekunden erneut fragt (`TurnEntryExpirySeconds`). Wird der Platz frei,
bleibt er höchstens 20 Sekunden für den ersten Aufrufer der Warteschlange reserviert (`TurnReservationSeconds`); jedes andere `RUN`,
`APPRETRY` und `HEALTH` bekommt dann `BUSY` (R37) und kommt in die Warteschlange. Die Reservierung endet, sobald dieser Aufrufer den Platz
nimmt; eine Reservierung, die nicht rechtzeitig genutzt wird, geht an den nächsten Aufrufer. Läuft eine Aktion neben einer Prüfung, wird beim
Ende der ersten der beiden nichts reserviert; der freie Platz wird reserviert, wenn die zweite endet. Wer den Aktionsplatz oder den Prüfplatz
hält, kommt durch seine eigenen Anfragen nie in die Warteschlange: Fragt er nach seinem Lauf erneut, kommt er nach jedem Aufrufer, der wartet. Den Warteplatz von `HEALTH`
bekommt nur der erste Aufrufer der Warteschlange (sonst R34). Fenster und Statussymbol senden `RUN`, `APPRETRY` und `HEALTH` alle 5 Sekunden
erneut, solange die Antwort `BUSY` ist (`SelfXTurnRetryMs` in `SelfXServiceClient.ps1`, höchstens 130 Minuten, `SelfXTurnMaxWaitSeconds`:
länger als die längste Aktion), und zeigen, dass die Anfrage wartet, bis sie an der Reihe ist; *Alle Probleme beheben* wartet ebenso.
`STATUS` und `PING` stehen nicht an. Ein Nutzer, der eine lange Aktion nach der anderen startet, und ein Nutzer, der wartet, sind also
abwechselnd dran, je eine Aktion: Der wartende Nutzer wartet höchstens den Rest der laufenden Aktion (höchstens ihre Zeitgrenze, 7200 s)
und je eine Runde für jeden Aufrufer vor ihm in der Warteschlange. Jede Ablehnung am Platz (R06, R07, R19, R34, R37, R38) geht durch die
Drosselung des Logs (*gedrosselt* in der Liste der Grundcodes) und schreibt kein Ereignis, damit ein Fenster, das alle 5 Sekunden erneut
fragt, `SelfXService.log` nicht füllen kann.

Die Hintergrundprüfung kommt in die Warteschlange, nachdem sie dreimal in Folge den Platz belegt vorfand
(`BackgroundTurnAfterPostponements`, ein Versuch alle 120 Sekunden); ihr Eintrag hat einen festen Schlüssel und endet nicht. Ist der Platz
für sie reserviert, weckt der Dienst sie, und sie startet ohne die Prüfung der Prozessorlast: Sie hat schon hinter den Aktionen der
Warteschlange gewartet. Nach fünf Versuchen in Folge, die wegen der Prozessorlast verschoben wurden (`MaxCpuPercent` aus
`Health_Config.xml`, `BackgroundMaxLoadPostponements`, etwa 10 Minuten), startet sie ohne diese Prüfung; eine Dauerschleife über der Grenze
kann die Prüfung des Geräts also nicht für immer verschieben. Eine Hintergrundprüfung, die nicht fällig, ausgeschaltet oder im Akkubetrieb
ist, verlässt die Warteschlange.

**Aufrufer ohne SID.** Jede Grenze je Nutzer (Pausen, laufende `HEALTH`-Anfrage, Warteschlange des Platzes) nutzt die SID aus dem Token des
Aufrufers, nie den Kontonamen; es gibt keinen gemeinsamen Schlüssel für Aufrufer ohne SID. Ein Aufrufer, dessen SID nicht lesbar ist (zum
Beispiel ein Client, der sich mit der Identitätsstufe `Anonymous` verbindet), bekommt nur `PING` und `STATUS`; jede andere Anfrage wird mit
R36 abgelehnt. Fenster und Statussymbol verbinden sich mit der Stufe `Identification` (`SelfXServiceClient.ps1`), bei der der Dienst die SID
liest.

**Vorgangsnummer.** Jeder Lauf (`RUN`, `APPRETRY`, `HEALTH`, Hintergrundprüfung) bekommt eine Vorgangsnummer: 8 Zeichen
aus dem Alphabet `23456789ABCDEFGHJKMNPQRSTVWXYZ` (ohne 0, 1, I, L, O, U, die man leicht verwechselt), gezogen aus dem
kryptografischen Zufallsgenerator von .NET (`RandomNumberGenerator.GetString`). Sie enthält keine SID, keine Zeit und
keinen Zähler. Sie steht in der Start- und der Endzeile von `SelfXService.log`, im letzten Feld der Ereignisse 4010 bis
4012 (siehe [Installation](Installation.md#felder-für-ein-siem)) und in der Antwort auf `RUN` und `APPRETRY`.
`HEALTH`-Antworten und die Hintergrundprüfung tragen sie nicht (nur im Log). Die Nummer entsteht nur im Dienst und geht
nur nach außen: an den Client (Antwort) und an das gestartete Skript (`SELFX_RUN_ID`, nur für dessen Log, siehe unten).
Keine Anfrage enthält eine, der Dienst liest nie eine, und sie berechtigt zu nichts. Das Fenster schreibt sie in seine
eigene Logzeile. Ein Ticket, das aus dem Ergebnis dieses Laufs geöffnet wird (Knopf einer fehlgeschlagenen Lösung oder *Copilot fragen* dieses
Ergebnisses und dann *Nein, Ticket erstellen*), trägt sie im Feld *Vorgangsnummer* (im englischen Ticket *Run ID*) mit dem Namen
der Lösung bzw. der Zeile des Gerätestatus, zum Beispiel `Vorgangsnummer: K7M2QX4P (Netzwerkverbindung neu starten)`, damit der
Support den Lauf in `SelfXService.log` findet. Das Ticket trägt die Nummer auch dann, wenn die Zeile sie nicht zeigt (Schnellscan
mit Fund, *Protokolle senden* ohne vorbereitete E-Mail). Ein Ticket aus dem Hilfe-Dialog, der Navigation oder Copilot Chat von
einer anderen Stelle, oder nach einer Nutzeraktion, hat dieses Feld nicht; der Block *Bereits versucht* jedes Tickets nennt die Vorgangsnummer hinter jedem aufgeführten Lauf. Das Fenster vergisst die Nummer, wenn das
Ergebnis geschlossen oder die Lösung neu gestartet wird. Was eine Vorgangsnummer ist und wie sie vom Ticket zum Lauf führt:
[Konfiguration](Configuration.md#vorgangsnummer).

Jede PowerShell, die der Dienst startet (auch für `HEALTH` und die Hintergrundprüfung), bekommt die Vorgangsnummer in der
Umgebungsvariablen `SELFX_RUN_ID`. Vorher entfernt der Dienst jede `SELFX_*`-Variable aus seiner eigenen Umgebung, damit nur
die Werte ein Skript erreichen, die er selbst setzt (`SELFX_CALLER_SID`, `SELFX_CALLER_ADMIN`, `SELFX_APP_ID`,
`SELFX_RUN_ID` und im Debug-Modus `SELFX_DEBUG`, siehe [unten](#debug-mode-service)). `Write-SelfXLog` (`SelfXLog.ps1`) beginnt dann jede Meldung im Skriptlog mit `[Run <Vorgangsnummer>]`:

```text
2026-12-03 10:15:02.481 | Info    |   5120 | [Run 7F3AK2QM] Start SelfX_Device_SyncTime as NT AUTHORITY\SYSTEM for S-1-5-21-… (PowerShell 7.6.0).
```

Der Logger übernimmt den Wert nur in der festen Form und nur für ein Log im Maschinenordner (`%ProgramData%\SelfXService\Logs`,
SYSTEM und Administratoren). Ein Wert in anderer Form wird mit einer Warnzeile ignoriert; der Wert selbst wird nicht
geschrieben. Nutzerlogs tragen nie eine Vorgangsnummer, weil ein Nutzer seine eigene Umgebung bestimmt. Die Variable
beschriftet nur Logzeilen: Kein Skript entscheidet damit etwas. Jedes Skript, das der Dienst startet, bekommt die
Variable; das Präfix steht in jedem Skriptlog, das `Write-SelfXLog` schreibt, auch bei *Protokolle an den Support senden*
(`SelfX_Device_CollectLogs.ps1`). Nur der Sammler `Collect-DeviceLogs.ps1`, den diese Aktion als Unterprozess startet,
schreibt kein eigenes Log; sein Bericht trägt keine Nummer.

**Eigene Aktionen im Bericht.** Für einen normalen Nutzer fügt der Sammler (`SelfX_Device_CollectLogs.ps1`, SYSTEM) zwei Teile hinzu, die er
nur aus Daten des Dienstes baut (`Sources\SelfXOwnRuns.ps1`) und durch einen einzigen Datenschutzfilter schickt (`Sources\SelfXPrivacy.ps1`,
dieselbe Grundlage wie der Text für Copilot Chat; kein zweiter Satz Adressregeln). Der Nutzer kommt aus `SELFX_CALLER_SID`, die der Dienst aus dem
Token des Pipe-Clients setzt. Eigene Aktionen werden nur über die SID zugeordnet, die der Dienst geschrieben hat: Lauf-Dateien (Debug-Modus) über
ihren Kopf (`Caller SID`, Kopf bis zur Zeile `Output (`, zuerst gelesen; Vorgangsnummer in Name und Inhalt müssen übereinstimmen), Zeilen des
Dienstprotokolls über die SID an der festen Stelle der Start-, End- und Ablehnungszeile, genau verglichen, Zeilen der Skriptprotokolle nur für
Vorgangsnummern, die eine dieser Zeilen diesem Nutzer gegeben hat. Eine Zeile ohne SID (älterer Dienst) wird nie zugeordnet. Hintergrundläufe,
Statusprüfungen (`HealthStatus.ps1`), andere Nutzer, Links, gefälschte Namen und Text innerhalb einer abgelehnten Zeile werden nie zugeordnet.
`Logs` und `Logs\Runs` werden nur gelesen, wenn nur SYSTEM und Administratoren sie besitzen und ändern dürfen. Alles ist durch Konstanten begrenzt
(20 Aktionen, 200 Zeilen je Aktion, 1 MB je Datei, 30 Ereignisse, 30 s für den Filter eines Berichts). Der Problembericht (`SelfX-Problembericht.md`)
hat feste, maskierte Felder und setzt Protokollzeilen in einen eingerückten Codeblock; ein erhöhter Administrator bekommt ihn auch für das eigene
Konto, dazu die Lauf-Dateien aus `Logs\Runs` ungefiltert. Einzelheiten für Administratoren:
[Konfiguration](Configuration.md#geräteprotokolle-für-den-support).

<a id="debug-mode-service"></a>
**Debug-Modus.** `Install.ps1` legt den Schlüssel `HKLM\SOFTWARE\SelfX\Diagnostics` mit den Rechten des Vertrauensankers an
(Eigentümer Administratoren; SYSTEM und Administratoren Vollzugriff, Nutzer lesen; nicht geerbt) und lässt einen Wert
`DebugUntilUtc` dort stehen; `Uninstall.ps1` entfernt den Schlüssel. Ein Administrator schaltet den Debug-Modus ein, indem er
`DebugUntilUtc` setzt (ein Zeitpunkt in UTC). Der Dienst liest den Schlüssel nur, mit derselben Rechteprüfung wie beim Anker
(`IsKeyProtected`: Eigentümer und jede Identität, die den Schlüssel ändern darf, sind SYSTEM oder Administratoren; eine Regel,
die nur weitervererbt wird, zählt mit). Er gilt höchstens 72 Stunden nach der letzten Änderung des Schlüssels; eine letzte
Änderung mehr als 5 Minuten in der Zukunft ist ungültig. Solange er an ist, setzt der Dienst für jeden Start außer der
Hintergrundprüfung `SELFX_DEBUG` = `1` (nach dem Entfernen der geerbten `SELFX_*`-Werte), schreibt je Aktion eine Lauf-Datei
nach `%ProgramData%\SelfXService\Logs\Runs` (nur SYSTEM und Administratoren, die Rechte von `Logs`), je Pipe-Anfrage eine
Trace-Zeile in `SelfXService.Requests.log` (20 Zeilen je Minute; die Logs behalten ihre Größe). Ereignisse: 4016 (ein), 4017 (aus), 4018 (Schlüssel nicht
geschützt). Auch eine Richtlinie kann ihn einschalten (`DebugUntilUtc` in `HKLM\SOFTWARE\Policies\SelfX`; 72 Stunden ab dem
ersten Sehen des Werts; Ereignis 4019, wenn der Richtlinienschlüssel nicht geschützt ist). Keine Anfrage schaltet den Debug-Modus, und nichts, was erlaubt ist, hängt von ihm ab. `Write-SelfXLog` schreibt
die Stufe `Debug` im Maschinenordner nur mit `SELFX_DEBUG` = `1`; in einem Nutzerlog nur, solange der Nutzer-Schalter in `HKCU`
(`VerboseLogUntilUtc`, höchstens 24 Stunden) an ist, der den Dienst nie erreicht. Details:
[Konfiguration](Configuration.md#debug-mode).

Die Logzeilen eines Laufs nennen außerdem die Zeiten in Millisekunden: die Rechte- und Dateiprüfung (Vertrauensmodus
Hash) oder die Rechte- und Signaturprüfung (Vertrauensmodus Signatur) in der Startzeile, dann Prozessstart und Laufzeit in
der Endzeile:

```
Start 'SelfX_Device_SyncTime.ps1' for <SID> requested by <user> (timeout 900 s, run K7M2QX4P, file check 41 ms).
End 'SelfX_Device_SyncTime.ps1' for <SID> requested by <user>: DONE 3 after 4 s (run K7M2QX4P, file check 41 ms, process start 28 ms, run time 4112 ms).
```

Startzeile, Endzeile und die Ablehnungen eines geprüften Skriptnamens (`[Rnn] Request for '<Skript>' from <SID> (<user>) refused: ...`,
`Rate limit: request for ...`, `Busy: request for ...`) nennen die SID des Aufrufers aus dem Token des Pipe-Clients, vor dem Kontonamen;
`-`, wenn das Token keine SID in der festen Form lieferte. Vor der SID stehen nur Text des Dienstes und der geprüfte Skriptname, so dass kein
Name und kein Text einer Anfrage davor geraten kann. Hintergrundläufe haben keine Startzeile und keine SID. Die SID steht neu in
`SelfXService.log` (nur SYSTEM und Administratoren lesen es); im Skriptlog und in der Lauf-Datei stand sie schon.

<a id="two-service-logs"></a>
**Zwei Dienstprotokolle.** Der Dienst schreibt zwei Dateien nach `%ProgramData%\SelfXService\Logs` (derselbe Ordner mit denselben Prüfungen):

- `SelfXService.log` ist die Prüfspur: Zeilen des Dienstes (Start, Stopp, Richtlinie, Debug-Modus, Hintergrundprüfung), die Start- und
  die Endzeile jeder Aktion (`RUN`, `APPRETRY`, Reparatur) mit der SID des Aufrufers und der Vorgangsnummer, und die Probleme der
  Prüfungen vor einem Start (R21 bis R30, R32, R42, R43). Die Endzeile trägt höchstens 8 Zeilen und 256 Zeichen der Ausgabe; ist die Ausgabe
  länger, folgt die Zeile `[output shortened; the whole output of run <Vorgangsnummer> is in SelfXService.Requests.log]`.
- `SelfXService.Requests.log` nimmt auf, was eine Anfrage beliebig oft auslösen kann: jede Ablehnung (auch `BUSY`), Fehler einer
  Anfrage (R31), Verbindungs- und Listener-Fehler, die Zeile einer Verbindung ohne vollständige Anfrage, die Start- und Endzeilen der
  `HEALTH`-Läufe einer Anfrage, den Trace des Debug-Modus und die ganze Ausgabe einer Aktion
  (`Output of run <Vorgangsnummer> of '<Skript>' for <SID>: <n> characters.` mit den Ausgabezeilen darunter).

Die Zeilen der Anfragen teilen sich eine Grenze von 20 Zeilen je Minute; der Rest wird in einer Summenzeile gezählt. Ein Problem der
Prüfungen vor einem Start (R21 bis R30, R32, R42, R43) kommt höchstens einmal je Grundcode und Stunde ins Prüfprotokoll, gleich wer es ausgelöst
hat (eine Aktion, eine `HEALTH`-Anfrage, die Hintergrundprüfung) und gleich mit welchem Text (anderes Skript, andere Datei, andere
Vorgangsnummer); jede weitere Zeile dieses Codes in der Stunde kommt ins Anfrageprotokoll. Eine Datei der Prüfung, die ein anderes
Programm offen hält (jeder Nutzer, der eine installierte Datei lesen darf, kann sie ohne Freigabe öffnen), ist R40: eine Zeile mit festem
Text im Anfrageprotokoll, nie im Prüfprotokoll; der Start wird wie bisher abgelehnt. Eine Aufrufer-SID kann in einer gleitenden Stunde
höchstens 20 System-Aktionen starten (`RUN` und `APPRETRY` zusammen), auch ein erhöhter Administrator; eine weitere Anfrage bekommt
`BUSY` (R39). Ein Aufrufer, dessen SID nicht lesbar ist, bekommt nur `PING` und `STATUS` (R36): Jede Grenze je Nutzer
hängt an dieser SID, es gibt keinen gemeinsamen Schlüssel. Beide Stundengrenzen gelten über einen Neustart des Dienstes oder des Geräts
hinweg: Der Dienst schreibt die Startzeiten und die Zeit jeder Zeile eines Prüfproblems nach `%ProgramData%\SelfXService\Cache\AuditLimits.json`
(nur SYSTEM und Administratoren; SIDs, Grundcodes und Zeiten, sonst nichts) und liest die Datei einmal beim Start. Eine Datei, die nicht
lesbar ist oder nicht die Form hat, die der Dienst schreibt, wird nicht verwendet: Beide Grenzen beginnen leer, und eine Zeile im
Prüfprotokoll nennt das. Jede Datei rotiert bei 5 MB und behält drei ältere Dateien (`.old`, `.2.old`, `.3.old`), in jedem Modus:
zusammen höchstens 40 MB (plus ein Eintrag je Datei). `Log_Retention_Days` löscht ältere Dateien wie bisher.

Was ein Standardnutzer dem Prüfprotokoll in einer Stunde antun kann: 20 Aktionen mit je etwa 1 KB (Startzeile, Endzeile, 256 Zeichen
Ausgabe, Hinweis; etwa 1,5 KB mit Ausgabe außerhalb von ASCII), also etwa 20 KB (30 KB). Die Probleme der Prüfungen fügen für alle Nutzer
zusammen höchstens 13 Zeilen je Stunde hinzu (13 Codes, je höchstens 600 Zeichen): etwa 8 KB (etwa 24 KB mit Text außerhalb von ASCII).
`HEALTH`-Anfragen, Ablehnungen und Fehler fügen nichts hinzu. Das sind höchstens etwa 28 KB je Stunde oder 670 KB am Tag (etwa 52 KB und
1,25 MB). Das Prüfprotokoll und seine drei älteren Dateien fassen 20 MB; eine Zeile wird erst nach mindestens 15 MB späterer Zeilen
hinausgeschoben, also frühestens nach etwa 23 Tagen (etwa 12 Tage mit Text außerhalb von ASCII). Ein Neustart des Geräts setzt die Grenzen
nicht zurück, fügt aber die Start- und Stoppzeilen des Dienstes hinzu (etwa 1 KB) und dauert etwa eine Minute: Ein Nutzer, der zusätzlich
das Gerät ohne Pause neu startet, fügt höchstens etwa 60 KB je Stunde mehr hinzu, insgesamt etwa 2 MB am Tag, und braucht etwa 7 Tage
(etwa 6 Tage). Der Bericht von *Protokolle an den Support senden* liest beide Dateien und alle älteren Dateien und ordnet Zeilen nur über
die SID zu.

**Ältere Fenster und Dienste.** Der Client versteht `DONE <Code>` und `TIMEOUT` ohne Vorgangsnummer (Dienst vor 1.3.0)
und mit ihr; nach dem Code ist nur eine Vorgangsnummer in genau der festen Form erlaubt, alles andere macht die Antwort zum
Fehler. Ein Fenster vor 1.3.0 liest `DONE <Code> <Vorgangsnummer>` als Fehler und `TIMEOUT <Vorgangsnummer>` weiter als
Zeitüberschreitung. Bei einem normalen Update kommt diese Mischung nicht vor: `Install.ps1` stoppt und entfernt den Dienst
und beendet alle SelfX-Prozesse aller Nutzer, auch offene Fenster, bevor es die neue Version kopiert.

**Grundcodes.** Jede Ablehnung einer Anfrage und jeder Start, den der Dienst verweigert, hat einen festen Code am Anfang
seiner Logzeile (`[R15] Request for '<Skript>' from <SID> (<user>) refused: another user is signed in.`). Antworten, die ein Fenster oder das Statussymbol vergleicht (`PONG`,
`STATUS`, `HEALTH`, `UNAVAILABLE`, `DONE`, `TIMEOUT`, `BUSY`, `ERROR OtherSessions`, `ERROR TerminalServer`, `ERROR NotNeeded`, `ERROR Unknown app`), ändern sich nie;
jeder andere `ERROR`-Text kommt im Fenster als allgemeiner Fehler an. Ein Code behält seine Bedeutung; ein neuer Grund bekommt die nächste freie Nummer. Ablehnungen, die höchstens
20-mal je Minute in `SelfXService.Requests.log` kommen (Drosselung), sind mit *gedrosselt* markiert (jede Ablehnung einer Anfrage, auch `BUSY`). Der Rest wird gezählt und spätestens etwa 15 Sekunden nach der Minute und beim
Stoppen des Dienstes in einer Logzeile genannt; eine Ablehnung mit Ereignis (4002) schreibt es auch, wenn ihre Zeile ausgelassen wird (das Ereignisprotokoll hat
eine eigene Grenze, danach 4099). R21 bis R30, R32, R42 und R43 sind Probleme der Prüfungen vor einem Start: Die erste Zeile jedes Codes in einer
Stunde steht in `SelfXService.log`, jede weitere in `SelfXService.Requests.log` (gedrosselt); R40 steht nur in `SelfXService.Requests.log`
(gedrosselt), siehe [Zwei Dienstprotokolle](#two-service-logs).

| Code | Antwort | Grund |
|---|---|---|
| R01 | `ERROR Empty request` | leere Anfrage (gedrosselt) |
| R02 | `UNAVAILABLE TerminalServer` | `HEALTH`, während der Gerätestatus auf einem Terminalserver aus ist (gedrosselt, Ereignis 4002) |
| R03 | `ERROR Health collector not installed` | `HealthStatus.ps1` fehlt (gedrosselt) |
| R04 | `ERROR Invalid health check name` | Name einer Einzelprüfung ist kein gültiges base64 (gedrosselt) |
| R05 | `BUSY` | `HEALTH` erneut innerhalb der Pause von 3 s oder während eine andere `HEALTH`-Anfrage desselben Nutzers läuft oder wartet (`MaxHealthRequestsPerUser` = 1) (gedrosselt, Ereignis 4002) |
| R06 | `BUSY` | `HEALTH`, während eine Aktion läuft (gedrosselt) |
| R07 | `BUSY` | `HEALTH`, während ein Statuslauf nicht rechtzeitig endete (gedrosselt) |
| R08 | `ERROR Invalid health request` | Anfrage beginnt mit `HEALTH`, hat aber die falsche Form (gedrosselt) |
| R09 | `ERROR Invalid app` | Anfrage beginnt mit `APPRETRY`, enthält aber keine GUID (gedrosselt, Ereignis 4002) |
| R10 | `ERROR Unknown command` | unbekannte Anfrage (gedrosselt) |
| R11 | `ERROR Invalid action` | `RUN` mit einem Namen, der kein reiner Skript-Dateiname ist (gedrosselt, Ereignis 4002) |
| R12 | `ERROR Action is not allowed` | Skript ist keine System-Aktion des installierten Katalogs oder von `Health_Config.xml` (gedrosselt, Ereignis 4002) |
| R13 | `ERROR TerminalServer` | Aktion auf einem Terminalserver nicht als `TerminalServer` = `Show` eingestuft (gedrosselt, Ereignis 4008) |
| R14 | `ERROR Script not found` | Skriptdatei fehlt (gedrosselt, Ereignis 4002) |
| R15 | `ERROR OtherSessions` | `OtherSessions` = `Block` und ein anderer Nutzer ist angemeldet (gedrosselt, Ereignis 4002) |
| R16 | `ERROR OtherSessions` | `OtherSessions` = `Block` und die Sitzungen sind nicht lesbar (gedrosselt, Ereignis 4002) |
| R17 | `ERROR NotNeeded` | Reparatur mit `When="NotOK"`, deren Prüfung im Statuscache OK ist (gedrosselt, Ereignis 4002) |
| R18 | `BUSY` | dieselbe Aktion erneut innerhalb der Pause von 15 s (gedrosselt, Ereignis 4002) |
| R19 | `BUSY` | eine andere Aktion läuft (gedrosselt) |
| R20 | `ERROR Unknown app` | `APPRETRY`: die App steht nicht im IME-Cache oder braucht keinen neuen Versuch (gedrosselt, Ereignis 4002) |
| R21 | `ERROR Service is stopping` | der Dienst wird beendet |
| R22 | `ERROR Data folder is not protected` | `%ProgramData%\SelfXService` ist nicht geschützt (dann wird nichts ins Log geschrieben; Ereignis 4004) |
| R23 | `ERROR PowerShell 7 is not installed` | `pwsh.exe` fehlt |
| R24 | `ERROR PowerShell 7 is not protected` | normale Nutzer dürfen PowerShell 7 ändern (Ereignis 4003) |
| R25 | `ERROR Your PowerShell 7 is too old` | PowerShell 7 älter als die Mindestversion ([Installation, 3.2](Installation.md#32-powershell-7-als-eigene-win32-app)); die Logzeile nennt die gefundene und die Mindestversion |
| R26 | `ERROR Installed files are not intact` | normale Nutzer dürfen die Installation ändern oder ihre private Kopie `System` öffnen (Ereignis 4005) |
| R27 | `ERROR Installed files are not intact` | Installation unvollständig, zum Beispiel `Config` während eines Updates |
| R28 | `ERROR Installed files are not intact` | Vertrauensanker fehlt, ist ungültig oder nicht geschützt (Ereignis 4006) |
| R29 | `ERROR Installed files are not intact` | Vertrauensmodus Signatur: Signaturprüfung fehlgeschlagen (Ereignis 4007) |
| R30 | `ERROR Installed files are not intact` | Dateien weichen von `SelfX.Code.json` / `SelfX.Config.json` ab (Ereignis 4005) |
| R31 | `ERROR Internal error` | unerwarteter Fehler bei der Bearbeitung einer Anfrage (Typ und gesäuberte Meldung im Log; gedrosselt) |
| R32 | `ERROR Process control is not available` | das Job-Objekt des Laufs ließ sich nicht anlegen, oder PowerShell kam nicht hinein (der Lauf startet nicht oder wird beendet; [Job-Objekt je Lauf](#job-objekt-je-lauf)) |
| R33 | wie der Lauf (`DONE <Code> <Vorgangsnummer>`) | keine Ablehnung: Prozesse des Laufs liefen 500 ms nach dem Ende von PowerShell noch und wurden mit dem Job beendet (Logzeile mit der Vorgangsnummer, `, R33: <n> processes ended` in der Endzeile) |
| R34 | `BUSY` | eine `HEALTH`-Anfrage, während eine Gesundheitsprüfung läuft und der eine Warteplatz (`MaxWaitingHealthRequests` = 1) belegt ist oder andere Aufrufer vor ihr in der Warteschlange des Platzes warten ([Ein Platz mit Warteschlange](#pipe-protokoll)) (gedrosselt) |
| R35 | `ERROR Action is not allowed` | `RUN` oder `APPRETRY` eines Skripts, das die Richtlinie sperrt (`BlockedActions` in `HKLM\SOFTWARE\Policies\SelfX`); für jeden Aufrufer, auch für erhöhte Administratoren ([Richtlinien](Policies.md)) |
| R36 | `ERROR Action is not allowed` | eine Anfrage außer `PING` und `STATUS` von einem Aufrufer, dessen SID aus dem Token nicht lesbar ist, zum Beispiel ein Client mit der Identitätsstufe `Anonymous` ([Aufrufer ohne SID](#pipe-protokoll)) (gedrosselt, Ereignis 4002) |
| R37 | `BUSY` | `RUN`, `APPRETRY` oder `HEALTH`, während der freie Platz höchstens 20 s für einen anderen Aufrufer der Warteschlange reserviert ist ([Ein Platz mit Warteschlange](#pipe-protokoll)) (gedrosselt) |
| R38 | `BUSY` | `RUN` oder `APPRETRY`, während eine Prüfung des Gerätestatus läuft (eines Nutzers oder die Hintergrundprüfung) und ein anderer Aufrufer vor ihr in der Warteschlange auf eine Aktion wartet ([Ein Platz mit Warteschlange](#pipe-protokoll)) (gedrosselt) |
| R39 | `BUSY` | `RUN` oder `APPRETRY`, wenn die Aufrufer-SID in der letzten Stunde schon 20 System-Aktionen gestartet hat (`MaxActionStartsPerUserPerHour`, gleitend; auch erhöhte Administratoren) (gedrosselt, Ereignis 4002) |
| R40 | `ERROR Installed files are not intact` | eine Datei der Prüfung vor einem Start ist in Benutzung: Ein anderes Programm hält sie ohne Lesefreigabe offen oder sperrt einen Teil, sie ist nicht lesbar; der Start wird wie bisher abgelehnt (mit `Service_FileCheck` = `Audit` startet eine gelistete Datei wie bisher trotzdem). Eine Zeile mit festem Text ohne Dateinamen (gedrosselt; kein eigenes Ereignis, Ereignis 4005 oder 4007 der Prüfung wie bisher) |
| R41 | `ERROR Action is not allowed` | `RUN` oder `APPRETRY` eines Skripts, das die Richtlinie beim Lesen gerade nicht sperrt, während `BlockedActions` nicht endgültig ist (zuletzt vor weniger als 60 Sekunden oder in der Zukunft geschrieben, seit weniger als 60 Sekunden fehlend gefunden, oder nicht lesbar) und ein früheres Lesen eine ID enthielt, die es sperrt: Die Gruppenrichtlinie schreibt die Liste neu; für jeden Aufrufer, auch für erhöhte Administratoren ([Richtlinien](Policies.md#prüfen-und-fehler-finden)) (gedrosselt, Ereignis 4002) |
| R42 | `ERROR PowerShell 7 is not trusted` | `pwsh.exe` hat keine gültige Signatur von Microsoft Corporation unter einer der zwei Microsoft-Wurzeln, oder es lässt sich für die Prüfung nicht öffnen, zum Beispiel weil ein anderes Programm es hält (Ereignis 4003 in beiden Fällen; Ereignis und Logzeile nennen den Grund) |
| R43 | `ERROR The .NET runtime is not protected` | die .NET-Laufzeit, mit der der Dienst läuft, darf ein anderes Konto als SYSTEM, Administratoren und TrustedInstaller ändern, enthält eine Verknüpfung, oder ihre Rechte lassen sich nicht lesen (geprüft beim Start des Dienstes und alle 5 Minuten; Ereignis 4021, wenn sie ungeschützt wird) |

`STATUS` antwortet `UNAVAILABLE TerminalServer` ohne Code und ohne Logzeile: Das ist die normale Zustandsantwort auf einem
Terminalserver, und das Status-Symbol jedes Nutzers fragt regelmäßig.

### Ort des Nutzerprotokolls

Der Nutzerteil (Fenster, Statussymbol, Skripte des Nutzers) schreibt sein Protokoll auf dem Terminalserver ins Profil des Nutzers und auf einem PC neben die
Maschinenprotokolle. `Get-SelfXUserLogOrder` (`Sources\SelfXEnvironment.ps1`) entscheidet an einer einzigen Stelle: Modus `Client` = `ProgramData\SelfXService\Logs\Users\<SID>`, dann
`%LOCALAPPDATA%\SelfX\Logs`; Modus `TerminalServer` = umgekehrt. `Get-SelfXLocalLogFolder` (`SelfXLog.ps1`) nutzt den Profilordner nur, wenn weder `SelfX` noch `Logs` ein Link ist
und der Besitzer der Nutzer, die Administratoren oder SYSTEM sind. Die Berichte (`SupportReport.ps1`, `SessionReport.ps1`) lesen die Orte in derselben Reihenfolge, den zweiten
nur, wenn der erste im Zeitraum kein Protokoll hat, mit den Rechten des Nutzers; sie lehnen den Profilordner ab, wenn `SelfX` oder `Logs` ein Link ist, wie der Schreiber.
Ein Nutzerprozess räumt auch den anderen Ort der Reihenfolge auf (`Invoke-SelfXLogOtherPlaceHousekeeping`, gleiche Aufbewahrung, nur ein vorhandener Ordner, der die
Prüfungen besteht, nichts wird angelegt). Ein unerwarteter Text des Modus zählt als `TerminalServer` (fail closed). Der Maschinenzweig von `SelfXLog.ps1`, `Install.ps1`, `Uninstall.ps1`, der Dienst und die Systemskripte
lesen, schreiben und löschen nie in einem Profil; `Test-UserLogPlace.ps1` prüft das im Code. Einzelheiten und Profillösungen: [Konfiguration](Configuration.md#terminal-server-log-place).

## Oberfläche

Das Fenster `Sources\Self_X.ps1` und das Status-Symbol `Sources\SelfX_Tray.ps1` laufen als angemeldeter Nutzer in `pwsh.exe`,
gestartet von `SelfX.exe`. Das XAML des Fensters ist fester Text im Code und kommt nie aus der Konfiguration; die gemeinsamen
Ressourcen `Sources\SelfX_Styles.xaml` sind eine Code-Datei, werden vom festen Pfad geladen und vor dem Parsen geprüft; Farben des Brandings
gelangen nur als geprüfte `#RRGGBB`-Werte (`ConvertTo-SelfXColor`) in Pinsel. Native Aufrufe kommen nur aus `Native\SelfXNative.dll`
nach deren Hash-Prüfung (`SelfXNative.ps1`); ohne sie arbeitet das Fenster mit den Rückfällen unten.

Benutzer-Aktionen (Katalogeinträge mit `Context` = `User`) und der Benutzerteil einer Reparatur laufen nie mit erhöhten Rechten.
Startet ein Administrator das Fenster mit "Als Administrator ausführen", startet das Fenster diese Skripte mit dem nicht erhöhten
Token der Desktop-Shell desselben Benutzers und derselben Sitzung (`Start-SelfXHiddenPowerShell -UserAction`,
`SelfXUserStart.StartAsShellUser` aus `SelfXNative.dll`: `GetShellWindow`, `DuplicateTokenEx`, `CreateProcessWithTokenW`). Das
Token der Shell muss zum selben Benutzer und zur selben Sitzung gehören und darf nicht erhöht sein. Geht das nicht (keine
Desktop-Shell, das Fenster läuft als anderer Administrator als der angemeldete Benutzer, UAC ist aus, die Bibliothek ist nicht
geladen), startet die Aktion nicht (Ergebnis *nicht gestartet*, eine Warnung im Benutzerprotokoll). So löscht oder startet ein
Benutzer-Skript nie etwas mit Administratorrechten auf einem Pfad, den nicht erhöhter Code desselben Kontos verbiegen kann
(Umgebungsvariablen in `HKCU\Environment`, Links im Profil). System-Aktionen betrifft das nicht: Sie startet der Dienst.

Dasselbe gilt für Links, Seiten der Einstellungen-App und die E-Mail an den Support: Ein Fenster mit erhöhten Rechten übergibt die Adresse
mit dem Token des Desktops an `explorer.exe` (`Open-SelfXUriUnelevated`, `SelfXUserStart.OpenUriAsShellUser`), denn welches Programm sie
öffnet, legt der Benutzer in `HKCU` fest. Es gehen nur die Schemata durch, die SelfX verwendet. Ohne dieses Token wird die Adresse nicht
geöffnet. Das Statussymbol beendet sich beim Start, wenn es erhöht läuft und der Desktop nicht, und ein Fenster oder Symbol mit erhöhten
Rechten lädt PowerShell-Module nur aus Ordnern, die nur Administratoren ändern können.

| Teil | So funktioniert es | Rückfall |
|---|---|---|
| DPI | `pwsh.exe` startet system-aware und kann als Prozess nicht mehr Per Monitor v2 werden. Der UI-Thread des Fensters und des Status-Symbols wird vor seinem ersten Fenster auf Per Monitor v2 gestellt (`SetThreadDpiAwarenessContext`); jedes Fenster, das er erzeugt, ist auf jedem Bildschirm scharf und folgt einer Änderung der Skalierung. Weil nur der Thread und nicht der Prozess Per Monitor v2 ist, legt WPF den Inhalt nach so einer Änderung bei offenem Fenster mit der alten Pixelgröße aus; das Fenster ändert dann seine Größe um ein Pixel und zurück (`ResyncWindowSize`, nur die Größe, nur ein eigenes Fenster des Threads), prüft das Layout gegen die Größe des Clientbereichs und schreibt das Ergebnis ins Log. Ein maximiertes Fenster wird zuerst geprüft; Windows behält seine Größe bei, deshalb bekommt es, wenn das Layout nicht passt, stattdessen ein eigenes `WM_SIZE` mit seiner Clientgröße (`ResendMaximizedSize`, B67) und bleibt maximiert. Die beiden nativen Aufrufe laufen in der DPI-Einstellung des Fensters, weil WPF auf dem UI-Thread system-aware zurückruft. Das Log nennt die Stufe vorher und nachher. | Ohne Bibliothek oder wenn Windows ablehnt: system-aware (beim Start scharf, nach einer Änderung der Skalierung bei offenem Fenster gestreckt). |
| Fensterrahmen | `WindowStyle` `SingleBorderWindow` mit `WindowChrome` (Glasrahmen über das ganze Fenster, `UseAeroCaptionButtons`). Windows zeichnet Minimieren, Maximieren und Schließen: Snap-Layouts, Alt+Leertaste, Tooltips und der Kontrastmodus funktionieren wie in jedem Fenster. Windows zeigt seine Fensterknöpfe nur dort, wo das Fenster durchsichtig ist; das Fenster lässt diesen Platz frei. Wirkt eine Titelfarbe, endet die Titelleiste mit dem Band, in dem Windows diese Farbe malt (Titelhöhe, Größenrand und Padded Border bei der DPI des Fensters, `GetSystemMetricsForDpi`; maximiert gemessen unter Windows 11 Build 26300 bei 100 %); sonst ist sie so hoch wie die Fensterknöpfe (`DWMWA_CAPTION_BUTTON_BOUNDS`). Beides wird nach einer Änderung der Skalierung und des Fensterzustands neu gelesen. Der Ziehbereich beginnt unter dem Größenrand. Maximiert hat die Wurzel des Fensters einen Rand in Höhe des Überstands des Fensters über den Arbeitsbereich seines Bildschirms. | Ohne Bibliothek: so hoch wie der Nicht-Client-Bereich eines Standardfensters (`SystemParameters`). |
| Mica | `DWMWA_SYSTEMBACKDROP_TYPE` = Mica hinter Titelleiste und Navigation; Inhaltsbereich und Karten bleiben deckend. `Get-SelfXMaterialMode` entscheidet und wird alle 2 Sekunden neu geprüft. | Deckende Fensterfarbe im Kontrastmodus, bei ausgeschalteten Transparenzeffekten, in einer Remotesitzung (also jeder Terminalserver-Sitzung), ohne Bibliothek oder wenn Windows Mica ablehnt. |
| Rahmen und Farbe der Titelleiste | Dunkler oder heller Rahmen folgt dem Design des Fensters (`DWMWA_USE_IMMERSIVE_DARK_MODE`). Die Farbe der Titelleiste setzt Windows als Titelfarbe (`DWMWA_CAPTION_COLOR`): `Brand_TitleBar_Color`, sonst die deckende Fensterfarbe, wenn Mica aus ist, sonst Mica. Windows wählt für diese Farbe helle oder dunkle Symbole der Fensterknöpfe. | Wo die Titelfarbe nicht wirkt (ohne Bibliothek, bei abgelehntem Hash, auf Windows ohne `DWMWA_CAPTION_COLOR` wie Windows Server 2022), malt das Fenster die Titelleiste selbst in dieser Farbe, links der Fensterknöpfe; die Firmenfarbe reicht dann nicht unter die Fensterknöpfe. |
| Akzent und Statussymbol | Der Akzent ist `Brand_Accent_Color`, sonst `Tool_Color`, sonst *Pink* oder *Blau* (Wahl des Nutzers in `HKCU\Software\SelfX`, Wert `Accent`, sonst `Ui_Accent`, sonst *Pink*; `Get-SelfXWindowAccent`). Nur die zwei Namen zählen; jeder andere Wert, auch ein Pfad oder Befehl, gilt als nicht gesetzt. *Blau* bringt die nachtblauen dunklen Flächen. Die Farben beider Akzente und des Statussymbols stehen in `Sources\SelfX_Styles.xaml` (gemeinsam mit dem Statussymbol und ab Schritt 26d dem Paket-Assistenten): `Get-SelfXStyleResources` liest die Datei einmal vom festen Pfad neben `Branding.ps1` (nie aus der Konfiguration), lehnt mehr als 64 KB und ungültiges UTF-8 ab und prüft sie gegen eine Positivliste, bevor der XAML-Parser sie liest: Ein XML-Reader (DTD verboten, kein Resolver) durchläuft die ganze Datei und erlaubt nur die Elemente `ResourceDictionary`, `Color`, `CombinedGeometry` (mit `.Geometry1`, `.Geometry2`, `.Transform`), `RectangleGeometry`, `EllipseGeometry`, `PathGeometry`, `TransformGroup`, `RotateTransform`, `TranslateTransform` und `Pen` im WPF-Namespace, die Attribute `GeometryCombineMode`, `Rect`, `RadiusX`, `RadiusY`, `Center`, `Figures`, `Angle`, `X`, `Y`, `Thickness` und `x:Key` (nur mit einem der erwarteten Schlüssel), Namespace-Deklarationen nur mit genau den Adressen von WPF und XAML (geprüft am aufgelösten Wert), keinen Wert, der mit `{` beginnt, Text nur als `#RRGGBB` in `Color` und keine Verarbeitungsanweisung, kein CDATA und keine Entity-Referenz. Nach dem Laden: keine eingebundenen Wörterbücher und genau die erwarteten Schlüssel, jeder im richtigen Typ. Das Statussymbol (WinForms) zeichnet den Schlüssel im Akzent und den Ring des Zustands mit WPF als Vektoren in der Größe des Infobereichs: geschlossen (in Ordnung), oben offen (bald erledigen), mit Punkt, der frei in einer Lücke des Rings steht (Fehler, ein Rot #E5383B auf beiden Taskleisten), gestrichelt (unbekannt), ohne Ring ohne Gerätestatus. Der Ton des Schlüssels folgt `SystemUsesLightTheme`. Firmenfarben und `Brand_Icon` erreichen das Statussymbol nie. Das Design der Taskleiste wird alle 10 Sekunden geprüft. Das Statussymbol lädt WPF zum Zeichnen; gemessen auf dem Entwicklungs-PC: rund 45 MB mehr privater Speicher je angemeldetem Nutzer (37 MB nur mit WinForms, 82 MB mit WPF und gezeichnetem Symbol). | Gemeinsame Datei fehlt oder abgelehnt: Warnung im Log; das Fenster nutzt die frühere Standardfarbe Cyan, das Statussymbol das frühere Symbol aus dem Code-Ordner mit farbigem Punkt. |
| Fenstersymbol | Das Symbol des Fensters (Titelleiste, Alt+Tab) ist der Schlüssel des Statussymbols ohne Ring, gezeichnet von `New-SelfXWindowIconBytes` / `New-SelfXWindowIconFrame` (`Branding.ps1`) aus denselben Vektoren und derselben Spezifikation (`Get-SelfXTrayIconSpec`, Zustand *None*) mit 16, 20, 24, 32, 40, 48, 64, 128 und 256 Pixeln, im Speicher als `.ico` gebaut. `Update-SelfXWindowIcon` (`Self_X.ps1`) setzt es beim Start, nach einem neuen Akzent, nach einem Wechsel des Designs und wenn sich der Ton der Taskleiste ändert. Taskleiste und Alt+Tab (`$Form.Icon`) haben den Ton der Taskleiste; das Bild in der Titelleiste (`$AppIcon`) hat den Ton mit dem höheren Kontrast zum Hintergrund der Titelleiste (`Get-SelfXWindowIconTone`, `TitleBarBg` des Designs). Nur das mitgelieferte `Brand_Icon` (`Repair.ico`) wird ersetzt; `Test-SelfXIconFollowsAccent` entscheidet nach dem aufgelösten Pfad des Symbols. Taskleistenknopf (laufend und angeheftet), Verknüpfungen, Apps & Features und `SelfX.exe` (eingebettetes Symbol) zeigen das Dateisymbol `Repair.ico`, die pinke Kachel mit weißem Schlüssel, auch beim Akzent *Blau*: Mit dem Relaunch-Symbol von `SetWindowIdentity` zeigt die Taskleiste dieses Symbol für den Knopf, ob SelfX läuft oder nicht (gemessen unter Windows 11 Build 26300; Microsoft Learn, System.AppUserModel.RelaunchIconResource). Im Kontrastmodus hat der Schlüssel der Titelleiste die Textfarbe der Windows-Titelleiste (B68). |
| Startseite | Eine scrollende Spalte. *Status-Kopf:* ein Satz zum Gerät und höchstens eine Empfehlung (*Jetzt ansehen*, öffnet *Gerätestatus*), mit Farbe, Symbol und Text und als Live-Region. Seine Daten sind die Statuszeilen des Caches (`STATUS`, dieselben wie auf der Seite Gerätestatus); er stellt keine eigene Anfrage. „… die ich beheben kann“ nur, wenn jedes Problem eine Reparatur hat, die SelfX jetzt starten kann (nicht gesperrt, nicht nur eine Seite der Einstellungen-App), und der Dienst antwortet, sonst „… die du dir ansehen solltest“. „Dein Gerät ist in Ordnung“ nur, wenn jede Zeile in Ordnung ist; mit unbekannten Zeilen „n Punkte konnte ich nicht prüfen“. Die Empfehlung rutscht unter den Satz, wenn sie mehr als die halbe Breite bräuchte. *Suche* mit der Beschriftung *Was funktioniert nicht?*: Der Text wird in Wörter zerlegt (höchstens 8); eine Lösung passt, wenn jedes Wort in ihrem Namen, ihrem Kurztext oder einem ihrer Suchwörter vorkommt (`Catalog/Search` der Sprachdatei, in allen 24 Sprachen; eine Sprache ohne eigene Wörter nutzt die englischen). Groß- und Kleinschreibung egal, höchstens 100 Zeichen; der Text bleibt im Fenster und wird nie protokolliert. Ein Wort ohne Buchstabe oder Ziffer zählt nicht (Zeichen und unsichtbare Zeichen, die der Vergleich der Kultur übergeht); eine Suche nur aus solchen Wörtern gilt als leer. Passt keine Lösung zu allen Wörtern einer Suche mit mehr als einem Wort, zeigt die Liste die Lösungen, die zu mindestens einem Wort passen (`Partial` von `Get-SelfXActionView`, Wörter aus `Get-SelfXAnyWords`, Treffer aus `Get-SelfXActionWordHits`, jeder Text wird einmal gelesen): Ein Wort, das zu mehr als der Hälfte der angebotenen Lösungen passt, zählt nicht, aber erst ab 10 angebotenen Lösungen; Reihenfolge: Zahl der Treffer-Wörter, dann seltenere Wörter zuerst (Summe von log(Lösungen / Lösungen, zu denen das Wort passt), gerundet), dann die Reihenfolge der Listen. Ein Hinweis sagt das (`Search_Partial_Text`, mit *Suche leeren* und, wenn sichtbar, *Hilfe und Support*); ein Verweis auf den Gerätestatus steht darüber. Bei einem Wort oder ganz ohne Treffer ändert sich nichts. Ohne Treffer ein Hinweis (Live-Region) mit *Suche leeren* und, wenn sichtbar, *Hilfe und Support*; findet die Suche eine Reparatur des Gerätestatus (`Fix_<Id>`, zum Beispiel *Speicher voll*), verweist er zusätzlich auf diese Seite. *Problem-Chips:* eine feste Liste im Code (`$Global:SelfX_ProblemChipIds`), Texte aus den Sprachdateien (`Problem_Chip_*`, eines der Suchwörter der Sprache). Ein Chip setzt nur seinen Text in die Suche und startet nichts; ein Chip, dessen Text auf diesem Gerät keine Lösung findet, wird nicht gezeigt; der gewählte Chip ist für Screenreader „ausgewählt“. *Mehr Lösungen anzeigen (n):* Gezeigt werden die einfachen Lösungen des Katalogs (`Quick_Solution`), die genaueren (`Detailed_Solution`) auf Wunsch darunter; Lösungen mit demselben Namen und Skript erscheinen einmal, mit den Suchwörtern aller. Einträge mit `Part_Of` haben keine eigene Zeile: Für sie steht die einfache Lösung mit demselben Skript und `Context` (`Get-SelfXActionOwners`; sonst behält der Eintrag seine Zeile). Die Suche vergleicht jeden Eintrag für sich, zeigt die Zeile seiner Lösung an der Stelle des ersten Treffers (`Get-SelfXOwnerRows`) und nennt dort bis zu drei passende Einträge und die Zahl der weiteren (*Auch für*; keine bei einer allgemeinen Suche wie *Teams*). Der Dienst liest `Part_Of` nicht. Die Suche findet immer beide Listen. `Default_Solution_Mode` `Detailed` klappt sie beim Start auf. *Was macht diese Lösung?* klappt „Das passiert“ und „Warum das hilft“ der Textgruppe der Lösung (`Plain`) in ihrer Zeile auf, dazu die weiteren Zeilen der Katalog-Erklärung. Beim Scrollen hält die Startseite 6 Pixel über und unter dem Element mit dem Fokus im Bild (Fokusrahmen). | Ohne Gerätestatus (Terminalserver, `TerminalServer_Health`, `Show_Status_Page` `False`): ein neutraler Satz ohne Symbol, Farbe und Empfehlung. Noch keine Daten: „Ich prüfe gerade dein Gerät.“ Dienst nicht erreichbar oder nur unbekannte Zeilen: „Ich kann den Zustand deines Geräts gerade nicht lesen.“ |
| Geführter Ablauf | `Sources\SelfXFlow.ps1` enthält nur reine Funktionen (kein Fenster, kein Gerätezugriff, per Tabelle getestet in `Test-GuidedRun.ps1`): den Zustand eines Laufs je Zeile (Ruhe, Bestätigung, Läuft, Prüfung, Ergebnis; `Step-SelfXFlow`), die Ergebnisart je Antwort des Dienstes (`Get-SelfXFlowResult`), die Phasen, die Laufleiste, die Balken von *Speicherplatz freigeben* und die Verbindungskette. *Start* und *Beheben* öffnen statt eines Dialogs eine Bestätigung in der Zeile: was passiert, was bleibt, was verloren gehen kann und wie lange (Textgruppe `Plain` der Sprachdatei, sonst der Text des Katalogs), eine Schild-Zeile für Aktionen über den Dienst, der Hinweis von `SelfXDisturb.ps1` als eigene Warnzeile, ein Button *Ja, …* (Feld `Yes`), kein Standard-Button; Esc bricht ab und gibt den Fokus an *Start* zurück. Immer nur eine Bestätigung, solange sie offen ist, sind alle Starten-Buttons gesperrt; Tippen in die Suche, ein Chip, *Mehr Lösungen anzeigen* oder ein Seitenwechsel schließt sie. Phasen nur aus dem, was das Fenster selbst weiß (die Pipe meldet keinen Zwischenstand): bestätigt, läuft mit bisheriger und erwarteter Dauer, Ergebnis prüfen (nur wenn eine Statusprüfung folgt), Ergebnis. Keine Prozente, kein Abbrechen-Knopf, keine Anfrage zum Abbrechen: Eine gestartete Aktion läuft, bis sie endet oder der Dienst sie an seinem Zeitlimit beendet. Ergebnisarten: geklappt (`DONE 0`), teilweise (*Speicherplatz freigeben* mit fehlgeschlagenem SYSTEM-Teil), nicht geklappt (`DONE` ≠ 0, `ERROR`; Ticket zuerst, Copilot Chat daneben nur, wo er angeboten wird, noch einmal versuchen), Zeitlimit (`TIMEOUT`), beschäftigt (`BUSY`), gerade nicht möglich (`OtherSessions`, `TerminalServer`, Dienst nicht erreichbar, Voraussetzungen des Suchindex-Neuaufbaus), nicht mehr nötig (`NotNeeded`, App nicht mehr fehlgeschlagen) und bitte ansehen (Schnellscan hat Bedrohungen gefunden). Beschäftigt, nicht möglich und nicht nötig haben nichts verändert und zeigen „Ich habe nichts verändert.“ ohne Phasen. Die Vorgangsnummer aus Protokoll 1.3.0 steht nach Fehlschlag und Zeitlimit dabei, erneut geprüft (`Get-SelfXFlowRunIdText`); der Text einer Dienst-Antwort wird nur geloggt. Aktionen über den Dienst sind gesperrt, solange der Dienst auf `PING` nicht antwortet (einmal pro Minute erneut geprüft). Der Name eines System-Skripts geht als Variable in den Hintergrund-Runspace. Die Bestätigung ändert nur den Weg zum Start: Der Dienst prüft weiter jede Anfrage (Katalog, Kontext, `OtherSessions`). Ein Start, den das Fenster selbst nicht schafft (Skript nicht gefunden oder nicht gelistet, Prozess oder Runspace nicht angelegt, Link nicht geöffnet), endet sofort mit dem Status `NotStarted`: nicht geklappt, „Ich habe nichts verändert.“, keine Prüfphase, Ticket und noch einmal versuchen; jeder Rücksprung der drei Startfunktionen schließt seinen Ablauf vorher ab (statischer Test). *Speicherplatz freigeben* nach seinem Nutzerteil ist bei jedem Status außer Erfolg *teilweise* (nie „Ich habe nichts verändert.“). Die Texte einer Reparatur (Gruppe `Fix_<Id>`) gelten nur, wenn die Karte das Standardskript des Projekts ausführt (`Get-SelfXRepairTextGroup`); ein anderes Skript der Firma bekommt die neutrale Bestätigung. Die Bericht-E-Mail bestimmt Art und nächste Schritte über ihren Status. Die Laufleiste zeigt Symbol und Farbe der Ergebnisart und ist eine Live-Region; ein Ergebnis wird einmal angesagt (Fokus oder Live-Region). Eine Bestätigung zu einer verschwundenen Karte wird geschlossen; kein Sprachwechsel, solange eine Nutzeraktion oder ein geführter Ablauf läuft. Eine offene Bestätigung wird ganz in den sichtbaren Bereich gescrollt, mit dem Kopf ihrer Zeile, wenn beide passen (`Get-SelfXRevealOffset`), nachdem der Fokus auf ihrer Frage steht; ein Rahmen in der Farbe des Fokusrahmens zeigt sie an, solange die Tastatur darin ist. Eine Zeile, die noch nicht gezeichnet ist, wird nach dem nächsten Zeichnen erneut versucht, höchstens fünfmal (`Get-SelfXFlowFocusStep`), danach eine Logzeile. Eine Anfrage eines zweiten Starts (Wert `ShowPage` des Nutzers) wird einmal gelesen und gelöscht, eine alte beim ersten Start gelöscht; *Protokolle senden* öffnet seine Bestätigung in der Lösungsliste, und eine zweite Anfrage lässt eine offene Bestätigung offen (`Get-SelfXPageRequestAction`). Nach einer Lösung der Liste mit dem Ergebnis geklappt, teilweise oder Seite geöffnet fragt die Zeile *Hat das geholfen?* (`Get-SelfXFollowUp`; nicht bei Berichten, Schnellscan, Neustart, Datenträgerprüfung, Firmeneinstellungen und Intune-Dienst, wo die Antwort noch offen ist). *Nein* nennt die nächste Lösung aus einer festen Tabelle nach Textgruppe (`Get-SelfXNextSolution`): nur Zeilen, die das Gerät anbietet, nie eine schon gelaufene, keine über den Dienst, solange er nicht antwortet; ihr Knopf öffnet die normale Bestätigung, ohne nächste Lösung ist das Ticket der nächste Schritt. Die Versuche des Fensters (höchstens 8, `Add-SelfXAttempt`) bleiben im Speicher und gehen nur in ein Ticket, das der Nutzer sendet; das Nutzerlog hat eine Zeile mit der Antwort. An den Dienst geht davon nichts. | Eine Firmen-Aktion ohne Textgruppe zeigt nur den Text des Katalogs. Ohne Ticket-Funktion ist der nächste Schritt nach einem Fehlschlag *Hilfe und Support*. |
| Copilot-Zwischenablage | Mit `Copilot_Clear_Clipboard` trägt der kopierte Text eine zufällige Markierung (`CopilotClipboard.ps1`). Ein Zeitgeber des Fensters leert die Zwischenablage nach der eingestellten Zeit nur, solange diese Markierung darin steht; das Schließen des Fensters (auch wenn es mit einem Fehler endet) macht dieselbe Prüfung einmal (`Clear-SelfXClipboardOnClose`, B66). Über die Markierung hinaus wird die Zwischenablage nie gelesen, das Log nennt nur das Ergebnis. | Zwischenablage von einem anderen Programm gesperrt: zwei Versuche, dann eine Warnung; das Fenster schließt trotzdem. |
| Hilfe-Fenster | Zeilen aus `Get-SelfXHelpEntries` (reine Funktion, Arten `Ticket`, `Remote`, `Copilot`, `Contact`): das Ticket hervorgehoben, dann die Fernhilfe als dezente Zeile, Copilot Chat, dann die Kontakte als dezente Zeilen ohne Karte unter einer Überschrift; leere Angaben entfallen. Für die Fernhilfe gibt es eine Entscheidung und einen Start für die Kachel in *Systeminformationen* und die Zeile: `Get-SelfXRemoteHelpOffer` (Werkzeug-Schalter, Modus aus Windows, auf einem Terminalserver `TerminalServer_RemoteHelp`, Remote Help aus `Get-SelfXRemoteHelpPath`, sonst Quick Assist; auf einem Terminalserver Quick Assist nur als System32-Datei oder Store-App von Microsoft) und `Start-SelfXRemoteHelp` (geprüfte Datei, `quickassist.exe` aus System32 oder die feste Adresse `ms-quick-assist:`; kein Argument; jedes andere Werkzeug startet nichts). Der Fernhilfe-Button steht unter seinem Satz, sein Text bricht um. Scheitert der Start aus dem Hilfe-Fenster, steht ein einfacher Satz in der Zeile (`Support_Remote_Failed`, Live-Region; ins Log nur der Fehlertyp), nicht in der Meldungsleiste hinter dem modalen Dialog. Nur angemeldeter Nutzer; nichts geht an den Dienst. | Ausgeblendete Kachel = keine Zeile. Auf einem Terminalserver ohne `On` oder ohne installiertes Werkzeug: beides nicht, eine Logzeile, keine Meldung. |
| Design-Tokens | Farben in `Sources\Branding.ps1` (hell, dunkel Anthrazit, dunkel Nachtblau), Akzente Pink und Blau in `Sources\SelfX_Styles.xaml`, Radien und der Fokusrahmen als feste Ressourcen am Anfang von `$Global:SelfX_StylesXaml`, die Schriftstufen von Windows 11 (12, 14, 20, 28) und die Mindestgrößen (40, 44, 48) als Zahlen im Theme-Wörterbuch (`Set-SelfXTypeResources`). Verteilung 60-30-10: ruhige Flächen, Struktur, Akzent. Der Paket-Assistent liest dieselben Stile und Farben. | – |
| Kontrast | WCAG 2.x (`Get-SelfXContrastRatio`, sRGB linearisiert). Text und Symbole erreichen 4,5:1, Ränder von Bedienelementen und der Fokusrahmen 3:1. Text und Symbole in der Akzent- oder einer Firmenfarbe (`AccentText`, `InfoIcon`) werden Richtung Weiß (dunkel) bzw. Schwarz (hell) gemischt, bis sie das erreichen; die Ränder der Akzent- und Start-Buttons (`PrimaryBorder`, `RunButtonBorder`) bis 3:1. Die Flächen behalten die eingestellte Farbe: Bedeutung und Rangfolge der `Brand_*`-Einstellungen ändern sich nicht. Text auf einer farbigen Fläche ist weiß, wenn Weiß 4,5:1 erreicht, sonst schwarz. `Test-ThemeContrast.ps1` prüft jedes Paar, auch für 100 zufällige Firmenfarben. | – |
| Kontrastmodus | Alle Farben kommen aus den Systemfarben von Windows (`New-SelfXHighContrastColors`): Jede Fläche hat die Fensterfarbe und einen Rand in der Textfarbe, Zustände unterscheiden sich durch Symbol und Text. Kein Akzent, keine Firmenfarbe (auch nicht als Titelfarbe), kein Mica. Die Titelleiste nimmt die Titelfarben des Kontrastdesigns (Windows zeichnet sie in seiner Titelfarbe, nicht in der Fensterfarbe): Titeltext und Schlüssel in der Textfarbe der Titelleiste, aktiv und inaktiv (`Get-SelfXHighContrastCaption`, neu gezeichnet beim Aktivieren und Deaktivieren des Fensters, B68). Alle 2 Sekunden neu geprüft. | – |
| Tastatur | Jede Funktion ist mit Tab erreichbar; ein zweifarbiger Fokusrahmen (unabhängig vom Branding) an jedem Bedienelement, außerhalb des Elements gezeichnet. Strg+F springt in die Suche, Esc bricht eine offene Bestätigung ab, sonst leert es die Suche oder schließt die Meldungsleiste, F1 öffnet *Hilfe und Support*. Dialoge halten Tab im Dialog, die Bestätigung hat keinen Standard-Button (Enter auf dem fokussierten Button wirkt weiter, Esc bricht ab), danach geht der Fokus zurück an das auslösende Element. | – |
| Screenreader | Jeder Button mit Symbol oder Vorlage hat einen Namen aus der Sprachdatei (`AutomationProperties.Name`; WPF findet in einer Vorlage keinen Namen). Ein Button in einer Vorlage nimmt seinen Namen vom Zeilen- oder Kartenobjekt (`RunName`, `InfoShowName`, `InfoHideName`, `FixName`, `CheckName`: Name der Lösung oder Karte mit den Schlüsseln `Action_*_Named` und `Card_*_Named`), und ein `ItemContainerStyle` gibt den Listeneinträgen (Lösungen, Gerätestatus, Systeminformationen, Verbindungskette) Name und Hilfetext, weil WPF sonst den Text des Datenobjekts liest. Das Statussymbol wird mit leerem Tooltip eingeblendet und bekommt seinen Text danach (`Show-TrayIcon`); ein neuer Text wird nur gesetzt. Gemessen auf Windows 11 26H2 (Build 26300) ist der Name eines Statussymbols der Tooltip, mit dem es eingeblendet wurde, gefolgt vom aktuellen; ein Ausblenden bei jedem Text würde die Tastatur auf das nächste Symbol setzen. Nach einem Neustart von explorer.exe wird das Symbol neu angelegt: am Fenster von `SelfX.exe` zuerst mit leerem Tooltip (`SelfXTrayIcon`), als Ersatzsymbol von PowerShell durch Windows Forms mit seinem aktuellen Text. Meldungsleiste, Ergebnis des Gerätestatus, Status-Kopf der Startseite, Stand der Systeminformationen und „Läuft…“ einer Aktion sind Live-Regionen. Seitentitel sind Überschriften der Ebene 1, Kartentitel der Ebene 2, Dialoge sind als Dialog gekennzeichnet. Jeder Status zeigt Farbe, Symbol und Text. Die Lösungsliste wird nach jeder Änderung und Suche über `Update-SelfXActionRows` neu gefüllt (ein leerer Durchgang, nie `Items.Refresh`): WPF behält die Peers der Zeilen und gäbe demselben Zeilenobjekt den alten Peer zurück, dann sähe UI Automation in den Zeilen keine Knöpfe, keine Bestätigung, keine Phasen und kein Ergebnis. Der leere Durchgang verwirft die behaltenen Peers; einen Peer, den ein Client noch hält (eine Sprachausgabe auf *Starten*), gibt WPF mit zurückgesetztem Zustand zurück, und er zeigt die neue Zeile. Textfelder in Dialogen tragen den Namen ihrer Beschriftung (`AutomationProperties.LabeledBy`); die Beschreibungsfelder von Ticket und Copilot Chat haben die Einleitung ihres Dialogs als Hilfetext. Ticket und Copilot Chat öffnen mit der Tastatur im ersten Textfeld, und Copilot Chat setzt die Tastatur auf das erste Element jedes Schritts, den es zeigt (nie einen Knopf). Die Gerätestatus-Karten entstehen jedes Mal als neue Objekte und bekommen so ebenfalls neue Peers. | – |
| Textgröße | WPF folgt der Textgröße von Windows nicht. SelfX liest `TextScaleFactor` (`HKCU\Software\Microsoft\Accessibility`, 100 bis 225, jeder andere Wert 100) beim Start und alle 2 Sekunden und multipliziert Schriftstufen und Mindestgrößen. Die Symbole der Navigation, der Suche, der Info-Schaltflächen, des Statuskopfs, der Hinweisleiste und der Schaltfläche *Hilfe und Support* wachsen mit dem Text (`IconNav`, `IconNavBox`, `IconSmall`, `IconSearch`, `IconClear`, `IconDot`, `IconStatusHead`, `IconBar` der Schriftleiter); die übrigen Symbole behalten ihre Größe. Texte haben keine feste Höhe. Die Navigation ist mindestens 220 Pixel breit (280 ab einer Textgröße von 200 %) und breiter, wenn das längste Wort eines ihrer Texte es braucht, damit kein Wort mitten im Wort umbricht; würde sie mehr als 40 % des Fensters belegen, zeigt sie nur die Symbole, wie unter 900 Pixeln. Diese schmale Navigation ist so breit, wie die Symbole ihrer sichtbaren Schaltflächen es brauchen (62 Pixel bei 100 %, 82 bei 200 %). Japanischer und chinesischer Text ohne Leerzeichen zählt je Zeichen (WPF umbricht ihn zwischen Zeichen); Thai zählt als ganzes Wort, weil WPF es an jedem Zeichen umbricht, daher kann die Navigation dort bei großer Textgröße nur die Symbole zeigen. Erscheint der Zähler des Gerätestatus oder ändert er seine Stellenzahl, ordnet das Fenster die Navigation neu an. | Fehlender oder ungültiger Wert: 100 %. |
| Bewegung | Drehende Symbole nur, wenn Windows Animationseffekte an hat und kein Kontrastdesign aktiv ist (`SystemParameters.ClientAreaAnimation`, `HighContrast`, wird bei offenem Fenster nachgezogen); sonst eine ruhende Uhr neben „Läuft…“. | – |

Die Fenstermethoden von `SelfXNative.dll` wirken nur auf ein Fenster des aufrufenden Prozesses (`GetWindowThreadProcessId`) und werfen nie.
`AllowForeground` gibt das Recht des Statussymbols, das Vordergrundfenster zu setzen (Windows gibt es ihm für einen Klick des Nutzers),
an genau einen anderen Prozess derselben Sitzung weiter (`AllowSetForegroundWindow`, `ProcessIdToSessionId`): das offene SelfX-Fenster
oder den gerade gestarteten Prozess. `ASFW_ANY` wird nie übergeben; Windows nimmt das Recht mit der nächsten Eingabe des Nutzers
zurück. Das Fenster schreibt seine Prozess-ID und seine Startzeit nach `HKCU\Software\SelfX` (`WindowProcessId`, `WindowProcessStart`)
und löscht beide beim Schließen. Das Statussymbol nutzt sie nur für einen laufenden `pwsh` seiner Sitzung, der nicht das Symbol selbst
ist und genau zu dieser Zeit gestartet wurde; ein Wert, der nach einem Update oder Absturz stehen bleibt, zeigt so nie auf einen
anderen Prozess. Ein offenes Fenster bekommt die Anfrage direkt (Wert `ShowPage`, dann das Ereignis `Local\SelfX.Gui.Show`, derselbe
Weg wie bei einem zweiten Start) und antwortet innerhalb einer halben Sekunde; PowerShell startet nur, wenn kein Fenster offen ist.

### Identität des Statussymbols

Windows benennt ein Symbol im Infobereich unter *Einstellungen > Personalisierung > Taskleiste > Andere Taskleistensymbole* nach
dem Programm, dem das Fenster des Symbols gehört, und führt eine Einstellung („Symbol anzeigen“) je Programm und Symbol-ID.
Gemessen auf Windows 11 26H2 (Build 26300): Mit dem Symbol an einem Fenster von `pwsh.exe` heißt der Eintrag „PowerShell 7“ und
gilt für jedes PowerShell-Skript mit Symbol; eine AppUserModelID des Prozesses ändert weder Namen noch Eintrag; eine GUID
(`NOTIFYICONDATA.guidItem`) gibt einen eigenen Eintrag, der Name bleibt; dasselbe Symbol am Fenster eines Programms mit der
Dateibeschreibung „SelfX Service“ ergibt „SelfX Service“, auch wenn PowerShell es anlegt. Die Nachrichten des Symbols gehen nur an
das Fenster, mit dem es angelegt wurde.

Darum läuft `SelfX.exe /tray` (Dateibeschreibung „SelfX Service“) weiter, solange das Statussymbol läuft. Es legt ein verstecktes
Fenster an, startet PowerShell mit dessen Handle in `SELFX_TRAY_HOST` (ein Wert des Aufrufers wird entfernt, nie weitergegeben)
und endet mit PowerShell. `SelfX_Tray.ps1` liest die Zahl (`Get-TrayHostHandle`: nur eine positive ganze Zahl), entfernt sie aus
seiner Umgebung und legt `SelfX.SelfXTrayIcon` aus `SelfXNative.dll` an. Die Klasse nimmt das Fenster nur an, wenn es zu einem
anderen Prozess derselben Sitzung gehört, dessen Programmdatei `SelfX.exe` neben dem Skript ist (`QueryFullProcessImageName` mit
`PROCESS_QUERY_LIMITED_INFORMATION`), und nur, wenn der Wirt das versteckte Fenster der Klasse innerhalb von 2 Sekunden annimmt
(`WM_APP + 0x101`). Der Wirt nimmt nur ein Fenster des PowerShell-Prozesses an, den er gestartet hat (Prozess-ID verglichen, bei der Anmeldung und
vor jedem Rückruf erneut; ein Fenster eines anderen Prozesses wird verworfen), und
reicht nur die Rückrufnachricht des Symbols (`WM_APP + 0x102`) daran weiter, nachdem er genau diesem Prozess erlaubt hat, das
Vordergrundfenster zu setzen (`AllowSetForegroundWindow`; Windows gibt dieses Recht für einen Klick dem Besitzer des Symbols, das
Statussymbol braucht es für sein Menü und gibt es an das SelfX-Fenster weiter). Das Symbol nutzt die feste GUID
`7b7b30be-56b0-40e1-a37d-449e68944dc9` und `NOTIFYICON_VERSION_4` (Menü auch per Tastatur, `WM_CONTEXTMENU`). Enter und Leertaste auf dem Symbol und ein einfacher Klick
senden `WM_LBUTTONDOWN`, `WM_LBUTTONUP` und `NIN_SELECT` (`0x400`); ein Doppelklick sendet `NIN_SELECT`, `WM_LBUTTONDBLCLK` und noch
einmal `NIN_SELECT` (gemessen auf Windows 11 26H2, Build 26300; `NIN_KEYSELECT` kam nie). Jedes davon öffnet den Gerätestatus, einmal
innerhalb der Doppelklickzeit des Nutzers bzw. mindestens 1 Sekunde (Ereignis `Select`). Jede Änderung am Symbol (neues Bild, Benachrichtigung) sendet den Tooltip mit: ohne ihn lässt Windows den Namen des Symbols für Screenreader leer (gemessen). Die Handler des Symbols loggen den Typ eines
Fehlers; Windows behält die
Wahl des Nutzers, solange Pfad und GUID gleich bleiben (`NOTIFYICONDATA`, Microsoft Learn), sie bleibt also nach einem Update. Ein neuer Pfad braucht eine neue GUID; die GUID oben gehört zu `%ProgramFiles%\SelfXService`.
`Tray_Pin_Icon` findet den Eintrag über seine GUID; ohne GUID über die Programmdatei, auch wenn Windows sie mit der GUID eines bekannten Ordners davor speichert (`{6D809377-…}\…` = `FOLDERID_ProgramFilesX64`; `ConvertTo-TrayEntryPath` kennt Program Files, Program Files (x86), Windows und System32, KNOWNFOLDERID in Microsoft Learn). Ohne passenden Eintrag nach 20 Sekunden schreibt es eine Infozeile. Hat es einen neuen Eintrag gerade auf „anzeigen“ gesetzt, verschiebt Windows das Symbol neben die Uhr und benennt den neuen Knopf nach dem Tooltip dieses Augenblicks, gefolgt vom aktuellen (gemessen auf Build 26300, erster Start nach dem Update); das Statussymbol legt das Symbol dann einmal neu an, zuerst mit leerem Tooltip. Dasselbe geschieht, wenn der Nutzer das Symbol in den Windows-Einstellungen zwischen Überlauf und Platz neben der Uhr verschiebt (gemessen auf Build 26300, in beide Richtungen): Alle 10 Sekunden liest das Symbol `IsPromoted` seines eigenen Eintrags (über die GUID, ohne GUID über die Programmdatei; es schreibt den Wert nie) und legt sich einmal neu an, wenn sich der Wert geändert hat (`Update-TrayPromotedWatch`, Logzeile „Status icon moved by the user“). Endet `SelfX.exe`, während das Symbol läuft, ist das Symbol von PowerShell ein neuer Eintrag: `Tray_Pin_Icon` bekommt 20 Sekunden ab dem Rückfall (`Tray_Pin_Start`), mit demselben Neuanlegen und derselben Logzeile wie beim Start. Neustarts des Symbols (Update, neue Sprache) und der Schalter in SelfX >
Einstellungen gehen über `SelfX.exe /tray`; `Install.ps1` und `Uninstall.ps1` beenden `SelfX.exe` aus dem Installationsordner
zusammen mit Fenstern und Symbolen.

**Vordergrund beim Öffnen (B57).** Ist kein Fenster offen, startet das Symbol `Self_X.ps1` versteckt (`CreateNoWindow`) und gibt sein Recht, das Vordergrundfenster zu setzen, an genau diesen Prozess weiter. Gemessen auf Build 26300: 1 bis 10 ms nach dem Start lehnt Windows das mit Fehler 87 ab (der Prozess ist noch nicht bereit), 100 ms später nimmt es an. `Invoke-SelfXForegroundGrant` fragt deshalb nur für denselben Prozess erneut, solange die Antwort 87 ist, höchstens 10-mal im Abstand von 100 ms (etwa eine Sekunde, in der das Symbol nicht reagiert); jeder andere Fehler beendet die Schleife sofort. Das Recht gilt bis zur nächsten Eingabe des Nutzers (`AllowSetForegroundWindow`, Microsoft Learn). Die Logzeile sagt nur dann True, wenn Windows es angenommen hat, sonst False mit dem Fehlercode (0: von `SelfXNative.dll` abgelehnt, zum Beispiel andere Sitzung). WPF zeigt das versteckt gestartete Fenster, ohne es zu aktivieren, auch wenn es nach vorn darf (kein Tastaturfokus, kein Taskleistenknopf); das Fenster aktiviert sich deshalb beim ersten Anzeigen einmal selbst, wenn es nicht aktiv ist. Ohne das Recht lässt Windows nur seinen Taskleistenknopf blinken. `ASFW_ANY` wird nie genutzt, es gibt keine neue Nachricht und keine Pipe.

**Hinweis nach einem Update (B55).** `Install.ps1` beendet ein offenes Fenster und startet nur das Symbol wieder, das Fenster
kommt also nicht zurück. Auf Tick 25 nach dem Start (nach dem letzten möglichen erneuten Setzen des Symbols auf Tick 22)
vergleicht das Symbol `ToolVersion` aus `SelfX.Code.json` (`Get-TrayToolVersion`: Klartext mit höchstens 30 Zeichen
`0-9 A-Z a-z . -`; eine Datei über 1 MB oder ungültiges JSON ergibt nichts) mit `HKCU\Software\SelfX\LastSeenVersion`
(`Get-TrayUpdateNotice`, eine reine Funktion). Andere Version: eine Benachrichtigung mit dem Text `Tray_Updated_Text`, sonst
nichts; das Fenster wird nie geöffnet, es wird kein Prozess gestartet. Nichts gespeichert: kein Hinweis, die Version wird
gespeichert (Nutzer, der SelfX nie benutzt hat). `Uninstall.ps1` lässt `HKCU` stehen, nach einer Deinstallation und einer
Neuinstallation einer anderen Version kommt der Hinweis also. Version nicht lesbar: nichts ändert sich. Benachrichtigungen aus
(`Tray_Notifications` oder der Nutzer): kein Hinweis, die Version wird gespeichert. Bei ausgeblendetem Symbol
(`HKCU\Software\SelfX\TrayIcon` = `0`) beendet sich das Symbol sofort: kein Hinweis, die Version wird nicht gespeichert, und
der Hinweis kommt verspätet, wenn der Nutzer das Symbol wieder einblendet. Die Version wird vor der Benachrichtigung gespeichert, ein Neustart
des Symbols kann den Hinweis also nicht zweimal zeigen. Den Wert schreibt und liest der Nutzer selbst; er entscheidet nur über
diese eine Benachrichtigung. Ein späterer Umbau des Updates (zum Beispiel das atomare Update) muss drei Dinge erhalten: das
Symbol wird nach dem Update in jeder Sitzung neu gestartet, `ToolVersion` steht in `App\SelfX.Code.json`, und `Install.ps1`
fasst `HKCU\Software\SelfX\LastSeenVersion` nicht an. Tests: `Test-TrayUpdateNotice.ps1`.

Alles läuft als angemeldeter Nutzer; es gibt keine neue Rechtegrenze. Ein anderer Prozess desselben Nutzers kann den versteckten
Fenstern Nachrichten schicken wie jedem Fenster dieses Nutzers; er gewinnt damit nichts, was er nicht selbst könnte.

| Fall | Verhalten |
|---|---|
| Direkt über PowerShell gestartet (kein `SELFX_TRAY_HOST`), ungültige Zahl, `SelfXNative.dll` nicht geladen, Fenster abgelehnt | Bisheriges Symbol von Windows Forms an einem Fenster von PowerShell („PowerShell 7“ in den Einstellungen), eine Logzeile |
| Windows lehnt die GUID ab (sie ist für `SelfX.exe` in einem anderen Ordner registriert) | Symbol-ID 1 am Fenster von `SelfX.exe`: weiter „SelfX Service“, die Einstellung hängt am Pfad |
| `SelfX.exe` endet, während das Symbol läuft | Innerhalb von 10 Sekunden erscheint das Symbol wieder als Symbol von PowerShell, Warnung im Log |
| `CreateWindowEx` scheitert in `SelfX.exe` | PowerShell startet wie bisher, `SelfX.exe` beendet sich |

## Dateien mit offener Klasse

Die Zuordnung oben wurde gegen die Dateien des Repositorys und gegen `Get-SelfXFileClass`
geprüft. Diese Punkte lassen sich ohne eine weitere Regel nicht klären:

1. **Dateien außerhalb des installierten Satzes:** `Install.ps1` prüft die Listen, kann also nicht
   in einer Liste stehen, die es prüft. `Detection.ps1` ist eine Vorlage: Der Bau ersetzt den
   Platzhalter `__SELFX_CODE_HASH__` und `__SELFX_CONFIG_HASH__`, sodass jedes Paket eine eigene Kopie hat. `README*.md`,
   `Service\*.cs`, `Bin\SelfXSessionStarter.dll` und `Bin\SelfX.Binaries.json` werden
   ausgeliefert, aber nicht installiert und stehen heute nicht in den Listen.
2. **Firmendateien in Projektordnern:** geklärt. Die Namensliste des Projekts unterscheidet eine
   Projektdatei von einer Firmendatei im selben Ordner (siehe oben).
3. **Bibliotheken aus `Bin`:** geklärt. Jeder Bibliotheksordner enthält nur seine eigene DLL, also steht jeder Name in
   der Liste des Projekts; auch die Lizenztexte haben feste Namen (siehe oben).

## Ordneraufbau

**Heute.** Die zwei Listen trennen die Dateien logisch, die Ordner `App` und
`Config` trennen sie physisch. Das Repository behält den Ordner `Sources`;
`tools\New-SelfXIntuneWin.ps1` sortiert dessen Dateien nach ihrer Dateiklasse in `App` und
`Config` (`ConvertTo-SelfXPackageLayout` in `tools\SelfXPackage.Common.ps1`). Eine Datei ohne
Klasse bricht den Bau ab.

```
Paket                                     Gerät (%ProgramFiles%\SelfXService)
+- Install.ps1  Uninstall.ps1             +- App\     (nur Code)
+- Detection.ps1                          |   +- SelfXService.exe  SelfX.exe  Uninstall.ps1
+- Bin\       (Programme, Bau-Nachweis)   |   +- *.ps1  Scripts_to_run\  HealthChecks\  Languages\
+- Service\*.cs (Quellen der Programme)   |   +- Licenses\  Audio\  Disturb\  Native\  Search\  Repair.ico  logo.png  icon_systray.ico
+- App\       (Code aus Sources)          |   +- SelfX.Code.json
|   +- SelfX.Code.json                    +- Config\  (nur Konfiguration)
+- Config\    (Konfiguration aus Sources)     +- *.xml  Branding\  eigene Scripts_to_run\, HealthChecks\, Languages\, Texts\
    +- SelfX.Config.json                      +- SelfX.Config.json
                                          (Rechte unverändert: Benutzer nur Lesen und Ausführen, S-1-5-32-545)
```

- Die Namen in beiden Listen sind relativ zu ihrem eigenen Ordner (`App` bzw. `Config`) und damit
  dieselben wie bisher. `Install.ps1` legt die Programme und Bibliotheken aus `Bin` und
  `Uninstall.ps1` nach `App`.
- **Ein Pfad-Auflöser.** PowerShell: `Sources\SelfXPaths.ps1` (`Get-SelfXConfigPath`,
  `Get-SelfXImagePath`, `Resolve-SelfXScriptPath`); Dienst: `GetConfigRoot`, `GetConfigFilePath`
  und `ResolveScriptPath` in `Service\SelfXService\SelfXService.FileCheck.cs`. Der Konfigurationsordner ist `Config` neben dem
  Code-Ordner, wenn der Code-Ordner `App` heißt; sonst (Ordner `Sources` des Repositorys) ist es der
  Code-Ordner selbst. Keine Umgebungsvariable, kein Registry-Wert und keine Anfrage entscheidet mit.
- Der Dienst lädt Katalog, `Health_Config.xml` und `Tool_Config.xml` nur aus `Config` und die
  Skripte des Projekts nur aus `App`. Ein Skript unter `Config` (eigener Code der Firma) startet nur,
  wenn der Katalog oder `Health_Config.xml` es nennt **und** `SelfX.Config.json` es mit dem SHA256
  auflistet, den die Datei jetzt hat, auch bei `Service_FileCheck` = `Audit`. Ein Skript des
  Projekts mit gleichem Namen hat immer Vorrang. `HealthStatus.ps1` wendet dieselbe Regel auf
  eigene Prüfskripte an.
- Die Dateiprüfung vergleicht `App` mit `SelfX.Code.json` und `Config` mit `SelfX.Config.json`; eine
  Datei zählt nur im Ordner ihrer Liste. In `%ProgramFiles%\SelfXService` selbst darf nichts außer
  `App`, `Config` und `System` liegen (ein leerer Ordner, den ein laufendes Programm noch nutzt, ist erlaubt).
- **Private Kopie für SYSTEM.** Wer eine Datei lesen darf, kann sie so öffnen, dass niemand sonst sie lesen kann, oder einen Teil
  von ihr sperren; ein normaler Benutzer könnte so jede SYSTEM-Aktion aller Benutzer stoppen. Deshalb schreibt `Install.ps1` eine
  zweite Kopie von `App` und `Config` nach `%ProgramFiles%\SelfXService\System\App` und `System\Config`, die nur SYSTEM und
  Administratoren öffnen können (Regeln per SID, nicht geerbt, Besitzer SYSTEM oder Administratoren). Jeder Ordner und jede Datei
  dort wird im selben Aufruf mit diesen Rechten angelegt. Benutzer lesen `App` und `Config` (Fenster, Statussymbol, Katalog,
  Sprachdateien); der Dienst liest, prüft, sperrt und startet nur `System\App` und `System\Config` (`GetSystemCodeRoot`), mit
  denselben Listen. Vor jedem Start prüft er neben den Rechten der Installation, dass keine andere Identität in `System` eine
  Zulassungsregel hat (auch keine nur für untergeordnete Einträge), dass dort nichts ein Link ist und dass der Besitzer vertraut
  ist (`IsSystemCopyPrivate`, sonst Ereignis 4005 und kein Start, auch bei `Service_FileCheck` = `Audit`). Von `App` und `Config`
  liest er nur die Rechte, die eine Sperre nicht blockieren kann. Eine Sperre eines Benutzers kann weiterhin PowerShell 7 selbst,
  das Fenster und die Kopien eines Updates oder von `-ConfigOnly` blockieren, solange sie laufen; diese enden mit Exitcode 1618 und
  Intune versucht es erneut.
- Bilder in `Tool_Config.xml`: `Branding\...` liegt in `Config`, ein anderer relativer Wert ist ein
  Standardbild in `App`, ein vollständiger Pfad wird unverändert verwendet.
- **Umstellung.** Eine Installation in einem älteren Aufbau (alles direkt in
  `%ProgramFiles%\SelfXService`) räumt das Update vollständig aus, bevor das neue `App` und `Config` hineinwandern;
  einen Mischzustand gibt es nicht. `Uninstall.ps1` entfernt beide Aufbauten.
- **Update mit Rückweg.** `Install.ps1` baut und prüft das neue `App` und `Config` in `%ProgramFiles%\SelfXService.UpdateStage`,
  während die alte Version läuft, stoppt dann den Dienst und tauscht den Inhalt des Installationsordners durch Umbenennen (der
  alte Inhalt kommt nach `SelfXService.UpdateOld`, mit `SelfX.Update.json`: Aufbau, Vertrauensanker und Version in Apps & Features von
  vorher, vor dem ersten Verschieben auf die Platte gebracht). Der Dienst bleibt angemeldet, wenn sein Pfad gleich ist und er
  als LocalSystem in einem eigenen Prozess läuft. Ein Fehler stellt alten Inhalt, Anker und Dienst in zwei Phasen wieder her
  (aus `SelfX.Update.json` wird `SelfX.Undo.json`, sobald jeder neue Eintrag draußen ist; ein späterer Lauf hält die alten
  Dateien so nie für neue). Das Update ist vollständig, sobald der leere geschützte Ordner `SelfXService.UpdateDone` existiert. Die
  Arbeitsordner liegen neben dem Installationsordner (der Dienst lehnt darin alles außer `App`, `Config` und `System` ab), haben feste
  Namen und geben Benutzern ab dem Anlegen kein Recht (ihre Leserechte auf `App` und `Config` bekommen sie nach dem Austausch und nach der
  Prüfung der Dateien); ein Arbeitsordner, der ein Link ist, nicht SYSTEM oder Administratoren gehört oder
  für andere beschreibbar ist, wird nie benutzt. Darin läuft nichts: Der Dienst startet nur aus `%ProgramFiles%\SelfXService\System\App` und
  `System\Config`. Einzelheiten: [Installation](Installation.md#update-mit-rückweg).
