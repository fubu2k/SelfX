<#
.SYNOPSIS
    Tests the product name SelfX Service: defaults, the shortcut of the old default name at an update, the uninstall of
    shortcuts, the entry in Apps & Features and a ban on the old name.

.DESCRIPTION
    Takes the functions Remove-SelfXOwnShortcut and Remove-SelfXLegacyShortcut out of Install.ps1 and Uninstall.ps1 (the scripts
    themselves are never run: they would install or uninstall SelfX) and runs them in a temporary folder with real shortcut files.
    Negative tests: a file that is no shortcut, a shortcut to another program, a folder, a junction and a file link with the name of
    the shortcut, a folder that is a junction, names with path characters. Static checks: the defaults of Tool_Config.xml, the
    fallbacks, the entry in Apps & Features (DisplayName, Publisher, key name), Detection.ps1 and the old default name, which
    may stand only in the cleanup constant of Install.ps1 and Uninstall.ps1 and in the changelogs.
    Files are created only in a temporary folder. Windows PowerShell 5.1:
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-ProductName.ps1

.NOTES
    Name    : Test-ProductName.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator before building the package; not installed)
    Version : 3.1.1
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-29  fubu2k               New: product name SelfX Service (defaults, shortcut of the old default name at an update)
    3.1.1    2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ("$Actual" -ne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}
function Assert-True($Condition, $Message) { Assert-Equal ([bool]$Condition) $true $Message }

# The old default name is built here so that this file does not contain it (the static check at the end looks at every file).
$legacy = 'SelfX (Self ' + 'fix)'
$packageRoot = $PSScriptRoot
$repoRoot = Split-Path -Parent $PSScriptRoot

function Get-FunctionDefinition([string]$File, [string]$Name) {
	$tokens = $null
	$parseErrors = $null
	$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $packageRoot $File), [ref]$tokens, [ref]$parseErrors)
	Assert-Equal @($parseErrors).Count 0 "$File parses"
	$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $Name }, $true)
	if (-not $definition) { $script:errors.Add("$File does not define $Name"); $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
	return $definition
}

# ---- defaults (a)
$toolConfigPath = Join-Path $packageRoot 'Sources\Tool_Config.xml'
$settings = New-Object System.Xml.XmlReaderSettings
$settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
$settings.XmlResolver = $null
$reader = [System.Xml.XmlReader]::Create($toolConfigPath, $settings)
$toolConfig = New-Object System.Xml.XmlDocument
$toolConfig.XmlResolver = $null
try { $toolConfig.Load($reader) } finally { $reader.Dispose() }
Assert-Equal $toolConfig.GUI_Config.Tool_Name 'SelfX Service' 'Tool_Config.xml: the default Tool_Name is SelfX Service'
Assert-Equal $toolConfig.GUI_Config.Shortcut_Name 'SelfX Service' 'Tool_Config.xml: the default Shortcut_Name is SelfX Service'
$gui = Get-Content -LiteralPath (Join-Path $packageRoot 'Sources\Self_X.ps1') -Raw
Assert-True ($gui.Contains('$Tool_Name = Get-SelfXText "Tool_Name" "SelfX Service"')) 'Self_X.ps1: the fallback of Tool_Name is SelfX Service'
$tray = Get-Content -LiteralPath (Join-Path $packageRoot 'Sources\SelfX_Tray.ps1') -Raw
Assert-True ($tray.Contains("Get-TrayConfig 'Tool_Name' 'SelfX Service'")) 'SelfX_Tray.ps1: the fallback of Tool_Name is SelfX Service'
$wizard = Get-Content -LiteralPath (Join-Path $repoRoot 'tools\Wizard\SelfXWizard.ps1') -Raw
Assert-True ($wizard -match "Id = 'ToolName'[^}]*Default = 'SelfX Service'") 'SelfXWizard.ps1: the default of the question ToolName is SelfX Service'
Assert-True ($wizard -match 'Tool_Name\s+=\s+\$A\.ToolName' -and $wizard -match 'Shortcut_Name\s+=\s+\$A\.ToolName') 'SelfXWizard.ps1: the answer goes to Tool_Name and Shortcut_Name unchanged (a company value stays)'

