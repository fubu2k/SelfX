# Hinweise zu Urheberschaft und Lizenzen

Stand: 05.12.2026. Dieses Repository ist ein Fork von SelfX (nur das Paket SelfX Service). Die Lizenzdatei
[LICENSE.md](LICENSE.md) enthält den Text und die ursprüngliche Copyright-Zeile des ursprünglichen Projekts (MIT-Lizenz) unverändert,
ergänzt um die Copyright-Zeile für die Änderungen in diesem Fork. Dieser Hinweis ergänzt sie, ersetzt sie aber nicht.

Die Lizenz von SelfX Service steht in [LICENSE.md](LICENSE.md). Die Lizenzen der Teile anderer Hersteller im Paket stehen
mit ihren Texten in [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt) (englisch).

Die aktuelle Version von SelfX Service, ihr Quellcode und ihre Releases stammen aus [fubu2k/SelfX](https://github.com/fubu2k/SelfX)
(https://github.com/fubu2k/SelfX, Releases: https://github.com/fubu2k/SelfX/releases).

## Herkunft

| Teil | Urheber / Quelle | Lizenz |
|------|------------------|--------|
| SelfX (Idee, WPF-Oberfläche, XML-Aktionskatalog, Skripte zur Fehlerbehebung) | Damien Van Robaeys, [damienvanrobaeys/SelfX](https://github.com/damienvanrobaeys/SelfX), vorgestellt auf [Syst & Deploy (August 2022)](https://www.systanddeploy.com/2022/08/selfx-tool-allowing-users-to-solve.html) | MIT laut seinem Repository (`LICENSE.md`, hinzugefügt am 21.05.2024). Der Blogbeitrag nennt keine Lizenz. |
| SelfX Service (Dienst, Installer, Health-Prüfungen, Tests, Doku) | Wolfgang Baeck, [wbaeck/SelfX](https://github.com/wbaeck/SelfX), Fork von damienvanrobaeys/SelfX | Sein README verweist auf die Lizenz des Originalprojekts in `LICENSE.md`; eine eigene Lizenzdatei für seine Ergänzungen gibt es dort nicht. |
| Änderungen in diesem Fork (Sicherheitshärtung, .NET-10-Dienst, PowerShell-7-Umstellung, Tests, CI, Doku) | fubu2k, [fubu2k/SelfX](https://github.com/fubu2k/SelfX), mit Unterstützung von Claude Code (Anthropic) | Copyright (c) 2026 fubu2k, lizenziert unter der MIT-Lizenz (Text in [LICENSE.md](LICENSE.md)). |

## Weitere Quellen

- **System Information Tool** von Jannik Reinhard
  ([JayRHa/windows-system-information](https://github.com/JayRHa/windows-system-information), MIT-Lizenz,
  Copyright (c) 2026 Jannik Reinhard): Idee und Datenpunkte der Seite „Systeminformationen“.
  Ein Vergleich am 22.11.2026 (Stand seines Repositorys: Commit `00c5220`, 14.10.2026) ergab keinen übernommenen
  Programmcode: keine identischen Funktionsnamen, keine identischen fachlichen Codezeilen (nur allgemeine
  Schlüsselwörter und XAML-Rahmen) und keine Übernahme seiner Skripte. Gleich sind nur öffentliche Windows-Datenquellen
  (zum Beispiel die Klassen `Win32_ComputerSystem` und `Win32_OperatingSystem`, der Registrypfad der MDM-Konten und das
  `intunemanagementextension://`-Protokoll). Die Nennung erfolgt als Quellenangabe, nicht weil sie die MIT-Lizenz hier
  verlangt. Wird künftig Code von dort übernommen, muss sein MIT-Hinweis vollständig hierher.
- **Microsoft Win32 Content Prep Tool**: gehört nicht zu diesem Repository. `tools\New-SelfXIntuneWin.ps1` lädt es nicht
  mit, prüft aber vor der Verwendung die Authenticode-Signatur von Microsoft.

## Fremdkomponenten im Paket

Das Paket liefert keine fremde DLL mit. Fremder Code steckt nur in den beiden Single-File-Programmen
`SelfXService.exe` und `SelfX.exe`. Die Bibliotheken in `App\Audio`, `App\Disturb`, `App\Native` und `App\Search` sowie
`SelfXSessionStarter.dll` werden aus den Quellen dieses Repositorys gebaut. Die Windows-SDK-Projektion
(`Microsoft.Windows.SDK.NET.dll`, `WinRT.Runtime.dll`) gehört nicht mehr zu SelfX.

Die Lizenztexte liegen auf jedem Gerät in `%ProgramFiles%\SelfXService\App\Licenses` (auch in der `.intunewin`). Der Build
(`tools\Build-SelfXBinaries.ps1`) kopiert sie aus den wiederhergestellten Paketen. Er bricht ab, wenn ein ausgeliefertes Paket
keinen Lizenzausdruck oder eine andere Lizenz als MIT hat. Den Text der Microsoft .NET Library License nimmt er aus
`tools\Licenses`.

| Komponente | Version | Lizenz (Beleg) | Enthalten in | Lizenztext in `App\Licenses` |
|---|---|---|---|---|
| Nativer Starter von .NET (`Microsoft.NETCore.App.Host.win-x64`, Teil der .NET-Laufzeit, aus dem .NET SDK) | 10.0.16 | Quellen: MIT, Copyright (c) .NET Foundation and Contributors (`LICENSE.TXT` des Pakets). In einem Programm für Windows: Microsoft .NET Library License (siehe unten) | `SelfXService.exe`, `SelfX.exe` | `dotnet-runtime.LICENSE.TXT`, `dotnet-runtime.THIRD-PARTY-NOTICES.TXT`, `dotnet-library.LICENSE.txt` |
| `System.ServiceProcess.ServiceController` | 10.0.15 | MIT (SPDX-Ausdruck im nuspec des von nuget.org signierten Pakets) | `SelfXService.exe` | `System.ServiceProcess.ServiceController.LICENSE.txt` |
| `System.Diagnostics.EventLog` (mit `System.Diagnostics.EventLog.Messages`) | 10.0.15 | MIT (SPDX-Ausdruck im nuspec des von nuget.org signierten Pakets) | `SelfXService.exe` | `System.Diagnostics.EventLog.LICENSE.txt` |

**Der native Starter in den Programmen.** Die Quellen von .NET stehen unter der MIT-Lizenz. Microsoft zählt den nativen Starter zur
.NET-Laufzeit und lizenziert ihn in einem Programm für Windows unter der Microsoft .NET Library License
([Lizenzinformationen von .NET](https://github.com/dotnet/core/blob/main/license-information.md),
[für Windows](https://github.com/dotnet/core/blob/main/license-information-windows.md)).
`SelfXService.exe` und `SelfX.exe` enthalten ihn. Der Text ist die Lizenz, die mit dem .NET SDK für Windows kommt, und wird
als `App\Licenses\dotnet-library.LICENSE.txt` installiert. Diese Teile bleiben unter den Bedingungen von Microsoft; die MIT-Lizenz
von SelfX gilt nur für den Code dieses Repositorys. Die Bedingungen erlauben, die Teile in einem Programm
weiterzugeben, und knüpfen daran Auflagen, zum Beispiel zu den Weitergabebedingungen und zu den Marken von Microsoft. Wer SelfX
weitergibt, gibt diese Teile unter diesen Bedingungen weiter.

**Nötig, nicht enthalten: die .NET 10 Runtime von Microsoft** (`Microsoft.NETCore.App`, x64, 10.0.16 oder ein neuerer 10.0-Patch). Sie wird getrennt auf
dem Gerät installiert; für sie gelten die Bedingungen von Microsoft. SelfX liefert sie nicht mit, lädt sie nicht herunter und installiert sie nicht.

Nur für den Build verwendet, nicht ausgeliefert:

| Komponente | Version | Lizenz |
|---|---|---|
| `Microsoft.NET.ILLink.Tasks` (Lock-Datei von `SelfXService`) | 10.0.16 | MIT |

In `App\Licenses` liegen außerdem [LICENSE.md](LICENSE.md), [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt), die englische Fassung [NOTICE.en.md](NOTICE.en.md) und diese Datei.

## Anerkennung der Lizenzen

SelfX Service enthält Teile anderer Hersteller. Wer SelfX Service herunterlädt, installiert, nutzt oder weitergibt,
erkennt für diese Teile die Lizenzen an, die in dieser Datei genannt sind, zusätzlich zur MIT-Lizenz von SelfX. Dazu
gehört die Microsoft .NET Library License für den nativen Starter von .NET in `SelfXService.exe` und `SelfX.exe`. Lies die
Lizenztexte vorher. Sie liegen in diesem Repository ([LICENSE.md](LICENSE.md), [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt)) und
auf jedem Gerät in `%ProgramFiles%\SelfXService\App\Licenses`. Wenn du mit einer Lizenz nicht einverstanden bist, nutze
SelfX Service nicht.

## Haftungsausschluss

Die Software wird so bereitgestellt, wie sie ist, ohne jede ausdrückliche oder stillschweigende Gewährleistung, unter
anderem ohne Gewähr für Marktgängigkeit, Eignung für einen bestimmten Zweck, Freiheit von Mängeln und Fehlern oder
Nichtverletzung von Rechten Dritter. Die Autoren und Rechteinhaber haften nicht für Ansprüche, Schäden oder sonstige
Haftung, die aus der Software oder ihrer Nutzung entstehen. SelfX Service läuft mit SYSTEM-Rechten und ändert
Einstellungen auf dem Gerät: Prüfen und testen Sie jede Version vor dem Einsatz in Ihrer Umgebung.

Verbindlich ist der englische Wortlaut der MIT-Lizenz:

> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
> WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
> COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE,
> ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
