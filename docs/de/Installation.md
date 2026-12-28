# Installation

[English](../Installation.md) | **Deutsch**

Diese Anleitung zeigt Schritt für Schritt, wie du **SelfX Service** vorbereitest, mit
Microsoft Intune verteilen und prüfen. Sie ist für Administratoren geschrieben. Sie
brauchen keine Programmierkenntnisse.

![Seite Fehlerbehebung von SelfX Service](../images/selfx-home-light-pink-de.png)

## Inhalt

1. [Das Wichtigste in Kürze](#das-wichtigste-in-kürze)
2. [Voraussetzungen](#voraussetzungen)
3. [Schritt 1: Release holen](#schritt-1-release-holen)
4. [Schritt 2: Paket erstellen](#schritt-2-paket-erstellen)
5. [Schritt 3: In Intune einrichten](#schritt-3-in-intune-einrichten)
6. [Schritt 4: Testen](#schritt-4-testen)
7. [Update auf eine neue Version](#update-auf-eine-neue-version)
8. [Deinstallation](#deinstallation)
9. [Optionale Bausteine](#optionale-bausteine)
10. [Hintergrund: Was die Installation macht](#hintergrund-was-die-installation-macht)
11. [Fehlerbehebung](#fehlerbehebung)
12. [Checkliste für die Bereitstellung](#checkliste-für-die-bereitstellung)

## Das Wichtigste in Kürze

- SelfX Service wird **einmal pro Gerät** installiert und läuft on-premises.
- Du brauchst **kein .NET SDK** und keine NuGet-Pakete. Das Nutzlast-Archiv eines Releases enthält die fertigen Programme.
  Auf den Geräten wird nichts kompiliert.
- Auf den Geräten müssen **Windows 11 25H2** (Build 26200 oder neuer), die **.NET 10 Runtime (x64), 10.0.16 oder ein neuerer
  10.0-Patch**, und **PowerShell 7.6 als MSI** vorhanden sein, beide maschinenweit (so installierst du sie: [Voraussetzungen](#voraussetzungen)). Terminalserver mit **Windows Server 2022 oder 2025**
  werden ebenfalls unterstützt; sie werden ohne Intune installiert (siehe
  [Windows Server](#windows-server-terminalserver)).
- Verteilt wird immer das **ganze Paket**, nie einzelne Dateien.
- Die Versionsnummer in `SelfX Service\Version.txt` und der Wert `$ExpectedVersion` in
  `Detection.ps1` müssen **gleich** sein. Sonst erkennt Intune das Update nicht. Die Version
  ist eine Eigenschaft des Codes: Der Bau schreibt sie in `SelfX.Code.json`; die
  Einstellungsdatei `Tool_Config.xml` enthält sie nicht.
- Fehlt PowerShell 7, wird SelfX trotzdem installiert. Fehlt die .NET Runtime, wird nichts geändert und Intune versucht es erneut
  (Exitcode 1618). Beides stört Autopilot nicht, solange keine der drei Apps die Statusseite blockiert.
- Ein Sicherheitsupdate von .NET braucht kein neues SelfX-Paket: Es kommt über Microsoft Update oder WSUS, und der Dienst startet sich dafür
  selbst neu.

## Voraussetzungen

**Auf den Geräten:**

| Voraussetzung | Einzelheiten |
|---|---|
| Windows 11 25H2 (Build 26200) oder neuer, 64 Bit, oder Windows Server 2022 oder 2025 mit Desktopdarstellung (Build 20348 oder neuer) | Auf älteren Versionen, auf Server Core, auf einem Domänencontroller und auf Windows Enterprise multi-session bricht der Installer ab, bevor er etwas ändert. Auf Windows Server arbeitet SelfX wie auf einem Terminalserver. |
| PowerShell 7.6 (LTS) als **MSI**, maschinenweit | Pfad `%ProgramFiles%\PowerShell\7\pwsh.exe`. So installierst du es: siehe Kasten unten. Die Store-Variante (MSIX) geht nicht. |
| Windows PowerShell 5.1 | Ist in Windows enthalten. Intune startet `Install.ps1` und `Uninstall.ps1` damit; beide laufen in PowerShell 7 weiter, sobald es da ist, und bleiben nur ohne PowerShell 7 in 5.1 ([Welche PowerShell die Installation ausführt](#welche-powershell-die-installation-ausführt)). `Detection.ps1` läuft darin. |
| .NET 10 **Runtime** (x64), 10.0.16 oder ein neuerer 10.0-Patch, maschinenweit | Ordner `%ProgramFiles%\dotnet`. Dienst und Starter nutzen sie; SelfX bringt sie nicht mit, lädt sie nicht herunter und installiert sie nicht. Nötig ist nur die „.NET Runtime“, nicht die Desktop Runtime, ASP.NET Core oder das SDK. .NET 8, 9 oder 11, eine Vorschau und die x86-Version zählen nicht. So installierst du sie: [3.3](#33-net-10-runtime-als-eigene-win32-app). |

> [!IMPORTANT]
> **Installiere PowerShell 7 genau so. Mit jeder anderen Art der Installation funktioniert SelfX nicht.**
>
> 1. **Paket:** die MSI-Datei `PowerShell-7.6.x-win-x64.msi` (LTS, mindestens 7.6.0) von Microsoft. Nicht
>    aus dem Microsoft Store, kein MSIX-Paket. `winget install Microsoft.PowerShell` installiert seit 7.6.0
>    das MSIX; mit WinGet gibt es das MSI nur mit `--installer-type wix`.
> 2. **Maschinenweit im Standardordner** `%ProgramFiles%\PowerShell\7`. Setze kein `INSTALLFOLDER` und
>    ändere die Rechte des Ordners nicht: Nur SYSTEM, Administratoren und TrustedInstaller dürfen ihn ändern,
>    sonst bricht die Installation von SelfX ab.
> 3. **Befehl** (Intune-Win32-App oder von Hand als Administrator):
>
>    ```text
>    msiexec.exe /package PowerShell-7.6.x-win-x64.msi /quiet DISABLE_TELEMETRY=1 USE_MU=1 ENABLE_MU=0
>    ```
>
> 4. **Vor SelfX:** in Intune als Abhängigkeit der SelfX-App mit *Automatisch installieren* = Ja
>    ([3.2](#32-powershell-7-als-eigene-win32-app)). Ohne PowerShell 7 wird SelfX zwar installiert, startet
>    aber keine Aktion, bis PowerShell 7 da ist.
> 5. **Aktuell halten:** Mit `USE_MU=1` aktualisiert Microsoft Update oder WSUS PowerShell 7. `ENABLE_MU=0` überlässt
>    den Schalter für Microsoft Update selbst deiner Richtlinie ([3.3](#33-net-10-runtime-als-eigene-win32-app), *Updates*).
>    Diese Updates können bis zu zwei Wochen nach der Veröffentlichung und als optionale Updates kommen. Ist
>    ein Fix eilig, verteile die neue 7.6-Version als neue Version der Win32-App.
>
> Gut zu wissen: Microsoft veröffentlicht **ab PowerShell 7.7 kein MSI mehr**; 7.6 LTS wird bis
> 14. November 2028 unterstützt. Das PowerShell 7, das Microsoft mit der nächsten Windows-Version mitliefern
> will, ist ein MSIX-Paket und zählt für SelfX nicht (Stand Dezember 2026).

**Auf dem Admin-Rechner (nicht auf den Geräten):**

| Voraussetzung | Einzelheiten |
|---|---|
| Windows-Rechner | Ein normaler Administrator-Arbeitsplatz reicht. |
| `SelfX-Service-<Version>-payload.zip` aus dem Release | Das Nutzlast-Archiv mit den fertigen Programmen (siehe „Schritt 1“). |
| `IntuneWinAppUtil.exe` | Das Win32 Content Prep Tool von Microsoft. |

## Schritt 1: Release holen

1. Lade `SelfX-Service-<Version>-payload.zip` und `SHA256SUMS.txt` von der Release-Seite auf GitHub.
2. Prüfe den Hash des Archivs und vergleiche ihn mit dem Eintrag in `SHA256SUMS.txt`:

   ```powershell
   Get-FileHash .\SelfX-Service-<Version>-payload.zip -Algorithm SHA256
   ```

3. Entpacke das Archiv in einen eigenen Ordner.
4. Lege `IntuneWinAppUtil.exe` (Win32 Content Prep Tool von Microsoft) in einen Ordner, zum Beispiel `C:\Tools\IntuneWinAppUtil.exe`, und merke dir den Pfad. Die Datei lädst du auf einem Rechner **mit** Internet aus dem offiziellen Repository <https://github.com/microsoft/Microsoft-Win32-Content-Prep-Tool> und übertrage sie auf den Admin-Rechner. Das Paketskript prüft die Microsoft-Signatur.

## Schritt 2: Paket erstellen

> **Einfacher mit dem Assistenten:** `tools\Start-SelfXPackageWizard.cmd` (Fenster) oder `tools\New-SelfXPackage.ps1` (Konsole) stellt Fragen mit Empfehlungen, baut das Paket danach
> in einem Lauf (Einstellungen, Logo, optional Signatur, Verpacken, Erkennungsskript, AppLocker- und App-Control-Dateien) und erklärt die
> Schritte in Intune. Er arbeitet mit dem entpackten **Nutzlast-Archiv** eines Release, das .NET SDK ist also nicht nötig. Siehe
> [Paketassistent](Assistent.md). Die folgenden Schritte zeigen den manuellen Weg.

Öffne PowerShell im Ordner mit dem entpackten Archiv.

1. **Einstellungen anpassen.** Branding, Support-Kontakte und Funktionen: siehe [Konfiguration](Configuration.md).
2. **AppLocker anpassen** (nur wenn du AppLocker nutzt). Das Skript schreibt
   `build\SelfX.AppLocker.xml`. Übernimm diese Regeln und lösche die Regeln der
   vorherigen Version, bevor das Paket die Geräte erreicht. Für ein **signiertes** Paket nimm
   stattdessen Herausgeberregeln, die du einmal einrichtest
   ([Einmal einrichten statt je Version](#einmal-einrichten-statt-je-version)).
3. **Intune-Paket erstellen.** Setze bei `-ToolPath` den Pfad aus Schritt 1:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\New-SelfXIntuneWin.ps1 -ToolPath C:\Tools\IntuneWinAppUtil.exe
   ```

Ergebnis im Ordner `build`:

| Datei | Wofür |
|---|---|
| `SelfX-Service-<Version>.intunewin` | Das Paket für Intune. |
| `SelfX-Service-<Version>.Detection.ps1` | Das Erkennungsskript für Intune. Lade **diese** Datei hoch, nicht die Kopie im Repository. |

Das Skript prüft vorher: Die Setup-Datei ist da, alle XML-Dateien sind gültig, `Bin` passt
zu den Quelltexten, die beiden Versionen sind gleich und `IntuneWinAppUtil.exe` hat die
Microsoft-Signatur. Es lädt nichts nach Intune hoch.

**Dateien eines Releases:**

| Datei | Zweck |
|---|---|
| `SelfX-Service-<Version>.intunewin` | Das Paket für Intune mit der Standardkonfiguration, für Tests. |
| `SelfX-Service-<Version>.Detection.ps1` | Das Erkennungsskript dieses Pakets. |
| `SelfX-Service-<Version>-payload.zip` | Das Nutzlast-Archiv: der Paketordner, wie er gepackt wird (`Install.ps1`, `Uninstall.ps1`, `Detection.ps1`, `Bin`, `App` mit `SelfX.Code.json`, `Config` mit der Standardkonfiguration und `SelfX.Config.json`, `Service`), der Paketassistent und die Skripte, die er aufruft (`tools`), `LICENSE.md`, `NOTICE.md`, `NOTICE.en.md`, `THIRD-PARTY-NOTICES.txt`. Damit konfigurierst und packst du SelfX für deine Firma. |
| `SelfX-Service-<Version>.sbom.cdx.json` | Stückliste (SBOM). |
| `SelfX-Service-<Version>-admx.zip` | Administrative Vorlagen (`SelfX.admx`, `en-US\SelfX.adml`, `de-DE\SelfX.adml`) für Gruppenrichtlinien und den ADMX-Import von Intune, mit `LICENSE.md`. Siehe [Richtlinien](Policies.md). |
| `SHA256SUMS.txt` | SHA-256 aller anderen Dateien. Die Release-Notes zeigen einen Befehl zur Prüfung. |

Die Release-Notes sind kurz, damit die Dateien oben stehen: was das Gerät braucht, die Downloads, die Schritte *Before you update* der Version und ihre Themen aus `CHANGELOG.en.md`, mit einem Link auf beide Changelogs für die Details, und die Prüfung der Dateien. Zwei Repository-Variablen steuern den Release-Workflow: `RELEASE_DRAFT` = `true` legt einen Entwurf an statt ein veröffentlichtes Release, `RELEASE_ATTEST` = `false` schaltet die Herkunftsbestätigung des Archivs ab.

## Schritt 3: In Intune einrichten

Öffne das Microsoft Intune Admin Center: *Apps > Windows > Hinzufügen > Windows-App
(Win32)*. Lade die Datei `SelfX-Service-<Version>.intunewin` hoch.

### 3.1 App-Einstellungen

| Einstellung | Wert |
|---|---|
| Installationsbefehl | `%SystemRoot%\sysnative\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1` |
| Deinstallationsbefehl | `%SystemRoot%\sysnative\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Uninstall.ps1` |
| Installationsverhalten | System |
| Erkennungsregel | Benutzerdefiniertes Skript: `SelfX-Service-<Version>.Detection.ps1` aus dem Ordner `build` |
| Voraussetzung (Requirement) | Windows 11 25H2, siehe 3.4 |
| Abhängigkeit | App „PowerShell 7“, *Automatisch installieren* = Ja, siehe 3.2 |

Die Erkennung meldet „installiert“ nur, wenn Version, registrierter Dienst, Dateiliste **und**
Vertrauensanker (`HKLM\SOFTWARE\SelfX\Trust`, von `Install.ps1` geschrieben) passen. So wird auch
ein Update mit geänderten Dateien, aber gleicher Versionsnummer, erkannt. Eine Installation einer
Version ohne Anker wird nicht erkannt und einmal erneut installiert.

#### Option: pwsh.exe direkt

Standard bleibt `powershell.exe` (oben). Stattdessen kann der Installationsbefehl PowerShell 7 selbst starten:

`"%ProgramW6432%\PowerShell\7\pwsh.exe" -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1`

Nur zusammen mit PowerShell 7 als Abhängigkeit (*Automatisch installieren* = Ja, [3.2](#32-powershell-7-als-eigene-win32-app)).
Dabei gilt:

- Scheitert die Abhängigkeit, versucht Intune SelfX nicht. Autopilot ohne PowerShell 7 geht so nicht.
- Intune prüft vor dem Start weder Pfad noch Rechte noch Signatur von `pwsh.exe`. Der Standardweg mit `powershell.exe` prüft alle
  drei vor dem Neustart ([Welche PowerShell die Installation ausführt](#welche-powershell-die-installation-ausführt)); `Install.ps1`
  prüft die Rechte auch hier später, aber dann läuft `pwsh.exe` schon.
- `%ProgramW6432%`, nicht `%ProgramFiles%`: Der Intune-Agent ist ein 32-Bit-Prozess, und für einen 32-Bit-Prozess ist
  `%ProgramFiles%` der Ordner der 32-Bit-Programme (`Program Files (x86)`); `%ProgramW6432%` ist in beiden Fällen das 64-Bit-
  `Program Files`.

#### Optional: signiertes Paket (Vertrauensmodus Signatur)

Für ein Paket, dessen Dateien mit dem Codesignatur-Zertifikat des Unternehmens signiert sind,
kommt der Fingerabdruck des Signaturzertifikats in den Installationsbefehl:

`%SystemRoot%\sysnative\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 -TrustedSigner <Fingerabdruck>`

- Der Fingerabdruck ist der SHA1-Fingerabdruck des **Signaturzertifikats** (40 Hexadezimalzeichen,
  ohne Leerzeichen), nicht der der Zertifizierungsstelle. Mehrere Fingerabdrücke werden durch
  Kommas ohne Leerzeichen getrennt (`-TrustedSigner <alt>,<neu>`); so lässt sich ein erneuertes
  Zertifikat schon vor dem Wechsel erlauben.
- `Install.ps1` installiert dann nur, wenn jedes Programm und jedes Skript des Pakets von einem
  dieser Zertifikate signiert ist und die beiden signierten Kataloge (`Config\SelfX.Config.cat`,
  `SelfX.Code.cat`) zum Paket passen. Andernfalls bricht es vor jeder Änderung am Gerät ab
  ([Architektur](Architecture.md#der-modus-signatur-in-installps1)).
- Die Zertifikatskette (Stamm- und Zwischenzertifikate) muss auf dem Gerät vertrauenswürdig sein,
  **bevor** SelfX installiert wird, auch bei Autopilot: Das Zertifikatsprofil so zuweisen, dass es
  zuerst ankommt.
- Ein Gerät, das mit `-TrustedSigner` installiert wurde, lehnt eine Installation ohne den
  Parameter ab. Für den Weg zurück zu einem unsignierten Paket einmal den Schalter
  `-AllowHashMode` angeben.
- Sperrliste: Windows fragt die Adresse ab, die im Zertifikat steht. Für Geräte außerhalb des
  Firmennetzes sollte das eine aus dem Internet erreichbare HTTP-Adresse sein. Eine nicht
  erreichbare Liste bricht die Installation nicht ab (Standardeinstellung von Windows), kann sie
  aber verlangsamen; `tools\Measure-SelfXRevocationDelay.ps1` misst das auf einem Testgerät.
- Der Paketassistent signiert das Paket (Seite **Signatur** des Fensters oder `-CertificateThumbprint` /
  `-PfxPath` in der Konsole) und schreibt den Installationsbefehl mit `-TrustedSigner`. Wie du das
  Zertifikat bekommst, wie die Geräte ihm vertrauen und wie du es wechselst:
  [Codesignatur-Zertifikat](Zertifikat.md).

**Rückgabecodes.** `Install.ps1` und `Uninstall.ps1` enden mit einem von drei Codes. Sie stehen als benannte Konstanten in einem
Block jedes Skripts; die Ausgabe des Builds und die Anleitung des Paketassistenten nennen sie ebenfalls.

| Code | Bedeutung | Intune-Typ | Beispiele |
|---|---|---|---|
| 0 | Erfolg | Erfolg | installiert, aktualisiert, entfernt; auch Autopilot ohne PowerShell 7 (die Installation bleibt in Windows PowerShell 5.1) |
| 1618 | Vorübergehender Fehler, ein neuer Versuch ist sinnvoll | Wiederholen (3 Versuche, 5 Minuten Abstand) | ein anderer Lauf von `Install.ps1` oder `Uninstall.ps1` oder ein Neustart des Dienstes für einen neuen .NET-Patch läuft (er hält `<Installationsordner>.InstallLock`), ein Ordner, den eine laufende Aktion offen hält, ein Dienst, der nicht binnen 60 Sekunden stoppt oder nicht verschwindet, Dateien, die andere Programme bei der Deinstallation noch halten, die .NET 10 Runtime fehlt oder ist zu alt, die Vorbereitung des Datenordners ist nicht binnen 5 Minuten fertig (ein Programm lässt eine Datei dort warten, zum Beispiel ein eigener Bericht eines Benutzers) |
| 1 | Jeder andere Fehler | Fehler | ungültiges Paket, falsche Signatur oder falscher Hash, Windows älter als 25H2, unsichere Rechte eines Ordners oder der .NET Runtime, eine Maschinenvariable `DOTNET_ROLL_FORWARD*` mit einem anderen Wert als `LatestPatch`, ein Rückweg, der nicht fertig wurde, kein Administratorrecht, ein relatives `-InstallFolder` |

Ein Sicherheits- oder Prüffehler ist nie vorübergehend: Er endet mit 1, und Intune behandelt 1 nicht als *Wiederholen*. Eine App mit der
Zuweisung *Erforderlich* bietet Intune innerhalb von etwa 24 Stunden erneut an, wenn die Erkennung sie als nicht installiert meldet; ein
neuer Versuch kommt also, aber nicht sofort ([Add, assign, and monitor a Win32 app](https://learn.microsoft.com/intune/app-management/deployment/add-win32),
Schritt Erkennungsregeln). Lass die Rückgabecodes der App auf den Intune-Standardwerten und prüfe einmal auf der Seite **Rückgabecodes**,
dass 1618 den Typ Wiederholen hat und 1 nicht in der Liste steht (ein nicht gelisteter Code gilt als Fehler). Microsoft beschreibt die
Codetypen (Fehler, Harter Neustart, Weicher Neustart, Wiederholen, Erfolg) auf derselben Seite, Schritt Programm; die Seite nennt die
Standardzahlen nicht, sieh sie in deinem Mandanten nach. Ein Rückweg, der im selben Lauf scheitert, endet mit 1. Setzt ein späterer Lauf
ein unterbrochenes Update fort und sein Rückweg scheitert an einem Ordner oder Dienst in Benutzung, endet er mit 1618, und der nächste
Versuch setzt den Rückweg fort.

Wo der Grund steht: Für einen Fehler nach dem Start des Protokolls in der letzten Zeile von `%ProgramData%\SelfXService\Logs\Install.log`
(`Uninstall.log`). Die Prüfungen davor (Signatur, Hash, Dateilisten, Windows-Version, unsichere Rechte, `-InstallFolder`) schreiben kein
Log; ihr Text ist die Ausgabe des Befehls. Intune hält den Installationsversuch und seinen Exitcode in `AppWorkload.log` der Intune
Management Extension fest (`%ProgramData%\Microsoft\IntuneManagementExtension\Logs`, siehe
[Troubleshoot Win32 app issues](https://learn.microsoft.com/intune/app-management/deployment/troubleshoot-win32)); zum Lesen des Texts
einer Prüfung den Installationsbefehl in einer Konsole mit erhöhten Rechten ausführen.

### 3.2 PowerShell 7 als eigene Win32-App

Nimm PowerShell 7.6 (LTS) als MSI von Microsoft, installiert wie im Kasten unter
[Voraussetzungen](#voraussetzungen) beschrieben. **Mindestversion: 7.6.0.** Das ist die erste Version auf .NET 10 LTS; mit einer älteren 7.x startet SelfX nichts als SYSTEM (die Installation schreibt eine
Warnung, der Dienst lehnt jeden Start ab und nennt den Grund).

1. Lade die MSI-Datei (`PowerShell-7.x.y-win-x64.msi`) von Microsoft und verpacke
   sie als **Win32-App**, nicht als Branchen-App (MSI). Die Mischung beider Typen kann bei
   Autopilot fehlschlagen.
2. Installationsbefehl, zum Beispiel:

   ```text
   msiexec.exe /package PowerShell-7.x.y-win-x64.msi /quiet DISABLE_TELEMETRY=1 USE_MU=1 ENABLE_MU=0
   ```

   Ändere den Installationsordner nicht. `ADD_PATH` ist nicht nötig. Teste den
   Befehl vorher auf einem Testgerät.
3. Erkennungsregel: Datei `%ProgramFiles%\PowerShell\7\pwsh.exe`, Dateiversion größer
   oder gleich der Mindestversion oben.
4. Mit `USE_MU=1` hält Microsoft Update oder WSUS PowerShell 7 aktuell (Bedingungen in
   [3.3](#33-net-10-runtime-als-eigene-win32-app), *Updates*). Ist ein Fix eilig, verteile eine neue Version dieser App. Ein Gerät, das mit
   `USE_MU=0` installiert wurde, bekommt so keine Updates, bis PowerShell 7 mit `USE_MU=1` neu installiert wird.
   Der SelfX-Dienst hält die Dateien von PowerShell 7 offen. Das MSI stoppt ihn deshalb während des Updates und startet ihn danach wieder.
   Windows muss dafür nicht neu starten; SelfX-Aktionen stehen etwa eine halbe Minute nicht zur Verfügung.
   Einstellungen in `powershell.config.json` für das ganze Gerät (`Set-ExecutionPolicy -Scope LocalMachine`, `Enable-ExperimentalFeature
   -Scope AllUsers`) lassen sich nicht schreiben, solange der Dienst läuft: Nimm eine Gruppenrichtlinie, oder führe
   `Stop-Service SelfXService` aus, ändere die Einstellung und führe `Start-Service SelfXService` aus.
5. In der SelfX-App unter *Abhängigkeiten* die App „PowerShell 7“ hinzufügen,
   *Automatisch installieren* = Ja. Intune installiert dann zuerst PowerShell 7.

### 3.3 .NET 10 Runtime als eigene Win32-App

Dienst und Starter nutzen die .NET 10 Runtime des Geräts. **Mindestversion: 10.0.16.**

1. Lade den Installer `dotnet-runtime-10.0.x-win-x64.exe` (*.NET Runtime*, x64) von
   [Microsoft](https://dotnet.microsoft.com/download/dotnet/10.0), prüfe seine Signatur und den SHA512 der Download-Seite und verpacke ihn als
   **Win32-App**.
2. Installations- und Deinstallationsbefehl:

   ```text
   dotnet-runtime-10.0.x-win-x64.exe /install /quiet /norestart
   dotnet-runtime-10.0.x-win-x64.exe /uninstall /quiet /norestart
   ```

   Exitcode 3010 heißt Erfolg, ein Neustart steht aus (Intune: *Weicher Neustart*, ein Standard-Rückgabecode). Ändere den Ordner und seine
   Rechte nicht: Nur SYSTEM, Administratoren und TrustedInstaller dürfen ihn ändern, sonst bricht `Install.ps1` mit 1 ab.
3. Erkennung: ein Skript, denn Microsoft Update ersetzt den Versionsordner. Eine Regel für eine feste Version würde die App nach dem
   ersten Update als fehlend melden. Als 64-Bit-Prozess ausführen:

   ```powershell
   $root = Join-Path $env:ProgramFiles 'dotnet\shared\Microsoft.NETCore.App'
   $found = Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Where-Object {
       $_.Name -match '^10\.0\.\d+$' -and [version]$_.Name -ge [version]'10.0.16' -and (Test-Path -LiteralPath (Join-Path $_.FullName 'coreclr.dll'))
   }
   if ($found) { Write-Output 'Installed' }
   exit 0
   ```

4. In der SelfX-App unter *Abhängigkeiten* diese App mit *Automatisch installieren* = Ja hinzufügen, neben PowerShell 7.

**Updates.** .NET-Updates kommen über **Microsoft Update** oder **WSUS**; Windows Update allein bringt sie nicht. SelfX baut dafür keine Verbindung
auf und ändert keine Einstellung.

- Intune: im Updatering *Updates für Microsoft-Produkte zulassen* einschalten (Richtlinie `Update/AllowMUUpdateService`).
- WSUS: das Produkt .NET 10 freigeben.
- Windows Server: Ohne WSUS wird .NET nur automatisch aktualisiert, wenn der DWORD-Wert `AllowAUOnServerOS` = 1 in
  `HKLM\SOFTWARE\Microsoft\.NET` gesetzt ist.
- Der Wert `BlockMU` in `HKLM\SOFTWARE\Microsoft\.NET` (oder im Unterschlüssel `10.0`) darf nicht gesetzt sein: Er schaltet diese Updates ab.

**Der laufende Dienst.** Der Dienst schreibt bei jedem Start die Version seiner Laufzeit in `SelfXService.log`. Alle fünf Minuten sucht er nach einem
neueren 10.0-Patch. Liegt der Patch seit fünf Minuten unverändert da, ist sein Ordner geschützt und klappt eine Probe damit, startet der
Dienst über die Dienststeuerung neu. Er wartet, bis keine Aktion oder Prüfung läuft und niemand darauf wartet. Ein Fenster, das in
dieser Zeit wartet, versucht es von selbst erneut. Offene Fenster und das Statussymbol laufen weiter; der Starter nutzt die neue
Laufzeit bei seinem nächsten Start. Je Version und Tag gibt es höchstens einen Neustart. Solange Nutzer den Dienst ohne Pause
beschäftigen, wartet der Neustart; spätestens der nächste Neustart des Geräts nutzt den neuen Patch.

**ARM64.** Die Programme sind x64. Auf Windows on ARM suchen sie die x64-Runtime in `%ProgramFiles%\dotnet\x64`. Das wurde nicht getestet.

### 3.4 Voraussetzungsregel für Windows 11 25H2

Prüfe, ob das Portal „Windows 11 25H2“ als Mindest-Betriebssystem anbietet. Wenn
nicht, lege eine Voraussetzungsregel vom Typ *Skript* an: Ausgabedatentyp *Ganzzahl*,
Operator *Größer oder gleich*, Wert `26200`:

```powershell
[int](Get-ItemPropertyValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber)
```

Ältere Geräte erhalten die App dann nicht, statt mit einem Fehler abzubrechen.

### 3.5 Autopilot und Statusseite (ESP)

Autopilot installiert Apps in beliebiger Reihenfolge und darf nie an SelfX scheitern.
Deshalb gilt:

- Nimm **weder SelfX noch die .NET Runtime noch PowerShell 7** in die Liste der blockierenden
  Apps der ESP auf (*Block device use until these required apps are installed* = *Selected*,
  ohne diese drei Apps).
- Ohne die **.NET Runtime** ändert die Installation nichts und endet mit 1618. Intune versucht es drei Mal im Abstand von fünf Minuten und
  wertet die App später erneut aus (etwa einmal am Tag). Mit der Abhängigkeit aus [3.3](#33-net-10-runtime-als-eigene-win32-app) ist die
  Runtime zuerst da. Intune zeigt nur den Code 1618; der Grund steht in der Ausgabe des Laufs und, wenn SelfX schon installiert war, in der
  letzten Zeile von `%ProgramData%\SelfXService\Logs\Install.log` (nur geschrieben, solange dieser Ordner so geschützt ist, wie ihn die
  Installation hinterlässt). Ein unterbrochenes Update wird erst mit vorhandener Runtime fortgesetzt oder zurückgenommen; bis dahin bleibt
  die bisherige Version, wie sie ist.
- Ein fehlendes PowerShell 7 ist nur eine **Warnung**. SelfX startet dann keine Skripte,
  prüft aber vor jedem Start erneut und arbeitet, sobald PowerShell 7 da ist.
- Ein **unsicheres** PowerShell 7 ist dagegen ein harter Abbruch (siehe Tabelle unten).

| Lage auf dem Gerät | Installer | Dienst |
|---|---|---|
| Windows älter als 25H2 | Abbruch vor jeder Änderung, Exitcode 1. Eine vorhandene Installation bleibt unverändert. | nicht betroffen |
| Die .NET 10 Runtime fehlt oder ist älter als 10.0.16; nur .NET 8, 9 oder 11, nur x86 oder nur eine Vorschau | Abbruch vor jeder Änderung, Exitcode 1618. Eine vorhandene Installation bleibt unverändert. | startet nicht; eine Version bis 3.1.2 bringt ihre eigene Laufzeit mit und läuft weiter |
| Die .NET Runtime ist in einem anderen Ordner registriert, ist ein Link, ist für normale Nutzer änderbar (auch ein Ordner darüber, den Nutzer löschen dürfen), oder die Probe scheitert | Abbruch vor jeder Änderung, Exitcode 1. | startet für diese Laufzeit nicht neu; wird die Laufzeit, mit der er läuft, ungeschützt, startet er nichts als SYSTEM (R43, Ereignis 4021) |
| Eine Maschinenvariable `DOTNET_ROLL_FORWARD`, `DOTNET_ROLL_FORWARD_TO_PRERELEASE` oder `DOTNET_ROLL_FORWARD_ON_NO_CANDIDATE_FX` (oder dieselbe im Wert `Environment` des Dienstes) mit einem anderen Wert als `LatestPatch` | Abbruch vor jeder Änderung, Exitcode 1. Variable entfernen und das Gerät neu starten. | startet sich für einen neuen Patch nicht selbst neu; mit einer Laufzeit, die er nicht annimmt, endet er sofort (Exitcode 3, Ereignis 4023) |
| PowerShell 7 fehlt oder ist älter als die Mindestversion ([3.2](#32-powershell-7-als-eigene-win32-app)) | **Warnung** im Installationsprotokoll, die Installation läuft in Windows PowerShell 5.1 weiter. | startet kein Skript und meldet den Grund |
| Der Ordner `%ProgramFiles%\PowerShell\7` oder `pwsh.exe` ist für normale Nutzer änderbar | Abbruch vor jeder Änderung, Exitcode 1. | startet nichts |

### 3.6 Zuweisung

Weise die App einer Gerätegruppe als *Erforderlich* zu. Beginne mit einer kleinen
Pilotgruppe.

## Schritt 4: Testen

Teste auf einem Gerät, das nicht produktiv ist:

1. Neuinstallation: Das SelfX-Fenster, das Statussymbol neben der Uhr und die
   Verknüpfungen erscheinen.
2. Als **normaler Nutzer** (ohne Administratorrechte) eine Aktion ausführen.
3. Update von der Vorversion.
4. Deinstallation und Erkennung.
5. Auf einem Gerät mit mehreren Nutzern: zweiten Nutzer angemeldet lassen.
6. Installation ohne PowerShell 7 (Warnung, später funktioniert SelfX von selbst) und
   auf Windows 11 24H2 (Abbruch mit Exitcode 1).
7. Installation ohne die .NET Runtime (nichts wird geändert, Exitcode 1618) und ein Autopilot-Lauf mit allen drei Apps (die
   Bereitstellung darf nicht hängen).

Gibt es `%ProgramData%\SelfXService` schon und gehört der Ordner einem anderen Konto, das ihn in Benutzung hält (ein Standardbenutzer
kann ihn vor der Installation anlegen), nutzt SelfX ihn nicht: Es legt seinen Datenordner als `%ProgramData%\SelfXService.<32 Zeichen>`
an und vermerkt den Namen in `HKLM\SOFTWARE\SelfX\Service` (Wert `DataFolder`). `Install.log` und die Dateien unten liegen dann in
diesem Ordner. Der fremde Ordner bleibt, wie er ist; lösche ihn von Hand, sobald ihn nichts mehr hält. `Uninstall.ps1` behält den Ausweichordner (mit
`-RemoveLogs` leer) und den Wert `DataFolder`, damit die nächste Installation wieder denselben Ordner nutzt.

Prüfen auf dem Gerät:

```powershell
Get-Service SelfXService
Get-Content "$env:ProgramData\SelfXService\Logs\Install.log" -Tail 20          # als Administrator
Get-Content "$env:ProgramData\SelfXService\Logs\SelfXService.log" -Tail 20     # als Administrator
Get-Content "$env:ProgramData\SelfXService\Logs\SelfXService.Requests.log" -Tail 20     # als Administrator
```

Die Tests des Repositorys führst du so aus (jeder Test endet mit Exitcode 1, wenn er einen
Fehler findet; GitHub Actions führt dieselben Tests bei jedem Pull Request aus):

```powershell
Get-ChildItem '.\SelfX Service' -Filter 'Test-*.ps1' | ForEach-Object {
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File $_.FullName
    if ($LASTEXITCODE -ne 0) { Write-Warning "$($_.Name) failed" }
}
```

## Update auf eine neue Version

**Von 3.1.2 oder älter:** Verteile zuerst die .NET 10 Runtime ([3.3](#33-net-10-runtime-als-eigene-win32-app)), dann SelfX. Ohne sie läuft die
alte Version weiter, und das Update wartet. Stelle vor dem Rollout jede Regel, die `%ProgramFiles%\SelfX` oder `%ProgramData%\SelfX` nennt,
auf `SelfXService` um (ASR-Ausnahmen, Pfadregeln in AppLocker und App Control, die veröffentlichte Anwendung auf Terminalservern, die
Datensammlungsregel des Inventars, das Erkennungsskript für Intune Remediations); eine Regel mit dem alten Pfad kann SelfX nach dem Update
blockieren. Angeheftete Verknüpfungen in der Taskleiste müssen Nutzer neu anheften. Zurück auf eine ältere Version geht nur nach einer
Deinstallation mit dem neuen `Uninstall.ps1`.

1. Verteile immer das **ganze Paket**. Oberfläche und Dienst müssen zusammenpassen.
2. Die neue Version kommt mit dem Release. Du änderst `Version.txt` und `$ExpectedVersion` nicht selbst.
3. Lade das neue Release (Schritt 1), baue das Paket neu (Schritt 2) und ersetze die AppLocker-Regeln (bei
   Herausgeberregeln für ein mit demselben Zertifikat signiertes Paket nicht nötig, siehe
   [Einmal einrichten statt je Version](#einmal-einrichten-statt-je-version)).
4. Lade die neue `.intunewin` **und** das neue Erkennungsskript in dieselbe Intune-App
   hoch.
5. Prüfe vor dem Paketieren die Support-Kontakte in `Tool_Config.xml` und
   `Health_Config.xml` (siehe [Konfiguration](Configuration.md)).
6. Ändern sich nur die Einstellungen, reicht ein [zweites Paket für die Konfiguration](#zweites-intune-paket-nur-die-konfiguration).

## Deinstallation

`Uninstall.ps1` entfernt den Dienst, `%ProgramFiles%\SelfXService` (mit `App`, `Config` und `System`), die Verknüpfungen (der eingestellte Name, *SelfX Service* und der alte
Standardname; nur einfache Verknüpfungsdateien, die auf `SelfX.exe` im Installationsordner zeigen), den Eintrag
unter Apps & Features, den Autostart des Statussymbols, den Status-Cache und die Berichte.
Offene SelfX-Fenster und Statussymbole werden vorher geschlossen. Hält ein anderes
Programm eine Datei offen, versucht der Deinstaller es bis zu 90 Sekunden lang erneut. Danach endet er mit 1618 (erneut versuchen).
Läuft gerade `Install.ps1` oder startet sich der Dienst für einen neuen .NET-Patch neu, ändert der Deinstaller nichts und endet ebenfalls mit
1618 (er hält dieselbe Sperre `<Installationsordner>.InstallLock`). Ohne nutzbare .NET Runtime kann der Löschhelfer nicht laufen: Ein
Arbeitsordner eines unterbrochenen Updates wird dann nur entfernt, wenn jeder Eintrag darin so ist, wie `Install.ps1` ihn anlegt (keine
Verknüpfung, nur SYSTEM und Administratoren dürfen ihn ändern); sonst bleibt er, eine Zeile nennt ihn, und ein Eintrag in Benutzung beendet den
Lauf mit 1618.
`App\SelfXService.exe` bleibt, bis jede andere Datei weg ist; so kann der nächste Lauf oder eine Neuinstallation die Arbeit beenden.

- Die Protokolle bleiben erhalten. Mit `-RemoveLogs` wird auch der Inhalt von `%ProgramData%\SelfXService`
  gelöscht; der leere Ordner bleibt, und nur SYSTEM und die Administratoren können ihn öffnen. Der Ordner selbst wird nie gelöscht: Er wird
  zuerst geschützt und danach geleert. Lässt er sich nicht schützen (zum Beispiel weil er einem anderen Konto gehört und in Benutzung ist),
  wird er nicht geleert und der Exitcode ist 1. Bleibt ein Eintrag darin in Benutzung (zum Beispiel ein Bericht, den ein Benutzer offen
  hält), ist der Exitcode 1618, und `App\SelfXService.exe` bleibt für den nächsten Lauf, der die Arbeit beendet. Den Exitcode 1 gibt es auch, wenn SelfX vorher ohne `-RemoveLogs` deinstalliert wurde: Der Löschhelfer
  ist mit dem Programmordner weg, deshalb bleibt der Ordner unangetastet, und die Ausgabe sagt es. SelfX erneut installieren und mit
  `-RemoveLogs` deinstallieren, oder den Ordner als Administrator löschen.
- Was eine Version bis 3.1.2 in `%ProgramFiles%\SelfX` und `%ProgramData%\SelfX` hinterlassen hat, wird auch entfernt, nur Dateien von
  SelfX; ihre Protokolle nur mit `-RemoveLogs`.
- Einstellungen einzelner Nutzer (`HKCU\Software\SelfX`, `%LOCALAPPDATA%\SelfX`) und der Ordner des Nutzers in
  *Downloads* (`SelfX-Berichte`, `SelfX Reports` ...) werden nicht entfernt.
- Ohne nutzbare .NET Runtime werden Dienst, Programm und Registrierung trotzdem entfernt. `%ProgramData%\SelfXService` bleibt mit seinen Rechten
  stehen, auch mit `-RemoveLogs`, denn das Werkzeug, das dort sicher löscht, braucht .NET. Die Ausgabe sagt es; der Exitcode ist 0.
- Die .NET Runtime wird nie entfernt: Andere Programme nutzen sie. Auch Intune entfernt Abhängigkeiten nicht.
- Das Ergebnis steht in `%ProgramData%\SelfXService\Logs\Uninstall.log`.

## Optionale Bausteine

### Windows Server (Terminalserver)

SelfX läuft auf Windows Server 2022 und 2025 mit Desktopdarstellung. Dort übernimmt es den Modus
`TerminalServer` von Windows: Angeboten werden nur Aktionen für die eigene Sitzung, und der Dienst lehnt
die anderen ab ([Konfiguration, Terminalserver](Configuration.md#terminalserver-windows-server)).

**Intune kann auf Windows Server keine Apps installieren.** Nur Builds von Windows Server Insider
Preview lassen sich in Intune registrieren, Server im Betrieb nicht. Installiere SelfX von Hand oder
mit Configuration Manager:

1. Baue das Paket mit dem Assistenten und beantworte *Für welches Windows ist das Paket?* mit
   `WindowsServer`. Der Assistent fragt dann, wer den Gerätestatus bekommt (`TerminalServer_Health`),
   ob die Fernhilfe erscheint (`TerminalServer_RemoteHelp`), ob das Statussymbol startet (`TerminalServer_Tray`)
   und schreibt statt der Intune-Anleitung die Anleitung `SelfX-Server-Guide.<Sprache>.txt`. Eine Datei
   `.intunewin` wird dafür nicht gebaut und `IntuneWinAppUtil.exe` wird nicht gebraucht.
2. Installiere die .NET 10 Runtime (x64; [3.3](#33-net-10-runtime-als-eigene-win32-app), auch zu ihren Updates auf Servern) und PowerShell 7
   (MSI, für alle Nutzer; Mindestversion in [3.2](#32-powershell-7-als-eigene-win32-app)) auf dem Server.
3. Kopiere den Ordner `package` des Ausgabeordners unverändert auf den Server oder in eine Freigabe,
   die nur Administratoren ändern können. Nutzer dürfen nur lesen: `Install.ps1` prüft jede Datei gegen
   die Dateilisten, wer die Freigabe ändern kann, kann aber auch die Listen ändern.
4. In einer erhöhten 64-Bit-Windows-PowerShell in diesem Ordner:
   `%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1`
   (bei einem signierten Paket mit `-TrustedSigner <Fingerabdruck>`). Deinstallieren: dasselbe mit
   `Uninstall.ps1`.
5. Configuration Manager: eine Anwendung mit dem Bereitstellungstyp *Skriptinstallationsprogramm*,
   Inhalt = der kopierte Ordner, die Befehle oben, Installationsverhalten *Für System installieren*,
   nicht als 32-Bit-Prozess. Erkennungsmethode: ein benutzerdefiniertes PowerShell-Skript mit dem Inhalt
   von `SelfX-Service-<Version>.Detection.ps1`. Es schreibt eine Zeile und endet mit 0, wenn SelfX
   installiert ist, und schreibt sonst nichts, wie Configuration Manager es erwartet.

`Install.ps1` bricht ohne Änderung ab auf Server Core (kein Desktop für das Fenster und das
Statussymbol), auf einem Domänencontroller und auf Windows Enterprise multi-session. Ein
Gruppenrichtlinien-Startskript passt nicht gut: `Install.ps1` installiert bei jedem Start neu (der Dienst
wird angehalten und die Dateien werden ersetzt).

### Zweites Intune-Paket: nur die Konfiguration

Der Assistent kann ein **zweites, kleines Paket** bauen (`SelfX-Config-<Version>.intunewin`), das nur `Install.ps1`, `Detection.ps1` und den Ordner
`Config` enthält. Es wird mit `Install.ps1 -ConfigOnly` installiert. Es ersetzt die Einstellungen eines SelfX, das **schon installiert** ist (Support-Adresse,
Logo, Ticket-Zuordnung, Aktionslisten, Sprache) und sonst nichts: Dienst, Programme und Vertrauensanker bleiben unberührt, nichts wird neu gestartet. Ein
geöffnetes SelfX-Fenster zeigt die neuen Einstellungen, nachdem es geschlossen und wieder geöffnet wurde.

**Wann lohnt sich das?** Wenn sich die Einstellungen oft ändern und der Code selten. Das kleine Paket ist in Sekunden installiert, du testest nicht
das ganze Produkt neu, und das Code-Paket (das große) bleibt wie es ist. Ändere Einstellungen nur zusammen mit einer neuen Version, ist ein Paket
einfacher: Bleib dann dabei.

**Beide Pakete bauen und installieren**

1. Baue das vollständige Paket mit dem Assistenten und antworte *Vollständiges Paket mit getrenntem Konfigurationspaket* (Konsole: `-SeparateConfig`). Sein Erkennungsskript
   vergleicht die Konfiguration nicht; das vollständige Paket wird also nicht neu installiert, wenn sich nur die Konfiguration geändert hat.
2. Baue das Konfigurationspaket aus demselben Release mit **denselben Antworten**: *Konfigurationspaket* (Konsole: `-ConfigPackage`).
3. Lege in Intune **zwei Apps** an: die vollständige App wie bisher und die Konfigurations-App mit dem Installationsbefehl
   `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 -ConfigOnly` (der Assistent schreibt die genaue Zeile in seine Anleitung).
   Deinstallationsbefehl: ein Befehl, der nichts tut (`...powershell.exe -NoProfile -Command exit 0`); die vollständige App entfernt SelfX.
4. Trage die **vollständige App als Abhängigkeit** der Konfigurations-App ein (*Automatisch installieren: Ja*). Weise beide denselben Gerätegruppen zu.
5. Erkennung der Konfigurations-App: die Datei `SelfX-Config-<Version>.Detection.ps1` (sie vergleicht nur die Konfiguration).

**Konfiguration später ändern.** Baue ein neues Konfigurationspaket und lade es als **neue Version der Konfigurations-App** hoch, oder lege eine neue
App an und trage die alte unter *Ablösung (Supersedence)* ein, mit *Vorherige Version deinstallieren* auf **Nein**. Die Ablösung gilt nur zwischen
Konfigurations-Apps: Eine neuere ersetzt eine ältere, die Geräte installieren die neue, die alte ist nicht mehr erforderlich.

> **Richte nie eine Ablösung zwischen Konfigurations-App und vollständiger App ein.** Die vollständige App würde durch die Ablösung deinstalliert und SelfX
> würde vom Gerät entfernt.

**Was `-ConfigOnly` prüft (es hält an, bevor es etwas ändert)**

- SelfX ist installiert und hat einen Vertrauensanker; der Anker ist sicher. Der Modus (Hash oder Signatur) ist der des Geräts. `-TrustedSigner` und
  `-AllowHashMode` lassen sich nicht mit `-ConfigOnly` kombinieren: Ein Konfigurationspaket kann nicht ändern, wem vertraut wird.
- Das Paket enthält nur `Install.ps1`, `Config` und `Detection.ps1` (sie wird weder ausgeführt noch installiert), keinen Link, und jede Datei steht mit ihrem SHA256 in `Config\SelfX.Config.json`. Im Modus Signatur müssen die Skripte
  und `Config\SelfX.Config.cat` eine gültige Signatur eines Signierers des Geräts tragen.
- `MinCodeVersion` in `SelfX.Config.json` (die Code-Version, für die die Konfiguration gemacht ist) darf nicht neuer sein als der installierte Code
  (`App\SelfX.Code.json`). Installiere in diesem Fall zuerst das vollständige Paket.
- Einstellungen, die nur die vollständige Installation anwendet (Name der Verknüpfung, Verknüpfung auf dem Desktop oder im Startmenü, Eintrag des Statussymbols,
  Symbol, `Service_Privileges`), müssen mit denen auf dem Gerät übereinstimmen. Weichen sie ab, lehnt das Konfigurationspaket mit ihren Namen ab: Ändere sie
  mit dem vollständigen Paket. Alles andere in `Tool_Config.xml` wird gelesen, wenn SelfX läuft, und darf sich ändern.
- `%ProgramData%\SelfXService` hat die Rechte, die die vollständige Installation setzt, und `Logs` ist kein Link. Sonst hält das Paket ohne
  Protokoll an: Installiere zuerst das vollständige Paket.

Der Ordner `Config` wird durch Umbenennen getauscht: Der neue Ordner wird neben den Installationsordner kopiert und dort geprüft, dann wird `Config` in `SelfXService.ConfigOld` (neben dem Installationsordner) und der neue
Ordner in `Config` umbenannt; bei einem Fehler kommt der alte Ordner zurück. Die Ordner neben dem Installationsordner heißen `SelfXService.ConfigStage` und `SelfXService.ConfigOld` (der Dienst startet
keine Skripte, wenn der Installationsordner mehr als `App`, `Config` und `System` enthält). Danach wird die private Kopie `System\Config`, die der Dienst liest,
auf dieselbe Weise getauscht (`SelfXService.SystemConfigStage`, `SelfXService.SystemConfigOld`; angelegt mit den Rechten der privaten Kopie). Eine Installation ohne den Ordner
`System` (vor 3.1.2) wird abgelehnt, bevor sich etwas ändert: Installiere zuerst das vollständige Paket. Scheitert nur die private Kopie, zeigt das Fenster schon
die neue Konfiguration, und der Dienst behält die bisherige, bis das Paket erneut läuft. Das Skript einer laufenden Aktion hält Dateien offen: Der Austausch wartet und versucht es etwa
20 Sekunden lang erneut, dann endet er mit Exitcode 1618 (vorübergehender Fehler) und Intune versucht es später noch einmal. Das Ergebnis steht in `%ProgramData%\SelfXService\Logs\Install.log`.

**Erkennung und das vollständige Paket.** Nach einer neuen Code-Version ersetzt das vollständige Paket `Config` durch die Konfiguration seines eigenen Builds. Das Konfigurationspaket
passt dann nicht mehr (sein Digest weicht ab) und Intune installiert es erneut: Die Einstellungen des Konfigurationspakets gelten wieder. Baue beide Pakete aus demselben
Release mit denselben Antworten und verteile das vollständige Paket zuerst.

### Ticket-Zuordnung per Intune

Nur nötig, wenn du die Ticket-Funktion (`Ticket_Enabled`) mit Zuordnungen nach Group Tag oder mit Kategorie in
`Ticket_Config.xml` nutzt (so funktioniert es: [Mehrere Organisationen](Configuration.md#multi-org)). SelfX liest die Werte nur.
Sie stehen in `HKLM\SOFTWARE\SelfX\Support`:

- `GroupTag` und `Category` (je bis 64 Zeichen: Buchstaben, Ziffern, Leerzeichen, `.`, `_`, `-`)

Hybrid-Geräte werden nach der OU des Computerkontos zugeordnet; dafür ist nichts zu setzen.

**Geräte ohne Group Tag:** Ein neues Autopilot-Gerät hat keinen Group Tag, bis sein Plattform-Skript darauf gelaufen ist.
Bis dahin passt keine Zuordnung, und Tickets gehen an das Standard-Postfach (`Ticket_Mail` / `Support_Mail`). Der Betreff
des Tickets nennt dann keine Zuordnung. Prüfe, ob das Gerät in der dynamischen Gruppe steht (sein `OrderID` muss zur Regel
passen) und ob das Skript dieser Gruppe zugewiesen ist. Ein reines Entra-Gerät hat keine OU; der Group Tag ist dann der
einzige Weg zur Zuordnung.

Der Paket-Assistent schreibt die Skripte: **je Group Tag ein** `Set-SelfXGroupTag-<Tag>.ps1` und **je Kategorie
ein** `Set-SelfXCategory-<Kategorie>.ps1`. Jedes Skript setzt genau seinen einen Wert und fasst keinen anderen an.
Es gibt keine Skripte für Kombinationen, und zwei Skripte überschreiben sich nicht.

So gehst du vor (*Geräte > Skripte und Fehlerbehebungen > Plattformskripts*):

1. Lege je Skript ein Plattformskript an. Einstellungen: *Mit den Anmeldeinformationen des angemeldeten Benutzers
   ausführen* = **Nein** (läuft als SYSTEM), *Skripthost in 64-Bit-PowerShell ausführen* = **Ja**.
2. Weise jedes Skript einer dynamischen Entra-Gerätegruppe zu. Die Anleitung des Assistenten nennt die Regel je
   Skript, zum Beispiel `(device.devicePhysicalIds -any (_ -eq "[OrderID]:DE-IT1-BER"))` für einen Group Tag oder
   `(device.deviceCategory -eq "Kiosk")` für eine Kategorie. Gruppen je Art dürfen sich nicht überschneiden: Ein
   Gerät hat genau einen Group Tag und höchstens eine Kategorie.
3. Kontrolle auf dem Gerät: `Get-ItemProperty 'HKLM:\SOFTWARE\SelfX\Support'`. Vor der Verteilung zeigt
   `tools\Test-SelfXTicketRouting.ps1 -GroupTag ... -Category ... -OU ...`, welche Zuordnung greift.

Intune führt ein Plattformskript nur erneut aus, wenn sich Skript oder Zuweisung ändern. Neu erzeugte Skripte lädst
du deshalb hoch und ersetzt die alten.

Ein Skript setzt seinen Wert und entfernt ihn nie. Verliert ein Gerät seinen Group Tag oder seine Kategorie, bleibt der
Wert in `HKLM\SOFTWARE\SelfX\Support` stehen, bis ein anderes Skript ihn überschreibt oder ein Administrator ihn entfernt.
Nach einem erfolgreichen Lauf startet Intune das Skript nicht von selbst erneut ([Use PowerShell scripts on Windows devices in Intune](https://learn.microsoft.com/intune/device-management/tools/run-powershell-scripts-windows)).

Das Skript läuft in Windows PowerShell 5.1 und PowerShell 7. Ein ungültiger Wert bricht ab, bevor etwas
geschrieben wird (Exitcode 1).

```powershell
# Set-SelfXGroupTag-DE-IT1-BER.ps1 (example) - sets the one value GroupTag that SelfX reads for the ticket routing.
# Intune platform script: run as SYSTEM (not as the signed-in user), 64-bit. Sets only the value GroupTag and no other value.
$Value = 'DE-IT1-BER'

$ErrorActionPreference = 'Stop'
$key = 'HKLM:\SOFTWARE\SelfX\Support'    # below HKLM\SOFTWARE: only administrators can write, users can only read
$name = 'GroupTag'                        # Set-SelfXCategory-<category>.ps1: 'Category'
$text = $Value.Trim()
if ($text -notmatch '^[A-Za-z0-9._ -]{1,64}\z') { Write-Output "$name has an invalid value."; exit 1 }
if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key -Force | Out-Null }
New-ItemProperty -LiteralPath $key -Name $name -Value $text -PropertyType String -Force | Out-Null
Write-Output "SelfX value $name set."
exit 0
```

**Adresse von Hand (ohne Assistent).** Du kannst für ein einzelnes Gerät auch `TicketMail` (und optional
`TicketCc`) in `HKLM\SOFTWARE\SelfX\Support` setzen: genau eine einfache Adresse je Wert, nur Funktionspostfächer.
Diese Adresse gewinnt vor allen Zuordnungen. Das Hilfe-Fenster zeigt dann kein Telefon und keine Servicezeiten
einer Zuordnung. Die Skripte des Assistenten setzen diese Werte nie.

### App Control for Business (WDAC)

SelfX braucht WDAC nicht, und im Paket ist nichts davon eingeschaltet. Wenn deine
Organisation App Control for Business einsetzt, kannst du damit zusätzlich verhindern, dass
auf den Geräten andere als die ausgelieferten SelfX-Programme und -Skripte laufen. Standardmäßig
wird SelfX per Hash zugelassen; für ein mit dem Zertifikat deiner Organisation signiertes Paket
gibt es eine Signer-Regel ([Einmal einrichten statt je Version](#einmal-einrichten-statt-je-version)).

1. **Basisrichtlinie.** Sie gehört deiner Organisation. Sie muss ergänzende Richtlinien
   erlauben (Regeloption 17) und die von Microsoft signierten Dateien zulassen, darunter
   `%ProgramFiles%\PowerShell\7\pwsh.exe`, die .NET Runtime in `%ProgramFiles%\dotnet` und den Intune-Agenten. `SelfXService.exe` und
   `SelfX.exe` laden die DLLs der Laufzeit von dort (siehe *.NET Runtime* unten).
2. **Paket bauen** (Schritt 2).
3. **Ergänzende Richtlinie erzeugen**, in Windows PowerShell 5.1 auf einem
   Administrator-PC (Modul ConfigCI):

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\New-SelfXWdacPolicy.ps1 -BasePolicyId {GUID der Basisrichtlinie}
   ```

   Das Skript legt in `build\wdac` die XML- und die `.cip`-Datei ab. Sie enthält
   Hashregeln für alle Programme, Bibliotheken und Skripte des Pakets. Es ändert nichts auf
   dem PC. Der Assistent (`New-SelfXPackage.ps1`) ruft dieses Skript für dich auf, wenn du die ID der Basisrichtlinie angibst; das Skript
   liest dann den Ordner `package` des Ergebnisses (Ordner `App`, `Config` und `Bin`) und das erzeugte Erkennungsskript
   (`-DetectionFile`), so wie Intune es ausführt.
4. **Verteilen** mit Intune (Richtlinie für App Control for Business) an dieselben Geräte
   wie das SelfX-Paket. Die Richtlinie muss vor dem Paket auf dem Gerät sein.
5. **Erst im Überwachungsmodus.** Ob überwacht oder erzwungen wird, bestimmt die
   Basisrichtlinie (Regeloption 3, „Audit Mode“). Im Überwachungsmodus läuft alles weiter,
   und Windows protokolliert, was blockiert würde (Protokoll
   `Microsoft-Windows-CodeIntegrity/Operational`, Ereignis 3076). Prüfe auf einem
   Testgerät, dass für SelfX kein Ereignis entsteht. Erst dann schaltet die Organisation
   die Option 3 ab.
6. **Bei jeder neuen Version** die Richtlinie neu erzeugen und mit dem Paket verteilen,
   denn jede Skriptänderung ändert den Hash. Für gestaffelte Rollouts erzeuge die
   Richtlinie mit `-PolicyId {neue GUID}` je Version und entfernen die alte, wenn alle
   Geräte aktualisiert sind.

**.NET Runtime.** Die Dateien der Laufzeit sind von Microsoft signiert (`O=Microsoft Corporation`, die meisten mit dem Namen `.NET`), genauso wie die
.NET-Dateien von PowerShell 7. Die SelfX-Richtlinien enthalten keine Regel dafür. Lass sie über den Signierer zu, nie über einen Pfad wie
`%ProgramFiles%\dotnet\*` und nicht per Hash (jeder Patch hat neue Hashes):

- App Control: Eine Basisrichtlinie, die von Microsoft signierte Dateien über den Herausgeber zulässt, deckt sie schon ab. Sonst
  erzeuge Signer-Regeln mit `New-CIPolicy -Level Publisher -ScanPath "$env:ProgramFiles\dotnet" -UserPEs` und füge sie in deine Richtlinie ein.
- AppLocker: nur mit der Regelsammlung für DLLs nötig. Nimm eine Herausgeberregel aus `coreclr.dll` und eine aus
  `System.Private.CoreLib.dll` der Laufzeit, ohne Dateiname und Version.

Hinweise: Regeloption 19 („Dynamic Code Security“) nur nach einem Test im Überwachungsmodus
einschalten, weil SelfX-Skripte `Add-Type` nutzen. Eine unsignierte Richtlinie kann ein
lokaler Administrator ersetzen. Die Vorlage ist noch nicht auf einem Gerät erprobt.

### Einmal einrichten statt je Version

Bei den Hashregeln (Standard) müssen AppLocker und App Control für jede neue Version ersetzt
werden, weil jede geänderte Datei einen neuen Hash hat. Für ein Paket, das mit dem
Codesignatur-Zertifikat deiner Organisation signiert ist, ersetzen **Herausgeberregeln** sie: Sie
erzeugen sie einmal, und sie bleiben für jede spätere Version gleich, die mit demselben Zertifikat
signiert ist.

Voraussetzungen:

- Das Paket ist signiert (Vertrauensmodus Signatur, siehe
  [Optional: signiertes Paket](#optional-signiertes-paket-vertrauensmodus-signatur) und
  [Architektur](Architecture.md#vertrauensmodi-hash-und-signatur)).
- Die Zertifikatskette des Signierzertifikats ist auf dem PC vertrauenswürdig, auf dem du die
  Regeln erzeugen. Eine Datei, deren Signatur Windows nicht akzeptiert (nach dem Signieren
  verändert, Zertifikat nicht vertrauenswürdig), stoppt beide Skripte; ebenso eine Datei ohne
  Signatur (AppLocker) oder ein Paket, dessen `Install.ps1` nicht signiert ist (App Control).
- Windows PowerShell 5.1 (`powershell.exe`). Für App Control zusätzlich das Modul ConfigCI.

**AppLocker.** Übergib dem Skript signierte Dateien des Pakets, getrennt durch `|`:
mindestens ein Programm und ein Skript, zum Beispiel:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\New-SelfXAppLockerRules.ps1 -Mode Publisher -PathList "C:\Paket\Bin\SelfXService.exe|C:\Paket\Bin\SelfX.exe|C:\Paket\Install.ps1" -OutputFile C:\Paket\SelfX.AppLocker.Publisher.xml -RuleNamePrefix SelfX
```

- Das Skript liest den Herausgebernamen aus der Signatur (er ist nie ein Parameter) und schreibt
  **eine Herausgeberregel je Regelsammlung** (Exe, Dll, Script): Zulassen, für die SID `S-1-1-0`
  (Jeder), ohne Produkt, Dateinamen oder Versionsbereich. Keine Hashregeln.
- Alle Dateien müssen mit demselben Zertifikat signiert sein. Die Regeln haben feste IDs: Ein
  zweiter Lauf für denselben Herausgeber ergibt dieselbe Datei.
- Übernimm die Regeln einmal und lösche die Hashregeln früherer SelfX-Versionen. Eine
  neue, mit demselben Zertifikat signierte Version braucht keine Änderung. Ein erneuertes
  Zertifikat mit demselben Antragsteller (gleicher Herausgebername) braucht auch keine; bei einem
  anderen Antragsteller erzeuge die Regeln neu, füge sie hinzu, bevor das erste Paket mit
  dem neuen Zertifikat die Geräte erreicht, und entfernen die alten, wenn alle Geräte aktualisiert
  sind.
- Ohne `-Mode` (oder mit `-Mode Hash`) schreibt das Skript wie bisher Hashregeln; das bleibt der
  Standard für ein Paket, das nicht signiert ist.

**App Control for Business (WDAC).** Schritt 3 von
[App Control for Business (WDAC)](#app-control-for-business-wdac) mit dem zusätzlichen Parameter
`-Level Publisher`:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\New-SelfXWdacPolicy.ps1 -BasePolicyId {GUID der Basisrichtlinie} -Level Publisher
```

- Die Richtlinie enthält statt der Hashregeln eine Signer-Regel (Zertifizierungsstelle und
  Herausgebername des Signierzertifikats, keine Version). Eine Datei ohne Signatur bekommt
  stattdessen eine Hashregel (Rückfall); bei einem vollständig signierten Paket enthält die
  Richtlinie gar keine Hashregel.
- Die Richtlinien-ID bleibt fest. Verteile die Richtlinie einmal; eine neue signierte Version
  braucht keine neue Richtlinie. Nur wenn sich das Signierzertifikat ändert, erzeuge die
  Richtlinie neu (während des Wechsels sind beide Zertifikate im Einsatz: `-AllowMultipleSigners`
  ergänzen).
- Das Skript stoppt vor dem Scan bei einer Datei mit ungültiger Signatur, bei Dateien, die mit
  verschiedenen Zertifikaten signiert sind (ohne `-AllowMultipleSigners`), und bei einem Paket,
  dessen `Install.ps1` nicht signiert ist (dafür die Stufe Hash verwenden). Nach dem Scan prüft es
  die Richtlinie: Signer-Regeln ohne Dateiattribut und keine Hashregel neben einer signierten
  Datei.
- Die Ausgabe nennt die Herausgeber, denen die Richtlinie vertraut. Prüfe, dass das dein
  Signierzertifikat ist und kein anderes.

Was eine Herausgeberregel **nicht** leistet:

- Sie vertraut dem **Signierer**, nicht einer Datei oder Version. Wer mit diesem Zertifikat
  signieren kann, bekommt Dateien zugelassen; schütze den Schlüssel (Smartcard, HSM oder ein
  eingeschränkter Signier-Host). Um das Vertrauen zu entziehen, tausche Zertifikat und Regeln
  aus.
- Sie verhindert nicht, dass eine ältere, noch korrekt signierte SelfX-Version läuft. Die
  Versionsbindung kommt aus den Dateilisten und, im Modus Signatur, aus den Prüfungen von
  `Install.ps1` und Dienst ([Architektur](Architecture.md#die-grenze-lokaler-administrator)).
- Die Grenze für einen lokalen Administrator bleibt: Nur App Control im Erzwingungsmodus hilft
  gegen ihn.

Die Skripte sind durch automatische Tests abgedeckt; die erzeugten Richtlinien sind noch nicht auf
einem Gerät erprobt. Teste sie zuerst im Überwachungsmodus.

### Defender ASR: Regel für ausführbare Dateien

Nutzen deine Geräte die Regel **Block executable files from running unless they meet a prevalence, age, or trusted list criterion**
zur Verringerung der Angriffsfläche (ASR, ID `01443614-cd74-433a-b99e-2ecdc07bfc25`), kann Defender Programme von SelfX blockieren.
Dieser Abschnitt erklärt die Ursache, wie du die blockierte Datei findest und was du tun kannst. Er folgt der Dokumentation von
Microsoft und dem Aufbau des Pakets; **er ist nicht auf einem Gerät erprobt, auf dem die Regel aktiv ist.**

**Was die Regel macht.** Sie hindert ausführbare Dateien (zum Beispiel `.exe`, `.dll`, `.scr`) am Start, wenn sie kein
Vertrauenskriterium erfüllen. Sie braucht den Cloudschutz. Der Cloudschutz von Microsoft entscheidet anhand von Verbreitung, Alter und
einer Vertrauensliste; diese Kriterien kannst du nicht einstellen. Der Benutzer sieht eine Benachrichtigung, im Defender-Portal
erzeugt die Regel keine Warnung ([Referenz der ASR-Regeln](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-rules-reference),
[ASR-FAQ](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-faq); beide Seiten sind englisch).

**Warum SelfX betroffen sein kann.** `SelfXService.exe`, `SelfX.exe`, `SelfXAudio.dll`, `SelfXDisturb.dll` und `SelfXNative.dll` kommen aus dem Release-Workflow und stehen nur in deinem Paket, also nur auf deinen Geräten. Ein Programm, das Microsoft noch nie gesehen hat, erfüllt die
Kriterien unter Umständen nicht, und laut FAQ kann eine neue Version einer App blockiert werden, solange sie Ruf aufbaut. Das ist ein
Schluss aus dem Aufbau von SelfX, keine Aussage von Microsoft über SelfX.

**1. Die blockierte Datei finden.** Kopiere `tools\Get-SelfXAsrEvents.ps1` auf das Gerät und führe es dort aus (nur
lesend; mit erhöhten Rechten, wenn das Protokoll sonst nicht lesbar ist):

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Get-SelfXAsrEvents.ps1 -SelfXOnly
```

Das Skript liest die Ereignisse 1121 (Regel im Blockmodus ausgelöst) und 1122 (Regel im Überwachungsmodus ausgelöst) des Protokolls
`Microsoft-Windows-Windows Defender/Operational` nur für diese eine Regel und zeigt `Time` (Zeit), `Mode` (`Block` oder `Audit`),
`File` (die blockierte Datei), `StartedBy` (der Prozess, der sie starten wollte) und `InSelfXFolder`. Ohne `-SelfXOnly` zeigt es die
Ereignisse für alle Programme; `-Days` (Standard 30) und `-MaxEvents` (Standard 100) begrenzen die Liste. Es ändert nichts und zeigt
keinen Benutzernamen: Es liest weder das Feld `User` noch die Befehlszeilen, und der Profilordner eines Benutzers wird in Pfaden als
`<user>` angezeigt. Ein Pfad außerhalb der lokalen Profilordner wird so angezeigt, wie das Ereignis ihn meldet; sieh dir die
Ausgabe an, bevor du sie weitergibst. In Defender for Endpoint stehen dieselben Ereignisse im Advanced Hunting als
`AsrUntrustedExecutableBlocked` und `AsrUntrustedExecutableAudited` bereit.

Keine Ereignisse können bedeuten: Die Regel ist aus, die Datei ist ausgeschlossen (ausgeschlossene Dateien schreiben keine
Ereignisse) oder nichts wurde blockiert. Die Namen der Ereignisfelder (`ID`, `Path`, `Process Name`) beschreibt Microsoft nicht; sie
stammen aus einem Beispielereignis. Meldet das Skript Ereignisse, die es keiner Regel zuordnen konnte, weicht der Aufbau der
Ereignisse von diesem Beispiel ab.

**2. Zuerst der Überwachungsmodus.** Stelle die Regel auf den Pilotgeräten auf **Audit**. Die Regel schreibt dann Ereignis 1122
und blockiert nichts. Die FAQ empfiehlt den Überwachungsmodus für Regeln allgemein, um die Programme zu finden, die einen Ausschluss
brauchen, und für diese Regel, wenn du Apps oft aktualisierst.

**3. Genau die SelfX-Dateien ausschließen, nur für diese Regel.** Öffne in Intune *Endpoint Security > Verringerung der
Angriffsfläche* und die Richtlinie vom Typ *Attack surface reduction rules*. Sobald die Regel auf Audit, Block oder Warn steht,
erscheint für sie die Einstellung **ASR Only Per Rule Exclusions** (Namen der englischen Oberfläche; [ASR-Regeln und Ausschlüsse
konfigurieren](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-rules-configure)). Trage nur die
Dateien ein, die die Ereignisse nennen, höchstens diese fünf:

```
C:\Program Files\SelfXService\App\SelfXService.exe
C:\Program Files\SelfXService\App\SelfX.exe
C:\Program Files\SelfXService\App\Audio\SelfXAudio.dll
C:\Program Files\SelfXService\App\Disturb\SelfXDisturb.dll
C:\Program Files\SelfXService\App\Native\SelfXNative.dll
```

- Schließe **nicht** den Ordner `C:\Program Files\SelfXService` aus und verwende keinen Platzhalter. Verwende **nicht** die
  globale Einstellung *Attack Surface Reduction Only Exclusions*: Sie gilt für jede ASR-Regel auf dem Gerät.

- Die Regel beachtet Ausschlüsse je Regel ([Übersicht der ASR-Regeln](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-rules-overview)).
  Ein Ausschluss gilt erst, wenn das Programm startet: Starte den Dienst `SelfXService` oder das Gerät neu. Ausgeschlossene
  Dateien schreiben keine Ereignisse; die Liste des Skripts wird nach dem Ausschluss also kürzer, und der Beleg ist, dass die
  Benachrichtigung ausbleibt und SelfX startet.
- Ein Ausschluss senkt den Schutz. Er gilt für den Pfad: Auch eine andere Datei an demselben Pfad würde von dieser Regel nicht
  geprüft. Benutzer haben im Ordner nur Lese- und Ausführungsrechte; die Dateilisten, die Dateiprüfung des Dienstes und, wenn du sie
  nutzen, AppLocker oder App Control schützen den Inhalt weiter. Ein lokaler Administrator kann beides ändern (siehe
  [Architektur](Architecture.md#die-grenze-lokaler-administrator)).

**4. Signieren ist keine Zusage.** Die Dokumentation von Microsoft zu dieser Regel sagt nicht, dass signierte Dateien durchgelassen
werden. Ein signiertes Paket (Vertrauensmodus Signatur) kann deshalb trotzdem blockiert werden; es gibt keine Zusage, dass das
Signieren den Block löst. Teste dein signiertes Paket im Überwachungsmodus. Laut Übersicht der ASR-Regeln beachtet die Regel
Indikatoren (IoC) für Dateien und Zertifikate; ein Indikator *Zulassen* für das Signaturzertifikat in Defender for Endpoint ist also
eine weitere Möglichkeit. Das wurde mit SelfX nicht erprobt.

<a id="debug-mode-with-intune"></a>
### Debug-Modus mit Intune

Der Debug-Modus des Dienstes schreibt je Aktion eine Lauf-Datei und mehr Zeilen in die Protokolle, höchstens 72 Stunden
lang (Details: [Debug-Modus](Configuration.md#debug-mode)). Schalte ihn mit einem Plattformskript für die Geräte ein, die du
untersuchst, nicht für alle Geräte. Die Installation von SelfX legt den Schlüssel `HKLM\SOFTWARE\SelfX\Diagnostics` mit den
richtigen Rechten an; das Skript setzt nur den Wert und ändert auf einem Gerät ohne SelfX nichts:

```powershell
# Switches the debug mode of SelfX on for 24 hours. Intune: Devices > Scripts, run as SYSTEM (not with the
# credentials of the user), "Run script in 64 bit PowerShell Host" = Yes. Windows PowerShell 5.1.
# The installation of SelfX creates the key with its rights; this script only sets the value.
$ErrorActionPreference = 'Stop'
$hours = 24    # at most 72; the service cuts a later time
$key = 'HKLM:\SOFTWARE\SelfX\Diagnostics'
if (-not (Test-Path -LiteralPath $key)) {
    Write-Output 'SelfX is not installed on this device (no key HKLM\SOFTWARE\SelfX\Diagnostics). Nothing was changed.'
    exit 0
}
$until = [datetime]::UtcNow.AddHours($hours).ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)
New-ItemProperty -LiteralPath $key -Name 'DebugUntilUtc' -PropertyType String -Value $until -Force | Out-Null
Write-Output "SelfX debug mode on until $until (UTC)."
```

Früher ausschalten: ein zweites Skript mit
`Remove-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\SelfX\Diagnostics' -Name 'DebugUntilUtc'`. Der Dienst bemerkt beides
innerhalb von 15 Sekunden (Ereignis 4016 ein, 4017 aus). Die Lauf-Dateien liest du als Administrator in
`%ProgramData%\SelfXService\Logs\Runs`. Ein Intune-Plattformskript läuft je Gerät einmal; zum erneuten Einschalten das Skript ändern oder neu zuweisen.

## Hintergrund: Was die Installation macht

`Install.ps1` läuft mit Administratorrechten, in Intune als SYSTEM. Es prüft **ganz am
Anfang**, bevor es etwas ändert: Windows-Version, PowerShell-7-Ordnerrechte, die Programme
in `Bin` (SHA256-Manifest), die Dateiliste und die .NET Runtime (Version, Ort, Rechte und ein Start der geprüften `SelfXService.exe`
damit). Passt etwas nicht, endet es mit Exitcode 1 (1618 bei fehlender oder zu alter .NET Runtime), und die bisherige Installation
bleibt unverändert. Danach:

1. Es kopiert die neue Version in den Arbeitsordner `%ProgramFiles%\SelfXService.UpdateStage` und prüft sie dort gegen beide
   Listen, während die installierte Version weiterläuft (Einzelheiten unter [Update mit Rückweg](#update-mit-rückweg)).
2. Es stoppt den Dienst, tauscht den Inhalt von `%ProgramFiles%\SelfXService` (der Ordner selbst bleibt) und legt so darin zwei Ordner an:
   `App` (Code: Programme, Bibliotheken, Skripte und Sprachdateien des Projekts,
   `Uninstall.ps1`, die Lizenztexte in `App\Licenses`, `SelfX.Code.json`) und `Config` (Konfiguration: die Einstellungsdateien,
   `Branding`, deine eigenen Skripte und Sprachdateien, `SelfX.Config.json`). Benutzer dürfen
   dort nur lesen und ausführen; SYSTEM und Administratoren haben Vollzugriff (dieselben
   Rechte wie bisher). Außerdem schreibt es eine private Kopie beider Ordner nach `System\App` und
   `System\Config`, die nur SYSTEM und Administratoren öffnen können; der Dienst liest und startet nur diese Kopie,
   so kann ein Benutzer, der eine Datei von `App` oder `Config` offen hält, seine Aktionen nicht stoppen. Die Kopie belegt
   denselben Platz noch einmal.
3. Es installiert `SelfXService.exe` (den Dienst) und `SelfX.exe` (einen kleinen Starter
   ohne Konsolenfenster, der SelfX oder das Statussymbol mit einem versteckten
   PowerShell 7 startet) nach `App`. Für das Statussymbol läuft `SelfX.exe` weiter, solange
   das Symbol läuft: Das Symbol gehört zu seinem versteckten Fenster, deshalb nennt Windows es
   in den Einstellungen der Taskleiste *SelfX Service* (ein Prozess je angemeldetem Nutzer,
   etwa 7 MB privater Speicher und 26 MB Arbeitssatz, gemessen auf Windows 11 26H2; auf einem
   Terminalserver mal der Zahl der Nutzer mit Statussymbol). Es prüft die installierten Dateien und die private Kopie noch einmal gegen
   beide Listen; außer `App`, `Config` und `System` darf in `%ProgramFiles%\SelfXService` nichts übrig sein.
4. Es registriert und startet den Dienst `SelfXService` (LocalSystem, automatischer Start,
   Neustart nach einem Fehler) und begrenzt seine Rechte. Vorher legt es den Schlüssel `HKLM\SOFTWARE\SelfX\Service` an
   (Besitzer Administratoren; SYSTEM und Administratoren Vollzugriff, Benutzer lesen; nicht vererbt), in dem der Dienst den
   Namen seiner Pipe veröffentlicht, wenn ein anderer Prozess den festen Namen hält (siehe [Architektur](Architecture.md#pipe-protokoll)).
   Ein Schlüssel, der nicht wie erwartet ist, wird gelöscht und neu angelegt. `Uninstall.ps1` entfernt ihn.
5. Es legt Verknüpfungen auf dem öffentlichen Desktop und im Startmenü an und einen
   Eintrag unter Apps & Features (Name: *SelfX Service*). Bei einem Update entfernt es die
   Verknüpfung des alten Standardnamens an diesen beiden Stellen, aber nur
   eine einfache Verknüpfungsdatei, die auf `SelfX.exe` im Installationsordner zeigt. Ein
   angeheftetes Symbol der alten Verknüpfung verschwindet damit: Hefte es neu an (Hinweis für
   Administratoren).
6. Ist `Show_Tray_Icon` = `True` (Standard), legt es den Autostart `SelfXTray` an. Als
   SYSTEM startet der Installer das Statussymbol in jeder aktiven Nutzersitzung mit den
   normalen Rechten des Nutzers. Bei manueller Installation erscheint es bei der nächsten
   Anmeldung. Auf Windows Server (Modus `TerminalServer`) braucht es dazu auch `TerminalServer_Tray` = `On`
   (Standard `Off`): ohne das gibt es keinen Autostart, und ein alter wird entfernt
   ([Konfiguration](Configuration.md#terminal-server-tray)).

### Welche PowerShell die Installation ausführt

Intune startet `Install.ps1` und `Uninstall.ps1` mit Windows PowerShell 5.1 (`powershell.exe`). Bevor sie etwas ändern,
suchen beide PowerShell 7:

- **PowerShell 7 ist da und sicher:** Das Skript startet sich einmal in `%ProgramFiles%\PowerShell\7\pwsh.exe` neu und endet
  mit dessen Exitcode. Intune sieht das Ergebnis des Laufs in PowerShell 7. Genutzt wird es nur, wenn die Datei an diesem festen
  Pfad liegt, mindestens die Mindestversion hat, nur von SYSTEM, Administratoren und TrustedInstaller geändert werden kann, kein
  Link ist, eine gültige Signatur des Signierers *Microsoft Corporation* hat, deren Kette in einer von zwei Microsoft-Wurzeln
  endet, und innerhalb von 30 Sekunden startet und antwortet (eine kurze Probe mit `-Version` direkt davor). Der neue Prozess
  bekommt eine feste Befehlszeile (`-NoProfile -NonInteractive -ExecutionPolicy Bypass -File` mit dem eigenen Pfad und den
  Parametern des Aufrufs; `-InstallFolder` nur als vollständiger Pfad) und startet in `System32`. Der Installer gibt die
  Modulordner von PowerShell 7 und von Windows mit; PowerShell 7 setzt beim Start den Modulordner des laufenden Kontos davor
  (als SYSTEM den des Systemprofils, den nur Administratoren ändern können). Alle anderen Umgebungsvariablen kommen vom Aufrufer.
- **PowerShell 7 fehlt, ist zu alt oder startet nicht:** Der Lauf bleibt mit einer Warnung in Windows PowerShell 5.1. Autopilot
  läuft weiter. Die Probe zeigt nur, dass `pwsh.exe` startet: Ein Fehler, der erst beim Lesen des Skripts auftritt, kommt als
  Exitcode von PowerShell 7 zurück.
- **Eine 32-Bit-Windows-PowerShell** startet PowerShell 7 nie. `Install.ps1` bricht wie bisher ab und verlangt die 64-Bit-
  PowerShell (`sysnative`); `Uninstall.ps1` bleibt mit einer Warnung in 5.1.
- **PowerShell 7 kann von normalen Nutzern geändert werden:** Der Lauf bleibt in 5.1, und `Install.ps1` bricht vor jeder
  Änderung ab (wie bisher, siehe [3.5](#35-autopilot-und-statusseite-esp)).

`Uninstall.ps1` verlässt den Installationsordner vor dem Neustart und kann deshalb auch aus `%ProgramFiles%\SelfXService\App` gestartet
werden. Die wartende Windows PowerShell 5.1 wird nicht beendet, wenn `Install.ps1` die SelfX-Prozesse schließt.

`Install.log` und `Uninstall.log` nennen in einer Zeile, welche PowerShell lief und warum, zum Beispiel
`This run uses PowerShell 7.6.6 (started by Windows PowerShell 5.1 after the check of PowerShell 7).`,
oder die Warnung `Windows PowerShell 5.1…: PowerShell 7 is not used: … This run stays in Windows PowerShell 5.1.`

Auch der Start von `Install.ps1` von Hand aus einem PowerShell-7-Fenster (als Administrator) funktioniert jetzt: Windows
PowerShell 5.1, über `Start-Process` oder `cmd.exe` gestartet, erbt die Modulordner von PowerShell 7, und SelfX lädt die
nötigen Module aus dem Ordner von Windows PowerShell selbst. `Collect-DeviceLogs.ps1` macht es genauso, wenn es von Hand in
Windows PowerShell 5.1 gestartet wird (zum Beispiel mit Umschalt+F10 in der ESP); der Bericht nennt die PowerShell des Laufs.

### Update mit Rückweg

Ein Update lässt ein Gerät nicht ohne SelfX zurück, solange der Installer Dateien verschieben und den Dienst anlegen kann. Was bei
einem Fehler zurückkommt und wann ein zweiter Lauf nötig ist, steht unten. Die Reihenfolge:

1. **Prüfen ohne Änderung.** Windows, im Vertrauensmodus Signatur die Signaturen, die Programme in `Bin`, beide Listen des Pakets,
   die Version, `Tool_Config.xml` und PowerShell 7. Ein Fehler endet mit Exitcode 1, bevor `%ProgramData%\SelfXService` oder der
   Installationsordner berührt wird; den Grund zeigt die Konsole, nicht `Install.log` (das Log beginnt nach diesen Prüfungen).
2. **Bereitstellen.** Das neue `App`, `Config` und die private Kopie `System` werden nach `%ProgramFiles%\SelfXService.UpdateStage` kopiert (neben dem
   Installationsordner, dasselbe Laufwerk) und dort geprüft. Der Ordner bekommt seine Rechte schon beim Anlegen: nur SYSTEM und
   Administratoren, damit kein Benutzer eine Datei der neuen Version offen halten kann. Die installierte Version und ihr Dienst laufen weiter. Ein Fehler hier
   ändert an der installierten Version nichts.
3. **Tauschen.** Erst jetzt stoppt der Dienst, und jeder SelfX-Prozess endet (Fenster und Statussymbole aller Nutzer, Prüfungen und
   Aktionen des Dienstes; auch eine laufende Aktion wird beendet). Der Stand von vorher (Aufbau, Vertrauensanker, Version in Apps &
   Features) wird nach `%ProgramFiles%\SelfXService.UpdateOld\SelfX.Update.json` geschrieben und auf die Platte gebracht. Dann wandert der
   Inhalt von `%ProgramFiles%\SelfXService` nach `SelfXService.UpdateOld`, das neue `App`, `Config` und `System` wandern hinein. Das sind Umbenennungen auf
   demselben Laufwerk und dauern Augenblicke. Gesperrte Einträge werden 20 Sekunden lang wiederholt. Der Ordner
   `%ProgramFiles%\SelfXService` selbst bleibt, damit behält `App\SelfX.exe` seinen Pfad: Der Eintrag des Statussymbols in den
   Taskleisten-Einstellungen und die Wahl „immer anzeigen“ bleiben.
4. **Abschließen.** Eine zweite Prüfung der installierten Dateien, dann die Leserechte der Benutzer, Ereignisprotokoll, Vertrauensanker, Debug-Schlüssel,
   Dienst, Verknüpfungen, Apps & Features, Autostart des Statussymbols. Der Dienst bleibt angemeldet, wenn er schon auf
   `App\SelfXService.exe` zeigt und als LocalSystem in einem eigenen Prozess läuft. Bei einem anderen Pfad, einem anderen Konto oder
   Typ wird er an seiner Stelle geändert und erneut geprüft; wechselt `Service_Privileges` auf `Default`, wird seine Liste der Rechte
   entfernt. Ein angemeldeter Dienst wird dafür nie gelöscht, so kann ein Programm, das den Dienst offen hält, das Update nicht
   blockieren. Dann entsteht der leere geschützte Ordner `SelfXService.UpdateDone`: Ab diesem Moment gilt die neue Version. Die Arbeitsordner
   werden gelöscht, und das Statussymbol startet in jeder aktiven Sitzung neu.

**Scheitert ein Schritt aus 3 oder 4** (auch wenn `SelfXService.UpdateDone` nicht angelegt werden kann), kommt die Version von vorher in zwei
Phasen zurück. Zuerst wird jeder neue Eintrag aus dem Installationsordner genommen; dann wird aus `SelfX.Update.json`
`SelfX.Undo.json`. Danach kommen die Dateien von vorher zurück, dann ihr Vertrauensanker, ihre Version in Apps & Features und ihr
Dienst; das Statussymbol startet wieder. Die Installation endet mit Exitcode 1, den Grund nennt `Install.log`, und das Statussymbol
zeigt keinen Hinweis „aktualisiert“. Auf einem Terminalserver folgt der Autostart des Statussymbols der Regel des laufenden Installers:
Eine `Tool_Config.xml` von vorher ohne `TerminalServer_Tray` zählt als `Off`, die Version von vorher läuft dort also ohne Statussymbol
(siehe [Statussymbol auf dem Terminalserver](Configuration.md#terminal-server-tray)).

- Scheitert auch das Anlegen des Dienstes von vorher (zum Beispiel ein Dienst, den Windows „zum Löschen markiert“ hält), sind die
  Dateien von vorher schon zurück. `SelfXService.UpdateOld` bleibt mit `SelfX.Undo.json`; der nächste Lauf wiederholt nur das Anmelden.
- Ist die Zustandsdatei nicht lesbar, kommen die Dateien trotzdem zurück. Der Vertrauensanker wird nicht zurückgeschrieben, Apps &
  Features und der Autostart bleiben, und `App\SelfXService.exe` entscheidet über den Dienst: Ist sie da, wird der Dienst angelegt
  und gestartet; fehlt sie, wird ein angemeldeter Dienst nur gestartet, wenn sein Programm existiert, und nie gelöscht.

Ohne laufenden Dienst ist das Gerät nur während Tauschen und Abschließen (Schritt 3 und 4), nicht während des Kopierens und der
Prüfung aller Dateien.

**Strom weg mittendrin.** Der nächste Lauf des Pakets findet zuerst die Arbeitsordner und räumt auf:

| Gefunden | Bedeutung | Was der Installer macht | Erkennungsskript |
|---|---|---|---|
| nichts oder nur `SelfXService.UpdateStage` / `SelfXService.UpdateFailed` | der Lauf stoppte beim Kopieren, oder ein Rest | löscht sie, installiert | prüft die Dateien |
| `SelfXService.UpdateDone` (geschützt) | die neue Version war vollständig | löscht `SelfXService.UpdateOld` ohne Rückweg, dann den Rest, installiert | prüft die Dateien |
| `SelfXService.UpdateOld` mit `SelfX.Update.json` (oder einer nicht lesbaren Datei) | der Tausch wurde nicht fertig | nimmt die neuen Einträge heraus, stellt die Version von vorher her, installiert dann | „nicht installiert“ |
| `SelfXService.UpdateOld` mit `SelfX.Undo.json` | der Rückweg wurde nicht fertig | holt zurück, was noch darin liegt, meldet die Version von vorher wieder an, installiert dann | „nicht installiert“ |
| ein Arbeitsordner, der eine Junction, ein Link, eine Datei oder nicht geschützt ist, auch ein solches `SelfXService.UpdateDone` | stammt nicht vom Installer | benutzt und verfolgt ihn nie; entfernt ihn mit dem Löschhelfer (ohne Links zu folgen) | wie die anderen Zeilen |

Solange `SelfXService.UpdateOld` ohne `SelfXService.UpdateDone` existiert, meldet das Erkennungsskript „nicht installiert“, Intune führt das Paket
also erneut aus. Ein Konfigurationspaket (`-ConfigOnly`) wird in diesem Zustand abgelehnt. Nach einem abgebrochenen Update vergleicht
der Installer das Paket mit dem Vertrauensmodus aus der Zustandsdatei, also dem Modus, zu dem er zurückkehrt; sonst gilt der
Vertrauensanker des Geräts.

Die Arbeitsordner liegen neben dem Installationsordner. Wird mit `-InstallFolder` ein anderer Ordner gewählt, darf der Ordner darüber
für normale Nutzer nicht beschreibbar sein. `-InstallFolder` muss ein vollständiger Pfad sein (Laufwerksbuchstabe und Backslash oder ein
UNC-Pfad); bei allem anderen brechen `Install.ps1` und `Uninstall.ps1` ab. Beide brechen außerdem vor jeder Änderung ab, wenn der Ordner
eine Laufwerks- oder Freigabewurzel ist, der Windows-Ordner oder ein Ordner darunter, Programme, Programme (x86) oder ProgramData, wenn der
Pfad `.`- oder `..`-Abschnitte, `/` oder einen Gerätepräfix (`\\?\`, `\\.\`) enthält, oder wenn der Ordner schon mit anderem Inhalt als SelfX
existiert. Angenommen wird ein Ordner, der noch nicht existiert, leer ist, SelfX enthält, einen Arbeitsordner eines Updates neben sich hat
oder unter „Apps & Features“ genannt ist. Einen Ordner mit anderem Inhalt vorher leeren. Der Löschcode folgt keiner Junction: Eine Junction im Installationsordner wandert mit dem
Rest und wird als Verweis entfernt, ihr Ziel bleibt. Ein Link, der schon vor dem Update im Installationsordner lag, macht
`SelfXService.UpdateOld` unsicher: Nach einem abgebrochenen Update wird dieser Ordner verworfen, die Version von vorher kommt also nicht
zurück (eine solche Installation lehnt der Dienst ohnehin ab).

Ein SelfX-Fenster, das offen war, wird nach dem Update nicht wieder geöffnet. Das Statussymbol, das der Installer wieder
startet (als SYSTEM in jeder aktiven Sitzung), sagt jedem Nutzer einmal in einem kurzen Hinweis, dass SelfX Service
aktualisiert wurde (Einzelheiten im Konfigurationsleitfaden, Abschnitt *Hinweis nach einem Update*); keiner, wenn
für den Nutzer noch nichts gespeichert ist (ein Nutzer, der SelfX nie benutzt hat; die Deinstallation lässt die Einstellungen
der Nutzer stehen, der Hinweis kann also auch nach einer Deinstallation und Neuinstallation kommen). Bei einer manuellen Installation startet das Symbol bei der nächsten Anmeldung und zeigt
den Hinweis dann.

**Umzug aus den bisherigen Ordnern.** Bis 3.1.2 lag das Programm in `%ProgramFiles%\SelfX` und die Daten in `%ProgramData%\SelfX`. Das
Update installiert nach `%ProgramFiles%\SelfXService` und lässt die bisherigen Dateien in Ruhe, bis es `SelfXService.UpdateDone` gibt. Auf dem
Rückweg trägt es die bisherige Version an ihrem Platz wieder ein. Solange es läuft, hält es auch die Sperre `SelfX.InstallLock`, damit kein
Paket einer älteren Version gleichzeitig läuft. Am Ende entfernt es dort nur, was nachweislich zu SelfX gehört:

- `App`, `Config` und `System` in `%ProgramFiles%\SelfX`, jeweils nur mit der eigenen Dateiliste. Andere Dateien bleiben, und der Ordner
  verschwindet nur, wenn er leer ist.
- `Reports`, `Cache` und `Inventory` in `%ProgramData%\SelfX`, nur solange der Ordner SYSTEM oder den Administratoren gehört und sonst niemand
  ein Recht darauf hat. Die Protokolle bleiben dort als Archiv.

Ein Fehler beim Aufräumen ist eine Zeile in `Install.log` und kein Fehler der Installation; das nächste vollständige Paket versucht es erneut.

**Lizenztexte auf dem Gerät.** `%ProgramFiles%\SelfXService\App\Licenses` enthält die Lizenztexte von SelfX (`LICENSE.md`,
`NOTICE.en.md`, `NOTICE.md`, `THIRD-PARTY-NOTICES.txt`) und des fremden Codes in `SelfXService.exe` und `SelfX.exe` (nativer Starter von .NET mit der
Lizenz und den Drittanbieter-Hinweisen der .NET-Laufzeit und der Microsoft .NET Library License, `System.ServiceProcess.ServiceController`,
`System.Diagnostics.EventLog`). Sie sind Code-Dateien, stehen in
`SelfX.Code.json` und gehören zur `.intunewin`. Das Konfigurationspaket trägt dieselben Texte in seinem Ordner `Licenses`;
`Install.ps1 -ConfigOnly` installiert sie nicht (die Texte des vollständigen Pakets bleiben auf dem Gerät). Das Paket enthält keine fremde DLL und keine Windows-SDK-Projektion.

**Aufbau des Pakets.** Das Paket hat die Ordner `App` und `Config` statt
`Sources`; baue es mit `tools\New-SelfXIntuneWin.ps1` (im Repository bleibt der Ordner
`Sources`).

### Protokolle

| Protokoll | Ort | Wer liest |
|---|---|---|
| Installation | `%ProgramData%\SelfXService\Logs\Install.log` | Administratoren, SYSTEM |
| Dienst (Prüfspur) | `%ProgramData%\SelfXService\Logs\SelfXService.log` (rotiert bei 5 MB, behält `.old`, `.2.old`, `.3.old`) | Administratoren, SYSTEM |
| Dienst (Anfragen) | `%ProgramData%\SelfXService\Logs\SelfXService.Requests.log` (rotiert bei 5 MB, behält `.old`, `.2.old`, `.3.old`) | Administratoren, SYSTEM |
| Skripte | `%ProgramData%\SelfXService\Logs` (eine Datei pro Skript und Tag) | Administratoren, SYSTEM |
| Fenster, Statussymbol, Nutzeraktionen | `%ProgramData%\SelfXService\Logs\Users\<SID>` (auf dem Terminalserver `%LOCALAPPDATA%\SelfX\Logs`, siehe [Konfiguration](Configuration.md#terminal-server-log-place)) | jeder Nutzer nur den eigenen Ordner |

Beide Dienstprotokolle haben einen Eintrag pro Zeile, vorne Datum und Uhrzeit. `SelfXService.log` ist die Prüfspur: Zeilen des
Dienstes, die Start- und Endzeile jeder Aktion und die Probleme der Prüfungen vor einem Start. Unter der Endzeile einer Aktion
stehen höchstens 8 Zeilen und 256 Zeichen der Ausgabe des Skripts; ist die Ausgabe länger, folgt die Zeile
`[output shortened; the whole output of run <Vorgangsnummer> is in SelfXService.Requests.log]`. `SelfXService.Requests.log` enthält
die Ablehnungen und Fehler von Anfragen (höchstens 20 Zeilen je Minute, der Rest in einer Zeile gezählt), die Statusprüfungen des
Fensters und die ganze Ausgabe jeder Aktion (Standardausgabe und Fehler, höchstens 20.000 Zeichen) unter
`Output of run <Vorgangsnummer> of '<Skript>' for <SID>: <n> characters.`, eine eingerückte Zeile pro Ausgabezeile. Ein Nutzer kann
höchstens 20 Aktionen als SYSTEM je Stunde starten (dann `BUSY`, Grundcode R39), jedes Problem der Prüfungen vor einem Start (R21 bis
R30, R32, R42, R43) kommt höchstens einmal je Code und Stunde in `SelfXService.log`, und beide Grenzen gelten über einen Neustart hinweg
(`%ProgramData%\SelfXService\Cache\AuditLimits.json`), so dass kein Nutzer die Start- und Endzeilen von Aktionen in kurzer Zeit aus
`SelfXService.log` hinausschieben kann (Details: [Architektur](Architecture.md#two-service-logs)). Eine Datei der Prüfung, die ein
anderes Programm offen hält, ist R40, eine Zeile in `SelfXService.Requests.log`. Der
Dienst startet jeden PowerShell-7-Kindprozess mit `NO_COLOR=1` und ohne
geerbtes `TERM`, `COLORTERM`, `FORCE_COLOR` oder `CLICOLOR_FORCE`; die eigene Ausgabe von PowerShell (Fehler,
Warnungen, Formatierung) ist damit Klartext. Ein Programm, das ein Skript startet, erbt `NO_COLOR` ebenfalls, aber nur eines,
das es beachtet, schreibt ohne Farbe; die Farbcodes jedes anderen erscheinen als `?[...`. Jede Zeile wird weiterhin
gesäubert (Steuerzeichen und Unicode-Zeilentrenner werden zu `?`) und bei 1.000 Zeichen gekürzt, damit keine Ausgabe wie ein
eigener Eintrag aussieht. Gekürzte Ausgabe endet mit `[output cut at 20000 characters]`. Text aus einer
Anfrage bleibt eine Zeile mit höchstens 600 Zeichen. Die Statusdaten eines erfolgreichen
Gerätestatus-Laufs werden nicht ins Protokoll kopiert. Hält ein vom Skript gestarteter Prozess die
Ausgabe nach dem Ende von PowerShell offen, wartet der Dienst höchstens 10 Sekunden, protokolliert
`Output of '<Skript>' is still open ...`, behält die bis dahin gelesene Ausgabe und meldet den
Exitcode des Skripts; der Aktionsplatz ist danach wieder frei. Eine Datei mit 5 MB von `SelfXService.Requests.log` fasst etwa 240
Läufe mit den vollen 20.000 Zeichen Ausgabe (weniger bei Text außerhalb von ASCII) und sehr viel
mehr gewöhnliche Läufe; eine Datei von `SelfXService.log` fasst etwa 5.000 Läufe.

Dateien, die älter sind als `Log_Retention_Days` (Standard 90), werden automatisch gelöscht
(siehe [Protokolle und Aufbewahrung](Configuration.md#protokolle-und-aufbewahrung)).

### Windows-Ereignisprotokoll

Der Dienst schreibt seine Ereignisse in ein eigenes Protokoll **SelfX** (Ereignisanzeige:
*Anwendungs- und Dienstprotokolle* > *SelfX*, Quelle `SelfXService`), damit Defender for
Endpoint, Intune oder ein SIEM sie auswerten können. `Install.ps1` legt das Protokoll an (höchstens
20 MB, wenn es voll ist, werden die ältesten Einträge überschrieben); `Uninstall.ps1` entfernt es. Nur SYSTEM und
Administratoren können hineinschreiben; ein anderes Programm eines Benutzers kann also keine Ereignisse unter dem Namen von SelfX ablegen. Lässt sich
das Protokoll nicht anlegen, läuft die Installation mit einer Warnung in `Install.log` weiter; der
Dienst schreibt dann nur seine zwei Protokolle `SelfXService.log` und `SelfXService.Requests.log`.

Wie das Protokoll Anwendung kann jeder angemeldete Nutzer das Protokoll lesen. Deshalb enthalten
die Einträge keine Anfragetexte, keine Nutzernamen, keine Pfade aus Nutzerprofilen und keine
Detailtexte der Gerätestatus-Prüfungen. Die SID des Nutzers, der eine Aktion gestartet hat, steht
nur darin, wenn in `Tool_Config.xml` `EventLog_CallerSid` = `True` gesetzt ist (Standard `False`,
siehe [Konfiguration](Configuration.md#protokolle-und-aufbewahrung)). Jedes Feld wird bereinigt
(Steuerzeichen entfernt, `%` wird `_`) und gekürzt (Feld 1 auf 800, die übrigen Felder auf 256
Zeichen); ein leeres Feld ist `-`.

Begrenzung je Ereignis-ID: Sicherheitsereignisse (4001-4008) höchstens 10 Einträge in 10 Minuten,
Betriebsereignisse (4010-4014, 4016, 4017, 4024, 4025) höchstens 20 Einträge je Minute (Ereignis 4015 schreibt das Reparaturskript selbst, höchstens einmal je Wartezeit der Reparatur). Danach meldet 4099 die Zahl der
ausgelassenen Einträge, etwa 15 Sekunden nach dem Ende des Zeitfensters, auch wenn kein weiteres Ereignis dieser
ID folgt. Beim Stoppen des Dienstes (auch bei einem Neustart oder wenn Windows herunterfährt) schreibt er 4099 sofort
für jedes Zeitfenster, das noch eine Zahl hat; ein Eintrag, der während des Stoppens begrenzt wird, bekommt ein zweites
4099 dieser ID (die Summe ist die Zahl der ausgelassenen). Jede Zahl wird einmal gemeldet. Beim Herunterfahren von
Windows ist die Meldung nicht garantiert: Windows gibt Diensten nur kurz Zeit zum Beenden und hat das
Ereignisprotokoll unter Umständen schon beendet. Auf Windows 11 und auf einem Terminalserver entstehen dieselben Ereignisse.
Jede abgelehnte Anfrage zählt für 4002 und 4099, auch wenn `SelfXService.Requests.log` ihre Zeile auslässt: Das Log hält höchstens
20 abgelehnte Anfragen je Minute fest und nennt den Rest in einer Zeile (`Rate limit: n further rejected request(s) ...`),
spätestens etwa 15 Sekunden nach dieser Minute und beim Stoppen des Dienstes.

| ID | Stufe | Bedeutung |
|---|---|---|
| 4001 | Fehler | Der Pipe-Name gehört schon einem anderen Prozess. Der Dienst nimmt Verbindungen auf einem Ersatznamen an und veröffentlicht ihn in `HKLM\SOFTWARE\SelfX\Service` (siehe [Architektur](Architecture.md#pipe-protokoll)); Fenster und Status-Symbole, die ihn nicht lesen, erreichen den Dienst erst nach einem Neustart. Lässt sich auch kein Ersatzname anlegen, nimmt der Dienst keine Verbindungen an und versucht es jede Sekunde neu. Das SelfX-Log nennt beide Namen. |
| 4002 | Warnung | Eine Anfrage oder Verbindung wurde abgelehnt (ungültig, nicht erlaubt, Begrenzung). |
| 4003 | Warnung | PowerShell 7 ist nicht gegen Änderungen durch Nutzer geschützt, nicht wie erwartet von Microsoft signiert, oder `pwsh.exe` lässt sich für die Signaturprüfung nicht öffnen (zum Beispiel weil ein anderes Programm es hält); Aktionen als SYSTEM werden nicht gestartet. Der Text nennt den Grund. |
| 4004 | Fehler | `%ProgramData%\SelfXService` ist nicht geschützt (Verknüpfung, fremder Besitzer oder ein Änderungsrecht für ein anderes Konto); der Dienst schreibt dort nichts, bis ein Administrator es repariert: das Recht des anderen Kontos von Hand entfernen; bei einer Verknüpfung oder einem fremden Besitzer SelfX neu installieren. |
| 4005 | Fehler | Installierte Skripte oder Konfigurationen stimmen nicht mit `SelfX.Code.json` und `SelfX.Config.json` überein; der Dienst startet nichts. Mit `Service_FileCheck` = `Audit` nur eine Warnung. Auch mit eigenem Text (*The SelfX installation folder or a file in it can be changed by normal users, its private copy for SYSTEM can be opened by them, or its rights cannot be read ...*), wenn eine andere Identität als SYSTEM, Administratoren und TrustedInstaller den Installationsordner, `App`, `Config` oder einen Eintrag darunter ändern darf, etwas in der privaten Kopie `System` öffnen darf oder die Rechte sich nicht lesen lassen: dann immer ein Fehler, auch mit `Audit` und in beiden Vertrauensmodi. Das SelfX-Protokoll nennt Ordner oder Datei und die SID. |
| 4006 | Fehler | Der Vertrauensanker `HKLM\SOFTWARE\SelfX\Trust` fehlt, ist ungültig oder kann von einer anderen Identität als SYSTEM und Administratoren geändert werden; der Dienst startet nichts. SelfX neu installieren. |
| 4007 | Fehler | Vertrauensmodus Signatur: Ein installiertes Skript oder eine Bibliothek hat keine gültige Signatur eines erlaubten Signierers, oder ein signierter Katalog (`SelfX.Code.cat`, `SelfX.Config.cat`) fehlt oder passt nicht; der Dienst startet nichts, auch mit `Service_FileCheck` = `Audit`. Das SelfX-Protokoll nennt Datei und Grund. |
| 4008 | Warnung | Terminalserver (Windows Server, Modus `TerminalServer`): Eine Anfrage für eine Aktion, die nicht als `TerminalServer` = `Show` eingestuft ist, wurde abgelehnt. Das SelfX-Protokoll nennt die Aktion. |
| 4009 | - | Nicht belegt (früher eine Warnung zum Modus; der Modus kommt von Windows). Die ID bleibt frei. |
| 4010 | Information | Eine Aktion wurde als SYSTEM gestartet (auch eine Reparatur einer Gerätestatus-Prüfung). |
| 4011 | Information | Eine Aktion als SYSTEM endete mit Exitcode 0. |
| 4012 | Warnung / Fehler | Eine Aktion als SYSTEM ist fehlgeschlagen: Warnung bei einem Exitcode ungleich 0, Fehler bei Zeitüberschreitung oder wenn PowerShell 7 nicht gestartet werden konnte. |
| 4013 | Warnung | Eine Zeile des Gerätestatus hat auf *Fehler* gewechselt. Der Dienst hält den Status der gemeldeten Zeilen in `ProgramData\SelfXService\Cache\Health.reported.json` fest (Art, Name und Status; nur SYSTEM und Administratoren) und übernimmt die Datei beim nächsten Start, wenn sie höchstens 24 Stunden alt ist: Eine Zeile, die er vor dem Neustart gemeldet hat, meldet er nicht erneut. Ohne diese Datei oder wenn sie älter ist, meldet die erste Prüfung nach dem Start jede Zeile auf *Fehler* einmal. Eine Zeile, deren Ereignis die Drosselung ausgelassen hat oder das sich nicht schreiben ließ, gilt als nicht gemeldet und wird bei der nächsten Prüfung gemeldet. |
| 4014 | Warnung | Eine Intune-App (Win32-App der Intune Management Extension) hat im lokalen Cache der Intune Management Extension auf *fehlgeschlagen* gewechselt. Geschrieben nach einer Prüfung des Gerätestatus, nur wenn die App vorher nicht fehlgeschlagen war. Der Dienst hält den letzten Zustand je App in `ProgramData\SelfXService\Cache\Apps.reported.json` fest (nur App-ID und Zustand; nur SYSTEM und Administratoren) und übernimmt die Datei beim nächsten Start, wenn sie höchstens 24 Stunden alt ist: Eine App, die weiter fehlschlägt, meldet er nach einem Neustart nicht erneut. Ohne diese Datei, oder wenn sie älter ist, meldet die erste Prüfung nach dem Start jede fehlgeschlagene App einmal. Eine App, deren Ereignis die Drosselung ausgelassen hat oder das nicht geschrieben werden konnte, gilt als nicht gemeldet und wird von der nächsten Prüfung gemeldet. Eine App, die der Cache nicht mehr führt, vergisst der Dienst (die Datei hält höchstens 200 Apps). |
| 4015 | Warnung | Der Neuaufbau der Windows-Suche (`SelfX_Search_ResetIndex.ps1`, SYSTEM) ist fehlgeschlagen, nachdem `LastResetUtc` geschrieben war: `Reset` schlug fehl oder antwortete nicht rechtzeitig (Exitcode 20), oder `WSearch` ließ sich nicht rechtzeitig beenden oder starten (22). Geschrieben vom Skript, nicht vom Dienst; 4012 folgt mit dem Exitcode. |
| 4016 | Information | Der Debug-Modus des Dienstes ist an: Ein Administrator hat `DebugUntilUtc` in `HKLM\SOFTWARE\SelfX\Diagnostics` gesetzt (siehe [Debug-Modus](Configuration.md#debug-mode)). Erneut geschrieben, wenn sich die Endzeit ändert. |
| 4017 | Information | Der Debug-Modus des Dienstes ist aus. |
| 4018 | Warnung | Den Schlüssel `HKLM\SOFTWARE\SelfX\Diagnostics` darf ein anderes Konto als SYSTEM und Administratoren ändern (oder ein solches Konto besitzt ihn); der Debug-Modus bleibt aus. Einmal geschrieben, bis der Schlüssel wieder geschützt ist. |
| 4019 | Warnung | Den Richtlinienschlüssel `HKLM\SOFTWARE\Policies\SelfX` (oder seinen Unterschlüssel `BlockedActions`) darf ein anderes Konto als SYSTEM und Administratoren ändern (oder ein solches Konto besitzt ihn); es gilt keine Richtlinie, auch keine Sperre ([Richtlinien](Policies.md)). Einmal geschrieben, bis der Schlüssel wieder geschützt ist; hat die Drosselung es weggelassen, wird es bei der nächsten Prüfung geschrieben. |
| 4020 | Warnung | Den Dienstschlüssel `HKLM\SOFTWARE\SelfX\Service` darf ein anderes Konto als SYSTEM und Administratoren ändern (oder ein solches Konto besitzt ihn), oder der Dienst kann ihn nicht schreiben; der Dienst veröffentlicht dort seinen Pipe-Namen nicht. Fenster und Status-Symbole nutzen dann den festen Namen. Geschrieben, wenn der Dienst zu lauschen beginnt; SelfX neu installieren repariert den Schlüssel. |
| 4021 | Fehler | Die .NET-Laufzeit, mit der der Dienst läuft (`%ProgramFiles%\dotnet`), darf ein anderes Konto als SYSTEM, Administratoren und TrustedInstaller ändern, enthält eine Verknüpfung, oder ihre Rechte lassen sich nicht lesen; der Dienst startet keine Aktion und keine Prüfung als SYSTEM (Grundcode R43), bis sie wieder geschützt ist. Geprüft beim Start des Dienstes und alle 5 Minuten; geschrieben, wenn sich der Zustand ändert. |
| 4022 | Fehler | Der Dienst wurde für einen neueren Patch der .NET-Laufzeit beendet und ließ sich nicht wieder starten. Geschrieben von `SelfXService.exe /restartservice`. Den Dienst `SelfXService` starten oder das Gerät neu starten. |
| 4023 | Fehler | Der Dienst wurde mit einer Laufzeit gestartet, die er nicht annimmt (kein stabiles 10.0.x ab 10.0.16, zum Beispiel wegen einer Maschinenvariable `DOTNET_ROLL_FORWARD`); er endet mit Exitcode 3. |
| 4024 | Warnung | Windows konnte ein offenes Update in den letzten 30 Tagen seit seinem letzten Erfolg mindestens zweimal nicht installieren (Zeile *Zu installierende Updates*). Geschrieben nach einer Prüfung des Gerätestatus, auch ohne geöffnetes Fenster: einmal je Update und Fehlercode (höchstens 10 Updates und fünf Codes je Update), und erneut, wenn das Update wieder scheitert, nachdem es nicht mehr offen war. Ein einzelner Fehlschlag schreibt nichts, denn Windows versucht es selbst noch einmal. Der Dienst hält in `ProgramData\SelfXService\Cache\Windows.reported.json` fest, was er gemeldet hat (Update-ID und Fehlercodes, Status der Zertifikate; nur SYSTEM und Administratoren). Für einen Neustart und für ein Ereignis, das nicht geschrieben werden konnte, gelten die Regeln von 4014: Ist die Datei beim Start älter als 24 Stunden, zum Beispiel nach einem Wochenende, meldet die erste Prüfung das Problem erneut. |
| 4025 | Warnung | Secure Boot ist an, aber Windows hat die Zertifikate von 2011 noch nicht durch die von 2023 ersetzt (Zeile *Secure-Boot-Zertifikate*). Geschrieben nach einer Prüfung des Gerätestatus, wenn sich Status oder Fehlercode geändert haben; sind die Zertifikate erneuert, wird nichts geschrieben. Dieselbe Datei und dieselben Regeln wie bei 4024. Nicht geschrieben, solange die Zeile abgeschaltet ist (`<SecureBoot Enabled="false" />` oder Richtlinie `Health_SecureBoot`), solange Secure Boot aus ist und wenn Windows keinen bekannten Status meldet. |
| 4099 | Warnung | Weitere Ereignisse einer ID wurden nicht geschrieben (Begrenzung). Geschrieben etwa 15 Sekunden nach dem Ende des Zeitfensters und beim Stoppen des Dienstes für jede noch offene Zahl (beim Herunterfahren von Windows nicht garantiert). |

#### Felder für ein SIEM

Jeder Eintrag trägt seine Werte als getrennte Zeichenfolgen (Einfügezeichenfolgen; in der
XML-Ansicht der Ereignisanzeige `EventData`, in PowerShell `(Get-WinEvent -LogName SelfX).Properties`).
Feld 1 ist immer ein fester englischer Text; die Reihenfolge der Felder ändert sich nicht: Ein neues Feld kommt nur
ans Ende (seit Protokoll 1.3.0 die Vorgangsnummer in 4010-4012). Die Ereignisanzeige zeigt Feld 1 als Beschreibung.

| ID | Feld 1 | Feld 2 | Feld 3 | Feld 4 | Feld 5 | Feld 6 | Feld 7 |
|---|---|---|---|---|---|---|---|
| 4001-4008 | fester Text | - | - | - | - | - | - |
| 4010 | fester Text | Skript (Dateiname aus dem Katalog) | SID des Aufrufers oder `-` | Aufrufer ist erhöhter Administrator: `True` / `False` | Vorgangsnummer | - | - |
| 4011 | fester Text | Skript | Ergebnis: `ExitCode` | Exitcode: `0` | Dauer in Sekunden | SID des Aufrufers oder `-` | Vorgangsnummer |
| 4012 | fester Text | Skript | Ergebnis: `ExitCode`, `Timeout`, `StartError`, `PrivilegeError` (der Dienst konnte `SeLoadDriverPrivilege` nicht aus dem Skript entfernen) oder `ServiceStopped` (der Stopp des Dienstes hat den Lauf beendet; Exitcode `-`) | Exitcode, `-` ohne | Dauer in Sekunden | SID des Aufrufers oder `-` | Vorgangsnummer |
| 4013 | fester Text | Art der Prüfung (`Id` in `Health_Config.xml`, zum Beispiel `Disk`, `Services`) | Name der Zeile (zum Beispiel Laufwerk oder Dienst, kann leer sein = `-`) | vorheriger Status (`OK`, `Pending`, `Unknown` oder `-`, wenn der Dienst keinen Status der Zeile kannte: erste Prüfung ohne `Health.reported.json` oder neue Zeile) | - | - | - |
| 4014 | fester Text | App-ID (GUID der Intune-App, Kleinbuchstaben) | Fehlercode als `0x` und acht Hexadezimalziffern (zum Beispiel `0x87D1041C`) | vorheriger Zustand (`EnforcementState` des Caches, zum Beispiel `2000`, oder `-` bei der ersten Prüfung) | - | - | - |
| 4015 | fester Text | Exitcode (`20` oder `22`) | HRESULT als `0x` und acht Hexadezimalziffern (`0x00000000` bei 22) | Schritt: `Reset`, `Stop` oder `Start` | - | - | - |
| 4016 | fester Text | Endzeit in UTC (`yyyy-MM-ddTHH:mm:ssZ`) | auf 72 Stunden gekappt: `True` / `False` | - | - | - | - |
| 4017 | fester Text | Grund: `Expired`, `Removed`, `Invalid` oder `Unsafe` | - | - | - | - | - |
| 4018 | fester Text | - | - | - | - | - | - |
| 4019 | fester Text | - | - | - | - | - | - |
| 4020 | fester Text | - | - | - | - | - | - |
| 4021-4023 | fester Text | - | - | - | - | - | - |
| 4024 | fester Text | KB-Nummer (zum Beispiel `KB5143579`, oder `-` bei einem Update ohne Nummer, etwa einem Treiber) | Fehlercode des letzten Versuchs als `0x` und acht Hexadezimalziffern (zum Beispiel `0x800F081F`) | Zahl der gescheiterten Versuche | Update-ID (GUID des Updates in Windows Update, Kleinbuchstaben) | - | - |
| 4025 | fester Text | Status, wie Windows ihn meldet: `NotStarted` oder `InProgress` | Fehlercode als `0x` und acht Hexadezimalziffern oder `-` ohne Fehler | ID des Ereignisses, das Windows zu dem Fehler ins Protokoll *System* geschrieben hat (zum Beispiel `1795`), oder `-` | vorheriger Status (`NotStarted`, `InProgress`, `Updated` oder `-`, wenn der Dienst keinen kannte) | - | - |
| 4099 | fester Text | begrenzte Ereignis-ID (zum Beispiel `4002`) | Zahl der ausgelassenen Einträge in diesem Zeitfenster | - | - | - | - |

Die Vorgangsnummer (8 Zeichen wie `K7M2QX4P`) ist derselbe Wert wie in der Start- und Endzeile von `SelfXService.log`,
in jeder Zeile des Skriptlogs (`[Run <Vorgangsnummer>]`), in der Antwort an das Fenster und im Ticket, das aus dem Ergebnis des Laufs geöffnet wird (siehe [Architektur](Architecture.md#pipe-protokoll); was sie ist und wie du sie nutzt: [Vorgangsnummer](Configuration.md#vorgangsnummer)). 4010 und das
zugehörige 4011 oder 4012 tragen dieselbe Nummer; `-`, wenn es keine gibt. Eine Abfrage auf 4012, die Feld 7 liest,
findet den Lauf im Log.

Beispiel (PowerShell, als Administrator oder Nutzer):
`Get-WinEvent -FilterHashtable @{ LogName = 'SelfX'; Id = 4012 } | ForEach-Object { $_.Properties[1].Value }`
listet die Skripte der fehlgeschlagenen Aktionen.

Ereignis 4014 nimmt seine Werte nur aus der eigenen Lesung des Dienstes im lokalen Cache der
Intune Management Extension (`HKLM\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps`, nur
lesend): kein App-Name, kein Nutzer, kein Detailtext, nichts, was ein Client geschickt hat. Ein
Eintrag ohne gültigen Fehlercode oder mit einer ID, die keine GUID ist, wird nicht geschrieben. Die
Zeile `Applications` selbst bekommt weiterhin 4013.

Die Ereignisse 4024 und 4025 kommen aus dem, was Windows auf dem Gerät speichert (Updateverlauf, Registry), gelesen von der
Prüfung des Gerätestatus als SYSTEM: kein Titel eines Updates, kein Nutzer, kein Detailtext. Ihre Zeilen stehen auf *Bald erledigen*,
nie auf *Fehler*, deshalb nennt 4013 sie nicht.

### Die Dateilisten `SelfX.Code.json` und `SelfX.Config.json`

Der Paketbau schreibt den SHA256 jeder installierten Datei in eine von zwei Listen.
`SelfX.Code.json` enthält die Programme, Bibliotheken sowie die Skripte, Sprachdateien und Bilder
des Projekts; `SelfX.Config.json` enthält die Einstellungsdateien, alles unter `Branding` und deine
eigenen Skripte und Sprachdateien. Jede Datei steht in genau einer Liste; eine Datei in beiden
Listen, in keiner oder in der falschen Liste wird abgelehnt. Die Listen werden bei jedem Bau neu
erzeugt; du musst nichts von Hand pflegen. Ein geändertes Firmenlogo ändert nur
`SelfX.Config.json`.

- `Install.ps1` prüft vor und nach dem Kopieren, dass jede Datei zur Liste passt und keine
  Datei ohne Eintrag im Paket liegt.
- Der Dienst prüft vor **jedem** Start (Aktion, Gesundheitsprüfung, Hintergrundprüfung), dass
  alle gelisteten Dateien unverändert sind, dass keine Datei ohne Eintrag im Ordner liegt und
  dass keine Verknüpfung im Weg ist. Bei einer Abweichung startet er nichts und schreibt
  Ereignis 4005.
- Vor der Dateiprüfung prüft der Dienst die Rechte der Installation: Nur SYSTEM, Administratoren
  und TrustedInstaller dürfen den Installationsordner, `App`, `Config` und jede Datei und jeden
  Ordner darunter ändern, und niemand sonst darf einen Ordner darüber entfernen oder übernehmen
  (dieselbe Regel wie bei PowerShell 7). In der privaten Kopie `System`, aus der der Dienst liest und
  startet, darf keine andere Identität irgendein Recht haben, kein Eintrag darf ein Link sein, und der
  Besitzer muss SYSTEM oder Administratoren sein. Sonst startet er nichts und schreibt Ereignis 4005 mit
  eigenem Text, auch mit `Service_FileCheck` = `Audit` und in beiden Vertrauensmodi. Fehlt `Config`
  kurz (Update mit dem Konfigurationspaket) oder fehlt `System`, startet er nichts und schreibt nur das SelfX-Protokoll.
  `Install.ps1` setzt diese Rechte bei jeder vollständigen Installation und entfernt Regeln anderer
  Identitäten auf dem Installationsordner, `App` und `Config`.
- Davor liest der Dienst den Vertrauensanker, den `Install.ps1` geschrieben hat (Ereignis 4006,
  wenn er fehlt, ungültig oder nicht geschützt ist). Ein mit `-TrustedSigner` installiertes Gerät
  prüft vor jedem Start zusätzlich Signaturen: die zwei Listen gegen die signierten Kataloge, jedes
  gelistete Skript und jede Bibliothek über die eingebettete Signatur, die Einstellungsdateien gegen
  `SelfX.Config.cat` (Ereignis 4007). Die geprüften Dateien bleiben geöffnet und damit unveränderbar,
  bis das Skript beendet ist. Die Sperrprüfung nutzt nur den lokalen Zwischenspeicher, der Dienst
  wartet also auf einem Gerät ohne Netz nicht
  ([Architektur](Architecture.md#der-modus-signatur-im-dienst)).
- Für den ersten Rollout kannst du `Service_FileCheck` auf `Audit` stellen (nur
  protokollieren).
- Die Bibliotheken `Audio\SelfXAudio.dll`
  (Aktion „Kein Ton an diesem PC“), `Disturb\SelfXDisturb.dll` (Hinweis vor störenden Aktionen) und `Native\SelfXNative.dll`
  (Taskleisten-Kennung des Fensters, Symbol-Handles des Status-Symbols, Prüfung, dass die Pipe zum Dienst gehört, DPI des UI-Threads, Mica und Rahmen des Fensters) werden zusätzlich **beim Laden** geprüft und dabei
  geöffnet gehalten, damit sie nicht zwischen Prüfung und Laden ersetzt werden können.
- Grenze: Die Prüfung erkennt Unfälle (defektes oder halbes Update) und eine ausgetauschte
  `SelfX.exe`, aber keinen Angreifer mit Administratorrechten. Dagegen helfen die
  Ordnerrechte und App Control.

Welche Datei zu welcher Klasse gehört, die Aufteilung in eine Code-Liste und eine
Konfigurationsliste sowie die geplanten Vertrauensmodi beschreibt die [Architektur](Architecture.md).

### Ausführungsrichtlinie `-ExecutionPolicy Bypass`

Dienst, Starter, Fenster, Statussymbol und Gesundheitsprüfung starten PowerShell mit
`-ExecutionPolicy Bypass`. Das ist gewollt: Die Skripte liegen im geschützten
Installationsordner, und die Ausführungsrichtlinie ist ohnehin keine Sicherheitsgrenze.
Schutz bieten die Dateiliste und App Control.

Erzwingt deine Gruppenrichtlinie `AllSigned`, hat `Bypass` keine Wirkung. Signiere dann
alle SelfX-Skripte (die Dateien in `Sources`, alle Prüf- und Aktionsskripte, auch
`Collect-DeviceLogs.ps1`) mit einem vertrauenswürdigen Codesignatur-Zertifikat. Ein eigenes
Signaturkonzept gibt es nicht.

### Rechte des Dienstes

Der Dienst läuft als LocalSystem. `Install.ps1` begrenzt sein Token mit `sc.exe privs` auf die
nötigen Rechte (`Service_Privileges` = `Restricted`, Standard). Gefährliche Rechte wie
`SeTcbPrivilege`, `SeDebugPrivilege`, `SeCreateTokenPrivilege` und `SeSecurityPrivilege` hat der
Dienst dann nicht.

| Recht | Wofür |
|---|---|
| `SeChangeNotifyPrivilege` | jeder Prozess |
| `SeImpersonatePrivilege` | Pipe-Client prüfen |
| `SeCreateGlobalPrivilege` | globale Objekte des Dienstes |
| `SeShutdownPrivilege` | Aktion Neustart |
| `SeSystemtimePrivilege` | Zeit synchronisieren |
| `SeBackupPrivilege`, `SeRestorePrivilege`, `SeTakeOwnershipPrivilege` | Dateireparaturen (zum Beispiel Spooler) |
| `SeManageVolumePrivilege` | Datenträgerprüfung |
| `SeLoadDriverPrivilege` | Netzwerkadapter neu starten (ohne dieses Recht verweigert Windows den Neustart eines Netzwerkadapters); nur `SelfX_Device_AirePlaneMode.ps1` behält es |

Der Dienst entfernt `SeLoadDriverPrivilege` direkt nach dem Start dauerhaft aus jedem anderen
Skript, das er startet. Im Token des Dienstes ist das Recht vorhanden, aber nicht aktiviert; ein
Skript müsste es also erst selbst einschalten. Klappt das Entfernen nicht, beendet der Dienst das
Skript, und die Aktion scheitert (Ereignis 4012 mit dem Ergebnis `PrivilegeError`).

Prüfen: `sc.exe qprivs SelfXService`. Schlägt das Setzen fehl, meldet `Install.ps1` nur eine
Warnung (Autopilot scheitert nie daran). `Service_Privileges` = `Default` lässt alle Rechte
und ist nur für die Fehlersuche gedacht. Teste vor der Verteilung jede System-Aktion
einmal auf einem Testgerät.

## Fehlerbehebung

| Meldung oder Lage | Bedeutung und Lösung |
|---|---|
| Installation endet mit Exitcode 1618 | Vorübergehend: Ein anderer Lauf von `Install.ps1` läuft (zum Beispiel Intune und ein Lauf von Hand), ein Ordner von SelfX ist in Benutzung (eine Datei darin ist offen, zum Beispiel ein Skript einer laufenden Aktion oder eine `SelfX.exe`, die noch läuft), der Dienst stoppt nicht binnen 60 Sekunden (zum Beispiel hängt eine Aktion des Dienstes) oder bleibt registriert, oder Dateien bleiben bei der Deinstallation in Benutzung, oder die .NET 10 Runtime fehlt oder ist zu alt (die Ausgabe nennt die Mindestversion; installiere sie, [3.3](#33-net-10-runtime-als-eigene-win32-app)). Nichts wurde geändert, oder die Version von vorher läuft wieder. Intune versucht es drei Mal im Abstand von fünf Minuten erneut. Bleibt es dabei: das Programm schließen, das die Datei hält (die Meldung nennt den Ordner), oder das Gerät neu starten. Hat der Lauf ein unterbrochenes Update fortgesetzt, schließt der nächste Versuch dessen Rückweg ab. |
| Installation endet mit Exitcode 1 | Für einen Fehler nach dem Start des Protokolls nennt die letzte Zeile von `Install.log` den Grund; die Prüfungen davor (Signatur, Hash, Dateilisten, Windows-Version, Rechte, `-InstallFolder`) schreiben kein Log, zum Lesen ihres Texts den Installationsbefehl in einer Konsole mit erhöhten Rechten ausführen. Die bisherige Installation bleibt unverändert oder kommt zurück, wenn das Update nach dem Tausch scheiterte (`The update failed, the version of before was put back and runs again: …`). |
| `The update failed (…) and the way back did not finish (…)` | Selten: Auch der Rückweg scheiterte (zum Beispiel ein Dienst, den Windows zum Löschen markiert hält, oder eine Datei, die ein anderes Programm sperrt). Die Meldung sagt, ob die Dateien von vorher schon wieder im Installationsordner liegen oder noch in `%ProgramFiles%\SelfXService.UpdateOld`. Das Paket erneut ausführen (Intune macht das von selbst, die Erkennung meldet „nicht installiert“); es schließt zuerst den Rückweg ab. Bleibt der Dienst zum Löschen markiert, vorher die Dienste-Konsole schließen oder das Gerät neu starten. |
| `Work folders of an interrupted update found: …` in `Install.log` | Ein früherer Lauf stoppte mittendrin (Strom weg, beendete Aufgabe). `RolledBack`: Erst kam die Version von vorher zurück, dann wurde das Paket installiert. `Completed`: Der frühere Lauf war vollständig, nur die Arbeitsordner wurden entfernt. `Discarded`: Ein Arbeitsordner, den der Installer nicht angelegt hat, wurde entfernt, ohne ihn zu benutzen. Nichts zu tun. |
| `Trust mode Signature: … have no valid signature of an allowed signer` | Ein Programm oder Skript des Pakets ist nicht signiert, wurde nach dem Signieren geändert, ist von einem Zertifikat signiert, das nicht in `-TrustedSigner` steht, oder seine Zertifikatskette ist auf dem Gerät nicht vertrauenswürdig (Grund in Klammern: `NotSigned`, `HashMismatch`, `SignerNotAllowed`, `NotTrusted`). Diese Meldung steht nicht in `Install.log`: zum Lesen den Installationsbefehl in einer Konsole mit erhöhten Rechten ausführen. |
| `The package is signed … but -TrustedSigner was not given` | Ein signiertes Paket wurde ohne `-TrustedSigner` installiert. Den Parameter im Installationsbefehl ergänzen. |
| Intune erkennt ein Update nicht | Du hast nicht das Erkennungsskript dieser Version hochgeladen. Lade `build\SelfX-Service-<Version>.Detection.ps1` hoch, nicht eine Kopie aus dem Repository. |
| Defender blockiert ein SelfX-Programm (Defender-Benachrichtigung, Ereignis 1121 für die Regel `01443614-cd74-433a-b99e-2ecdc07bfc25`) | Die ASR-Regel für ausführbare Dateien hat gegen die Datei entschieden. Finde die Datei mit `tools\Get-SelfXAsrEvents.ps1` und folge [Defender ASR: Regel für ausführbare Dateien](#defender-asr-regel-für-ausführbare-dateien). |
| Der Dienst startet nicht, oder `SelfX.exe` endet sofort ohne Fenster | Die .NET 10 Runtime wurde entfernt oder ist zu alt. Installiere sie neu ([3.3](#33-net-10-runtime-als-eigene-win32-app)) und starte das Gerät neu. `Detection.ps1` meldet SelfX als nicht installiert, deshalb bringt Intune es zusammen mit seiner Abhängigkeit zurück. |
| SelfX startet keine Aktion | PowerShell 7 fehlt oder ist zu alt (Warnung im `Install.log`). Aktuelle PowerShell 7 installieren ([3.2](#32-powershell-7-als-eigene-win32-app))). |

## Checkliste für die Bereitstellung

1. Konfiguration angepasst (Branding, Support-Kontakte, Funktionen) und alle XML-Dateien
   gültig.
2. `Version.txt` und `$ExpectedVersion` sind gleich und neu; Verlauf in `Detection.ps1`
   ergänzt.
3. Alle Tests laufen ohne Fehler.
4. Release-Archiv geladen und SHA256 geprüft, AppLocker-Regeln ersetzt (falls genutzt).
5. Paket gebaut; `.intunewin` **und** `…Detection.ps1` aus `build` verwendet.
6. Die .NET 10 Runtime (x64) und PowerShell 7 als Win32-Apps und als Abhängigkeiten eingerichtet, für beide Microsoft Update oder WSUS
   an; Voraussetzungsregel Windows 11 25H2 gesetzt; keine der drei Apps blockiert die ESP.
7. Auf einem Testgerät geprüft (Neuinstallation, Update, Deinstallation, Standardnutzer,
   Autopilot; nutzt dein Mandant die ASR-Regel für ausführbare Dateien, auch deren Ereignisse:
   [Defender ASR](#defender-asr-regel-für-ausführbare-dateien)).
8. Erst mit einer Pilotgruppe verteilen, dann breit.