# ---- Apps & Features (d): DisplayName changes, key name and Publisher stay
$installText = Get-Content -LiteralPath (Join-Path $packageRoot 'Install.ps1') -Raw
Assert-True ($installText.Contains("-Name DisplayName -Value 'SelfX Service'")) 'Install.ps1: the DisplayName of the uninstall entry is SelfX Service'
Assert-True ($installText.Contains("-Name Publisher -Value 'SelfX'")) 'Install.ps1: the Publisher stays SelfX'
Assert-True ($installText.Contains("CurrentVersion\Uninstall\SelfX'")) 'Install.ps1: the key name stays SelfX'
$uninstallText = Get-Content -LiteralPath (Join-Path $packageRoot 'Uninstall.ps1') -Raw
Assert-True ($uninstallText.Contains("CurrentVersion\Uninstall\SelfX'")) 'Uninstall.ps1: the key name stays SelfX'
$detectionText = Get-Content -LiteralPath (Join-Path $packageRoot 'Detection.ps1') -Raw
Assert-True (-not ($detectionText -match 'DisplayName|CurrentVersion\\Uninstall')) 'Detection.ps1 does not read the uninstall entry (the name change cannot break the detection)'
# ---- the functions of Install.ps1
$installOwn = Get-FunctionDefinition 'Install.ps1' 'Remove-SelfXOwnShortcut'
$installLegacy = Get-FunctionDefinition 'Install.ps1' 'Remove-SelfXLegacyShortcut'
. ([scriptblock]::Create($installOwn.Extent.Text))
. ([scriptblock]::Create($installLegacy.Extent.Text))

$uninstallOwn = Get-FunctionDefinition 'Uninstall.ps1' 'Remove-SelfXOwnShortcut'
$uninstallAll = Get-FunctionDefinition 'Uninstall.ps1' 'Remove-SelfXAllShortcut'
Assert-Equal ($uninstallOwn.Body.Extent.Text -replace '\s+', ' ') ($installOwn.Body.Extent.Text -replace '\s+', ' ') 'Uninstall.ps1 and Install.ps1 have the same text of Remove-SelfXOwnShortcut'
. ([scriptblock]::Create($uninstallAll.Extent.Text))
Assert-True ($uninstallText.Contains('Remove-SelfXAllShortcut -Name @($ShortcutName, ''SelfX Service'', $LegacyShortcutName)')) 'Uninstall.ps1 removes the configured name, the default name and the old default name'
Assert-True ($uninstallText.Contains('$ShortcutName = ''SelfX Service''')) 'Uninstall.ps1: the fallback name is SelfX Service'
# ---- fixture
$script:Root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXProductNameTest_' + [guid]::NewGuid().ToString('N'))
$script:Case = 0
$install = Join-Path $script:Root 'ProgramFiles\SelfXService'
$appFolder = Join-Path $install 'App'
New-Item -ItemType Directory -Path $appFolder -Force | Out-Null
$launcher = Join-Path $appFolder 'SelfX.exe'
$oldLauncher = Join-Path $install 'SelfX.exe'
$otherProgram = Join-Path $script:Root 'other\notepad.exe'
New-Item -ItemType Directory -Path (Split-Path -Parent $otherProgram) -Force | Out-Null
foreach ($file in $launcher, $oldLauncher, $otherProgram) { [IO.File]::WriteAllText($file, 'x') }

function New-Lnk([string]$Path, [string]$Target) {
	$shell = New-Object -ComObject WScript.Shell
	try { $link = $shell.CreateShortcut($Path); $link.TargetPath = $Target; $link.Save() } finally { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($shell) }
}
function New-Places {
	$script:Case++
	$places = @{ Desktop = (Join-Path $script:Root "case$($script:Case)\Desktop"); Menu = (Join-Path $script:Root "case$($script:Case)\Programs") }
	foreach ($folder in $places.Values) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
	return $places
}
function Remove-Link([string]$Path) { try { [IO.Directory]::Delete($Path) } catch { try { [IO.File]::Delete($Path) } catch { } } }

