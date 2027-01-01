<#
.SYNOPSIS
    Tests SelfX.Code.json and SelfX.Config.json: the two hash lists of all installed files.

.DESCRIPTION
    Loads tools\SelfXPackage.Common.ps1 (functions only) and takes Test-SelfXFileManifest, Test-SelfXInstalledFiles,
    Read-SelfXFileList and Test-SelfXListPlacement out of Install.ps1 (the script itself is never run) and runs them against
    a copy of the real Sources folder in a temporary folder, sorted into the package layout App\ and Config\
    (ConvertTo-SelfXPackageLayout) as tools\New-SelfXIntuneWin.ps1 does.
    Checked: every file of the repository has a class and the name list of the project equals the repository; the generator
    lists every file in exactly one list and the check accepts the result; a changed logo of the company changes only
    SelfX.Config.json (SelfX.Code.json stays byte-identical); a changed file, an extra file (also in Scripts_to_run), a missing
    file, a changed Uninstall.ps1, a file in both lists, a settings file in the code list, a program in the configuration list,
    a broken JSON, an unknown format and names with a path traversal are refused; a package without the lists is reported as
    not checked. The version is a property of the code: the test checks that a new version changes no configuration file, that a
    changed configuration changes neither the version nor a code file, that an old Tool_Version element is ignored, that Version.txt,
    ConfigRevision and the version in the package are validated (fail closed), and that no script, tool or workflow reads Tool_Version.
    Nothing is installed.
    Windows PowerShell 5.1 or PowerShell 7: powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-FileManifest.ps1

.NOTES
    Name    : Test-FileManifest.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator or the CI before building the package; not installed)
    Version : 3.1.8
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Text overrides: class and placement of Texts/<culture>.xml, same pattern in the service.
    3.1.0    2026-11-27  fubu2k               Layout App\ and Config\ in the package and on the device: sorting by file class, lists in App and Config,
                                              a package in the old layout, a configuration file in App and a code file in Config are refused, the
                                              installed folder may hold nothing but App and Config (left-over files and non-empty folders refused,
                                              empty folders allowed), unlisted files in Config are refused, the icon rule of Install.ps1 equals
                                              Get-SelfXImagePath.
    3.1.0    2026-11-28  fubu2k               Library Disturb/SelfXDisturb.dll (Bin\Disturb): code list, check, extra, changed and missing file.
    3.1.0    2026-11-28  fubu2k               Library Native/SelfXNative.dll (Bin\Native): code list, check, extra, changed and missing file.
    3.1.0    2026-11-29  fubu2k               Program Assist/SelfX.Assist.exe (Bin\Assist): code list, check, extra, changed and missing file.
    3.1.0    2026-11-29  fubu2k               Library Search/SelfXSearch.dll (Bin\Search): code list, check, extra, changed and missing file.
    3.1.0    2026-11-29  fubu2k               Refusals by the parameter binding are recognised by the exception type, not by the English text (the
                                              tests also pass on Windows in other languages).
    3.1.0    2026-11-29  fubu2k               On-premises AI interface removed: no Assist/SelfX.Assist.exe, no Assist_Config.xml, AssistPolicy.ps1,
                                              AssistHelper.ps1 or DiagnosticPayload.ps1 in the lists; a left-over Bin\Assist is not listed; Install.ps1,
                                              the generator and the service name nothing of it.
    3.1.0    2026-11-29  fubu2k               Windows SDK projection removed: no WinRT/<name> (class refused, a package with Bin\WinRT refused); licence
                                              texts Licenses/<name> (Add-SelfXLicenseFolder: listed, changed, missing, unlisted and unknown texts); fall-back
                                              checks: package, Bin, SelfX.Code.json, SelfX.Binaries.json and the deps.json of the bundles hold no projection,
                                              MSAL, MCP or Microsoft.Extensions file; no project for windows10 or C#/WinRT; every package of the lock files
                                              is in NOTICE.en.md; App\Licenses holds the required texts.
    3.1.1    2026-12-01  fubu2k               App\Licenses also holds the Microsoft .NET Library License (dotnet-library.LICENSE.txt); the
                                              text in tools\Licenses and in a built Bin is that licence; both notice files name it.
    3.1.1    2026-12-01  fubu2k               THIRD-PARTY-NOTICES.txt in the root ends with exactly that licence text; both notice files
                                              link it and LICENSE.md.
    3.1.1    2026-12-01  fubu2k               THIRD-PARTY-NOTICES.txt is a licence text of the package (App\Licenses): list, root files; a missing file stops the build.
    3.1.2    2026-12-04  fubu2k               P7: loads Get-SelfXFileSha256 (SHA256 through .NET instead of Get-FileHash)
    3.1.3    2026-12-04  fubu2k               P7-R1: checksums through Get-SelfXFileSha256 and Import-SelfXSecurityModule at the start (module path of PowerShell 7)
    3.1.4    2026-12-05  fubu2k               R7: the checks of the service source read all files of Service\SelfXService (partial files)
    3.1.5    2026-12-09  fubu2k               The two programs embed no .NET runtime
    3.1.6    2026-12-09  fubu2k               Comment: the licence text is the one of the native starter
    3.1.7    2026-12-25  fubu2k               Files are read through Open-SelfXFileLimited
    3.1.8    2027-01-01  fubu2k               Comments name AGENTS.md, which replaces CLAUDE.md
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ("$Actual" -ne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}
# -OrBinding: a refusal by the parameter binding of PowerShell ([ValidateNotNullOrEmpty()], [ValidateSet()], ...) counts as well. It is
# recognised by the type of the exception, not by its text, because PowerShell writes that text in the language of Windows.
function Assert-Throws([scriptblock]$Action, [string]$Pattern, [string]$Message, [switch]$OrBinding) {
	$script:checks++
	try { & $Action | Out-Null; $script:errors.Add("$Message (no error)") }
	catch {
		if ($OrBinding -and ($_.Exception -is [System.Management.Automation.ParameterBindingException])) { return }
		if ($_.Exception.Message -notmatch $Pattern) { $script:errors.Add("$Message (wrong error: $($_.Exception.Message))") }
	}
}

