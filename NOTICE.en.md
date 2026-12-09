# Notices on authorship and licenses

As of 2026-12-05. This repository is a fork of SelfX (the SelfX Service package only). The license file
[LICENSE.md](LICENSE.md) contains the text and the original copyright line of the original project (MIT License) unchanged,
plus the copyright line for the changes in this fork. This notice adds to it and does not replace it.

The license of SelfX Service is in [LICENSE.md](LICENSE.md). The licenses of the third-party parts in the package, with
their texts, are in [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt).

The current version of SelfX Service, its source code and its releases come from [fubu2k/SelfX](https://github.com/fubu2k/SelfX)
(https://github.com/fubu2k/SelfX, releases: https://github.com/fubu2k/SelfX/releases).

## Origin

| Part | Author / source | License |
|------|-----------------|---------|
| SelfX (idea, WPF interface, XML action catalogue, troubleshooting scripts) | Damien Van Robaeys, [damienvanrobaeys/SelfX](https://github.com/damienvanrobaeys/SelfX), introduced on [Syst & Deploy (August 2022)](https://www.systanddeploy.com/2022/08/selfx-tool-allowing-users-to-solve.html) | MIT according to his repository (`LICENSE.md`, added 2024-05-21). The blog post names no license. |
| SelfX Service (service, installer, health checks, tests, documentation) | Wolfgang Baeck, [wbaeck/SelfX](https://github.com/wbaeck/SelfX), a fork of damienvanrobaeys/SelfX | His README points to the license of the original project in `LICENSE.md`; there is no separate license file for his additions. |
| Changes in this fork (security hardening, .NET 10 service, PowerShell 7 migration, tests, CI, documentation) | fubu2k, [fubu2k/SelfX](https://github.com/fubu2k/SelfX), with the help of Claude Code (Anthropic) | Copyright (c) 2026 fubu2k, licensed under the MIT License (text in [LICENSE.md](LICENSE.md)). |

## Other sources

- **System Information Tool** by Jannik Reinhard
  ([JayRHa/windows-system-information](https://github.com/JayRHa/windows-system-information), MIT License,
  Copyright (c) 2026 Jannik Reinhard): idea and data points of the System information page.
  A comparison on 2026-11-22 (state of his repository: commit `00c5220`, 2026-10-14) found no copied program code:
  no identical function names, no identical functional code lines (only generic keywords and XAML boilerplate) and none of
  his scripts. The only common elements are public Windows data sources (for example the classes `Win32_ComputerSystem` and
  `Win32_OperatingSystem`, the registry path of the MDM accounts and the `intunemanagementextension://` protocol). He is
  named as a source of the idea, not because the MIT License requires it here. If code is taken from there in the future,
  his full MIT notice must be added to this file.
- **Microsoft Win32 Content Prep Tool**: not part of this repository. `tools\New-SelfXIntuneWin.ps1` does not bundle it but
  checks Microsoft's Authenticode signature before using it.

## Third-party components in the package

The package ships no third-party DLL. Third-party code is embedded only in the two single-file programs
`SelfXService.exe` and `SelfX.exe`. The libraries in `App\Audio`, `App\Disturb`, `App\Native` and `App\Search` and
`SelfXSessionStarter.dll` are built from the sources of this repository. The Windows SDK projection
(`Microsoft.Windows.SDK.NET.dll`, `WinRT.Runtime.dll`) is no longer part of SelfX.

The licence texts are installed on every device in `%ProgramFiles%\SelfXService\App\Licenses` (also in the `.intunewin`). The build
(`tools\Build-SelfXBinaries.ps1`) copies them from the restored packages; it stops when a shipped package has no licence
expression or a licence other than MIT. The text of the Microsoft .NET Library License comes from `tools\Licenses`.

| Component | Version | Licence (source) | Shipped in | Licence text in `App\Licenses` |
|---|---|---|---|---|
| Native starter of .NET (`Microsoft.NETCore.App.Host.win-x64`, part of the .NET runtime, from the .NET SDK) | 10.0.16 | Sources: MIT, Copyright (c) .NET Foundation and Contributors (`LICENSE.TXT` of the package). Inside a program for Windows: Microsoft .NET Library License (see below) | `SelfXService.exe`, `SelfX.exe` | `dotnet-runtime.LICENSE.TXT`, `dotnet-runtime.THIRD-PARTY-NOTICES.TXT`, `dotnet-library.LICENSE.txt` |
| `System.ServiceProcess.ServiceController` | 10.0.15 | MIT (SPDX expression in the nuspec of the package signed by nuget.org) | `SelfXService.exe` | `System.ServiceProcess.ServiceController.LICENSE.txt` |
| `System.Diagnostics.EventLog` (with `System.Diagnostics.EventLog.Messages`) | 10.0.15 | MIT (SPDX expression in the nuspec of the package signed by nuget.org) | `SelfXService.exe` | `System.Diagnostics.EventLog.LICENSE.txt` |

**The native starter inside the programs.** The sources of .NET are under the MIT License. Microsoft counts the native starter as a part of the
.NET runtime and licenses it inside a program for Windows under the Microsoft .NET Library License
([license information of .NET](https://github.com/dotnet/core/blob/main/license-information.md),
[for Windows](https://github.com/dotnet/core/blob/main/license-information-windows.md)).
`SelfXService.exe` and `SelfX.exe` contain it. The text is the licence that comes with the .NET SDK for Windows and is
installed as `App\Licenses\dotnet-library.LICENSE.txt`. These parts stay under Microsoft's terms; the MIT License of SelfX
covers the code of this repository only. The terms allow passing the parts on inside a program and set conditions for it,
for example on the distribution terms and on Microsoft's trademarks. Whoever passes SelfX on passes these parts on under these
terms.

**Needed, not included: the .NET 10 runtime of Microsoft** (`Microsoft.NETCore.App`, x64, 10.0.16 or a newer 10.0 patch). It is installed separately on
the device; Microsoft's terms apply to it. SelfX neither ships nor downloads nor installs it.

Used only by the build, not shipped:

| Component | Version | Licence |
|---|---|---|
| `Microsoft.NET.ILLink.Tasks` (lock file of `SelfXService`) | 10.0.16 | MIT |

`App\Licenses` also holds [LICENSE.md](LICENSE.md), [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt), this file and its German version [NOTICE.md](NOTICE.md).

## Accepting the licenses

SelfX Service contains parts of other parties. Whoever downloads, installs, uses or passes on SelfX Service accepts
the licenses named in this file for these parts, in addition to the MIT License of SelfX. This includes the Microsoft
.NET Library License for the native starter of .NET inside `SelfXService.exe` and `SelfX.exe`. Read the license texts first.
They are in this repository ([LICENSE.md](LICENSE.md), [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt)) and on every device in
`%ProgramFiles%\SelfXService\App\Licenses`. If you do not agree with a license, do not use SelfX Service.

## Disclaimer

The software is provided as is, without warranty of any kind, express or implied, including but not limited to
merchantability, fitness for a particular purpose, freedom from defects and errors, and non-infringement. The authors and
copyright holders are not liable for any claim, damages or other liability arising from the software or its use. SelfX
Service runs with SYSTEM rights and changes settings on the device: review and test every version before using it in
your environment.

The wording of the MIT License applies:

> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
> WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
> COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE,
> ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