try {
	# ---- update from a state with the old shortcut: old one gone, new one there
	$p = New-Places
	foreach ($folder in $p.Values) { New-Lnk (Join-Path $folder "$legacy.lnk") $launcher; New-Lnk (Join-Path $folder 'SelfX Service.lnk') $launcher }
	$lines = @(Remove-SelfXLegacyShortcut -ShortcutName 'SelfX Service' -LegacyName $legacy -Folder @($p.Desktop, $p.Menu) -LauncherPath @($launcher, $oldLauncher))
	Assert-Equal $lines.Count 2 'Update: one line per place'
	foreach ($folder in $p.Values) {
		Assert-Equal (Test-Path -LiteralPath (Join-Path $folder "$legacy.lnk")) $false 'Update: the shortcut of the old name is removed'
		Assert-Equal (Test-Path -LiteralPath (Join-Path $folder 'SelfX Service.lnk')) $true 'Update: the shortcut of the new name stays'
	}
	Assert-True (($lines -join ' ') -match 'Removed') 'Update: the line says Removed'

	# the old layout (SelfX.exe directly in the install folder) counts too; the case of the path does not matter
	$p = New-Places
	New-Lnk (Join-Path $p.Desktop "$legacy.lnk") $oldLauncher
	New-Lnk (Join-Path $p.Menu "$legacy.lnk") $launcher.ToUpperInvariant().Replace('SELFX.EXE', 'selfx.exe')
	[void](Remove-SelfXLegacyShortcut -ShortcutName 'SelfX Service' -LegacyName $legacy -Folder @($p.Desktop, $p.Menu) -LauncherPath @($launcher, $oldLauncher))
	Assert-Equal (Test-Path -LiteralPath (Join-Path $p.Desktop "$legacy.lnk")) $false 'Old layout: the shortcut to SelfX.exe in the install folder is removed'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $p.Menu "$legacy.lnk")) $false 'The case of the target path does not matter'

	# only one of the places has the old shortcut; nothing there: no line, no error
	$p = New-Places
	New-Lnk (Join-Path $p.Menu "$legacy.lnk") $launcher
	$lines = @(Remove-SelfXLegacyShortcut -ShortcutName 'SelfX Service' -LegacyName $legacy -Folder @($p.Desktop, $p.Menu) -LauncherPath @($launcher))
	Assert-Equal $lines.Count 1 'Only the place with the old shortcut gets a line'
	Assert-Equal (Remove-SelfXOwnShortcut -Folder $p.Desktop -Name $legacy -LauncherPath @($launcher)) 'Absent' 'No shortcut: Absent'
	Assert-Equal (Remove-SelfXOwnShortcut -Folder (Join-Path $script:Root 'missing') -Name $legacy -LauncherPath @($launcher)) 'Absent' 'No folder: Absent'

	# a name that the company set stays untouched, also when it is an own shortcut
	$p = New-Places
	foreach ($folder in $p.Values) { New-Lnk (Join-Path $folder 'Contoso Help.lnk') $launcher }
	[void](Remove-SelfXLegacyShortcut -ShortcutName 'Contoso Help' -LegacyName $legacy -Folder @($p.Desktop, $p.Menu) -LauncherPath @($launcher))
	foreach ($folder in $p.Values) { Assert-Equal (Test-Path -LiteralPath (Join-Path $folder 'Contoso Help.lnk')) $true 'A company name (Shortcut_Name) stays' }
	# the company uses the old name itself: nothing is removed (the installer wrote that shortcut just now)
	$p = New-Places
	foreach ($folder in $p.Values) { New-Lnk (Join-Path $folder "$legacy.lnk") $launcher }
	$lines = @(Remove-SelfXLegacyShortcut -ShortcutName $legacy -LegacyName $legacy -Folder @($p.Desktop, $p.Menu) -LauncherPath @($launcher))
	Assert-Equal $lines.Count 0 'The company uses the old name itself: no action'
	foreach ($folder in $p.Values) { Assert-Equal (Test-Path -LiteralPath (Join-Path $folder "$legacy.lnk")) $true 'The company uses the old name itself: the shortcut stays' }

	# ---- negative: what is not a shortcut of SelfX stays
	$p = New-Places
	$foreign = Join-Path $p.Desktop "$legacy.lnk"
	[IO.File]::WriteAllText($foreign, 'this is not a shortcut')
	Assert-True ((Remove-SelfXOwnShortcut -Folder $p.Desktop -Name $legacy -LauncherPath @($launcher)) -like 'Kept:*') 'A file with the name that is no shortcut: kept'
	Assert-Equal ([IO.File]::ReadAllText($foreign)) 'this is not a shortcut' 'A foreign file of the same name is unchanged'
	New-Lnk (Join-Path $p.Menu "$legacy.lnk") $otherProgram
	Assert-True ((Remove-SelfXOwnShortcut -Folder $p.Menu -Name $legacy -LauncherPath @($launcher)) -like 'Kept:*does not point*') 'A shortcut to another program: kept'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $p.Menu "$legacy.lnk")) $true 'A shortcut to another program stays'
	# a program of the same name in another folder
	$lookAlike = Join-Path $script:Root 'ProgramFiles\SelfX2\App\SelfX.exe'
	New-Item -ItemType Directory -Path (Split-Path -Parent $lookAlike) -Force | Out-Null
	[IO.File]::WriteAllText($lookAlike, 'x')
	$p = New-Places
	New-Lnk (Join-Path $p.Desktop "$legacy.lnk") $lookAlike
	Assert-True ((Remove-SelfXOwnShortcut -Folder $p.Desktop -Name $legacy -LauncherPath @($launcher, $oldLauncher)) -like 'Kept:*') 'A SelfX.exe of a look-alike folder: kept'
	# an empty file
	$p = New-Places
	[IO.File]::WriteAllBytes((Join-Path $p.Desktop "$legacy.lnk"), [byte[]]@())
	Assert-True ((Remove-SelfXOwnShortcut -Folder $p.Desktop -Name $legacy -LauncherPath @($launcher)) -like 'Kept:*') 'An empty file with the name: kept'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $p.Desktop "$legacy.lnk")) $true 'An empty file with the name stays'

	# a folder with the name of the shortcut (with an own shortcut inside)
	$p = New-Places
	$folderLnk = Join-Path $p.Desktop "$legacy.lnk"
	New-Item -ItemType Directory -Path $folderLnk | Out-Null
	New-Lnk (Join-Path $folderLnk 'inner.lnk') $launcher
	Assert-True ((Remove-SelfXOwnShortcut -Folder $p.Desktop -Name $legacy -LauncherPath @($launcher)) -like 'Kept:*') 'A folder with the name of the shortcut: kept'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $folderLnk 'inner.lnk')) $true 'The content of that folder is untouched'

	# a junction with the name of the shortcut: it is not followed and not removed; what it points to is untouched
	$p = New-Places
	$targetFolder = Join-Path $script:Root "case$($script:Case)\realfolder"
	New-Item -ItemType Directory -Path $targetFolder | Out-Null
	New-Lnk (Join-Path $targetFolder 'inner.lnk') $launcher
	$junction = Join-Path $p.Desktop "$legacy.lnk"
	New-Item -ItemType Junction -Path $junction -Target $targetFolder | Out-Null
	Assert-True ((Remove-SelfXOwnShortcut -Folder $p.Desktop -Name $legacy -LauncherPath @($launcher)) -like 'Kept:*link*') 'A junction with the name of the shortcut: kept'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $targetFolder 'inner.lnk')) $true 'A junction is not followed: the target is untouched'
	Assert-Equal (Test-Path -LiteralPath $junction) $true 'A junction is not removed either'
	Remove-Link $junction

	# a symbolic link to an own shortcut (needs the right to create links; skipped without it)
	$p = New-Places
	$realLnk = Join-Path $script:Root "case$($script:Case)\real.lnk"
	New-Lnk $realLnk $launcher
	$symlink = Join-Path $p.Desktop "$legacy.lnk"
	$symlinkMade = $true
	try { New-Item -ItemType SymbolicLink -Path $symlink -Target $realLnk | Out-Null } catch { $symlinkMade = $false }
	if ($symlinkMade) {
		Assert-True ((Remove-SelfXOwnShortcut -Folder $p.Desktop -Name $legacy -LauncherPath @($launcher)) -like 'Kept:*link*') 'A file link with the name of the shortcut: kept'
		Assert-Equal (Test-Path -LiteralPath $realLnk) $true 'A file link is not followed: the target file is untouched'
		Remove-Link $symlink
	} else { Write-Output 'NOTE: file symbolic link not tested (no right to create links).' }

	# the folder itself is a junction
	$p = New-Places
	$realDesktop = Join-Path $script:Root "case$($script:Case)\RealDesktop"
	New-Item -ItemType Directory -Path $realDesktop | Out-Null
	New-Lnk (Join-Path $realDesktop "$legacy.lnk") $launcher
	$linkedDesktop = Join-Path $script:Root "case$($script:Case)\LinkedDesktop"
	New-Item -ItemType Junction -Path $linkedDesktop -Target $realDesktop | Out-Null
	Assert-True ((Remove-SelfXOwnShortcut -Folder $linkedDesktop -Name $legacy -LauncherPath @($launcher)) -like 'Kept:*folder is a link*') 'A folder that is a junction: kept'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $realDesktop "$legacy.lnk")) $true 'A folder that is a junction is not followed'
	Remove-Link $linkedDesktop

	# names that are no plain file name never leave the folder
	$p = New-Places
	$outside = Join-Path $script:Root "case$($script:Case)\outside.lnk"
	New-Lnk $outside $launcher
	foreach ($name in '..\outside', '../outside', 'sub\x', 'C:\x', '', '   ', 'a|b', 'x.') {
		Assert-True ((Remove-SelfXOwnShortcut -Folder $p.Desktop -Name $name -LauncherPath @($launcher)) -like 'Kept: the name is not a plain file name') "The name '$name' is refused"
	}
	Assert-Equal (Test-Path -LiteralPath $outside) $true 'A name with path characters does not reach a file outside the folder'

	# an empty Shortcut_Name (empty element in Tool_Config.xml) must not stop the installation or the uninstall with a binding error
	$p = New-Places
	New-Lnk (Join-Path $p.Desktop "$legacy.lnk") $launcher
	$emptyOk = $true
	try { [void](@(Remove-SelfXLegacyShortcut -ShortcutName '' -LegacyName $legacy -Folder @($p.Desktop) -LauncherPath @($launcher))) } catch { $emptyOk = $false }
	Assert-True $emptyOk 'Install: an empty Shortcut_Name does not throw'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $p.Desktop "$legacy.lnk")) $false 'Install: with an empty Shortcut_Name the shortcut of the old default name is still removed'
	$emptyOk = $true
	try { [void](@(Remove-SelfXAllShortcut -Name @('', 'SelfX Service') -Folder @($p.Desktop) -LauncherPath @($launcher))) } catch { $emptyOk = $false }
	Assert-True $emptyOk 'Uninstall: an empty name in the list does not throw'
	# ---- uninstall (c): every own shortcut goes, whatever its name; nothing else
	$lc = @($launcher, $oldLauncher)
	$p = New-Places
	foreach ($folder in $p.Values) { foreach ($n in $legacy, 'SelfX Service', 'Contoso Help') { New-Lnk (Join-Path $folder "$n.lnk") $launcher } }
	$lines = @(Remove-SelfXAllShortcut -Name @('Contoso Help', 'SelfX Service', $legacy) -Folder @($p.Desktop, $p.Menu) -LauncherPath $lc)
	Assert-Equal $lines.Count 6 'Uninstall: a line for each removed shortcut'
	foreach ($folder in $p.Values) { Assert-Equal @(Get-ChildItem -LiteralPath $folder -Force).Count 0 'Uninstall: the configured name, the new and the old default name are gone' }
	# the configured name is the old default (the state before the update): no double work, no error
	$p = New-Places
	New-Lnk (Join-Path $p.Desktop "$legacy.lnk") $oldLauncher
	$lines = @(Remove-SelfXAllShortcut -Name @($legacy, 'SelfX Service', $legacy) -Folder @($p.Desktop, $p.Menu) -LauncherPath $lc)
	Assert-Equal $lines.Count 1 'Uninstall: a name that appears twice is handled once'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $p.Desktop "$legacy.lnk")) $false 'Uninstall: the shortcut of the old layout is removed'
	# a company shortcut of another name and a foreign shortcut of one of the names stay
	$p = New-Places
	New-Lnk (Join-Path $p.Desktop 'Other Tool.lnk') $launcher
	New-Lnk (Join-Path $p.Desktop 'SelfX Service.lnk') $otherProgram
	[IO.File]::WriteAllText((Join-Path $p.Menu "$legacy.lnk"), 'not a shortcut')
	$lines = @(Remove-SelfXAllShortcut -Name @('SelfX Service', $legacy) -Folder @($p.Desktop, $p.Menu) -LauncherPath $lc)
	Assert-Equal @(Get-ChildItem -LiteralPath $p.Desktop -Force).Count 2 'Uninstall: another name and a shortcut to another program stay'
	Assert-Equal ([IO.File]::ReadAllText((Join-Path $p.Menu "$legacy.lnk"))) 'not a shortcut' 'Uninstall: a foreign file of the name stays'
	Assert-Equal $lines.Count 2 'Uninstall: the kept items are reported'
	# a name with path characters from a damaged Tool_Config.xml cannot reach a file outside the folder
	$p = New-Places
	$outside = Join-Path $script:Root "case$($script:Case)\outside.lnk"
	New-Lnk $outside $launcher
	[void](Remove-SelfXAllShortcut -Name @('..\outside', 'SelfX Service') -Folder @($p.Desktop) -LauncherPath $lc)
	Assert-Equal (Test-Path -LiteralPath $outside) $true 'Uninstall: a name with path characters does not reach a file outside the folder'
	# a folder that is a junction is not followed
	$p = New-Places
	$realDesktop = Join-Path $script:Root "case$($script:Case)\RealDesktop"
	New-Item -ItemType Directory -Path $realDesktop | Out-Null
	New-Lnk (Join-Path $realDesktop 'SelfX Service.lnk') $launcher
	$linkedDesktop = Join-Path $script:Root "case$($script:Case)\LinkedDesktop"
	New-Item -ItemType Junction -Path $linkedDesktop -Target $realDesktop | Out-Null
	[void](Remove-SelfXAllShortcut -Name @('SelfX Service') -Folder @($linkedDesktop) -LauncherPath $lc)
	Assert-Equal (Test-Path -LiteralPath (Join-Path $realDesktop 'SelfX Service.lnk')) $true 'Uninstall: a folder that is a junction is not followed'
	Remove-Link $linkedDesktop
}
finally {
	if (Test-Path -LiteralPath $script:Root) {
		Get-ChildItem -LiteralPath $script:Root -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint } | ForEach-Object { Remove-Link $_.FullName }
		Remove-Item -LiteralPath $script:Root -Recurse -Force -ErrorAction SilentlyContinue
	}
}

