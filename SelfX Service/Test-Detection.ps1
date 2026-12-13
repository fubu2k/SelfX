<#
.SYNOPSIS
    Tests the file list check of Detection.ps1 and the Detection.ps1 that tools\New-SelfXIntuneWin.ps1 writes.

.DESCRIPTION
    Detection.ps1 compares the digests of the installed SelfX.Code.json and SelfX.Config.json with digests that the packaging
    tool embeds, so an update with changed files is found even when the version did not change (finding M2). The code version is
    ToolVersion of the installed SelfX.Code.json; Tool_Config.xml is not read for it. The test takes the functions out of
    Detection.ps1 (the script is not run), loads tools\SelfXPackage.Common.ps1 (functions only) and checks that both compute the same
    digest, that a changed, missing or damaged list is reported, that the tool fills both placeholders exactly once, that a changed
    logo changes only the configuration digest, and that the detection recognizes a new code version, changed code files and a
    changed configuration separately (each with its own reason).
    Files are created only in a temporary folder; no administrator rights are needed.
    Windows PowerShell 5.1 or PowerShell 7: powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-Detection.ps1

.NOTES
    Name    : Test-Detection.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator before building the package; not installed)
    Version : 3.1.7
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Layout App/Config: lists in App and Config, the old layout is not detected, paths of the programs and of
                                              Tool_Config.xml.
    3.1.0    2026-11-27  fubu2k               Trust anchor: Test-SelfXTrustAnchor against a test key in HKCU (missing, Hash, Signature, other values).
    3.1.0    2026-11-28  fubu2k               "Not detected" ends with exit code 0 and no output (Intune and Configuration Manager).
    3.1.0    2026-12-03  fubu2k               R3: not detected while SelfX.UpdateOld exists (static check of the order).
    3.1.0    2026-12-03  fubu2k               R3-R: the check is part of Test-SelfXInstalledPackage and runs in the test folder for every row of the state table
    3.1.1    2026-12-04  fubu2k               P7-R1: Import-SelfXSecurityModule at the start (module path of PowerShell 7)
    3.1.1    2026-12-04  fubu2k               P7-R9: Detection.ps1 has no function of the restart and starts no pwsh.exe (static)
    3.1.2    2026-12-06  fubu2k               F1: Test-SelfXDetectionLogFolder and Write-DetectionLog in a test folder: protected folder passes and gets the line;
                                              a Users write rule on the data folder or a Logs junction gets no line
    3.1.3    2026-12-06  fubu2k               F15/F16/F24: private copy System: missing, other version, other code or configuration list,
                                              missing list with the placeholders; the configuration package compares System\Config too
    3.1.4    2026-12-06  fubu2k               F3: no log line while the install folder is missing; Test-SelfXDetectionLogStream reads the owner of the open
                                              file; Write-DetectionLog checks both folders again after the open (static)
    3.1.5    2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.6    2026-12-13  fubu2k               F31: a list of App or Config kept open without read sharing, with a locked range or under an oplock that
                                              is never released is judged by its private copy (same size: detected; another size: not detected); a
                                              private copy in use and another read error of a public list give the result of before
    3.1.7    2026-12-13  fubu2k               F34: the block SELFX-DATAROOT is the same in Install.ps1, Uninstall.ps1, Detection.ps1, SelfXPaths.ps1
                                              and Detect-SelfXHealth.ps1, plain ASCII, with the pattern of the service; Get-SelfXDataRoot does not
                                              follow the variable ProgramData
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ("$Actual" -ne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}

function Import-DetectionFunction([string]$Script, [string[]]$Names) {
	$ast = [Management.Automation.Language.Parser]::ParseFile($Script, [ref]$null, [ref]$null)
	foreach ($name in $Names) {
		$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
		Assert-Equal ($null -ne $definition) $true "$(Split-Path -Leaf $Script) defines $name"
		if (-not $definition) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
		# Defined in the global scope as Det_<name>; calls of the imported functions inside (for example Get-SelfXFilesDigest) point to
		# the Detection.ps1 versions, not to the ones of tools\SelfXPackage.Common.ps1.
		$text = $definition.Extent.Text
		foreach ($other in $Names) { $text = $text -replace "(?<![\w-])$([regex]::Escape($other))(?![\w-])", "Det_$other" }
		$text = $text -replace '^function\s+Det_', 'function global:Det_'
		. ([scriptblock]::Create($text))
	}
}
$detectionScript = Join-Path $PSScriptRoot 'Detection.ps1'
$commonScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\SelfXPackage.Common.ps1'

Import-DetectionFunction $detectionScript @('Get-SelfXFilesDigest', 'Test-SelfXInUseError', 'Read-SelfXPublicList', 'Test-SelfXFilesList', 'Test-SelfXListInUse', 'Get-SelfXInstalledVersion', 'Test-SelfXInstalledPackage')
# P7-R1: this process may be Windows PowerShell 5.1 with the module path of PowerShell 7 (CI step of service-ci.yml). Like Install.ps1,
# it loads Microsoft.PowerShell.Security from $PSHOME first (the function of Install.ps1; Detection.ps1 itself needs no module of it).
$installAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Install.ps1'), [ref]$null, [ref]$null)
$securityDefinition = $installAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Import-SelfXSecurityModule' }, $true)
Assert-Equal ($null -ne $securityDefinition) $true 'Install.ps1 defines Import-SelfXSecurityModule'
if ($securityDefinition) { . ([scriptblock]::Create($securityDefinition.Extent.Text)); Import-SelfXSecurityModule }
. $commonScript
$files = [ordered]@{ 'Self_X.ps1' = 'aa11'; 'Languages/de.xml' = 'bb22'; 'Uninstall.ps1' = 'cc33'; 'SelfXService.exe' = 'dd44' }
$plain = @{}; foreach ($key in $files.Keys) { $plain[$key] = $files[$key] }

$digestDetection = Det_Get-SelfXFilesDigest -Files $plain
$digestTool = Get-SelfXFilesDigest -Files $files
Assert-Equal ($digestDetection -match '^[0-9A-F]{64}$') $true 'digest: 64 upper-case hex characters'
Assert-Equal $digestTool $digestDetection 'digest: tool and Detection.ps1 compute the same value'
$reordered = [ordered]@{ 'SelfXService.exe' = 'DD44'; 'Uninstall.ps1' = 'cc33'; 'Languages/de.xml' = 'bb22'; 'Self_X.ps1' = 'AA11' }
Assert-Equal (Get-SelfXFilesDigest -Files $reordered) $digestTool 'digest: independent of order and letter case of the hashes'
$changed = [ordered]@{} ; foreach ($key in $files.Keys) { $changed[$key] = $files[$key] }; $changed['Self_X.ps1'] = 'aa12'
Assert-Equal ((Get-SelfXFilesDigest -Files $changed) -ne $digestTool) $true 'digest: one changed file hash changes the digest'
$renamed = [ordered]@{ 'Self_Y.ps1' = 'aa11'; 'Languages/de.xml' = 'bb22'; 'Uninstall.ps1' = 'cc33'; 'SelfXService.exe' = 'dd44' }
Assert-Equal ((Get-SelfXFilesDigest -Files $renamed) -ne $digestTool) $true 'digest: a renamed file changes the digest'