# Load only the two functions, never the rest of the scripts.
function Get-FunctionText($Path, $Name) {
	$parseErrors = $null
	$ast = [Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$parseErrors)
	Assert-Equal @($parseErrors).Count 0 "$([IO.Path]::GetFileName($Path)) parses"
	$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $Name }.GetNewClosure(), $true)
	Assert-Equal ($null -ne $definition) $true "$([IO.Path]::GetFileName($Path)) defines $Name"
	if (-not $definition) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
	return $definition.Extent.Text
}
# P7-R1: this process may be Windows PowerShell 5.1 with the module path of PowerShell 7 (CI step of service-ci.yml). Like Install.ps1,
# it loads Microsoft.PowerShell.Security from $PSHOME first; checksums of this test use Get-SelfXFileSha256. tools\SelfXPackage.Common.ps1
# (build machine) uses Get-FileHash: Microsoft.PowerShell.Utility is loaded from the fixed folder of the running PowerShell for it.
. ([scriptblock]::Create((Get-FunctionText (Join-Path $PSScriptRoot 'Install.ps1') 'Import-SelfXSecurityModule')))
Import-SelfXSecurityModule
Import-Module -Name (Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Utility\Microsoft.PowerShell.Utility.psd1') -ErrorAction Stop
# Dot-sourced here (script scope), not inside a function, so the functions stay visible.
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\SelfXPackage.Common.ps1')
# The placement rule of the generator keeps its own name; Install.ps1 has a copy of the same rule under the same name.
${function:Common_Test-SelfXListPlacement} = ${function:Test-SelfXListPlacement}
foreach ($name in 'Get-SelfXFileSha256', 'Test-SelfXListPlacement', 'Read-SelfXFileList', 'Test-SelfXFileManifest', 'Open-SelfXFileLimited', 'Get-SelfXPackageToolVersion', 'Test-SelfXInstalledFiles', 'Resolve-SelfXInstalledImage',
	'Get-SelfXPrivateSecurity', 'Get-SelfXPrivateProblem', 'New-SelfXPrivateFolder', 'Copy-SelfXPrivateFile', 'Copy-SelfXPrivateTree', 'Test-SelfXPrivateTree', 'Copy-SelfXSystemCopy') {
	. ([scriptblock]::Create((Get-FunctionText (Join-Path $PSScriptRoot 'Install.ps1') $name)))
}
# F15/F16/F24: the private copy System is made and checked with the rights of the installation; this test runs without administrator
# rights, so its own account is added to SYSTEM and the administrators (the parameters for the tests of these functions).
$privateSids = @('S-1-5-18', 'S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
$PSDefaultParameterValues['Copy-SelfXSystemCopy:FullControlSids'] = $privateSids
$PSDefaultParameterValues['Copy-SelfXPrivateTree:FullControlSids'] = $privateSids
$PSDefaultParameterValues['Test-SelfXInstalledFiles:PrivateSids'] = $privateSids

$root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXFileManifestTest_' + [guid]::NewGuid().ToString('N'))
$pristine = Join-Path $root 'pristine'
$package = Join-Path $root 'package'
function Reset-Package {
	if (Test-Path -LiteralPath $package) { Remove-Item -LiteralPath $package -Recurse -Force }
	Copy-Item -LiteralPath $pristine -Destination $package -Recurse
}
# Reads the bundle manifest of a single-file program (.NET bundle format, header version 2 or newer): the names of the embedded files
# and the text of the embedded deps.json. Read only; nothing of the file is loaded or run.
function Get-BundleContent([string]$Path) {
	$bytes = [IO.File]::ReadAllBytes($Path)
	# The single-file host keeps the offset of the bundle header in the 8 bytes before this fixed signature.
	$signature = [byte[]](0x8b, 0x12, 0x02, 0xb9, 0x6a, 0x61, 0x20, 0x38, 0x72, 0x7b, 0x93, 0x02, 0x14, 0xd7, 0xa0, 0x32, 0x13, 0xf5, 0xb9, 0xe6, 0xef, 0xae, 0x33, 0x18, 0xee, 0x3b, 0x2d, 0xce, 0x24, 0xb3, 0x6a, 0xae)
	$latin = [Text.Encoding]::GetEncoding(28591)
	$index = $latin.GetString($bytes).IndexOf($latin.GetString($signature), [StringComparison]::Ordinal)
	if ($index -lt 8) { throw "No bundle signature in $([IO.Path]::GetFileName($Path))." }
	$headerOffset = [BitConverter]::ToInt64($bytes, $index - 8)
	if ($headerOffset -le 0 -or $headerOffset -ge $bytes.Length) { throw "No bundle header in $([IO.Path]::GetFileName($Path))." }
	$reader = New-Object IO.BinaryReader((New-Object IO.MemoryStream(, $bytes)), [Text.Encoding]::UTF8)
	try {
		[void]$reader.BaseStream.Seek($headerOffset, 'Begin')
		$major = $reader.ReadUInt32(); [void]$reader.ReadUInt32()
		$count = $reader.ReadInt32()
		[void]$reader.ReadString()
		if ($major -lt 2) { throw "Bundle format $major is too old." }
		$depsOffset = $reader.ReadInt64(); $depsSize = $reader.ReadInt64()
		[void]$reader.ReadInt64(); [void]$reader.ReadInt64(); [void]$reader.ReadUInt64()
		$names = New-Object System.Collections.Generic.List[string]
		for ($i = 0; $i -lt $count; $i++) {
			[void]$reader.ReadInt64(); [void]$reader.ReadInt64()
			if ($major -ge 6) { [void]$reader.ReadInt64() }
			[void]$reader.ReadByte()
			$names.Add($reader.ReadString())
		}
	} finally { $reader.Dispose() }
	$deps = ''
	if ($depsSize -gt 0) { $deps = [Text.Encoding]::UTF8.GetString($bytes, [int]$depsOffset, [int]$depsSize) }
	return [pscustomobject]@{ Names = $names.ToArray(); Deps = $deps; Major = $major }
}
# Path of a list in a package or an installed folder: App\SelfX.Code.json or Config\SelfX.Config.json.
function Get-ListPath([string]$Root, [string]$ListName) {
	if ($ListName -eq 'SelfX.Code.json') { return (Join-Path $Root 'App\SelfX.Code.json') }
	return (Join-Path $Root 'Config\SelfX.Config.json')
}
# Writes a list file of the package (or of the installed folder) from a name -> hash table.
function Set-List([string]$Path, $Files, $Version = 1) {
	Set-Content -LiteralPath $Path -Value ([ordered]@{ ManifestVersion = $Version; Files = $Files } | ConvertTo-Json)
}
# ConfigRevision as written in the file (PowerShell 7 turns an ISO 8601 string into a DateTime in ConvertFrom-Json, so the text is read).
function Get-ConfigRevisionText([string]$Path) {
	return [regex]::Match([IO.File]::ReadAllText($Path), '"ConfigRevision"\s*:\s*"([^"]*)"').Groups[1].Value
}
function Get-ListFiles([string]$Path) {
	$list = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
	$files = [ordered]@{}; foreach ($property in $list.Files.PSObject.Properties) { $files[$property.Name] = $property.Value }
	return $files
}
# What Install.ps1 does: App\* (with SelfX.Code.json and Licenses), Uninstall.ps1, the programs from Bin, the DLLs from Bin\Audio, Bin\Disturb, Bin\Native and Bin\Search into
# App, and Config\* (with SelfX.Config.json) into Config; then the private copy System\App and System\Config (Copy-SelfXSystemCopy).
$installed = Join-Path $root 'installed'
function New-InstalledCopy([switch]$NoSystemCopy) {
	if (Test-Path -LiteralPath $installed) { Remove-Item -LiteralPath $installed -Recurse -Force }
	$app = Join-Path $installed 'App'
	$config = Join-Path $installed 'Config'
	New-Item -ItemType Directory -Path $app, $config -Force | Out-Null
	Copy-Item -Path (Join-Path $pristine 'App\*') -Destination $app -Recurse
	Copy-Item -Path (Join-Path $pristine 'Config\*') -Destination $config -Recurse
	Copy-Item -LiteralPath (Join-Path $pristine 'Uninstall.ps1') -Destination $app
	foreach ($name in 'SelfXService.exe', 'SelfX.exe') { Copy-Item -LiteralPath (Join-Path $pristine "Bin\$name") -Destination $app }
	Copy-Item -LiteralPath (Join-Path $pristine 'Bin\Audio') -Destination (Join-Path $app 'Audio') -Recurse
	Copy-Item -LiteralPath (Join-Path $pristine 'Bin\Disturb') -Destination (Join-Path $app 'Disturb') -Recurse
	Copy-Item -LiteralPath (Join-Path $pristine 'Bin\Native') -Destination (Join-Path $app 'Native') -Recurse
	Copy-Item -LiteralPath (Join-Path $pristine 'Bin\Search') -Destination (Join-Path $app 'Search') -Recurse
	if (-not $NoSystemCopy) { $null = Copy-SelfXSystemCopy -InstallFolder $installed }
}
# Only the DACL is read and written (Set-Acl would also write the SACL, which needs SeSecurityPrivilege).
function Add-AllowRule([string]$Path, [string]$Sid, [string]$Rights = 'Read') {
	$item = Get-Item -LiteralPath $Path -Force
	$sections = [Security.AccessControl.AccessControlSections]::Access
	$acl = $(if ($PSVersionTable.PSEdition -eq 'Desktop') { $item.GetAccessControl($sections) } elseif ($item.PSIsContainer) { [IO.FileSystemAclExtensions]::GetAccessControl([IO.DirectoryInfo]$item, $sections) } else { [IO.FileSystemAclExtensions]::GetAccessControl([IO.FileInfo]$item, $sections) })
	$rule = $(if ($item.PSIsContainer) { New-Object Security.AccessControl.FileSystemAccessRule((New-Object Security.Principal.SecurityIdentifier($Sid)), $Rights, 'ContainerInherit, ObjectInherit', 'InheritOnly', 'Allow') } else { New-Object Security.AccessControl.FileSystemAccessRule((New-Object Security.Principal.SecurityIdentifier($Sid)), $Rights, 'Allow') })
	$acl.AddAccessRule($rule)
	if ($PSVersionTable.PSEdition -eq 'Desktop') { $item.SetAccessControl($acl) } elseif ($item.PSIsContainer) { [IO.FileSystemAclExtensions]::SetAccessControl([IO.DirectoryInfo]$item, $acl) } else { [IO.FileSystemAclExtensions]::SetAccessControl([IO.FileInfo]$item, $acl) }
}
try {
	New-Item -ItemType Directory -Path $pristine -Force | Out-Null
	Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Sources') -Destination (Join-Path $pristine 'Sources') -Recurse
	Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Uninstall.ps1') -Destination $pristine
	# Stand-ins for the licence texts of Bin\Licenses (the build copies the real ones from the packages), listed in SelfX.Binaries.json.
	$licenseBin = Join-Path $pristine 'Bin\Licenses'
	New-Item -ItemType Directory -Path $licenseBin -Force | Out-Null
	$licenseList = [ordered]@{}
	foreach ($name in @($script:SelfXLicenseFileNames | ForEach-Object { $_.Substring('Licenses/'.Length) } | Where-Object { $script:SelfXRepositoryLicenseFiles -notcontains $_ })) {
		[IO.File]::WriteAllText((Join-Path $licenseBin $name), "licence text $name")
		$licenseList[$name] = (Get-SelfXFileSha256 -LiteralPath (Join-Path $licenseBin $name))
	}
	[IO.File]::WriteAllText((Join-Path $pristine 'Bin\SelfX.Binaries.json'), ([ordered]@{ ManifestVersion = 3; Sources = @{}; Binaries = @{}; Licenses = $licenseList } | ConvertTo-Json -Depth 3))
	$licenseSource = Join-Path $root 'licence-source'
	New-Item -ItemType Directory -Path $licenseSource -Force | Out-Null
	foreach ($name in $script:SelfXRepositoryLicenseFiles) { Copy-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) $name) -Destination $licenseSource }
	# Stand-in for Bin\Audio\SelfXAudio.dll (audio library of the action "No sound").
	New-Item -ItemType Directory -Path (Join-Path $pristine 'Bin\Audio') -Force | Out-Null
	[IO.File]::WriteAllBytes((Join-Path $pristine 'Bin\Audio\SelfXAudio.dll'), [byte[]](9, 10, 11, 12))
	# Stand-in for Bin\Disturb\SelfXDisturb.dll (library of the hint before disruptive actions).
	New-Item -ItemType Directory -Path (Join-Path $pristine 'Bin\Disturb') -Force | Out-Null
	[IO.File]::WriteAllBytes((Join-Path $pristine 'Bin\Disturb\SelfXDisturb.dll'), [byte[]](13, 14, 15, 16))
	# Stand-in for Bin\Native\SelfXNative.dll (native calls of the window and the status icon).
	New-Item -ItemType Directory -Path (Join-Path $pristine 'Bin\Native') -Force | Out-Null
	[IO.File]::WriteAllBytes((Join-Path $pristine 'Bin\Native\SelfXNative.dll'), [byte[]](25, 26, 27, 28))
	# Stand-in for Bin\Search\SelfXSearch.dll (read-only state of the Windows Search catalog).
	New-Item -ItemType Directory -Path (Join-Path $pristine 'Bin\Search') -Force | Out-Null
	[IO.File]::WriteAllBytes((Join-Path $pristine 'Bin\Search\SelfXSearch.dll'), [byte[]](33, 34, 35, 36))
	# Stand-ins for the two programs of Bin (service and starter).
	[IO.File]::WriteAllBytes((Join-Path $pristine 'Bin\SelfXService.exe'), [byte[]](17, 18, 19, 20))
	[IO.File]::WriteAllBytes((Join-Path $pristine 'Bin\SelfX.exe'), [byte[]](21, 22, 23, 24))
	# Add-SelfXLicenseFolder: fail closed for a changed, unlisted, missing or unknown text and a missing file of the root; then the real step.
	$licenseCases = @(
		@{ Name = 'a changed text'; Change = { Add-Content -LiteralPath (Join-Path $args[0] 'Bin\Licenses\dotnet-runtime.LICENSE.TXT') -Value 'x' }; Pattern = 'does not match its SHA256' },
		@{ Name = 'an unlisted text'; Change = { Set-Content -LiteralPath (Join-Path $args[0] 'Bin\Licenses\Extra.txt') -Value 'x' }; Pattern = 'is not listed' },
		@{ Name = 'a missing text'; Change = { Remove-Item -LiteralPath (Join-Path $args[0] 'Bin\Licenses\dotnet-runtime.THIRD-PARTY-NOTICES.TXT') }; Pattern = 'listed in Bin\\SelfX.Binaries.json but missing' },
		@{ Name = 'a sub folder'; Change = { New-Item -ItemType Directory -Path (Join-Path $args[0] 'Bin\Licenses\sub') | Out-Null }; Pattern = 'Unexpected sub folder' },
		@{ Name = 'a manifest without Licenses'; Change = { [IO.File]::WriteAllText((Join-Path $args[0] 'Bin\SelfX.Binaries.json'), '{ "ManifestVersion": 3, "Sources": {}, "Binaries": {} }') }; Pattern = 'lists no licence texts' },
		@{ Name = 'a missing Bin\Licenses'; Change = { Remove-Item -LiteralPath (Join-Path $args[0] 'Bin\Licenses') -Recurse -Force }; Pattern = 'Bin\\Licenses is missing' },
		@{ Name = 'an existing Sources\Licenses'; Change = { New-Item -ItemType Directory -Path (Join-Path $args[0] 'Sources\Licenses') | Out-Null }; Pattern = 'already has a folder Sources\\Licenses' }
	)
	$licenseStage = Join-Path $root 'licence-stage'
	foreach ($case in $licenseCases) {
		if (Test-Path -LiteralPath $licenseStage) { Remove-Item -LiteralPath $licenseStage -Recurse -Force }
		New-Item -ItemType Directory -Path (Join-Path $licenseStage 'Sources') -Force | Out-Null
		Copy-Item -LiteralPath (Join-Path $pristine 'Bin') -Destination (Join-Path $licenseStage 'Bin') -Recurse
		& $case.Change $licenseStage
		Assert-Throws { Add-SelfXLicenseFolder -Stage $licenseStage -LicenseSource $licenseSource } $case.Pattern "licences: $($case.Name) is refused"
	}
	$emptySource = Join-Path $root 'licence-empty'
	New-Item -ItemType Directory -Path $emptySource -Force | Out-Null
	Remove-Item -LiteralPath $licenseStage -Recurse -Force; New-Item -ItemType Directory -Path (Join-Path $licenseStage 'Sources') -Force | Out-Null
	Copy-Item -LiteralPath (Join-Path $pristine 'Bin') -Destination (Join-Path $licenseStage 'Bin') -Recurse
	Assert-Throws { Add-SelfXLicenseFolder -Stage $licenseStage -LicenseSource $emptySource } 'LICENSE.md is missing next to the package folder' 'licences: a missing LICENSE.md of the root is refused'
	$partialSource = Join-Path $root 'licence-partial'
	New-Item -ItemType Directory -Path $partialSource -Force | Out-Null
	foreach ($name in $script:SelfXRepositoryLicenseFiles) { if ($name -ne 'THIRD-PARTY-NOTICES.txt') { Copy-Item -LiteralPath (Join-Path $licenseSource $name) -Destination $partialSource } }
	Assert-Throws { Add-SelfXLicenseFolder -Stage $licenseStage -LicenseSource $partialSource } 'THIRD-PARTY-NOTICES.txt is missing next to the package folder' 'licences: a missing THIRD-PARTY-NOTICES.txt of the root is refused'
	Remove-Item -LiteralPath $licenseStage -Recurse -Force
	Assert-Equal (Add-SelfXLicenseFolder -Stage $pristine -LicenseSource $licenseSource) $script:SelfXLicenseFileNames.Count 'licences: every text of the list is put into Sources\Licenses'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $pristine 'Bin\Licenses')) $false 'licences: Bin\Licenses is removed from the package'
	Remove-Item -LiteralPath (Join-Path $pristine 'Bin\SelfX.Binaries.json')
	$expectedCount = @(Get-ChildItem -LiteralPath $pristine -Recurse -File).Count
	# The package layout of tools\New-SelfXIntuneWin.ps1: code files into App, configuration files into Config, Sources removed.
	$layout = ConvertTo-SelfXPackageLayout -Stage $pristine
	Assert-Equal (Test-Path -LiteralPath (Join-Path $pristine 'Sources')) $false 'layout: Sources is removed'
	Assert-Equal ($layout.Code + $layout.Config) ($expectedCount - 7) 'layout: every file of Sources is sorted (Uninstall.ps1 and the 6 files of Bin stay)'
	foreach ($name in $script:SelfXLicenseFileNames) { Assert-Equal (Test-Path -LiteralPath (Join-Path $pristine ('App\' + $name.Replace('/', '\'))) -PathType Leaf) $true "layout: $name is in App" }
	foreach ($name in 'Self_X.ps1', 'SelfXPaths.ps1', 'Scripts_to_run\SelfX_Device_SyncTime.ps1', 'HealthChecks\Check-Compliance.ps1', 'Languages\de.xml', 'Repair.ico', 'logo.png') {
		Assert-Equal (Test-Path -LiteralPath (Join-Path $pristine "App\$name") -PathType Leaf) $true "layout: $name is in App"
		Assert-Equal (Test-Path -LiteralPath (Join-Path $pristine "Config\$name")) $false "layout: $name is not in Config"
	}
	foreach ($name in 'Tool_Config.xml', 'Issues_List.xml', 'Health_Config.xml', 'Ticket_Config.xml', 'Network_Test_Config.xml', 'Branding\company_logo.png') {
		Assert-Equal (Test-Path -LiteralPath (Join-Path $pristine "Config\$name") -PathType Leaf) $true "layout: $name is in Config"
		Assert-Equal (Test-Path -LiteralPath (Join-Path $pristine "App\$name")) $false "layout: $name is not in App"
	}
	Assert-Throws { ConvertTo-SelfXPackageLayout -Stage $pristine } 'Sources is missing' 'layout: a package that is already sorted is not sorted again'
	# A file without a class stops the sorting before anything is moved (fail closed).
	$unsorted = Join-Path $root 'unsorted'
	New-Item -ItemType Directory -Path (Join-Path $unsorted 'Sources') -Force | Out-Null
	Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Sources\Self_X.ps1') -Destination (Join-Path $unsorted 'Sources')
	Set-Content -LiteralPath (Join-Path $unsorted 'Sources\Unknown.dll') -Value 'x'
	Assert-Throws { ConvertTo-SelfXPackageLayout -Stage $unsorted } 'belongs to no file class' 'layout: a file without a class stops the sorting'
	Assert-Equal ((Test-Path -LiteralPath (Join-Path $unsorted 'App')) -or (Test-Path -LiteralPath (Join-Path $unsorted 'Config'))) $false 'layout: nothing is moved when a file has no class'
	# The generator refuses the old layout (Sources still there).
	Assert-Throws { New-SelfXCodeManifest -Stage $unsorted -Version '9.9.9' } 'still has the folder Sources' 'generator: the old layout (Sources) is refused'
	Remove-Item -LiteralPath $unsorted -Recurse -Force

	# Every file of the repository has a class, and the name list of the project equals the files of the repository.
	$sourceFiles = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'Sources') -Recurse -File | ForEach-Object { $_.FullName.Substring((Join-Path $PSScriptRoot 'Sources').Length + 1).Replace('\', '/') })
	foreach ($name in $sourceFiles) {
		$class = Get-SelfXFileClass -Name $name
		$expectedClass = if (($script:SelfXConfigFileNames -contains $name) -or $name -like 'Branding/*') { 'Config' } else { 'Code' }
		Assert-Equal $class $expectedClass "class: $name"
		if ($expectedClass -eq 'Code') { Assert-Equal ($script:SelfXCodeFileNames -ccontains $name) $true "name list of the project contains $name" }
	}
	$fromSources = @($script:SelfXCodeFileNames | Where-Object { $_ -notin 'Uninstall.ps1', 'SelfXService.exe', 'SelfX.exe', 'Audio/SelfXAudio.dll', 'Disturb/SelfXDisturb.dll', 'Native/SelfXNative.dll', 'Search/SelfXSearch.dll' -and $script:SelfXLicenseFileNames -notcontains $_ })
	foreach ($name in $fromSources) { Assert-Equal ($sourceFiles -ccontains $name) $true "name list of the project: $name exists in Sources" }
	Assert-Equal @($script:SelfXCodeFileNames | Group-Object { $_.ToLowerInvariant() } | Where-Object Count -gt 1).Count 0 'name list of the project has no duplicates'
	foreach ($case in @(@('Branding/company_logo.png', 'Config'), @('Branding/a/b.xml', 'Config'), @('Tool_Config.xml', 'Config'), @('Licenses/NOTICE.en.md', 'Code'), @('Scripts_to_run/Own_Action.ps1', 'Config'), @('HealthChecks/Own-Check.ps1', 'Config'), @('Languages/de-AT.xml', 'Config'), @('Texts/de.xml', 'Config'), @('Texts/zh-Hans.xml', 'Config'))) {
		Assert-Equal (Get-SelfXFileClass -Name $case[0]) $case[1] "class: $($case[0])"
	}
	foreach ($bad in 'Extra.dll', 'Evil.ps1', 'WinRT/SelfXWinRT.dll', 'WinRT/Microsoft.Windows.SDK.NET.dll', 'Licenses/Other.txt', 'Sources/Self_X.ps1', 'Scripts_to_run/sub/Own.ps1', 'Languages/xx_yy.xml', 'Texts/x.ps1', 'Texts/sub/de.xml', 'Texts/de.xml.txt', 'Texts/xx_yy.xml', 'Texts/', 'Bin/SelfX.exe', '../Install.ps1', 'a//b.ps1', 'Branding/../Self_X.ps1') {
		Assert-Throws { Get-SelfXFileClass -Name $bad } 'belongs to no file class|Unsupported file name' "class: '$bad' is refused (fail closed)"
	}
	# The placement rules of the generator and of Install.ps1 give the same answer for every name.
	$placementNames = @($script:SelfXCodeFileNames) + $script:SelfXConfigFileNames + @('Branding/x.png', 'Branding/', 'Scripts_to_run/Own.ps1', 'Scripts_to_run/Own.exe', 'Scripts_to_run/a/b.ps1', 'HealthChecks/Own-Check.ps1', 'Languages/it.xml', 'Languages/it-CH.xml', 'Languages/x.ps1', 'Texts/de.xml', 'Texts/de-CH.xml', 'Texts/x.ps1', 'Texts/sub/de.xml', 'Texts/xx_yy.xml', 'Texts/', 'WinRT/A.dll', 'Evil.ps1', '../x', 'a/../b', 'C:/x')
	foreach ($name in $placementNames) {
		foreach ($list in 'Code', 'Config') {
			Assert-Equal (Test-SelfXListPlacement -Name $name -List $list) (Common_Test-SelfXListPlacement -Name $name -List $list) "placement of '$name' in $list is the same in Install.ps1 and the generator"
		}
	}
	Assert-Equal (Test-SelfXListPlacement -Name 'SelfXService.exe' -List 'Config') $false 'placement: a program must not be in the configuration list'
	Assert-Equal (Test-SelfXListPlacement -Name 'Tool_Config.xml' -List 'Code') $false 'placement: a settings file must not be in the code list'
	Assert-Equal (Test-SelfXListPlacement -Name 'Texts/de.xml' -List 'Config') $true 'placement: a text override belongs in the configuration list'
	Assert-Equal (Test-SelfXListPlacement -Name 'Texts/de.xml' -List 'Code') $false 'placement: a text override must not be in the code list'
	Assert-Equal (Test-SelfXListPlacement -Name 'Texts/x.ps1' -List 'Code') $false 'placement: nothing below Texts may be in the code list'
	Assert-Equal (Test-SelfXListPlacement -Name 'Texts/x.ps1' -List 'Config') $false 'placement: only <culture>.xml may be below Texts in the configuration list'
	# The service has the same rule: the names of the settings files and the two patterns are the same text.
	# R7: the service is one partial class in all .cs files of Service\SelfXService.
	$serviceText = (@(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'Service\SelfXService') -Filter '*.cs' -File | Sort-Object Name | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n")
	$serviceNames = [regex]::Match($serviceText, 'ConfigFileNames = \{([^}]*)\}').Groups[1].Value
	Assert-Equal (([regex]::Matches($serviceNames, '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value } | Sort-Object) -join ',') (($script:SelfXConfigFileNames | Sort-Object) -join ',') 'service: the settings files are the same as in the generator'
	Assert-Equal $serviceText.Contains('^(Scripts_to_run|HealthChecks)/[A-Za-z0-9._-]+\.ps1\z') $true 'service: same pattern for own scripts'
	Assert-Equal $serviceText.Contains('^Languages/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml\z') $true 'service: same pattern for own language files'
	Assert-Equal $serviceText.Contains('^Texts/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml\z') $true 'service: same pattern for text overrides'
	Assert-Equal $serviceText.Contains('name.StartsWith("Texts/", StringComparison.Ordinal)') $true 'service: nothing below Texts is allowed in the code list'

	# The generator lists every installed file in exactly one list and the check accepts the result.
	$codeCount = New-SelfXCodeManifest -Stage $pristine -Version '9.9.9'
	$configCount = New-SelfXConfigManifest -Stage $pristine
	$count = $codeCount + $configCount
	Assert-Equal $count $expectedCount 'generator: every file of Sources, the licence texts, Uninstall.ps1, Bin\Audio, Bin\Disturb, Bin\Native, Bin\Search and the two programs is listed in one of the two lists'
	$manifest = Get-Content -LiteralPath (Get-ListPath $pristine 'SelfX.Code.json') -Raw | ConvertFrom-Json
	$configManifest = Get-Content -LiteralPath (Get-ListPath $pristine 'SelfX.Config.json') -Raw | ConvertFrom-Json
	Assert-Equal $manifest.ManifestVersion 1 'code list: format 1'
	Assert-Equal $configManifest.ManifestVersion 1 'configuration list: format 1'
	Assert-Equal $manifest.ToolVersion '9.9.9' 'code list: version'
	Assert-Equal ($null -eq $manifest.BuiltUtc) $true 'code list: no build time (same contents give the same bytes)'
	Assert-Equal ($null -eq $manifest.ConfigRevision) $true 'code list: no configuration revision'
	Assert-Equal ($null -eq $configManifest.ToolVersion) $true 'configuration list: no version (the version is a property of the code)'
	Assert-Equal ($null -eq $configManifest.BuiltUtc) $true 'configuration list: no BuiltUtc any more'
	Assert-Equal ((Get-ConfigRevisionText (Get-ListPath $pristine 'SelfX.Config.json')) -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$') $true 'configuration list: ConfigRevision is a UTC time (yyyy-MM-ddTHH:mm:ssZ)'
	foreach ($name in 'Uninstall.ps1', 'Self_X.ps1', 'Scripts_to_run/SelfX_Device_SyncTime.ps1', 'Languages/de.xml', 'logo.png', 'HealthChecks/Check-Compliance.ps1') {
		Assert-Equal ($null -ne $manifest.Files.$name) $true "code list contains $name"
		Assert-Equal ($null -eq $configManifest.Files.$name) $true "configuration list does not contain $name"
	}
	foreach ($name in 'Tool_Config.xml', 'Issues_List.xml', 'Health_Config.xml', 'Ticket_Config.xml', 'Network_Test_Config.xml', 'Branding/company_logo.png') {
		Assert-Equal ($null -ne $configManifest.Files.$name) $true "configuration list contains $name"
		Assert-Equal ($null -eq $manifest.Files.$name) $true "code list does not contain $name"
	}
	foreach ($listName in 'SelfX.Code.json', 'SelfX.Config.json') { Assert-Equal ($null -eq $manifest.Files.$listName -and $null -eq $configManifest.Files.$listName) $true "no list contains $listName" }
	foreach ($name in @('Audio/SelfXAudio.dll', 'Disturb/SelfXDisturb.dll', 'Native/SelfXNative.dll', 'Search/SelfXSearch.dll') + $script:SelfXLicenseFileNames) {
		Assert-Equal ($null -ne $manifest.Files.$name) $true "code list contains $name"
	}
	foreach ($name in 'SelfXService.exe', 'SelfX.exe') {
		Assert-Equal ($null -ne $manifest.Files.$name) $true "code list contains $name"
		Assert-Equal $manifest.Files.$name (Get-SelfXFileSha256 -LiteralPath (Join-Path $pristine "Bin\$name")) "code list: SHA256 of $name"
	}
	Assert-Equal $manifest.Files.'Licenses/NOTICE.en.md' (Get-SelfXFileSha256 -LiteralPath (Join-Path $pristine 'App\Licenses\NOTICE.en.md')) 'code list: SHA256 of a licence text'
	Assert-Equal (@($manifest.Files.PSObject.Properties.Name) | Where-Object { $_ -like 'WinRT/*' }).Count 0 'removed projection: nothing below WinRT/ in the code list'
	Assert-Equal $manifest.Files.'Audio/SelfXAudio.dll' (Get-SelfXFileSha256 -LiteralPath (Join-Path $pristine 'Bin\Audio\SelfXAudio.dll')) 'code list: SHA256 of the audio library'
	Assert-Equal $manifest.Files.'Disturb/SelfXDisturb.dll' (Get-SelfXFileSha256 -LiteralPath (Join-Path $pristine 'Bin\Disturb\SelfXDisturb.dll')) 'code list: SHA256 of the disturb library'
	Assert-Equal $manifest.Files.'Native/SelfXNative.dll' (Get-SelfXFileSha256 -LiteralPath (Join-Path $pristine 'Bin\Native\SelfXNative.dll')) 'code list: SHA256 of the native library'
	# The on-premises AI interface was removed: nothing of it is a file of the project, and no part of the package names it.
	$removedNames = 'Assist/SelfX.Assist.exe', 'AssistHelper.ps1', 'AssistPolicy.ps1', 'Assist_Config.xml', 'DiagnosticPayload.ps1'
	foreach ($name in $removedNames) {
		Assert-Equal (($script:SelfXCodeFileNames + $script:SelfXConfigFileNames) -contains $name) $false "removed AI interface: $name is no file of the project"
		Assert-Equal ($null -eq $manifest.Files.$name -and $null -eq $configManifest.Files.$name) $true "removed AI interface: no list contains $name"
	}
	Assert-Equal (@($manifest.Files.PSObject.Properties.Name) | Where-Object { $_ -like 'Assist/*' }).Count 0 'removed AI interface: nothing below Assist/ in the code list'
	$serviceParts = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'Service\SelfXService') -Filter '*.cs' -File | ForEach-Object { 'Service\SelfXService\' + $_.Name })
	Assert-Equal ($serviceParts.Count -gt 1 -and $serviceParts -contains 'Service\SelfXService\SelfXService.cs') $true 'R7: the parts of the service are found'
	foreach ($file in @('Install.ps1', 'Uninstall.ps1') + $serviceParts) {
		$text = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $file))
		$end = if ($file -like '*.cs') { $text.IndexOf('*/') } else { $text.IndexOf('#>') }
		$body = $text.Substring([Math]::Max(0, $end))
		Assert-Equal ($body -match 'SelfX\.Assist|Assist_Config|SelfXAssist|Bin\\Assist|''Assist/') $false "removed AI interface: $file names nothing of it (outside the history)"
	}
	Assert-Equal (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'Service\SelfXAssist.cs')) $false 'removed AI interface: no source Service\SelfXAssist.cs'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'Service\Projects\SelfXAssist')) $false 'removed AI interface: no project SelfXAssist'
	# A left-over Bin\Assist of an older build is not taken into the package lists.
	$stray = Join-Path $pristine 'Bin\Assist'
	New-Item -ItemType Directory -Path $stray -Force | Out-Null
	[IO.File]::WriteAllBytes((Join-Path $stray 'SelfX.Assist.exe'), [byte[]](29, 30, 31, 32))
	$strayEntries = @(Get-SelfXPackageEntries -Stage $pristine | Where-Object { $_.Name -like 'Assist/*' })
	Assert-Equal $strayEntries.Count 0 'removed AI interface: a left-over Bin\Assist is not an entry of the package'
	Remove-Item -LiteralPath $stray -Recurse -Force
	Assert-Equal $manifest.Files.'Search/SelfXSearch.dll' (Get-SelfXFileSha256 -LiteralPath (Join-Path $pristine 'Bin\Search\SelfXSearch.dll')) 'code list: SHA256 of the search library'
	# The lists are in App and Config: they must not count as extra files.
	Assert-Equal (Test-SelfXFileManifest -PackageFolder $pristine) ($count) 'check: the unchanged package is accepted'

	# A changed logo of the company changes only SelfX.Config.json and the configuration digest; SelfX.Code.json stays byte-identical.
	$logoStage = Join-Path $root 'logo'
	Copy-Item -LiteralPath $pristine -Destination $logoStage -Recurse
	Remove-Item -LiteralPath (Get-ListPath $logoStage 'SelfX.Code.json'), (Get-ListPath $logoStage 'SelfX.Config.json')
	[IO.File]::WriteAllBytes((Join-Path $logoStage 'Config\Branding\company_logo.png'), [byte[]](1, 1, 1, 1, 1))
	[void](New-SelfXCodeManifest -Stage $logoStage -Version '9.9.9'); [void](New-SelfXConfigManifest -Stage $logoStage)
	$codeBefore = [IO.File]::ReadAllBytes((Get-ListPath $logoStage 'SelfX.Code.json'))
	$configBefore = [IO.File]::ReadAllBytes((Get-ListPath $logoStage 'SelfX.Config.json'))
	$codeDigestBefore = Get-SelfXListDigest -Stage $logoStage -ListName 'SelfX.Code.json'
	$configDigestBefore = Get-SelfXListDigest -Stage $logoStage -ListName 'SelfX.Config.json'
	[IO.File]::WriteAllBytes((Join-Path $logoStage 'Config\Branding\company_logo.png'), [byte[]](2, 2, 2, 2, 2))
	Start-Sleep -Seconds 1
	[void](New-SelfXCodeManifest -Stage $logoStage -Version '9.9.9'); [void](New-SelfXConfigManifest -Stage $logoStage)
	Assert-Equal ([Convert]::ToBase64String([IO.File]::ReadAllBytes((Get-ListPath $logoStage 'SelfX.Code.json'))) -ceq [Convert]::ToBase64String($codeBefore)) $true 'logo changed: SelfX.Code.json is byte-identical'
	Assert-Equal ([Convert]::ToBase64String([IO.File]::ReadAllBytes((Get-ListPath $logoStage 'SelfX.Config.json'))) -ceq [Convert]::ToBase64String($configBefore)) $false 'logo changed: SelfX.Config.json changes'
	Assert-Equal (Get-SelfXListDigest -Stage $logoStage -ListName 'SelfX.Code.json') $codeDigestBefore 'logo changed: the code digest stays'
	Assert-Equal ((Get-SelfXListDigest -Stage $logoStage -ListName 'SelfX.Config.json') -ne $configDigestBefore) $true 'logo changed: the configuration digest changes'
	Assert-Equal (Test-SelfXFileManifest -PackageFolder $logoStage) $count 'logo changed: the new package is accepted'
	# The same package built twice gives the same code list (no build time in it).
	Start-Sleep -Seconds 1
	[void](New-SelfXCodeManifest -Stage $logoStage -Version '9.9.9')
	Assert-Equal ([Convert]::ToBase64String([IO.File]::ReadAllBytes((Get-ListPath $logoStage 'SelfX.Code.json'))) -ceq [Convert]::ToBase64String($codeBefore)) $true 'rebuilt: SelfX.Code.json is byte-identical'

	# The version is a property of the code: changing the version changes no configuration file, changing the configuration does not
	# change the version.
	$versionStage = Join-Path $root 'version'
	function New-VersionStage([string]$Version, [string]$LegacyVersionElement) {
		if (Test-Path -LiteralPath $versionStage) { Remove-Item -LiteralPath $versionStage -Recurse -Force }
		Copy-Item -LiteralPath $pristine -Destination $versionStage -Recurse
		Remove-Item -LiteralPath (Get-ListPath $versionStage 'SelfX.Code.json'), (Get-ListPath $versionStage 'SelfX.Config.json')
		if ($LegacyVersionElement) {
			# A Tool_Config.xml of a company that still has the old element: tolerated, but never evaluated.
			$configFile = Join-Path $versionStage 'Config\Tool_Config.xml'
			$text = [IO.File]::ReadAllText($configFile)
			[IO.File]::WriteAllText($configFile, $text.Replace('<GUI_Config>', "<GUI_Config><Tool_Version>$LegacyVersionElement</Tool_Version>"), (New-Object System.Text.UTF8Encoding($true)))
		}
		[void](New-SelfXCodeManifest -Stage $versionStage -Version $Version)
		[void](New-SelfXConfigManifest -Stage $versionStage -ConfigRevision '2026-11-27T10:00:00Z')
		return @{
			CodeBytes   = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Get-ListPath $versionStage 'SelfX.Code.json')))
			ConfigBytes = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Get-ListPath $versionStage 'SelfX.Config.json')))
			CodeFiles   = (Get-ListFiles (Get-ListPath $versionStage 'SelfX.Code.json'))
			ConfigFiles = (Get-ListFiles (Get-ListPath $versionStage 'SelfX.Config.json'))
			CodeDigest  = (Get-SelfXListDigest -Stage $versionStage -ListName 'SelfX.Code.json')
			ConfigDigest = (Get-SelfXListDigest -Stage $versionStage -ListName 'SelfX.Config.json')
			Version     = (Get-Content -LiteralPath (Get-ListPath $versionStage 'SelfX.Code.json') -Raw | ConvertFrom-Json).ToolVersion
		}
	}
	$versionA = New-VersionStage '3.0.2'
	$versionB = New-VersionStage '3.0.3'
	Assert-Equal $versionA.Version '3.0.2' 'version: the code list carries the version of the run'
	Assert-Equal $versionB.Version '3.0.3' 'version: a new version is written into the code list'
	Assert-Equal ($versionA.CodeBytes -ceq $versionB.CodeBytes) $false 'version: a new version changes SelfX.Code.json'
	Assert-Equal ($versionA.ConfigBytes -ceq $versionB.ConfigBytes) $true 'version: a new version does not change SelfX.Config.json (same bytes)'
	Assert-Equal $versionB.ConfigDigest $versionA.ConfigDigest 'version: a new version does not change the configuration digest'
	Assert-Equal (($versionA.ConfigFiles.Keys | ForEach-Object { "$_=$($versionA.ConfigFiles[$_])" }) -join ';') (($versionB.ConfigFiles.Keys | ForEach-Object { "$_=$($versionB.ConfigFiles[$_])" }) -join ';') 'version: a new version changes no configuration file (all hashes the same)'
	Assert-Equal (($versionA.CodeFiles.Keys | ForEach-Object { "$_=$($versionA.CodeFiles[$_])" }) -join ';') (($versionB.CodeFiles.Keys | ForEach-Object { "$_=$($versionB.CodeFiles[$_])" }) -join ';') 'version: a new version changes no file of the code either (the version is in no file of the package)'
	Assert-Equal $versionB.CodeDigest $versionA.CodeDigest 'version: the code digest does not contain the version (only changed files change it)'
	# The configuration changes (logo, a setting, a new own script): the version and the code files stay.
	New-VersionStage '3.0.2' | Out-Null
	[IO.File]::WriteAllBytes((Join-Path $versionStage 'Config\Branding\company_logo.png'), [byte[]](4, 4, 4, 4))
	Add-Content -LiteralPath (Join-Path $versionStage 'Config\Ticket_Config.xml') -Value '<!-- changed -->'
	[void](New-SelfXConfigManifest -Stage $versionStage -ConfigRevision '2026-11-27T11:00:00Z')
	$configChanged = @{
		CodeBytes    = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Get-ListPath $versionStage 'SelfX.Code.json')))
		ConfigDigest = (Get-SelfXListDigest -Stage $versionStage -ListName 'SelfX.Config.json')
		Revision     = (Get-ConfigRevisionText (Get-ListPath $versionStage 'SelfX.Config.json'))
	}
	Assert-Equal ($configChanged.CodeBytes -ceq $versionA.CodeBytes) $true 'configuration changed: SelfX.Code.json is byte-identical (version and code files stay)'
	Assert-Equal ($configChanged.ConfigDigest -ne $versionA.ConfigDigest) $true 'configuration changed: the configuration digest changes'
	Assert-Equal $configChanged.Revision '2026-11-27T11:00:00Z' 'configuration changed: ConfigRevision is the time that the run was given'
	# The ConfigRevision alone is not part of the digest: the same configuration at another time has the same digest.
	[void](New-SelfXConfigManifest -Stage $versionStage -ConfigRevision '2030-01-01T00:00:00Z')
	Assert-Equal (Get-SelfXListDigest -Stage $versionStage -ListName 'SelfX.Config.json') $configChanged.ConfigDigest 'configuration changed: another ConfigRevision with the same files gives the same digest'
	# An old Tool_Version element in Tool_Config.xml is tolerated and never evaluated: the version is the one of the run, and the code list
	# does not depend on it.
	$legacyA = New-VersionStage '3.0.2' '1.1.1'
	$legacyB = New-VersionStage '3.0.2' '2.2.2'
	Assert-Equal $legacyA.Version '3.0.2' 'legacy Tool_Version: the code list has the version of the run, not the one of Tool_Config.xml'
	Assert-Equal ($legacyA.CodeBytes -ceq $versionA.CodeBytes) $true 'legacy Tool_Version: SelfX.Code.json is the same as without the element'
	Assert-Equal ($legacyA.CodeBytes -ceq $legacyB.CodeBytes) $true 'legacy Tool_Version: another value in Tool_Config.xml does not change SelfX.Code.json'
	Assert-Equal ($legacyA.ConfigDigest -ne $legacyB.ConfigDigest) $true 'legacy Tool_Version: the element is only a changed configuration file (the configuration digest)'
	# The generators refuse a version or revision that is not allowed (fail closed).
	foreach ($bad in '', ' ', '3.0.2 beta', '..\x', '3.0.2;calc', ('1' * 31), "3.0.2`n3.0.3") {
		Assert-Throws { New-SelfXCodeManifest -Stage $versionStage -Version $bad } 'Invalid version' "generator: the version '$($bad -replace '\s', '_')' is refused" -OrBinding
	}
	foreach ($bad in 'now', '2026-11-27', '2026-11-27 10:00:00', '2026-11-27T10:00:00+01:00', "2026-11-27T10:00:00Z`n", '2026-11-27T10:00:00Z;x') {
		Assert-Throws { New-SelfXConfigManifest -Stage $versionStage -ConfigRevision $bad } 'Invalid ConfigRevision' "generator: the ConfigRevision '$($bad -replace '\s', '_')' is refused"
	}
	[void](New-SelfXConfigManifest -Stage $versionStage)
	$defaultRevision = Get-ConfigRevisionText (Get-ListPath $versionStage 'SelfX.Config.json')
	Assert-Equal ($defaultRevision -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$') $true 'ConfigRevision: without a value it is written in the format yyyy-MM-ddTHH:mm:ssZ'
	$revisionTime = [DateTime]::ParseExact($defaultRevision, "yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal)
	Assert-Equal ([Math]::Abs(([DateTime]::UtcNow - $revisionTime).TotalMinutes) -lt 5) $true 'ConfigRevision: without a value it is the current UTC time'
	Remove-Item -LiteralPath $versionStage -Recurse -Force

	# Version.txt: one line, only the allowed characters.
	$versionFiles = Join-Path $root 'versionfiles'
	New-Item -ItemType Directory -Path $versionFiles -Force | Out-Null
	$versionFile = Join-Path $versionFiles 'Version.txt'
	foreach ($case in @(@("3.0.2`n", '3.0.2'), @("3.0.2`r`n", '3.0.2'), @('3.0.2', '3.0.2'), @("  3.0.2  `n`n", '3.0.2'), @("`n3.0.2-rc.1`n", '3.0.2-rc.1'))) {
		[IO.File]::WriteAllText($versionFile, $case[0])
		Assert-Equal (Get-SelfXVersionFromFile -Path $versionFile) $case[1] "Version.txt: '$($case[0] -replace '\s', '_')' gives $($case[1])"
	}
	[IO.File]::WriteAllText($versionFile, "3.0.2`n", (New-Object System.Text.UTF8Encoding($true)))
	Assert-Equal (Get-SelfXVersionFromFile -Path $versionFile) '3.0.2' 'Version.txt: a byte order mark is accepted'
	foreach ($bad in '', "`n", '   ', "3.0.2`n3.0.3", "3.0.2`n# comment", '3.0.2 beta', '..\evil', '3.0.2/../x', '$(calc)', ('1' * 31), '3,0,2') {
		[IO.File]::WriteAllText($versionFile, $bad)
		Assert-Throws { Get-SelfXVersionFromFile -Path $versionFile } 'exactly one line|Invalid version' "Version.txt: '$($bad -replace '\s', '_')' is refused"
	}
	Assert-Throws { Get-SelfXVersionFromFile -Path (Join-Path $versionFiles 'missing.txt') } 'version file is missing' 'Version.txt: a missing file is refused'
	Assert-Throws { Get-SelfXVersionFromFile -Path $versionFiles } 'version file is missing' 'Version.txt: a folder is refused'
	Remove-Item -LiteralPath $versionFiles -Recurse -Force

	# Install.ps1 reads the version from the code list of the package (Get-SelfXPackageToolVersion).
	Reset-Package
	Assert-Equal (Get-SelfXPackageToolVersion -PackageFolder $package) '9.9.9' 'install: the version of the package is ToolVersion of SelfX.Code.json'
	Reset-Package; Remove-Item -LiteralPath (Get-ListPath $package 'SelfX.Code.json')
	Assert-Throws { Get-SelfXPackageToolVersion -PackageFolder $package } 'has no version' 'install: a package without SelfX.Code.json has no version (refused)'
	Reset-Package; Set-Content -LiteralPath (Get-ListPath $package 'SelfX.Code.json') -Value '{ not json'
	Assert-Throws { Get-SelfXPackageToolVersion -PackageFolder $package } 'not valid JSON' 'install: a broken SelfX.Code.json is refused'
	Reset-Package; Set-Content -LiteralPath (Get-ListPath $package 'SelfX.Code.json') -Value '"9.9.9"'
	Assert-Throws { Get-SelfXPackageToolVersion -PackageFolder $package } 'no valid ToolVersion' 'install: a list that is only a string is refused'
	foreach ($bad in $null, '', ' ', '9.9.9 x', '..\evil', '9.9.9"; calc; "', ('1' * 31), "9.9.9`n9.9.10") {
		Reset-Package
		[IO.File]::WriteAllText((Get-ListPath $package 'SelfX.Code.json'), (([ordered]@{ ManifestVersion = 1; ToolVersion = $bad; Files = @{ 'Uninstall.ps1' = 'AA' } }) | ConvertTo-Json))
		Assert-Throws { Get-SelfXPackageToolVersion -PackageFolder $package } 'no valid ToolVersion' "install: the ToolVersion '$("$bad" -replace '\s', '_')' is refused"
	}
	Reset-Package; Set-Content -LiteralPath (Get-ListPath $package 'SelfX.Code.json') -Value '{"ManifestVersion":1,"Files":{"Uninstall.ps1":"AA"}}'
	Assert-Throws { Get-SelfXPackageToolVersion -PackageFolder $package } 'no valid ToolVersion' 'install: a list without ToolVersion is refused'
	Reset-Package; $codeListOnly = Get-Content -LiteralPath (Get-ListPath $package 'SelfX.Config.json') -Raw
	Assert-Equal ($codeListOnly -match 'ToolVersion') $false 'install: the configuration list has no version that could be taken instead'

	# An own script of the company is Code for nobody: it goes into SelfX.Config.json and the check accepts it.
	New-Item -ItemType Directory -Path (Join-Path $logoStage 'Config\Scripts_to_run') -Force | Out-Null
	[IO.File]::WriteAllText((Join-Path $logoStage 'Config\Scripts_to_run\Own_Action.ps1'), 'Write-Output 1')
	[void](New-SelfXCodeManifest -Stage $logoStage -Version '9.9.9'); [void](New-SelfXConfigManifest -Stage $logoStage)
	Assert-Equal ($null -ne (Get-ListFiles (Get-ListPath $logoStage 'SelfX.Config.json'))['Scripts_to_run/Own_Action.ps1']) $true 'own script: listed in SelfX.Config.json'
	Assert-Equal ($null -eq (Get-ListFiles (Get-ListPath $logoStage 'SelfX.Code.json'))['Scripts_to_run/Own_Action.ps1']) $true 'own script: not in SelfX.Code.json'
	Assert-Equal (Test-SelfXFileManifest -PackageFolder $logoStage) ($count + 1) 'own script: the package is accepted'
	# A file that no rule knows stops the generator (fail closed).
	[IO.File]::WriteAllText((Join-Path $logoStage 'App\Unknown.dll'), 'x')
	Assert-Throws { New-SelfXCodeManifest -Stage $logoStage -Version '9.9.9' } 'belongs to no file class' 'generator: an unknown file stops the build'
	Assert-Throws { New-SelfXConfigManifest -Stage $logoStage } 'belongs to no file class' 'generator: an unknown file stops the build (configuration list)'
	Remove-Item -LiteralPath (Join-Path $logoStage 'App\Unknown.dll')
	# A file in the wrong folder of the package stops the generator: an own script in App, a settings file in App, a project file in Config.
	Move-Item -LiteralPath (Join-Path $logoStage 'Config\Scripts_to_run\Own_Action.ps1') -Destination (Join-Path $logoStage 'App\Scripts_to_run\Own_Action.ps1')
	Assert-Throws { New-SelfXConfigManifest -Stage $logoStage } 'Own_Action.ps1 is in the folder App but belongs to the class Config' 'generator: an own script in App is refused'
	Remove-Item -LiteralPath (Join-Path $logoStage 'App\Scripts_to_run\Own_Action.ps1')
	Copy-Item -LiteralPath (Join-Path $logoStage 'App\SelfXPaths.ps1') -Destination (Join-Path $logoStage 'Config\SelfXPaths.ps1')
	Assert-Throws { New-SelfXCodeManifest -Stage $logoStage -Version '9.9.9' } 'Duplicate file name|SelfXPaths.ps1 is in the folder Config but belongs to the class Code' 'generator: a project file in Config is refused'
	Remove-Item -LiteralPath $logoStage -Recurse -Force

	Reset-Package
	Assert-Equal (Test-SelfXFileManifest -PackageFolder $package) $count 'check: a copy of the package is accepted'

	# Tampering is refused before anything is installed.
	Reset-Package; Add-Content -LiteralPath (Join-Path $package 'App\Scripts_to_run\SelfX_Device_SyncTime.ps1') -Value '# changed'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'does not match its SHA256' 'check: a changed script is refused'
	Reset-Package; Set-Content -LiteralPath (Join-Path $package 'App\Scripts_to_run\Evil.ps1') -Value 'calc.exe'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'not listed' 'check: an extra script in Scripts_to_run is refused'
	Reset-Package; Set-Content -LiteralPath (Join-Path $package 'App\Extra.dll') -Value 'x'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'not listed' 'check: an extra file in App is refused'
	Reset-Package; Set-Content -LiteralPath (Join-Path $package 'Config\Extra.xml') -Value '<x />'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Extra.xml is in the package but not listed in SelfX.Config.json' 'check: an extra file in Config is refused'
	# A file in the wrong folder of the package: a settings file in App, a project script in Config.
	Reset-Package; Copy-Item -LiteralPath (Join-Path $package 'Config\Tool_Config.xml') -Destination (Join-Path $package 'App\Tool_Config.xml')
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Tool_Config.xml is in the package but not listed in SelfX.Code.json' 'check: a settings file in App is refused'
	Reset-Package; Copy-Item -LiteralPath (Join-Path $package 'App\Self_X.ps1') -Destination (Join-Path $package 'Config\Self_X.ps1')
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Self_X.ps1 is in the package but not listed in SelfX.Config.json' 'check: a project script in Config is refused'
	# A package in the old layout (folder Sources) is refused.
	Reset-Package; New-Item -ItemType Directory -Path (Join-Path $package 'Sources') -Force | Out-Null
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'old layout' 'check: a package with the folder Sources is refused'
	Reset-Package; Remove-Item -LiteralPath (Join-Path $package 'Config\Issues_List.xml')
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'missing in the package' 'check: a missing file is refused'
	Reset-Package; Add-Content -LiteralPath (Join-Path $package 'App\Licenses\NOTICE.en.md') -Value 'x'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Licenses/NOTICE.en.md does not match its SHA256' 'check: a changed licence text is refused'
	Reset-Package; Remove-Item -LiteralPath (Join-Path $package 'App\Licenses\dotnet-runtime.LICENSE.TXT')
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'missing in the package' 'check: a missing licence text is refused'
	Reset-Package; Add-Content -LiteralPath (Join-Path $package 'Bin\Audio\SelfXAudio.dll') -Value 'x'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Audio/SelfXAudio.dll does not match its SHA256' 'check: a changed audio library is refused'
	Reset-Package; Set-Content -LiteralPath (Join-Path $package 'Bin\Audio\Extra.dll') -Value 'x'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Audio/Extra.dll is in the package but not listed' 'check: an extra audio file is refused'
	Reset-Package; Remove-Item -LiteralPath (Join-Path $package 'Bin\Audio\SelfXAudio.dll')
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'missing in the package' 'check: a missing audio library is refused'
	Reset-Package; Add-Content -LiteralPath (Join-Path $package 'Bin\Disturb\SelfXDisturb.dll') -Value 'x'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Disturb/SelfXDisturb.dll does not match its SHA256' 'check: a changed disturb library is refused'
	Reset-Package; Set-Content -LiteralPath (Join-Path $package 'Bin\Disturb\Extra.dll') -Value 'x'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Disturb/Extra.dll is in the package but not listed' 'check: an extra disturb file is refused'
	Reset-Package; Remove-Item -LiteralPath (Join-Path $package 'Bin\Disturb\SelfXDisturb.dll')
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'missing in the package' 'check: a missing disturb library is refused'
	Reset-Package; Add-Content -LiteralPath (Join-Path $package 'Bin\Native\SelfXNative.dll') -Value 'x'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Native/SelfXNative.dll does not match its SHA256' 'check: a changed native library is refused'
	Reset-Package; Set-Content -LiteralPath (Join-Path $package 'Bin\Native\Extra.dll') -Value 'x'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Native/Extra.dll is in the package but not listed' 'check: an extra native file is refused'
	Reset-Package; Remove-Item -LiteralPath (Join-Path $package 'Bin\Native\SelfXNative.dll')
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'missing in the package' 'check: a missing native library is refused'
	Reset-Package; Add-Content -LiteralPath (Join-Path $package 'Bin\Search\SelfXSearch.dll') -Value 'x'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Search/SelfXSearch.dll does not match its SHA256' 'check: a changed search library is refused'
	Reset-Package; Set-Content -LiteralPath (Join-Path $package 'Bin\Search\version.dll') -Value 'x'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Search/version.dll is in the package but not listed' 'check: an extra file next to the search library (DLL sideloading) is refused'
	Reset-Package; Remove-Item -LiteralPath (Join-Path $package 'Bin\Search\SelfXSearch.dll')
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'missing in the package' 'check: a missing search library is refused'
	# Fall-back: a package with the Windows SDK projection in Bin\WinRT is refused by the generator; a projection DLL in App by the check.
	Reset-Package; New-Item -ItemType Directory -Path (Join-Path $package 'Bin\WinRT') -Force | Out-Null; [IO.File]::WriteAllBytes((Join-Path $package 'Bin\WinRT\Microsoft.Windows.SDK.NET.dll'), [byte[]](5, 6, 7, 8))
	Assert-Throws { New-SelfXCodeManifest -Stage $package -Version '9.9.9' } 'Bin\\WinRT' 'generator: a package with Bin\WinRT is refused'
	Reset-Package; New-Item -ItemType Directory -Path (Join-Path $package 'App\WinRT') -Force | Out-Null; [IO.File]::WriteAllBytes((Join-Path $package 'App\WinRT\WinRT.Runtime.dll'), [byte[]](5, 6))
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'WinRT/WinRT.Runtime.dll is in the package but not listed' 'check: a projection DLL in App is refused'
	foreach ($program in 'SelfXService.exe', 'SelfX.exe') {
		Reset-Package; [IO.File]::WriteAllBytes((Join-Path $package "Bin\$program"), [byte[]](99, 99))
		Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } "$([regex]::Escape($program)) does not match its SHA256" "check: a changed $program is refused"
		Reset-Package; Remove-Item -LiteralPath (Join-Path $package "Bin\$program")
		Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'missing in the package' "check: a missing $program is refused"
	}
	Reset-Package; Add-Content -LiteralPath (Join-Path $package 'Uninstall.ps1') -Value '# changed'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'does not match its SHA256' 'check: a changed Uninstall.ps1 is refused'
	Reset-Package; Add-Content -LiteralPath (Join-Path $package 'Config\Health_Config.xml') -Value '<!-- changed -->'
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'does not match its SHA256' 'check: a changed catalog configuration is refused'

	# A broken or unexpected list is refused, a missing list is reported.
	foreach ($listName in 'SelfX.Code.json', 'SelfX.Config.json') {
		Reset-Package; Set-Content -LiteralPath (Get-ListPath $package $listName) -Value '{ not json'
		Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'not valid JSON' "check: broken JSON in $listName is refused"
		Reset-Package; Set-Content -LiteralPath (Get-ListPath $package $listName) -Value '{"ManifestVersion":2,"Files":{"Uninstall.ps1":"00"}}'
		Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'unknown format' "check: an unknown format in $listName is refused"
		foreach ($bad in '../Install.ps1', 'a/../../b.ps1', 'C:/Windows/x.ps1', '/etc/x', 'a//b.ps1', '.hidden/..') {
			Reset-Package
			Set-List (Get-ListPath $package $listName) ([ordered]@{ $bad = 'AA' })
			Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'unsupported name' "check: the name '$bad' in $listName is refused"
		}
		Reset-Package; Remove-Item -LiteralPath (Get-ListPath $package $listName)
		$other = if ($listName -eq 'SelfX.Code.json') { 'SelfX.Config.json' } else { 'SelfX.Code.json' }
		Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } "$([regex]::Escape($listName)) is missing in the package" "check: a package with only $other is refused"
	}
	# A list without Uninstall.ps1 or without one of the programs is refused.
	foreach ($missing in 'Uninstall.ps1', 'SelfXService.exe', 'SelfX.exe') {
		Reset-Package; $files = Get-ListFiles (Get-ListPath $package 'SelfX.Code.json'); $files.Remove($missing)
		Set-List (Get-ListPath $package 'SelfX.Code.json') $files
		Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } "$([regex]::Escape($missing)) is not listed" "check: a code list without $missing is refused"
	}
	# A file in both lists, a file in none, and a file in the wrong list are refused.
	Reset-Package; $codeFiles = Get-ListFiles (Get-ListPath $package 'SelfX.Code.json'); $configFiles = Get-ListFiles (Get-ListPath $package 'SelfX.Config.json')
	$configFiles['Scripts_to_run/SelfX_Device_SyncTime.ps1'] = $codeFiles['Scripts_to_run/SelfX_Device_SyncTime.ps1']
	Set-List (Get-ListPath $package 'SelfX.Config.json') $configFiles
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'listed in both SelfX.Code.json and SelfX.Config.json' 'check: a file in both lists is refused'
	Reset-Package; $codeFiles = Get-ListFiles (Get-ListPath $package 'SelfX.Code.json'); $codeFiles.Remove('Self_X.ps1')
	Set-List (Get-ListPath $package 'SelfX.Code.json') $codeFiles
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Self_X.ps1 is in the package but not listed' 'check: a file in no list is refused'
	Reset-Package; $codeFiles = Get-ListFiles (Get-ListPath $package 'SelfX.Code.json'); $configFiles = Get-ListFiles (Get-ListPath $package 'SelfX.Config.json')
	$codeFiles['Tool_Config.xml'] = $configFiles['Tool_Config.xml']; $configFiles.Remove('Tool_Config.xml')
	Set-List (Get-ListPath $package 'SelfX.Code.json') $codeFiles; Set-List (Get-ListPath $package 'SelfX.Config.json') $configFiles
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Tool_Config.xml must not be listed in SelfX.Code.json' 'check: a settings file in the code list is refused'
	Reset-Package; $codeFiles = Get-ListFiles (Get-ListPath $package 'SelfX.Code.json'); $configFiles = Get-ListFiles (Get-ListPath $package 'SelfX.Config.json')
	$configFiles['Branding/company_logo.png'] = $configFiles['Branding/company_logo.png']; $codeFiles['Branding/company_logo.png'] = $configFiles['Branding/company_logo.png']; $configFiles.Remove('Branding/company_logo.png')
	Set-List (Get-ListPath $package 'SelfX.Code.json') $codeFiles; Set-List (Get-ListPath $package 'SelfX.Config.json') $configFiles
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Branding/company_logo.png must not be listed in SelfX.Code.json' 'check: a file of Branding in the code list is refused'
	foreach ($moved in 'SelfXService.exe', 'Uninstall.ps1', 'Self_X.ps1', 'logo.png', 'Licenses/LICENSE.md', 'Languages/de.xml/../x') {
		Reset-Package; $codeFiles = Get-ListFiles (Get-ListPath $package 'SelfX.Code.json'); $configFiles = Get-ListFiles (Get-ListPath $package 'SelfX.Config.json')
		if ($codeFiles.Contains($moved)) { $configFiles[$moved] = $codeFiles[$moved]; $codeFiles.Remove($moved) } else { $configFiles[$moved] = 'AA' }
		Set-List (Get-ListPath $package 'SelfX.Code.json') $codeFiles; Set-List (Get-ListPath $package 'SelfX.Config.json') $configFiles
		Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'must not be listed in SelfX.Config.json|unsupported name' "check: '$moved' in the configuration list is refused"
	}
	Reset-Package; $files = Get-ListFiles (Get-ListPath $package 'SelfX.Code.json'); $files['Extra.dll'] = 'AA'
	Set-List (Get-ListPath $package 'SelfX.Code.json') $files
	Assert-Throws { Test-SelfXFileManifest -PackageFolder $package } 'Extra.dll is listed in SelfX.Code.json but missing in the package' 'check: a listed file that is not in the package is refused'
	Reset-Package; Remove-Item -LiteralPath (Get-ListPath $package 'SelfX.Code.json'), (Get-ListPath $package 'SelfX.Config.json')
	Assert-Equal ($null -eq (Test-SelfXFileManifest -PackageFolder $package)) $true 'check: a package without the lists is reported as not checked'

	# The generator refuses a package without one of the programs.
	foreach ($program in 'SelfXService.exe', 'SelfX.exe') {
		Reset-Package; Remove-Item -LiteralPath (Join-Path $package "Bin\$program")
		Assert-Throws { New-SelfXCodeManifest -Stage $package -Version '9.9.9' } "Bin\\$([regex]::Escape($program)) is missing" "generator: a package without $program is refused"
	}

	# The installed folder after copying: the same list, the files at their installed places.
	New-InstalledCopy
	Assert-Equal (Test-SelfXInstalledFiles -InstallFolder $installed) $count 'installed: the unchanged installation is accepted'
	foreach ($program in 'SelfXService.exe', 'SelfX.exe') {
		New-InstalledCopy; [IO.File]::WriteAllBytes((Join-Path $installed "App\$program"), [byte[]](99, 99))
		Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } "$([regex]::Escape($program)) in the folder App does not match" "installed: a changed $program is refused"
		New-InstalledCopy; Remove-Item -LiteralPath (Join-Path $installed "App\$program")
		Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } "$([regex]::Escape($program)) is missing in the folder App" "installed: a missing $program is refused"
	}
	New-InstalledCopy; Add-Content -LiteralPath (Join-Path $installed 'App\Scripts_to_run\SelfX_Device_SyncTime.ps1') -Value '# changed'
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'does not match its SHA256' 'installed: a changed script is refused'
	New-InstalledCopy; Add-Content -LiteralPath (Join-Path $installed 'App\Licenses\NOTICE.md') -Value 'x'
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'Licenses/NOTICE.md in the folder App does not match' 'installed: a changed licence text is refused'
	New-InstalledCopy; New-Item -ItemType Directory -Path (Join-Path $installed 'App\WinRT') | Out-Null; [IO.File]::WriteAllBytes((Join-Path $installed 'App\WinRT\Microsoft.Windows.SDK.NET.dll'), [byte[]](1, 2))
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'WinRT/Microsoft.Windows.SDK.NET.dll' 'installed: a left-over App\WinRT is refused'
	New-InstalledCopy; Remove-Item -LiteralPath (Join-Path $installed 'Config\Issues_List.xml')
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'Issues_List.xml is missing in the folder Config' 'installed: a missing configuration file is refused'
	# Unlisted files in App and Config are refused (also a settings file copied into App).
	New-InstalledCopy; New-Item -ItemType Directory -Path (Join-Path $installed 'Config\Scripts_to_run') -Force | Out-Null
	Set-Content -LiteralPath (Join-Path $installed 'Config\Scripts_to_run\Planted.ps1') -Value 'calc.exe'
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'Config/Scripts_to_run/Planted.ps1 is not listed in SelfX.Config.json' 'installed: an unlisted own script in Config is refused'
	New-InstalledCopy; Copy-Item -LiteralPath (Join-Path $installed 'Config\Tool_Config.xml') -Destination (Join-Path $installed 'App\Tool_Config.xml')
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'App/Tool_Config.xml is not listed in SelfX.Code.json' 'installed: a settings file in App is refused'
	# Migration: nothing of an older layout may be left next to App and Config.
	New-InstalledCopy; Set-Content -LiteralPath (Join-Path $installed 'Tool_Config.xml') -Value '<GUI_Config />'
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'Tool_Config.xml in the installation folder is left over' 'installed: a file of the old layout next to App and Config is refused'
	New-InstalledCopy; New-Item -ItemType Directory -Path (Join-Path $installed 'Scripts_to_run') | Out-Null; Set-Content -LiteralPath (Join-Path $installed 'Scripts_to_run\SelfX_Device_Restart.ps1') -Value 'old'
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'Scripts_to_run in the installation folder is left over from an older installation and is not empty' 'installed: a non-empty folder of the old layout is refused'
	New-InstalledCopy; New-Item -ItemType Directory -Path (Join-Path $installed 'Scripts_to_run\Empty') -Force | Out-Null
	Assert-Equal (Test-SelfXInstalledFiles -InstallFolder $installed) $count 'installed: an empty folder of the old layout (still in use) is allowed'
	New-InstalledCopy; Remove-Item -LiteralPath (Join-Path $installed 'Config') -Recurse -Force
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'The folder Config is missing' 'installed: a missing folder Config is refused'
	New-InstalledCopy; Remove-Item -LiteralPath (Get-ListPath $installed 'SelfX.Config.json')
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'SelfX.Config.json is missing' 'installed: a missing list is refused'
	New-InstalledCopy; Remove-Item -LiteralPath (Get-ListPath $installed 'SelfX.Code.json')
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'SelfX.Code.json is missing' 'installed: a missing code list is refused'
	foreach ($listName in 'SelfX.Code.json', 'SelfX.Config.json') {
		New-InstalledCopy; Set-Content -LiteralPath (Get-ListPath $installed $listName) -Value '{ not json'
		Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'not valid JSON' "installed: a broken $listName is refused"
		New-InstalledCopy; Set-Content -LiteralPath (Get-ListPath $installed $listName) -Value '{"ManifestVersion":2,"Files":{"Uninstall.ps1":"00"}}'
		Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'unknown format' "installed: an unknown format of $listName is refused"
		foreach ($bad in '../Install.ps1', 'a/../../b.ps1', 'C:/Windows/x.ps1', 'a//b.ps1') {
			New-InstalledCopy
			Set-List (Get-ListPath $installed $listName) ([ordered]@{ $bad = 'AA' })
			Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'unsupported name' "installed: the name '$bad' in $listName is refused"
		}
	}
	New-InstalledCopy; $configFiles = Get-ListFiles (Get-ListPath $installed 'SelfX.Config.json'); $codeFiles = Get-ListFiles (Get-ListPath $installed 'SelfX.Code.json')
	$configFiles['Self_X.ps1'] = $codeFiles['Self_X.ps1']
	Set-List (Get-ListPath $installed 'SelfX.Config.json') $configFiles
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'Self_X.ps1 must not be listed in SelfX.Config.json' 'installed: a project script in the configuration list is refused'
	New-InstalledCopy; $configFiles = Get-ListFiles (Get-ListPath $installed 'SelfX.Config.json'); $codeFiles = Get-ListFiles (Get-ListPath $installed 'SelfX.Code.json')
	$configFiles['Scripts_to_run/SelfX_Device_SyncTime.ps1'] = $codeFiles['Scripts_to_run/SelfX_Device_SyncTime.ps1']
	Set-List (Get-ListPath $installed 'SelfX.Config.json') $configFiles
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'listed in both SelfX.Code.json and SelfX.Config.json' 'installed: a file in both lists is refused'
	New-InstalledCopy; Add-Content -LiteralPath (Join-Path $installed 'Config\Branding\company_logo.png') -Value 'x'
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'Branding/company_logo.png in the folder Config does not match its SHA256 in SelfX.Config.json' 'installed: a changed logo is reported against SelfX.Config.json'

	# F15/F16/F24: the private copy System that the service reads.
	New-InstalledCopy
	Assert-Equal (@(Get-ChildItem -LiteralPath $installed -Force | ForEach-Object { $_.Name } | Sort-Object) -join ',') 'App,Config,System' 'private copy: the install folder holds App, Config and System'
	Assert-Equal (@(Get-ChildItem -LiteralPath (Join-Path $installed 'System') -Force | ForEach-Object { $_.Name } | Sort-Object) -join ',') 'App,Config' 'private copy: System holds App and Config'
	Assert-Equal ((Get-ChildItem -LiteralPath (Join-Path $installed 'System') -Recurse -Force -File).Count) ((Get-ChildItem -LiteralPath $installed -Recurse -Force -File).Count / 2) 'private copy: System holds a copy of every file'
	Assert-Equal (Test-SelfXPrivateTree -Path (Join-Path $installed 'System') -TrustedSids $privateSids) '' 'private copy: every folder and file is private'
	$systemAcl = Get-Acl -LiteralPath (Join-Path $installed 'System\Config\Issues_List.xml')
	Assert-Equal $systemAcl.AreAccessRulesProtected $true 'private copy: the rules of a file are not inherited'
	Assert-Equal (@($systemAcl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique) -join ',') (@($privateSids | Sort-Object) -join ',') 'private copy: a file names only SYSTEM, the administrators (and the account of the test)'
	# The owner of new files is the account of the test, or Administrators when the test runs elevated (CI): that owner is left out of
	# the trusted identities, and exactly it is refused (the owner is checked before any rule).
	$systemOwner = (Get-Acl -LiteralPath (Join-Path $installed 'System')).GetOwner([Security.Principal.SecurityIdentifier]).Value
	Assert-Equal (Test-SelfXPrivateTree -Path (Join-Path $installed 'System') -TrustedSids @($privateSids | Where-Object { $_ -ne $systemOwner })) "the folder itself: its owner is $systemOwner" 'private copy: an owner outside the trusted identities is refused'
	Assert-Throws { Copy-SelfXSystemCopy -InstallFolder $installed } 'exists' 'private copy: an existing System is never taken over (created new only)'
	New-InstalledCopy -NoSystemCopy
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'The private copy System is missing in the installation folder' 'private copy: a missing System is refused'
	New-InstalledCopy; Add-AllowRule (Join-Path $installed 'System\Config\Issues_List.xml') 'S-1-5-32-545'
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'The private copy System is not private: Config/Issues_List.xml: S-1-5-32-545 may open it' 'private copy: a file that Users can read is refused'
	New-InstalledCopy; Add-AllowRule (Join-Path $installed 'System\App') 'S-1-5-11'
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'App: S-1-5-11 may open it' 'private copy: an inherit-only rule for Authenticated Users on a folder is refused'
	New-InstalledCopy; Add-AllowRule (Join-Path $installed 'System') 'S-1-1-0'
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'the folder itself: S-1-1-0 may open it' 'private copy: a rule for Everyone on System is refused'
	New-InstalledCopy; [IO.File]::WriteAllText((Join-Path $installed 'System\Config\Issues_List.xml'), '<changed />')
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'Issues_List.xml in the folder System\\Config does not match its SHA256 in SelfX.Config.json' 'private copy: a changed file in System is refused'
	New-InstalledCopy; Remove-Item -LiteralPath (Join-Path $installed 'System\App\Scripts_to_run\SelfX_Device_SyncTime.ps1')
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'SelfX_Device_SyncTime.ps1 is missing in the folder System\\App' 'private copy: a missing script in System is refused'
	New-InstalledCopy; $null = Copy-SelfXPrivateFile -Source (Join-Path $installed 'App\Self_X.ps1') -Destination (Join-Path $installed 'System\App\Planted.ps1') -FullControlSids $privateSids
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'System/App/Planted.ps1 is not listed in SelfX.Code.json' 'private copy: an unlisted file in System is refused'
	New-InstalledCopy; New-SelfXPrivateFolder -Path (Join-Path $installed 'System\Extra') -FullControlSids $privateSids
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'System\\Extra is not part of the private copy' 'private copy: another folder in System is refused'
	New-InstalledCopy; $codeFiles = Get-ListFiles (Join-Path $installed 'System\App\SelfX.Code.json'); $codeFiles.Remove('Scripts_to_run/SelfX_Device_SyncTime.ps1'); Remove-Item -LiteralPath (Join-Path $installed 'System\App\Scripts_to_run\SelfX_Device_SyncTime.ps1')
	Remove-Item -LiteralPath (Join-Path $installed 'System\App\SelfX.Code.json'); $listText = ([ordered]@{ ManifestVersion = 1; ToolVersion = (Get-SelfXPackageToolVersion -PackageFolder $installed); Files = $codeFiles } | ConvertTo-Json -Depth 4)
	$listFile = Join-Path $root 'other.Code.json'; [IO.File]::WriteAllText($listFile, $listText); $null = Copy-SelfXPrivateFile -Source $listFile -Destination (Join-Path $installed 'System\App\SelfX.Code.json') -FullControlSids $privateSids
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'System\\App\\SelfX.Code.json differs from App\\SelfX.Code.json: the private copy is not the installed version' 'private copy: another code list in System (consistent with its files) is refused'
	New-InstalledCopy
	$junctionTarget = Join-Path $root 'junction-target'; New-Item -ItemType Directory -Path $junctionTarget -Force | Out-Null
	Remove-Item -LiteralPath (Join-Path $installed 'System\Config\Branding') -Recurse -Force
	New-Item -ItemType Junction -Path (Join-Path $installed 'System\Config\Branding') -Target $junctionTarget | Out-Null
	Assert-Throws { Test-SelfXInstalledFiles -InstallFolder $installed } 'Config/Branding is a junction or a link' 'private copy: a junction in System is refused'
	[IO.Directory]::Delete((Join-Path $installed 'System\Config\Branding'))
	Assert-Throws { Copy-SelfXPrivateTree -From $junctionTarget -To (Join-Path $installed 'System\Config') } 'exists' 'private copy: Copy-SelfXPrivateTree never writes into an existing folder'
	New-InstalledCopy; $from = Join-Path $root 'with-link'; New-Item -ItemType Directory -Path $from -Force | Out-Null
	New-Item -ItemType Junction -Path (Join-Path $from 'Linked') -Target $junctionTarget | Out-Null
	Assert-Throws { Copy-SelfXPrivateTree -From $from -To (Join-Path $root 'with-link-copy') } 'link' 'private copy: Copy-SelfXPrivateTree does not follow a junction of the source'
	[IO.Directory]::Delete((Join-Path $from 'Linked'))

	# The icon rule of Install.ps1 (shortcuts) equals Get-SelfXImagePath of SelfXPaths.ps1 (window, status icon).
	. (Join-Path $PSScriptRoot 'Sources\SelfXPaths.ps1')
	$appFolder = Join-Path $installed 'App'
	$configFolder = Join-Path $installed 'Config'
	foreach ($value in 'Repair.ico', 'Branding\logo.ico', 'Branding/logo.ico', 'Languages\x.ico', '..\x.ico', 'Branding\..\..\x.ico', 'C:\Images\x.ico', '', ' ') {
		Assert-Equal "$(Resolve-SelfXInstalledImage -Value $value -AppFolder $appFolder -ConfigFolder $configFolder)" "$(Get-SelfXImagePath -Value $value -CodeRoot $appFolder)" "icon rule: '$value' resolves the same in Install.ps1 and SelfXPaths.ps1"
	}
	Assert-Equal (Resolve-SelfXInstalledImage -Value 'Branding\logo.ico' -AppFolder $appFolder -ConfigFolder $configFolder) ([IO.Path]::GetFullPath((Join-Path $configFolder 'Branding\logo.ico'))) 'icon rule: Branding\... is in Config'
	Assert-Equal (Resolve-SelfXInstalledImage -Value 'Repair.ico' -AppFolder $appFolder -ConfigFolder $configFolder) ([IO.Path]::GetFullPath((Join-Path $appFolder 'Repair.ico'))) 'icon rule: a default icon is in App'
	Assert-Equal ($null -eq (Resolve-SelfXInstalledImage -Value '..\x.ico' -AppFolder $appFolder -ConfigFolder $configFolder)) $true 'icon rule: a value that leaves its folder gives nothing'

	# The service file check covers every file type (an unlisted .exe, .dll, .json or .config in the install folder is refused):
	# there is no list of checked extensions any more (behaviour tested in Test-ServicePipe.ps1).
	$serviceSource = (@(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'Service\SelfXService') -Filter '*.cs' -File | Sort-Object Name | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n")
	Assert-Equal ($serviceSource -match 'CheckedExtensions') $false 'service: the file check has no extension filter'
	Assert-Equal ($serviceSource -match '"not listed: "') $true 'service: the file check reports unlisted files'

	# Readers of the version: nothing evaluates Tool_Version any more. The file Version.txt is the source, SelfX.Code.json carries it.
	$repository = Split-Path -Parent $PSScriptRoot
	$versionTextPath = Join-Path $PSScriptRoot 'Version.txt'
	Assert-Equal (Test-Path -LiteralPath $versionTextPath -PathType Leaf) $true 'readers: SelfX Service\Version.txt exists'
	$repositoryVersion = Get-SelfXVersionFromFile -Path $versionTextPath
	Assert-Equal ($repositoryVersion -match '^[0-9]+\.[0-9]+\.[0-9]+$') $true 'readers: Version.txt is <major>.<minor>.<patch> (the tag of a release is v<version>)'
	$detectionText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Detection.ps1'))
	Assert-Equal ($detectionText -match "\`$ExpectedVersion\s*=\s*'([^']+)'") $true 'readers: Detection.ps1 has $ExpectedVersion'
	Assert-Equal $Matches[1] $repositoryVersion 'readers: $ExpectedVersion in Detection.ps1 equals Version.txt (the packaging tool refuses a difference)'
	$toolConfigText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\Tool_Config.xml'))
	Assert-Equal ($toolConfigText -match '<Tool_Version[\s>]') $false 'readers: Tool_Config.xml of the repository has no Tool_Version element'
	$readerPattern = 'GUI_Config\.Tool_Version|/GUI_Config/Tool_Version|\.Tool_Version\b'
	$scanned = New-Object System.Collections.Generic.List[object]
	foreach ($folder in $PSScriptRoot, (Join-Path $repository 'tools'), (Join-Path $repository '.github')) {
		foreach ($file in @(Get-ChildItem -LiteralPath $folder -Recurse -File | Where-Object { $_.Extension -in '.ps1', '.yml', '.cs' })) {
			# Not the programs and build leftovers, and not the two tests that name the old element on purpose.
			if ($file.FullName -match '[\\/](obj|bin|Bin)[\\/]' -or $file.Name -in 'Test-FileManifest.ps1', 'Test-Detection.ps1') { continue }
			$scanned.Add($file)
		}
	}
	Assert-Equal ($scanned.Count -gt 20) $true 'readers: the scan covers the scripts, the tools and the workflows'
	foreach ($file in $scanned) {
		$hits = @(Select-String -LiteralPath $file.FullName -Pattern $readerPattern)
		Assert-Equal $hits.Count 0 "readers: $($file.FullName.Substring($repository.Length + 1)) does not read Tool_Version"
	}
	# The texts of the wizard name Version.txt for an update, not the old element.
	foreach ($wizardText in @(Get-ChildItem -LiteralPath (Join-Path $repository 'tools\Wizard') -Filter '*.xml' -File)) {
		Assert-Equal ([IO.File]::ReadAllText($wizardText.FullName).Contains('Tool_Version')) $false "readers: $($wizardText.Name) does not name Tool_Version"
	}
	$releaseText = [IO.File]::ReadAllText((Join-Path $repository '.github\workflows\release.yml'))
	Assert-Equal ($releaseText.Contains('SelfX Service/Version.txt')) $true 'readers: release.yml compares the tag with Version.txt'
	Assert-Equal ($releaseText.Contains('Tool_Config.xml')) $false 'readers: release.yml does not read Tool_Config.xml'
	# The pattern of a version is the same text in Install.ps1, Detection.ps1, Self_X.ps1 and the package tools.
	$versionPattern = [regex]::Escape('^[0-9A-Za-z.\-]{1,30}\z')
	foreach ($copy in @(@('Install.ps1', 'Install.ps1'), @('Detection.ps1', 'Detection.ps1'), @('Self_X.ps1', 'Sources\Self_X.ps1'), @('SelfXPackage.Common.ps1', '..\tools\SelfXPackage.Common.ps1'))) {
		Assert-Equal ([IO.File]::ReadAllText((Join-Path $PSScriptRoot $copy[1])) -match $versionPattern) $true "readers: $($copy[0]) has the version pattern"
	}

	# ---- Fall-back checks (AGENTS.md 3.5): no Windows SDK projection, no MSAL, no MCP SDK, no Microsoft.Extensions, no third-party DLL.
	$forbidden = '(?i)(^|[\\/"\s])(Microsoft\.Windows\.SDK\.NET|WinRT\.Runtime|msalruntime|Microsoft\.Identity\.|ModelContextProtocol|Microsoft\.Extensions\.)'
	$packageNames = @(Get-ChildItem -LiteralPath $pristine -Recurse -File | ForEach-Object { $_.FullName.Substring($pristine.Length) })
	Assert-Equal (@($packageNames | Where-Object { $_ -match $forbidden }) -join ', ') '' 'fall-back: the package holds no projection, MSAL, MCP or Microsoft.Extensions file'
	Assert-Equal (@($manifest.Files.PSObject.Properties.Name | Where-Object { ('/' + $_) -match $forbidden -or $_ -like 'WinRT/*' }) -join ', ') '' 'fall-back: SelfX.Code.json lists no such file and nothing below WinRT/'
	$projects = Join-Path $PSScriptRoot 'Service\Projects'
	foreach ($project in @(Get-ChildItem -LiteralPath $projects -Recurse -Filter '*.csproj' -File)) {
		$projectText = [IO.File]::ReadAllText($project.FullName)
		Assert-Equal ($projectText -match '(?i)<TargetFrameworks?>[^<]*-windows10\.') $false "fall-back: $($project.Name) does not target windows10 (no Windows SDK projection)"
		Assert-Equal ($projectText -match '(?i)CsWinRT|UseWinRT|Microsoft\.Windows\.SDK\.NET|Microsoft\.Identity|ModelContextProtocol|Microsoft\.Extensions\.') $false "fall-back: $($project.Name) references no C#/WinRT, MSAL, MCP or Microsoft.Extensions package"
	}
	Assert-Equal (Test-Path -LiteralPath (Join-Path $projects 'SelfXWinRT')) $false 'fall-back: the project SelfXWinRT is removed'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'Service\SelfXWinRT.cs')) $false 'fall-back: Service\SelfXWinRT.cs is removed'
	# Every package of the lock files is named with its version in both notice files; every package of the RID part (shipped in a
	# single-file program) has a licence text in the list of App\Licenses.
	$noticeEn = [IO.File]::ReadAllText((Join-Path $repository 'NOTICE.en.md'))
	$noticeDe = [IO.File]::ReadAllText((Join-Path $repository 'NOTICE.md'))
	$lockFiles = @(Get-ChildItem -LiteralPath $projects -Recurse -Filter 'packages.lock.json' -File)
	Assert-Equal ($lockFiles.Count -ge 1) $true 'fall-back: the lock files are found'
	foreach ($lockFile in $lockFiles) {
		$lock = Get-Content -LiteralPath $lockFile.FullName -Raw | ConvertFrom-Json
		foreach ($framework in @($lock.dependencies.PSObject.Properties)) {
			foreach ($package in @($framework.Value.PSObject.Properties)) {
				$line = '(?m)^\|[^\r\n]*`' + [regex]::Escape($package.Name) + '`[^\r\n]*\|\s*' + [regex]::Escape("$($package.Value.resolved)") + '\s*\|'
				Assert-Equal ($noticeEn -match $line) $true "fall-back: NOTICE.en.md names $($package.Name) $($package.Value.resolved) ($($lockFile.Directory.Name))"
				Assert-Equal ($noticeDe -match $line) $true "fall-back: NOTICE.md names $($package.Name) $($package.Value.resolved) ($($lockFile.Directory.Name))"
				if ($framework.Name -match '/win-x64$') { Assert-Equal ($script:SelfXLicenseFileNames -contains "Licenses/$($package.Name).LICENSE.txt") $true "fall-back: App\Licenses has the text of $($package.Name)" }
			}
		}
	}
	foreach ($required in 'LICENSE.md', 'NOTICE.en.md', 'NOTICE.md', 'THIRD-PARTY-NOTICES.txt', 'dotnet-runtime.LICENSE.TXT', 'dotnet-runtime.THIRD-PARTY-NOTICES.TXT', 'dotnet-library.LICENSE.txt') {
		Assert-Equal (Test-Path -LiteralPath (Join-Path $pristine "App\Licenses\$required") -PathType Leaf) $true "fall-back: App\Licenses holds $required"
	}
	# The native starter inside the programs for Windows (a part of the .NET runtime) is under the Microsoft .NET Library License: the build copies the text from
	# tools\Licenses, and both notice files name the licence.
	$libraryText = [IO.File]::ReadAllText((Join-Path $repository 'tools\Licenses\dotnet-library.LICENSE.txt'))
	Assert-Equal ($libraryText.StartsWith('MICROSOFT SOFTWARE LICENSE TERMS') -and $libraryText -match 'MICROSOFT \.NET LIBRARY' -and $libraryText -match 'DISTRIBUTABLE CODE') $true 'fall-back: tools\Licenses\dotnet-library.LICENSE.txt is the Microsoft .NET Library License'
	Assert-Equal ($noticeEn -match '\.NET Library License' -and $noticeEn -match 'dotnet-library\.LICENSE\.txt') $true 'fall-back: NOTICE.en.md names the .NET Library License and its text'
	Assert-Equal ($noticeDe -match '\.NET Library License' -and $noticeDe -match 'dotnet-library\.LICENSE\.txt') $true 'fall-back: NOTICE.md names the .NET Library License and its text'
	# THIRD-PARTY-NOTICES.txt in the root holds the same licence text (its last part), and both notice files link it and LICENSE.md.
	$thirdPartyPath = Join-Path $repository 'THIRD-PARTY-NOTICES.txt'
	Assert-Equal (Test-Path -LiteralPath $thirdPartyPath -PathType Leaf) $true 'fall-back: THIRD-PARTY-NOTICES.txt is in the root of the repository'
	$thirdPartyText = [IO.File]::ReadAllText($thirdPartyPath)
	Assert-Equal $thirdPartyText.EndsWith($libraryText, [StringComparison]::Ordinal) $true 'fall-back: THIRD-PARTY-NOTICES.txt ends with the text of the Microsoft .NET Library License'
	Assert-Equal ($thirdPartyText -match 'The MIT License \(MIT\)' -and $thirdPartyText -match 'accepts the licenses') $true 'fall-back: THIRD-PARTY-NOTICES.txt holds the MIT text of .NET and the sentence on accepting the licenses'
	Assert-Equal (($script:SelfXLicenseFileNames -contains 'Licenses/THIRD-PARTY-NOTICES.txt') -and ($script:SelfXRepositoryLicenseFiles -contains 'THIRD-PARTY-NOTICES.txt')) $true 'fall-back: THIRD-PARTY-NOTICES.txt is in the lists of licence texts'
	foreach ($notice in @(@('NOTICE.en.md', $noticeEn), @('NOTICE.md', $noticeDe))) {
		Assert-Equal ($notice[1].Contains('](THIRD-PARTY-NOTICES.txt)') -and $notice[1].Contains('](LICENSE.md)')) $true "fall-back: $($notice[0]) links THIRD-PARTY-NOTICES.txt and LICENSE.md"
	}
	# The built Bin (when present; required with SELFX_REQUIRE_BIN=1): no forbidden file, the libraries of the project only, the licence
	# texts listed and real, and no forbidden assembly embedded in the two single-file programs (bundle manifest and deps.json).
	$builtBin = Join-Path $PSScriptRoot 'Bin'
	if (Test-Path -LiteralPath (Join-Path $builtBin 'SelfX.Binaries.json') -PathType Leaf) {
		$binNames = @(Get-ChildItem -LiteralPath $builtBin -Recurse -File | ForEach-Object { $_.FullName.Substring($builtBin.Length) })
		Assert-Equal (@($binNames | Where-Object { $_ -match $forbidden }) -join ', ') '' 'fall-back (Bin): no projection, MSAL, MCP or Microsoft.Extensions file'
		Assert-Equal (Test-Path -LiteralPath (Join-Path $builtBin 'WinRT')) $false 'fall-back (Bin): no folder WinRT'
		$dlls = @($binNames | Where-Object { $_ -like '*.dll' } | Sort-Object)
		Assert-Equal ($dlls -join ',') ((@('\Audio\SelfXAudio.dll', '\Disturb\SelfXDisturb.dll', '\Native\SelfXNative.dll', '\Search\SelfXSearch.dll', '\SelfXSessionStarter.dll') | Sort-Object) -join ',') 'fall-back (Bin): only the libraries built from this repository'
		$built = Get-Content -LiteralPath (Join-Path $builtBin 'SelfX.Binaries.json') -Raw | ConvertFrom-Json
		Assert-Equal (@($built.Binaries.PSObject.Properties.Name | Where-Object { ('/' + $_) -match $forbidden -or $_ -like 'WinRT/*' }) -join ', ') '' 'fall-back (Bin): SelfX.Binaries.json lists no such file'
		foreach ($property in @($built.Licenses.PSObject.Properties)) {
			$text = Join-Path $builtBin "Licenses\$($property.Name)"
			Assert-Equal ((Test-Path -LiteralPath $text -PathType Leaf) -and (Get-SelfXFileSha256 -LiteralPath $text) -eq "$($property.Value)") $true "fall-back (Bin): licence text $($property.Name) is listed with its SHA256"
			Assert-Equal ($script:SelfXLicenseFileNames -contains "Licenses/$($property.Name)") $true "fall-back (Bin): $($property.Name) is in the list of licence texts"
		}
		Assert-Equal ([IO.File]::ReadAllText((Join-Path $builtBin 'Licenses\dotnet-runtime.LICENSE.TXT')).StartsWith('The MIT License (MIT)')) $true 'fall-back (Bin): the licence text of the .NET runtime is the MIT licence'
		Assert-Equal ([IO.File]::ReadAllText((Join-Path $builtBin 'Licenses\dotnet-library.LICENSE.txt')).StartsWith('MICROSOFT SOFTWARE LICENSE TERMS')) $true 'fall-back (Bin): the text of the Microsoft .NET Library License is in Bin\Licenses'
		foreach ($program in 'SelfXService.exe', 'SelfX.exe') {
			$bundle = Get-BundleContent (Join-Path $builtBin $program)
			Assert-Equal ($bundle.Names.Count -gt 2 -and $bundle.Deps.Length -gt 100) $true "fall-back (Bin): the bundle of $program is read ($($bundle.Names.Count) files, format $($bundle.Major))"
			Assert-Equal (@($bundle.Names | Where-Object { ('/' + $_) -match $forbidden }) -join ', ') '' "fall-back (Bin): $program embeds no projection, MSAL, MCP or Microsoft.Extensions assembly"
			Assert-Equal ($bundle.Deps -match $forbidden.Replace('(^|[\\/"\s])', '"')) $false "fall-back (Bin): the deps.json of $program names no such package"
			Assert-Equal (@($bundle.Names | Where-Object { $_ -match '^(System\.Private\.|System\.Runtime|coreclr|clrjit|hostpolicy|mscor)' }) -join ', ') '' "fall-back (Bin): $program embeds no .NET runtime"
		}
	} elseif ($env:SELFX_REQUIRE_BIN -eq '1') {
		Assert-Equal 'missing' 'present' 'fall-back (Bin): SELFX_REQUIRE_BIN=1 but Bin\SelfX.Binaries.json is missing'
	} else { Write-Output 'SKIP fall-back checks of the built Bin (no Bin; set SELFX_REQUIRE_BIN=1 to require it)' }
}
finally { if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue } }

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