# ---- the old default name may stand only in the changelogs and in the cleanup constant of Install.ps1 and Uninstall.ps1
function Test-LegacyNameAllowed([string]$RelativePath, [string]$Line, [string]$LegacyName) {
	# True when the line has no legacy name or may have it. A pure function so that the test can check it with samples.
	if (-not $Line.Contains($LegacyName)) { return $true }
	$leaf = Split-Path -Leaf $RelativePath
	if ($leaf -in 'CHANGELOG.md', 'CHANGELOG.en.md') { return $true }
	if ($leaf -in 'Install.ps1', 'Uninstall.ps1' -and $Line -match '^\$LegacyShortcutName = ') { return $true }
	return $false
}
Assert-True (Test-LegacyNameAllowed 'README.md' 'a line without it' $legacy) 'Checker: a line without the old name passes'
Assert-True (-not (Test-LegacyNameAllowed 'README.md' "# $legacy" $legacy)) 'Checker: the old name in a README fails'
Assert-True (-not (Test-LegacyNameAllowed 'SelfX Service\Sources\Tool_Config.xml' "<Tool_Name>$legacy</Tool_Name>" $legacy)) 'Checker: the old name as a default fails'
Assert-True (Test-LegacyNameAllowed 'CHANGELOG.en.md' "- renamed from $legacy" $legacy) 'Checker: the old name in a changelog passes'
Assert-True (Test-LegacyNameAllowed 'SelfX Service\Install.ps1' "`$LegacyShortcutName = '$legacy'" $legacy) 'Checker: the cleanup constant of Install.ps1 passes'
Assert-True (-not (Test-LegacyNameAllowed 'SelfX Service\Install.ps1' "`$ShortcutName = '$legacy'" $legacy)) 'Checker: another use in Install.ps1 fails'
Assert-True (-not (Test-LegacyNameAllowed 'SelfX Service\Test-X.ps1' "`$LegacyShortcutName = '$legacy'" $legacy)) 'Checker: the constant in another file fails'
$skipFolders = '\.git\', '\build\', '\.nuget-cache\', '\Bin\', '\obj\'
$extensions = '.ps1', '.psm1', '.psd1', '.md', '.xml', '.yml', '.yaml', '.json', '.txt', '.cs', '.csproj', '.props', '.cmd'
$found = New-Object System.Collections.Generic.List[string]
$scanned = 0
foreach ($file in Get-ChildItem -LiteralPath $repoRoot -Recurse -File -Force -ErrorAction SilentlyContinue) {
	$relative = $file.FullName.Substring($repoRoot.Length)
	$skip = $false
	foreach ($folder in $skipFolders) { if (($relative + '\').Contains($folder) -or $relative.Contains($folder)) { $skip = $true } }
	if ($skip -or $file.Extension -notin $extensions) { continue }
	$scanned++
	$number = 0
	foreach ($line in [IO.File]::ReadLines($file.FullName)) {
		$number++
		if (-not (Test-LegacyNameAllowed $relative $line $legacy)) { $found.Add("${relative}:$number") }
	}
}
Assert-True ($scanned -gt 100) "The scan looks at the repository ($scanned files)"
Assert-Equal ($found -join ', ') '' 'The old default name stands only in the changelogs and in the cleanup constants'
if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "FAILED: $($script:errors.Count) of $script:checks checks."
	exit 1
}
Write-Output "PASS: $script:checks checks. Only a shortcut of SelfX is removed; links are never followed."
exit 0