$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXDetectionTest-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
try {
	function Write-List($Path, $Files, $Version = 1) {
		# The code list has ToolVersion, the configuration list has ConfigRevision (neither is part of the digest).
		$list = [ordered]@{ ManifestVersion = $Version; ToolVersion = '3.0.0'; ConfigRevision = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ'); Files = $Files }
		[IO.File]::WriteAllText($Path, ($list | ConvertTo-Json -Depth 4), (New-Object System.Text.UTF8Encoding($false)))
	}
	$list = Join-Path $temp 'SelfX.Code.json'
	Write-List $list $files
	Assert-Equal ($null -eq (Det_Test-SelfXFilesList -Path $list -ExpectedHash $digestTool)) $true 'list: the installed list with the expected digest is accepted (ToolVersion and ConfigRevision are not part of the digest)'
	Assert-Equal ($null -eq (Det_Test-SelfXFilesList -Path $list -ExpectedHash $digestTool.ToLowerInvariant())) $true 'list: the expected digest may be lower case'
	Write-List $list $changed
	Assert-Equal (Det_Test-SelfXFilesList -Path $list -ExpectedHash $digestTool) 'SelfX.Code.json differs from the package' 'list: a changed file hash is reported'
	Assert-Equal (Det_Test-SelfXFilesList -Path (Join-Path $temp 'SelfX.Config.json') -ExpectedHash $digestTool) 'SelfX.Config.json missing' 'list: a missing file is reported with its name'
	[IO.File]::WriteAllText($list, '{ not json')
	Assert-Equal (Det_Test-SelfXFilesList -Path $list -ExpectedHash $digestTool) 'SelfX.Code.json cannot be read' 'list: damaged JSON is reported'
	Write-List $list $files 2
	Assert-Equal (Det_Test-SelfXFilesList -Path $list -ExpectedHash $digestTool) 'SelfX.Code.json has an unknown format' 'list: an unknown manifest version is reported'
	Write-List $list ([ordered]@{})
	Assert-Equal ("$(Det_Test-SelfXFilesList -Path $list -ExpectedHash $digestTool)" -ne '') $true 'list: an empty list is reported'

	# The tool writes the Detection.ps1 with the digests of the staged lists.
	$stage = Join-Path $temp 'Stage'
	[void][IO.Directory]::CreateDirectory((Join-Path $stage 'App'))
	[void][IO.Directory]::CreateDirectory((Join-Path $stage 'Config'))
	Copy-Item -LiteralPath $detectionScript -Destination (Join-Path $stage 'Detection.ps1')
	$codeFiles = [ordered]@{ 'Self_X.ps1' = 'aa11'; 'Uninstall.ps1' = 'cc33' }
	$configFiles = [ordered]@{ 'Tool_Config.xml' = 'bb22'; 'Branding/logo.png' = 'ee55' }
	Write-List (Join-Path $stage 'App\SelfX.Code.json') $codeFiles
	Write-List (Join-Path $stage 'Config\SelfX.Config.json') $configFiles
	$expectedCode = Get-SelfXFilesDigest -Files $codeFiles
	$expectedConfig = Get-SelfXFilesDigest -Files $configFiles
	$target = Join-Path $temp 'out\Detection.ps1'
	[void][IO.Directory]::CreateDirectory((Split-Path -Parent $target))
	$written = New-SelfXDetectionScript -Stage $stage -Target $target
	Assert-Equal $written.Code $expectedCode 'tool: the digest of the staged code list is returned'
	Assert-Equal $written.Config $expectedConfig 'tool: the digest of the staged configuration list is returned'
	Assert-Equal ($expectedCode -ne $expectedConfig) $true 'tool: the two digests differ'
	$text = [IO.File]::ReadAllText($target)
	Assert-Equal ($text -match "\`$ExpectedCodeHash = '$expectedCode'") $true 'tool: the code digest replaces its placeholder in Detection.ps1'
	Assert-Equal ($text -match "\`$ExpectedConfigHash = '$expectedConfig'") $true 'tool: the configuration digest replaces its placeholder in Detection.ps1'
	Assert-Equal ([regex]::Matches($text, '__SELFX_CODE_HASH__').Count) 1 'tool: only the comparison with the code placeholder is left'
	Assert-Equal ([regex]::Matches($text, '__SELFX_CONFIG_HASH__').Count) 1 'tool: only the comparison with the configuration placeholder is left'
	$parseErrors = $null
	[void][Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$parseErrors)
	Assert-Equal @($parseErrors).Count 0 'tool: the written Detection.ps1 parses'

	# A changed logo changes only the configuration digest.
	$configLogo = [ordered]@{ 'Tool_Config.xml' = 'bb22'; 'Branding/logo.png' = 'ee56' }
	Write-List (Join-Path $stage 'Config\SelfX.Config.json') $configLogo
	$logo = New-SelfXDetectionScript -Stage $stage -Target (Join-Path $temp 'out\Logo.ps1')
	Assert-Equal $logo.Code $expectedCode 'logo changed: the code digest stays'
	Assert-Equal ($logo.Config -ne $expectedConfig) $true 'logo changed: the configuration digest changes'

	# A Detection.ps1 with a missing or doubled placeholder is refused (a digest would not be embedded).
	$zeros = '0' * 64
	$cases = @(
		@{ Name = 'without the code placeholder'; Text = "`$ExpectedCodeHash = '$zeros'`n`$ExpectedConfigHash = '__SELFX_CONFIG_HASH__'" },
		@{ Name = 'without the configuration placeholder'; Text = "`$ExpectedCodeHash = '__SELFX_CODE_HASH__'`n`$ExpectedConfigHash = '$zeros'" },
		@{ Name = 'with the code placeholder twice'; Text = "`$ExpectedCodeHash = '__SELFX_CODE_HASH__'`n`$ExpectedCodeHash = '__SELFX_CODE_HASH__'`n`$ExpectedConfigHash = '__SELFX_CONFIG_HASH__'" }
	)
	foreach ($case in $cases) {
		Set-Content -LiteralPath (Join-Path $stage 'Detection.ps1') -Value $case.Text
		$threw = $false
		try { [void](New-SelfXDetectionScript -Stage $stage -Target (Join-Path $temp 'out\Bad.ps1')) } catch { $threw = $true }
		Assert-Equal $threw $true "tool: a Detection.ps1 $($case.Name) is refused"
	}
	# A staged package without one of the lists is refused.
	Copy-Item -LiteralPath $detectionScript -Destination (Join-Path $stage 'Detection.ps1') -Force
	Remove-Item -LiteralPath (Join-Path $stage 'Config\SelfX.Config.json')
	$threw = $false
	try { [void](New-SelfXDetectionScript -Stage $stage -Target (Join-Path $temp 'out\Bad.ps1')) } catch { $threw = $true }
	Assert-Equal $threw $true 'tool: a package without SelfX.Config.json is refused'

	# The installed package: the code version, the code files and the configuration are detected separately.
	$codeInstalled = [ordered]@{ 'Self_X.ps1' = 'aa11'; 'Uninstall.ps1' = 'cc33'; 'SelfXService.exe' = 'dd44' }
	$configInstalled = [ordered]@{ 'Tool_Config.xml' = 'bb22'; 'Branding/logo.png' = 'ee55' }
	$digestCode = Get-SelfXFilesDigest -Files $codeInstalled
	$digestConfig = Get-SelfXFilesDigest -Files $configInstalled
	function New-InstalledFolder([string]$ToolVersion, $CodeFiles, $ConfigFiles, [string]$LegacyToolConfigVersion, [switch]$NoSystemCopy) {
		$dir = Join-Path $temp ('inst-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
		# Layout of the installation: SelfX.Code.json in App, SelfX.Config.json and Tool_Config.xml in Config, and the same two lists in the
		# private copy System\App and System\Config (F15/F16/F24) unless -NoSystemCopy (an installation before 3.1.2).
		$places = @($dir)
		if (-not $NoSystemCopy) { $places += (Join-Path $dir 'System') }
		foreach ($place in $places) {
			[void][IO.Directory]::CreateDirectory((Join-Path $place 'App'))
			[void][IO.Directory]::CreateDirectory((Join-Path $place 'Config'))
			$codeList = [ordered]@{ ManifestVersion = 1; ToolVersion = $ToolVersion; Files = $CodeFiles }
			[IO.File]::WriteAllText((Join-Path $place 'App\SelfX.Code.json'), ($codeList | ConvertTo-Json -Depth 4), (New-Object System.Text.UTF8Encoding($false)))
			if ($ConfigFiles) { Write-List (Join-Path $place 'Config\SelfX.Config.json') $ConfigFiles }
		}
		if ($LegacyToolConfigVersion) { [IO.File]::WriteAllText((Join-Path $dir 'Config\Tool_Config.xml'), "<GUI_Config><Tool_Version>$LegacyToolConfigVersion</Tool_Version></GUI_Config>") }
		return $dir
	}
	function Test-Installed([string]$Dir, [string]$ExpectedVersion = '3.0.2', [string]$CodeDigest = $digestCode, [string]$ConfigDigest = $digestConfig) {
		return (Det_Test-SelfXInstalledPackage -InstallFolder $Dir -ExpectedVersion $ExpectedVersion -ExpectedCodeHash $CodeDigest -ExpectedConfigHash $ConfigDigest)
	}
	$installedOk = New-InstalledFolder '3.0.2' $codeInstalled $configInstalled
	Assert-Equal $null (Test-Installed $installedOk).Reason 'installed: the expected version and both digests are accepted'
	# F15/F16/F24: the private copy System of the service must hold the same version and lists.
	Assert-Equal (Test-Installed (New-InstalledFolder '3.0.2' $codeInstalled $configInstalled -NoSystemCopy)).Reason 'no private copy System\App\SelfX.Code.json' 'private copy: an installation without System (before 3.1.2) is not detected'
	$systemOld = New-InstalledFolder '3.0.2' $codeInstalled $configInstalled
	[IO.File]::WriteAllText((Join-Path $systemOld 'System\App\SelfX.Code.json'), (([ordered]@{ ManifestVersion = 1; ToolVersion = '3.0.1'; Files = $codeInstalled }) | ConvertTo-Json -Depth 4))
	Assert-Equal (Test-Installed $systemOld).Reason 'private copy of version 3.0.1' 'private copy: another code version in System is not detected'
	$systemCode = New-InstalledFolder '3.0.2' $codeInstalled $configInstalled
	[IO.File]::WriteAllText((Join-Path $systemCode 'System\App\SelfX.Code.json'), (([ordered]@{ ManifestVersion = 1; ToolVersion = '3.0.2'; Files = [ordered]@{ 'Self_X.ps1' = 'aa12' } }) | ConvertTo-Json -Depth 4))
	Assert-Equal (Test-Installed $systemCode).Reason 'private copy: SelfX.Code.json differs from the package' 'private copy: other code files in System are not detected'
	$systemConfig = New-InstalledFolder '3.0.2' $codeInstalled $configInstalled
	Write-List (Join-Path $systemConfig 'System\Config\SelfX.Config.json') ([ordered]@{ 'Tool_Config.xml' = 'bb22'; 'Branding/logo.png' = 'ee56' })
	Assert-Equal (Test-Installed $systemConfig).Reason 'private copy: SelfX.Config.json differs from the package' 'private copy: another configuration in System is not detected'
	Assert-Equal (Det_Test-SelfXInstalledPackage -InstallFolder $systemConfig -ExpectedVersion '3.0.2' -ExpectedCodeHash $digestCode -ExpectedConfigHash $digestConfig -Kind ConfigOnly).Reason 'private copy: SelfX.Config.json differs from the package' 'private copy: the configuration package compares System\Config too'
	Remove-Item -LiteralPath (Join-Path $systemConfig 'System\Config\SelfX.Config.json')
	Assert-Equal (Test-Installed $systemConfig -CodeDigest '__SELFX_CODE_HASH__' -ConfigDigest '__SELFX_CONFIG_HASH__').Reason 'private copy: SelfX.Config.json missing' 'private copy: with the placeholders the lists of System must exist'
	Assert-Equal (Test-Installed $installedOk -CodeDigest '__SELFX_CODE_HASH__' -ConfigDigest '__SELFX_CONFIG_HASH__').Reason $null 'private copy: with the placeholders a complete installation is accepted'
	# F31: every user can open App\SelfX.Code.json and Config\SelfX.Config.json. A list there that another program keeps open without read
	# sharing or with a locked range (errors 32 and 33) is judged by its private copy in System, which must have the same size. The private
	# copies are read as before (in use there is still "not detected"), and every other read error of a public list gives the result of before.
	Assert-Equal (Det_Test-SelfXInUseError -Exception (New-Object IO.IOException('in use', -2147024864))) $true 'F31: error 32 (sharing violation) is in use'
	Assert-Equal (Det_Test-SelfXInUseError -Exception (New-Object Exception('outer', (New-Object IO.IOException('locked', -2147024863))))) $true 'F31: error 33 (lock violation) inside another exception is in use'
	Assert-Equal (Det_Test-SelfXInUseError -Exception (New-Object UnauthorizedAccessException('denied'))) $false 'F31: access denied is not in use'
	Assert-Equal (Det_Test-SelfXInUseError -Exception $null) $false 'F31: no exception is not in use'
	$lockedFolder = New-InstalledFolder '3.0.2' $codeInstalled $configInstalled
	foreach ($case in @(
			@{ List = 'App\SelfX.Code.json'; Share = [IO.FileShare]::None; Range = $false; Name = 'App\SelfX.Code.json kept open without read sharing' },
			@{ List = 'Config\SelfX.Config.json'; Share = [IO.FileShare]::None; Range = $false; Name = 'Config\SelfX.Config.json kept open without read sharing' },
			@{ List = 'App\SelfX.Code.json'; Share = [IO.FileShare]::ReadWrite; Range = $true; Name = 'App\SelfX.Code.json with a locked range' })) {
		$hold = [IO.File]::Open((Join-Path $lockedFolder $case.List), [IO.FileMode]::Open, [IO.FileAccess]::Read, $case.Share)
		try {
			if ($case.Range) { $hold.Lock(0, $hold.Length) }
			$result = Test-Installed $lockedFolder
		} finally { $hold.Dispose() }
		Assert-Equal $result.Reason $null "F31: $($case.Name): the private copy decides (detected)"
		Assert-Equal ((@($result.Notes) -join ' ') -like "*$($case.List) was in use by another program*") $true "F31: $($case.Name): the log note names the list"
	}
	Assert-Equal (Test-Installed $lockedFolder).Reason $null 'F31: the same installation without a lock is detected'
	# A list in App that differs from its private copy is still found: by its digest while it can be read, by its size while it is in use.
	$lockedOther = New-InstalledFolder '3.0.2' $codeInstalled $configInstalled
	$otherCodeList = [ordered]@{ ManifestVersion = 1; ToolVersion = '3.0.2'; Files = [ordered]@{ 'Self_X.ps1' = 'aa11'; 'Uninstall.ps1' = 'cc33'; 'SelfXService.exe' = 'dd44'; 'Extra.ps1' = 'ee55' } }
	[IO.File]::WriteAllText((Join-Path $lockedOther 'App\SelfX.Code.json'), ($otherCodeList | ConvertTo-Json -Depth 4), (New-Object System.Text.UTF8Encoding($false)))
	Assert-Equal (Test-Installed $lockedOther).Reason 'SelfX.Code.json differs from the package' 'F31: another code list in App is found while it can be read'
	$hold = [IO.File]::Open((Join-Path $lockedOther 'App\SelfX.Code.json'), [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
	try { $result = Test-Installed $lockedOther } finally { $hold.Dispose() }
	Assert-Equal $result.Reason 'SelfX.Code.json was in use by another program and differs in size from its private copy' 'F31: a list in use with another size than its private copy is not detected'
	# The private copies are read as before: in use there is not detected (no second try, no other copy decides).
	$hold = [IO.File]::Open((Join-Path $lockedFolder 'System\App\SelfX.Code.json'), [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
	try { $result = Test-Installed $lockedFolder } finally { $hold.Dispose() }
	Assert-Equal $result.Reason 'no private copy System\App\SelfX.Code.json' 'F31: System\App\SelfX.Code.json in use is not detected, as before'
	$hold = [IO.File]::Open((Join-Path $lockedFolder 'System\Config\SelfX.Config.json'), [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
	try { $result = Test-Installed $lockedFolder } finally { $hold.Dispose() }
	Assert-Equal ("$($result.Reason)" -like 'private copy: SelfX.Config.json*') $true "F31: System\Config\SelfX.Config.json in use is not detected, as before ($($result.Reason))"
	# Another read error of a public list (here: no right to read its content) is no "in use": the error of Get-Content is written to the error
	# stream and the reason is the one of before.
	$deniedFolder = New-InstalledFolder '3.0.2' $codeInstalled $configInstalled
	$deniedList = Join-Path $deniedFolder 'App\SelfX.Code.json'
	$icaclsTool = Join-Path ([Environment]::SystemDirectory) 'icacls.exe'
	$account = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	$null = & $icaclsTool $deniedList /deny "*$($account):(RD)" 2>&1
	Assert-Equal $LASTEXITCODE 0 'F31: the deny rule of the test is set'
	try {
		$deniedInUse = @{}
		$out = @(Det_Test-SelfXFilesList -Path $deniedList -ExpectedHash $digestCode -InUse $deniedInUse -ErrorAction Continue 2>&1)
		Assert-Equal (@($out | Where-Object { $_ -is [string] }) -join '|') 'SelfX.Code.json has an unknown format' 'F31: a public list that cannot be read for another reason keeps the reason of before'
		Assert-Equal (@($out | Where-Object { $_ -is [Management.Automation.ErrorRecord] }).Count -ge 1) $true 'F31: the error of Get-Content is written to the error stream, as before'
		Assert-Equal $deniedInUse.Count 0 'F31: a read error that is not 32 or 33 is not taken for a list in use'
		Assert-Equal (Test-Installed $deniedFolder).Reason 'no code version in SelfX.Code.json' 'F31: such an installation is not detected, as before'
	} finally { $null = & $icaclsTool $deniedList /remove:d "*$account" 2>&1 }
	# An oplock whose break is never acknowledged (a standard user can take one on a file that they may only read): the read of the public list
	# ends after 10 seconds, the private copy decides, and the list is not read a second time.
	if (-not ('SelfXTestOplock' -as [type])) {
		Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class SelfXTestOplock
{
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern SafeFileHandle CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool DeviceIoControl(SafeFileHandle handle, uint code, IntPtr inBuffer, uint inSize, IntPtr outBuffer, uint outSize, IntPtr returned, IntPtr overlapped);
    // Opens the file for reading (GENERIC_READ, share read, write and delete, OPEN_EXISTING, FILE_FLAG_OVERLAPPED) and asks for an exclusive
    // oplock (FSCTL_REQUEST_OPLOCK_LEVEL_1). ERROR_IO_PENDING means granted: the returned handle holds it until it is closed, and its break is
    // never acknowledged, so another open of the file waits until then. Null when it was not granted. The OVERLAPPED is never freed: the
    // request completes only when the handle is closed (a few bytes in a test).
    public static SafeFileHandle Take(string path)
    {
        SafeFileHandle handle = CreateFileW(path, 0x80000000, 7, IntPtr.Zero, 3, 0x40000000, IntPtr.Zero);
        if (handle.IsInvalid) throw new Win32Exception(Marshal.GetLastWin32Error());
        IntPtr overlapped = Marshal.AllocHGlobal(64);
        for (int i = 0; i < 64; i++) Marshal.WriteByte(overlapped, i, 0);
        if (!DeviceIoControl(handle, 0x00090000, IntPtr.Zero, 0, IntPtr.Zero, 0, IntPtr.Zero, overlapped) && Marshal.GetLastWin32Error() == 997) return handle;
        handle.Dispose();
        return null;
    }
}
'@
	}
	$oplockFolder = New-InstalledFolder '3.0.2' $codeInstalled $configInstalled
	$oplock = $null
	for ($try = 0; $try -lt 20 -and $null -eq $oplock; $try++) {
		$oplock = [SelfXTestOplock]::Take((Join-Path $oplockFolder 'App\SelfX.Code.json'))
		if ($null -eq $oplock) { Start-Sleep -Milliseconds 250 }
	}
	if ($null -eq $oplock) { Write-Output 'Skipped: F31 oplock check, no oplock was granted on the test list (another program had it open).' }
	else {
		$watch = [Diagnostics.Stopwatch]::StartNew()
		try { $result = Test-Installed $oplockFolder } finally { $oplock.Dispose(); $watch.Stop() }
		Assert-Equal $result.Reason $null 'F31: App\SelfX.Code.json under an oplock that is never released: the private copy decides (detected)'
		Assert-Equal ((@($result.Notes) -join ' ') -like '*App\SelfX.Code.json was not read within 10 seconds*') $true 'F31: the log note says that the list was not read in time'
		Assert-Equal ($watch.Elapsed.TotalSeconds -lt 60) $true "F31: the detection does not wait for the holder of the oplock ($([int]$watch.Elapsed.TotalSeconds) s)"
	}
	# R3-R9: the work folders of an update next to the install folder, one case per row of the state table that Detection can see.
	$updateBase = [IO.Path]::GetFullPath($installedOk).TrimEnd('\')
	foreach ($case in @(
			@(@(), $null, 'no work folder'),
			@(@('.UpdateStage'), $null, 'only Stage (copy stopped)'),
			@(@('.UpdateFailed'), $null, 'only Failed (rest of a way back)'),
			@(@('.UpdateOld'), 'an update did not finish (SelfXService.UpdateOld exists)', 'Old without Done (exchange or way back not finished)'),
			@(@('.UpdateOld', '.UpdateStage'), 'an update did not finish (SelfXService.UpdateOld exists)', 'Old and Stage'),
			@(@('.UpdateOld', '.UpdateDone'), $null, 'Old and Done (complete, clean-up open)'),
			@(@('.UpdateDone'), $null, 'only Done'))) {
		foreach ($suffix in $case[0]) { New-Item -ItemType Directory -Path ($updateBase + $suffix) -Force | Out-Null }
		Assert-Equal (Test-Installed $installedOk).Reason $case[1] "R3-R9 detection, $($case[2])"
		foreach ($suffix in $case[0]) { Remove-Item -LiteralPath ($updateBase + $suffix) -Recurse -Force }
	}
	# Old without Done also wins over a wrong version (never a false "installed", never another reason first).
	New-Item -ItemType Directory -Path ($updateBase + '.UpdateOld') -Force | Out-Null
	Assert-Equal (Test-Installed $installedOk -ExpectedVersion '9.9.9').Reason 'an update did not finish (SelfXService.UpdateOld exists)' 'R3-R9 detection: an unfinished update is reported before the version'
	Remove-Item -LiteralPath ($updateBase + '.UpdateOld') -Recurse -Force
	# Package kinds (Full, FullWithoutConfig, ConfigOnly): the two Intune packages of a setup with a configuration package.
	function Test-InstalledKind([string]$Dir, [string]$Kind, [string]$ExpectedVersion = '3.0.2', [string]$CodeDigest = $digestCode, [string]$ConfigDigest = $digestConfig) {
		return (Det_Test-SelfXInstalledPackage -InstallFolder $Dir -ExpectedVersion $ExpectedVersion -ExpectedCodeHash $CodeDigest -ExpectedConfigHash $ConfigDigest -Kind $Kind)
	}
	$configOther = [ordered]@{ 'Tool_Config.xml' = 'bb22'; 'Branding/logo.png' = 'ff66' }
	$installedOtherConfig = New-InstalledFolder '3.0.2' $codeInstalled $configOther
	Assert-Equal (Test-InstalledKind $installedOk 'Full').Reason $null 'kind Full: version and both digests are accepted'
	Assert-Equal ((Test-InstalledKind $installedOtherConfig 'Full').Reason -like '*SelfX.Config.json*') $true 'kind Full: another configuration is a difference (as before)'
	Assert-Equal (Test-InstalledKind $installedOtherConfig 'FullWithoutConfig').Reason $null 'kind FullWithoutConfig: another configuration is not compared (no reinstall loop with the configuration package)'
	Assert-Equal (@((Test-InstalledKind $installedOtherConfig 'FullWithoutConfig').Notes).Count -ge 1) $true 'kind FullWithoutConfig: the note says that the configuration is delivered separately'
	Assert-Equal (Test-InstalledKind $installedOk 'FullWithoutConfig' -ExpectedVersion '3.0.3').Reason 'installed version 3.0.2' 'kind FullWithoutConfig: the code version is still compared'
	$installedOtherCode = New-InstalledFolder '3.0.2' ([ordered]@{ 'Self_X.ps1' = 'aa99' }) $configInstalled
	Assert-Equal ((Test-InstalledKind $installedOtherCode 'FullWithoutConfig').Reason -like '*SelfX.Code.json*') $true 'kind FullWithoutConfig: the code digest is still compared'
	Assert-Equal (Test-InstalledKind $installedOk 'ConfigOnly').Reason $null 'kind ConfigOnly: the configuration digest is accepted'
	Assert-Equal ((Test-InstalledKind $installedOtherConfig 'ConfigOnly').Reason -like '*SelfX.Config.json*') $true 'kind ConfigOnly: another configuration is a difference'
	Assert-Equal (Test-InstalledKind $installedOk 'ConfigOnly' -ExpectedVersion '9.9.9' -CodeDigest '0000').Reason $null 'kind ConfigOnly: version and code files are not compared (the configuration package does not own them)'
	$installedNoCode = New-InstalledFolder '3.0.2' $codeInstalled $configInstalled
	Remove-Item -LiteralPath (Join-Path $installedNoCode 'App\SelfX.Code.json')
	Assert-Equal (Test-InstalledKind $installedNoCode 'ConfigOnly').Reason $null 'kind ConfigOnly: a missing code list does not matter for this package'
	Assert-Equal ((Test-InstalledKind $installedOk 'ConfigOnly' -ConfigDigest '__SELFX_CONFIG_HASH__').Reason -like '*no digest*') $true 'kind ConfigOnly: the placeholder of the repository copy is a problem (not "installed")'
	Assert-Equal ((Test-InstalledKind $installedOk 'Everything').Reason -like 'invalid package kind*') $true 'an unknown kind is refused (fail closed)'
	Assert-Equal ((Test-InstalledKind $installedOk 'full').Reason -like 'invalid package kind*') $true 'the kind is case sensitive'
	$noConfigList = New-InstalledFolder '3.0.2' $codeInstalled $null
	Assert-Equal ((Test-InstalledKind $noConfigList 'ConfigOnly').Reason -ne $null) $true 'kind ConfigOnly: no configuration list means not installed'

	# The writer sets the kind: ConfigOnly needs only the configuration list and leaves the code placeholder, FullWithoutConfig keeps both digests.
	$kindStage = Join-Path $temp 'kind-stage'
	[void][IO.Directory]::CreateDirectory((Join-Path $kindStage 'Config'))
	[void][IO.Directory]::CreateDirectory((Join-Path $kindStage 'App'))
	Copy-Item -LiteralPath $detectionScript -Destination (Join-Path $kindStage 'Detection.ps1')
	Write-List (Join-Path $kindStage 'Config\SelfX.Config.json') $configInstalled
	$configKind = New-SelfXDetectionScript -Stage $kindStage -Target (Join-Path $temp 'out\ConfigKind.ps1') -Kind ConfigOnly
	$configKindText = [IO.File]::ReadAllText((Join-Path $temp 'out\ConfigKind.ps1'))
	Assert-Equal $configKind.Code $null 'tool: ConfigOnly writes no code digest'
	Assert-Equal $configKindText.Contains("`$PackageKind = 'ConfigOnly'") $true 'tool: ConfigOnly sets $PackageKind'
	Assert-Equal $configKindText.Contains("`$ExpectedCodeHash = '__SELFX_CODE_HASH__'") $true 'tool: ConfigOnly leaves the code placeholder (the script never compares it)'
	Assert-Equal $configKindText.Contains("`$ExpectedConfigHash = '$digestConfig'") $true 'tool: ConfigOnly writes the configuration digest'
	Write-List (Join-Path $kindStage 'App\SelfX.Code.json') $codeInstalled
	$separateKind = New-SelfXDetectionScript -Stage $kindStage -Target (Join-Path $temp 'out\SeparateKind.ps1') -Kind FullWithoutConfig
	Assert-Equal ([IO.File]::ReadAllText((Join-Path $temp 'out\SeparateKind.ps1')).Contains("`$PackageKind = 'FullWithoutConfig'")) $true 'tool: FullWithoutConfig sets $PackageKind'
	Assert-Equal ($null -ne $separateKind.Code) $true 'tool: FullWithoutConfig still writes the code digest'
	$fullKind = New-SelfXDetectionScript -Stage $kindStage -Target (Join-Path $temp 'out\FullKind.ps1')
	Assert-Equal ([IO.File]::ReadAllText((Join-Path $temp 'out\FullKind.ps1')).Contains("`$PackageKind = 'Full'")) $true 'tool: the default kind is Full (unchanged behaviour)'
	$threw = $false
	try { [void](New-SelfXDetectionScript -Stage $kindStage -Target (Join-Path $temp 'out\Bad.ps1') -Kind 'Other') } catch { $threw = $true }
	Assert-Equal $threw $true 'tool: an unknown kind is refused'
	Set-Content -LiteralPath (Join-Path $kindStage 'Detection.ps1') -Value "`$ExpectedCodeHash = '__SELFX_CODE_HASH__'`n`$ExpectedConfigHash = '__SELFX_CONFIG_HASH__'"
	$threw = $false
	try { [void](New-SelfXDetectionScript -Stage $kindStage -Target (Join-Path $temp 'out\Bad.ps1') -Kind ConfigOnly) } catch { $threw = $true }
	Assert-Equal $threw $true 'tool: a Detection.ps1 without $PackageKind is refused for a kind other than Full'

	# 1. A new code version (same files, same configuration): only the version is reported.
	$installedNewVersion = New-InstalledFolder '3.0.3' $codeInstalled $configInstalled
	Assert-Equal (Test-Installed $installedNewVersion).Reason 'installed version 3.0.3' 'installed: a different code version is reported as version'
	Assert-Equal (Test-Installed $installedOk -ExpectedVersion '3.0.3').Reason 'installed version 3.0.2' 'installed: an update to a new code version is detected (expected 3.0.3, installed 3.0.2)'
	Assert-Equal $null (Det_Test-SelfXFilesList -Path (Join-Path $installedNewVersion 'Config\SelfX.Config.json') -ExpectedHash $digestConfig) 'installed: a different code version does not touch the configuration list'
	Assert-Equal $null (Det_Test-SelfXFilesList -Path (Join-Path $installedNewVersion 'App\SelfX.Code.json') -ExpectedHash $digestCode) 'installed: the code digest does not contain the version'
	# 2. Changed code files with the same version: reported as code files.
	$codeChanged = [ordered]@{ 'Self_X.ps1' = 'aa12'; 'Uninstall.ps1' = 'cc33'; 'SelfXService.exe' = 'dd44' }
	Assert-Equal (Test-Installed (New-InstalledFolder '3.0.2' $codeChanged $configInstalled)).Reason 'SelfX.Code.json differs from the package' 'installed: changed code files without a new version are detected'
	# 3. A changed configuration (logo) with the same code version and code files: reported as configuration, the version stays.
	$configLogo = [ordered]@{ 'Tool_Config.xml' = 'bb22'; 'Branding/logo.png' = 'ee56' }
	$digestConfigLogo = Get-SelfXFilesDigest -Files $configLogo
	Assert-Equal (Test-Installed $installedOk -ConfigDigest $digestConfigLogo).Reason 'SelfX.Config.json differs from the package' 'installed: a changed configuration is detected without a new code version'
	Assert-Equal (Det_Get-SelfXInstalledVersion -Path (Join-Path $installedOk 'App\SelfX.Code.json')) '3.0.2' 'installed: a changed configuration does not change the code version'
	Assert-Equal $null (Test-Installed (New-InstalledFolder '3.0.2' $codeInstalled $configLogo) -ConfigDigest $digestConfigLogo).Reason 'installed: the package with the new configuration is accepted'
	# 4. Tool_Config.xml is not evaluated for the version (an old Tool_Version element is ignored in both directions).
	Assert-Equal $null (Test-Installed (New-InstalledFolder '3.0.2' $codeInstalled $configInstalled '9.9.9')).Reason 'installed: an old Tool_Version in Tool_Config.xml does not matter'
	Assert-Equal (Test-Installed (New-InstalledFolder '3.0.3' $codeInstalled $configInstalled '3.0.2')).Reason 'installed version 3.0.3' 'installed: Tool_Config.xml cannot make an old code version look current'
	# 5. Negative cases: a missing, damaged or manipulated code list never counts as installed.
	$negative = Join-Path $temp 'negative'
	[void][IO.Directory]::CreateDirectory((Join-Path $negative 'App'))
	$negativeList = Join-Path $negative 'App\SelfX.Code.json'
	Assert-Equal ($null -eq (Det_Get-SelfXInstalledVersion -Path $negativeList)) $true 'version: a missing list gives no version'
	Assert-Equal (Test-Installed $negative).Reason 'no code version in SelfX.Code.json' 'installed: a missing code list is reported'
	[IO.File]::WriteAllText($negativeList, '{ not json')
	Assert-Equal ($null -eq (Det_Get-SelfXInstalledVersion -Path $negativeList)) $true 'version: damaged JSON gives no version'
	[IO.File]::WriteAllText($negativeList, '"3.0.2"')
	Assert-Equal ($null -eq (Det_Get-SelfXInstalledVersion -Path $negativeList)) $true 'version: JSON that is a string gives no version'
	[IO.File]::WriteAllText($negativeList, '{"ManifestVersion":1,"Files":{"a":"b"}}')
	Assert-Equal ($null -eq (Det_Get-SelfXInstalledVersion -Path $negativeList)) $true 'version: a list without ToolVersion gives no version'
	foreach ($bad in '', ' ', '..\evil', 'a b', '3.0.2;calc', ('1' * 31), '3.0.2/../x', "3.0.2`r`n3.0.3") {
		[IO.File]::WriteAllText($negativeList, (([ordered]@{ ManifestVersion = 1; ToolVersion = $bad; Files = @{ a = 'b' } }) | ConvertTo-Json))
		Assert-Equal ($null -eq (Det_Get-SelfXInstalledVersion -Path $negativeList)) $true "version: the value '$($bad -replace '\s', '_')' is refused"
	}
	[IO.File]::WriteAllText($negativeList, '{"ManifestVersion":1,"ToolVersion":["3.0.2","3.0.3"],"Files":{"a":"b"}}')
	Assert-Equal ($null -eq (Det_Get-SelfXInstalledVersion -Path $negativeList)) $true 'version: a list of versions is refused'
	[IO.File]::WriteAllText($negativeList, '{"ManifestVersion":1,"ToolVersion":" 3.0.2 ","Files":{"a":"b"}}')
	Assert-Equal (Det_Get-SelfXInstalledVersion -Path $negativeList) '3.0.2' 'version: spaces around the version are removed'
	[IO.File]::WriteAllText($negativeList, ('{"ManifestVersion":1,"ToolVersion":"3.0.2","Files":{"x":"' + ('A' * 1100000) + '"}}'))
	Assert-Equal ($null -eq (Det_Get-SelfXInstalledVersion -Path $negativeList)) $true 'version: a list larger than 1 MB is refused'
	Remove-Item -LiteralPath $negativeList -Force
	[void][IO.Directory]::CreateDirectory($negativeList)
	Assert-Equal ($null -eq (Det_Get-SelfXInstalledVersion -Path $negativeList)) $true 'version: a folder instead of the list gives no version'
	Assert-Equal (Test-Installed (New-InstalledFolder '3.0.2' $codeInstalled $null)).Reason 'SelfX.Config.json missing' 'installed: a missing configuration list is reported'
	# 5b. An installation in the old layout (everything directly in the install folder, version 3.0.2) is not detected, so Intune installs
	#     the update; a copy of the lists in the wrong folder does not count either.
	$oldLayout = Join-Path $temp 'oldlayout'
	[void][IO.Directory]::CreateDirectory($oldLayout)
	[IO.File]::WriteAllText((Join-Path $oldLayout 'SelfX.Code.json'), (([ordered]@{ ManifestVersion = 1; ToolVersion = '3.0.2'; Files = $codeInstalled }) | ConvertTo-Json -Depth 4))
	Write-List (Join-Path $oldLayout 'SelfX.Config.json') $configInstalled
	Assert-Equal (Test-Installed $oldLayout).Reason 'no code version in SelfX.Code.json' 'installed: the old layout (lists in the install folder) is not detected'
	$swapped = New-InstalledFolder '3.0.2' $codeInstalled $configInstalled
	Move-Item -LiteralPath (Join-Path $swapped 'Config\SelfX.Config.json') -Destination (Join-Path $swapped 'App\SelfX.Config.json')
	Assert-Equal (Test-Installed $swapped).Reason 'SelfX.Config.json missing' 'installed: SelfX.Config.json in App instead of Config is not accepted'
	# 6. Digests in the script: a placeholder is not checked (and noted), a damaged value is refused, the version is checked first.
	$placeholders = Test-Installed $installedOk -CodeDigest '__SELFX_CODE_HASH__' -ConfigDigest '__SELFX_CONFIG_HASH__'
	Assert-Equal $null $placeholders.Reason 'installed: the repository copy (placeholders) checks the version only'
	Assert-Equal @($placeholders.Notes).Count 2 'installed: both placeholders are noted for the log'
	Assert-Equal (Test-Installed $installedNewVersion -CodeDigest '__SELFX_CODE_HASH__' -ConfigDigest '__SELFX_CONFIG_HASH__').Reason 'installed version 3.0.3' 'installed: the repository copy still checks the version'
	Assert-Equal (Test-Installed $installedOk -CodeDigest 'xyz').Reason 'invalid digest of SelfX.Code.json in this script' 'installed: a damaged code digest in the script is refused'
	Assert-Equal (Test-Installed $installedOk -ConfigDigest ('0' * 63)).Reason 'invalid digest of SelfX.Config.json in this script' 'installed: a damaged configuration digest in the script is refused'
	Assert-Equal (Test-Installed $installedOk -CodeDigest '__SELFX_CONFIG_HASH__').Reason 'invalid digest of SelfX.Code.json in this script' 'installed: the placeholder of the other list is refused'

	# The repository copy contains each placeholder exactly once as assignment and keeps working as version check.
	$repoText = [IO.File]::ReadAllText($detectionScript)
	Assert-Equal ([regex]::Matches($repoText, "\`$ExpectedCodeHash\s*=\s*'__SELFX_CODE_HASH__'").Count) 1 'Detection.ps1: one code placeholder assignment'
	Assert-Equal ([regex]::Matches($repoText, "\`$ExpectedConfigHash\s*=\s*'__SELFX_CONFIG_HASH__'").Count) 1 'Detection.ps1: one configuration placeholder assignment'
	Assert-Equal ($repoText -match 'GUI_Config\.Tool_Version|Tool_Config\.xml\s*-Raw') $false 'Detection.ps1: the version is not read from Tool_Config.xml'
	Assert-Equal ($repoText.Contains("'^[0-9A-Za-z.\-]{1,30}\z'")) $true 'Detection.ps1: the version pattern is the one of the package tools'
	# R3: while the work folder of an update with the version of before exists, the device is not detected (checked before the files).
	# Layout App/Config: programs in App, Tool_Config.xml in Config.
	foreach ($expected in @("`$AppFolder = Join-Path `$InstallFolder 'App'", "(Join-Path `$AppFolder 'SelfXService.exe')", "(Join-Path `$AppFolder 'SelfX.exe')", "`$ToolConfigFile = Join-Path `$InstallFolder 'Config\Tool_Config.xml'")) {
		Assert-Equal $repoText.Contains($expected) $true "Detection.ps1 contains: $expected"
	}

	# The trust anchor (HKLM\SOFTWARE\SelfX\Trust in the script; here a test key of the current user): the key must exist and Mode must
	# be Hash or Signature. Neither mode is a problem.
	Import-DetectionFunction $detectionScript @('Test-SelfXTrustAnchor')
	if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { Write-Output 'Skipped: the trust anchor checks need the Windows registry.' }
	else {
		$anchorRoot = 'Software\SelfXDetectionTest_' + [guid]::NewGuid().ToString('N')
		$anchorKey = $anchorRoot + '\Trust'
		try {
			$missing = Det_Test-SelfXTrustAnchor -Hive CurrentUser -SubKey $anchorKey
			Assert-Equal $missing.Reason 'trust anchor missing' 'anchor: a missing key is not detected'
			$key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($anchorKey)
			try {
				Assert-Equal (Det_Test-SelfXTrustAnchor -Hive CurrentUser -SubKey $anchorKey).Reason 'trust anchor has no valid mode' 'anchor: a key without the value Mode is not detected'
				foreach ($mode in 'Hash', 'Signature') {
					$key.SetValue('Mode', $mode, [Microsoft.Win32.RegistryValueKind]::String)
					$anchor = Det_Test-SelfXTrustAnchor -Hive CurrentUser -SubKey $anchorKey
					Assert-Equal $null $anchor.Reason "anchor: the mode $mode is not a problem"
					Assert-Equal $anchor.Mode $mode "anchor: the mode $mode is returned for the log"
				}
				foreach ($bad in 'hash', 'SIGNATURE', 'None', '', ' Hash') {
					$key.SetValue('Mode', $bad, [Microsoft.Win32.RegistryValueKind]::String)
					Assert-Equal (Det_Test-SelfXTrustAnchor -Hive CurrentUser -SubKey $anchorKey).Reason 'trust anchor has no valid mode' "anchor: the value '$bad' is not a mode"
				}
				$key.SetValue('Mode', 1, [Microsoft.Win32.RegistryValueKind]::DWord)
				Assert-Equal (Det_Test-SelfXTrustAnchor -Hive CurrentUser -SubKey $anchorKey).Reason 'trust anchor has no valid mode' 'anchor: a number is not a mode'
			} finally { $key.Dispose() }
		} finally {
			[Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($anchorRoot, $false)
		}
	}
	$anchorText = [IO.File]::ReadAllText($detectionScript)
	Assert-Equal $anchorText.Contains('$Anchor = Test-SelfXTrustAnchor') $true 'Detection.ps1 checks the trust anchor'
	Assert-Equal $anchorText.Contains('If($Anchor.Reason) { Exit-Detection 1') $true 'Detection.ps1: a missing trust anchor is "not detected"'
	Assert-Equal $anchorText.Contains('[Microsoft.Win32.RegistryView]::Registry64') $true 'Detection.ps1 reads the trust anchor from the 64-bit view'
	Assert-Equal ([regex]::Matches($anchorText, 'Exit-Detection 1[^\r\n]*(Signature|Hash)').Count) 0 'Detection.ps1: no exit with an error because of the mode'
	# "Not detected" is exit code 0 without output: Configuration Manager reads any other exit code as "unknown" (and does not install),
	# Intune reads both as "not installed". Only a detected installation writes to the output.
	$exitStart = $anchorText.IndexOf('function Exit-Detection {')
	$exitBody = $anchorText.Substring($exitStart, $anchorText.IndexOf("`n}", $exitStart) - $exitStart)
	Assert-Equal ($exitBody -match '(?m)^\s*exit 0\s*$' -and $exitBody -notmatch 'exit \$Code') $true 'Detection.ps1: every result ends with exit code 0'
	Assert-Equal ($exitBody -match 'if \(\$Code -eq 0\) \{ Write-Output') $true 'Detection.ps1: only a detected installation writes to the output'
	Assert-Equal ([regex]::Matches($anchorText, '(?m)^\s*exit\b').Count) 1 'Detection.ps1: Exit-Detection is the only place that ends the script'

	# F1: the log line of the detection is written only into ProgramData\SelfXService\Logs (here: a test folder) when the data folder and Logs are
	# real folders of SYSTEM, the administrators or this account and no other account may change them. Rights are set with icacls on the
	# test folder only (this account owns it; no administrator rights needed).
	Import-DetectionFunction $detectionScript @('Test-SelfXDetectionLogFolder', 'Test-SelfXDetectionLogStream', 'Write-DetectionLog')
	# F3: Write-DetectionLog writes only while the install folder exists (here: a test folder).
	$InstallFolder = Join-Path $temp 'InstallRoot\SelfX'
	[void][IO.Directory]::CreateDirectory($InstallFolder)
	$icaclsExe = Join-Path ([Environment]::SystemDirectory) 'icacls.exe'
	$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	$dataRoot = Join-Path $temp 'DataRoot\SelfX'
	$LogFolder = Join-Path $dataRoot 'Logs'
	[void][IO.Directory]::CreateDirectory($LogFolder)
	$null = & $icaclsExe $dataRoot /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' "*$($me):(OI)(CI)F" 2>&1
	Assert-Equal $LASTEXITCODE 0 'F1: the rights of the test data folder are set'
	Assert-Equal (Det_Test-SelfXDetectionLogFolder -Path $dataRoot) $true 'F1: a protected data folder of this account passes'
	Assert-Equal (Det_Test-SelfXDetectionLogFolder -Path $LogFolder) $true 'F1: Logs that inherits the protected rules passes'
	Assert-Equal (Det_Test-SelfXDetectionLogFolder -Path (Join-Path $dataRoot 'Missing')) $false 'F1: a missing folder does not pass'
	Det_Write-DetectionLog 'F1 test line'
	$written = @(Get-ChildItem -LiteralPath $LogFolder -Filter 'Detection_*.log' -Force)
	Assert-Equal $written.Count 1 'F1: the log line is written into a protected Logs folder'
	# F3: the owner of the open log file is read through its handle; this account owns the file it wrote.
	foreach ($file in $written) {
		$stream = New-Object IO.FileStream($file.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
		try { Assert-Equal (Det_Test-SelfXDetectionLogStream -Stream $stream) $true 'F3: the open log file of this account passes the owner check' } finally { $stream.Dispose() }
		Assert-Equal ([IO.File]::ReadAllText($file.FullName).Contains('F1 test line')) $true 'F3: the line is in the log file'
		Remove-Item -LiteralPath $file.FullName -Force
	}
	Assert-Equal (Det_Test-SelfXDetectionLogStream -Stream $null) $false 'F3: a stream that cannot be checked does not pass'
	# F3: without the install folder (before the first installation, after an uninstallation) no line, also in a protected Logs folder.
	[IO.Directory]::Delete($InstallFolder)
	Det_Write-DetectionLog 'F3 test line'
	Assert-Equal @(Get-ChildItem -LiteralPath $LogFolder -Filter 'Detection_*.log' -Force).Count 0 'F3: no log line while the install folder is missing'
	[void][IO.Directory]::CreateDirectory($InstallFolder)
	# Users (S-1-5-32-545) may change the data folder: no line, also not in Logs below it.
	$null = & $icaclsExe $dataRoot /grant '*S-1-5-32-545:(OI)(CI)M' 2>&1
	Assert-Equal $LASTEXITCODE 0 'F1: the Users rule of the test is set'
	Assert-Equal (Det_Test-SelfXDetectionLogFolder -Path $dataRoot) $false 'F1: a data folder that Users may change does not pass'
	Assert-Equal (Det_Test-SelfXDetectionLogFolder -Path $LogFolder) $false 'F1: Logs that inherits a Users write rule does not pass'
	Det_Write-DetectionLog 'F1 test line'
	Assert-Equal @(Get-ChildItem -LiteralPath $LogFolder -Filter 'Detection_*.log' -Force).Count 0 'F1: no log line when Users may change the data folder'
	$null = & $icaclsExe $dataRoot /remove:g '*S-1-5-32-545' 2>&1
	Assert-Equal (Det_Test-SelfXDetectionLogFolder -Path $dataRoot) $true 'F1: the data folder passes again without the Users rule'
	# Logs is a link (junction) to a folder of the user's choice: no line in the target.
	$linkTarget = Join-Path $temp 'LinkTarget'
	[void][IO.Directory]::CreateDirectory($linkTarget)
	[IO.Directory]::Delete($LogFolder)
	$null = New-Item -ItemType Junction -Path $LogFolder -Value $linkTarget
	try {
		Assert-Equal (Det_Test-SelfXDetectionLogFolder -Path $LogFolder) $false 'F1: a Logs folder that is a junction does not pass'
		Det_Write-DetectionLog 'F1 test line'
		Assert-Equal @(Get-ChildItem -LiteralPath $linkTarget -Force).Count 0 'F1: no log line through a Logs junction'
	} finally { [IO.Directory]::Delete($LogFolder) }
	$detectionText = [IO.File]::ReadAllText($detectionScript)
	$logStart = $detectionText.IndexOf('function Write-DetectionLog {')
	$logBody = $detectionText.Substring($logStart, $detectionText.IndexOf("`n}", $logStart) - $logStart)
	$folderCheck = "if (-not (Test-SelfXDetectionLogFolder -Path `$dataFolder) -or -not (Test-SelfXDetectionLogFolder -Path `$LogFolder)) { return }"
	$openAt = $logBody.IndexOf('New-Object IO.FileStream(')
	Assert-Equal ([regex]::Matches($logBody, [regex]::Escape($folderCheck)).Count) 2 'F1/F3: Write-DetectionLog checks the data folder and Logs before and after the open'
	Assert-Equal ($logBody.IndexOf($folderCheck) -lt $openAt -and $logBody.LastIndexOf($folderCheck) -gt $openAt) $true 'F3: one folder check before the open, one after it'
	Assert-Equal ($logBody.IndexOf('Test-SelfXDetectionLogStream -Stream $stream') -gt $openAt -and $logBody.IndexOf('Test-SelfXDetectionLogStream -Stream $stream') -lt $logBody.IndexOf('$stream.Write(')) $true 'F3: the owner of the open file is checked before the first write'
	Assert-Equal ($logBody.IndexOf('Test-Path -LiteralPath $InstallFolder -PathType Container') -ge 0 -and $logBody.IndexOf('Test-Path -LiteralPath $InstallFolder -PathType Container') -lt $openAt) $true 'F3: no log line without the install folder'
	Assert-Equal ($logBody -match 'AppendAllText') $false 'F3: the log line is not written by path'
} finally {
	Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

# P7-R9: Detection.ps1 stays in Windows PowerShell 5.1 (Intune offers no PowerShell 7 for detection scripts): no function of the restart in
# PowerShell 7 and no start of pwsh.exe or of another process.
$detectionAst = [Management.Automation.Language.Parser]::ParseFile($detectionScript, [ref]$null, [ref]$null)
$restartNames = @('Get-SelfXPowerShell7Restart', 'Start-SelfXPowerShell7', 'Test-SelfXPowerShell7Start', 'New-SelfXPowerShell7StartInfo', 'ConvertTo-SelfXRestartArgument', 'Test-SelfXPowerShell7Signature')
Assert-Equal @($detectionAst.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $restartNames -contains $node.Name }, $true)).Count 0 'P7-R9: Detection.ps1 has no function of the restart in PowerShell 7'
Assert-Equal ([IO.File]::ReadAllText($detectionScript) -match '(?i)pwsh|ProcessStartInfo|Diagnostics\.Process\]::Start|Start-Process') $false 'P7-R9: Detection.ps1 starts no pwsh.exe and no other process'

# F34: the data folder comes from one text block SELFX-DATAROOT, the same in every reader that runs as SYSTEM or installs (Get-SelfXDataRoot),
# with the same pattern of the fallback name as the service (FallbackDataFolderPattern) and as Install.ps1 (Publish-SelfXDataFolder).
$repoRoot = Split-Path -Parent $PSScriptRoot
$dataRootFiles = @('Install.ps1', 'Uninstall.ps1', 'Detection.ps1', 'Sources\SelfXPaths.ps1') | ForEach-Object { Join-Path $PSScriptRoot $_ }
$dataRootFiles += Join-Path $repoRoot 'tools\Intune\Detect-SelfXHealth.ps1'
$dataRootBlocks = @($dataRootFiles | ForEach-Object { $m = [regex]::Match([IO.File]::ReadAllText($_), '(?s)# SELFX-DATAROOT-BEGIN.*?# SELFX-DATAROOT-END'); if ($m.Success) { $m.Value.Replace("`r`n", "`n") } else { '' } })
Assert-Equal ($dataRootBlocks[0].Length -gt 500) $true 'F34: Install.ps1 has the block SELFX-DATAROOT'
for ($i = 1; $i -lt $dataRootBlocks.Count; $i++) { Assert-Equal ($dataRootBlocks[$i] -ceq $dataRootBlocks[0]) $true "F34: $(Split-Path -Leaf $dataRootFiles[$i]) has the same block SELFX-DATAROOT as Install.ps1" }
Assert-Equal ($dataRootBlocks[0] -match '[^\x00-\x7F]') $false 'F34: the block SELFX-DATAROOT is plain ASCII (Detect-SelfXHealth.ps1, Windows PowerShell 5.1)'
Assert-Equal ($dataRootBlocks[0].Contains("'\ASelfXService\.[0-9a-f]{32}\z'") -and $dataRootBlocks[0].Contains("'S-1-5-18', 'S-1-5-32-544'")) $true 'F34: only the exact fallback form, only a key that SYSTEM or Administrators own and change'
$pipeSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXService\SelfXService.Pipe.cs'))
Assert-Equal ($pipeSource.Contains('new Regex(@"\ASelfXService\.[0-9a-f]{32}\z"') -and $pipeSource.Contains('IsKeyProtected(key, TrustAnchorWriterSids, out problem)')) $true 'F34: the service reads the value with the same pattern, only from a protected key'
Assert-Equal ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1')).Contains("`$Fallback = `$Name -cmatch '\ASelfXService\.[0-9a-f]{32}\z'")) $true 'F34: Install.ps1 publishes only the same form'
. ([scriptblock]::Create($dataRootBlocks[0]))
$dataRootNow = Get-SelfXDataRoot
$dataRootBase = [Environment]::GetFolderPath('CommonApplicationData')
Assert-Equal ([string]::Equals((Split-Path -Parent $dataRootNow), $dataRootBase, [StringComparison]::OrdinalIgnoreCase) -and ((Split-Path -Leaf $dataRootNow) -cmatch '\ASelfXService(\.[0-9a-f]{32})?\z')) $true "F34: Get-SelfXDataRoot gives the fixed folder or a fallback below CommonApplicationData ($dataRootNow)"
$savedProgramData = $env:ProgramData
try { $env:ProgramData = 'C:\Elsewhere'; Assert-Equal (Get-SelfXDataRoot) $dataRootNow 'F34: the variable ProgramData of the caller does not move the data folder' } finally { $env:ProgramData = $savedProgramData }

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "FAILED: $($script:errors.Count) of $script:checks checks."
	exit 1
}
Write-Output "PASS: $script:checks checks. The file list digests of the detection match the packaging tool."
exit 0
