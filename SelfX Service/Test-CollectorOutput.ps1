<#
.SYNOPSIS
    Tests that the log collector creates its report file safely.

.DESCRIPTION
    Takes the function Open-SelfXReportWriter out of Sources\Scripts_to_run\Collect-DeviceLogs.ps1 (the collector itself is
    never run) and runs it in a temporary folder. A user can create a file with the predictable name of the report in
    C:\Windows\Temp in advance; such a file (link, foreign owner) must be removed and replaced, the target of a link must
    stay untouched, and an existing file of a trusted owner is overwritten. The default report is readable only by SYSTEM
    and administrators. Files are created only in a temporary folder. Runs in PowerShell 7 and Windows PowerShell 5.1:
    pwsh -NoProfile -File .\Test-CollectorOutput.ps1

.NOTES
    Name    : Test-CollectorOutput.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator or the CI before building the package; not installed)
    Version : 2.8.2
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    2.8.1    2026-12-13  fubu2k               F36: the report writer stops at its first failure (7d, a planted file held open keeps its rules) and
                                              sets rights only through its handle (7e, static checks)
    2.8.2    2026-12-25  fubu2k               Open-SelfXDefaultReport: a folder with the name of the report or a held file gives a new random name
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ("$Actual" -ne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}

if ($PSVersionTable.PSEdition -eq 'Core' -and -not $IsWindows) { Write-Output 'Skipped: Windows only.'; exit 0 }

# Load only the one function, never the rest of the collector.
$tokens = $null
$parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Sources\Scripts_to_run\Collect-DeviceLogs.ps1'), [ref]$tokens, [ref]$parseErrors)
Assert-Equal @($parseErrors).Count 0 'Collect-DeviceLogs.ps1 parses'
$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Open-SelfXReportWriter' }, $true)
Assert-Equal ($null -ne $definition) $true 'Collect-DeviceLogs.ps1 defines Open-SelfXReportWriter'
if (-not $definition) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
. ([scriptblock]::Create($definition.Extent.Text))

$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXCollectorOutputTest_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root -Force | Out-Null
function Write-Report($Path, $Trusted, [switch]$Protect) {
	$writer = Open-SelfXReportWriter -Path $Path -TrustedOwnerSids $Trusted -Protect:$Protect
	$writer.WriteLine('new report')
	$writer.Dispose()
}
function Read-Text($Path) { [IO.File]::ReadAllText($Path).Trim() }

try {
	# 1. A new file is created.
	$file1 = Join-Path $root 'new.log'
	Write-Report $file1 @($me)
	Assert-Equal (Read-Text $file1) 'new report' 'new report file is written'

	# 2. An existing file of a trusted owner is overwritten (not appended).
	$file2 = Join-Path $root 'trusted.log'
	Set-Content -LiteralPath $file2 -Value ('old content ' * 50)
	Write-Report $file2 @($me)
	Assert-Equal (Read-Text $file2) 'new report' 'existing file of a trusted owner is overwritten'

	# 3. An existing file whose owner is not in the list (created in advance by a user) is removed and replaced.
	$file3 = Join-Path $root 'foreign.log'
	Set-Content -LiteralPath $file3 -Value 'planted'
	# An open handle on the planted file shows that the name is replaced and the file itself is not truncated (the creation
	# time cannot be used: Windows restores it for a file that is recreated with the same name within seconds).
	$planted3 = New-Object System.IO.FileStream($file3, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
	try {
		Write-Report $file3 @('S-1-5-18-no-match')
		Assert-Equal (Read-Text $file3) 'new report' 'file of an untrusted owner is replaced'
		$planted3.Position = 0
		Assert-Equal ((New-Object System.IO.StreamReader($planted3)).ReadToEnd().Trim()) 'planted' 'file of an untrusted owner: the planted file itself is not written'
	}
	finally { $planted3.Dispose() }

	# 4. A symbolic link at the report path: the link is removed, the target is not written.
	$target4 = Join-Path $root 'target4.txt'
	Set-Content -LiteralPath $target4 -Value 'target stays'
	$link4 = Join-Path $root 'link.log'
	$linked = $false
	try { New-Item -ItemType SymbolicLink -Path $link4 -Value $target4 | Out-Null; $linked = $true } catch { Write-Output "Skipped: symbolic link cannot be created here ($($_.Exception.Message))." }
	if ($linked) {
		Write-Report $link4 @($me)
		Assert-Equal (Read-Text $target4) 'target stays' 'link: the target is not written'
		Assert-Equal (Read-Text $link4) 'new report' 'link: the report is a regular file'
		Assert-Equal (([IO.File]::GetAttributes($link4) -band [IO.FileAttributes]::ReparsePoint) -eq 0) $true 'link: the report is not a link any more'
	}

	# 5. A hard link at the report path: the name is removed, the other name and its content stay.
	$target5 = Join-Path $root 'target5.txt'
	Set-Content -LiteralPath $target5 -Value 'hard target stays'
	$hard5 = Join-Path $root 'hard.log'
	$null = & cmd.exe /c mklink /H "`"$hard5`"" "`"$target5`"" 2>&1
	if ($LASTEXITCODE -eq 0) {
		Write-Report $hard5 @($me)
		Assert-Equal (Read-Text $target5) 'hard target stays' 'hard link: the other name is not written'
		Assert-Equal (Read-Text $hard5) 'new report' 'hard link: the report is a new file'
	}

	# 6. A folder at the report path is refused.
	$dir6 = Join-Path $root 'folder.log'
	New-Item -ItemType Directory -Path $dir6 | Out-Null
	$threw = $false
	try { Write-Report $dir6 @($me) } catch { $threw = $true }
	Assert-Equal $threw $true 'a folder at the report path is refused'

	# 7. Default reports (-Protect): only SYSTEM and administrators have explicit rights, no inherited rights. (needs administrator rights)
	if ($isAdmin) {
		$file7 = Join-Path $root 'protected.log'
		Write-Report $file7 @($me) -Protect
		Assert-Equal (Read-Text $file7) 'new report' 'protected report is written'
		$rules = @((Get-Acl -LiteralPath $file7).Access)
		Assert-Equal (@($rules | Where-Object { $_.IsInherited }).Count) 0 'protected report: no inherited rights'
		Assert-Equal (@($rules | ForEach-Object { $_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value } | Sort-Object -Unique) -join ',') 'S-1-5-18,S-1-5-32-544' 'protected report: only SYSTEM and administrators'
	}

	# 7b. Sharing: a normal report may be read while it is written; a default report (-Protect) is opened without sharing, so
	# nobody can hold a read handle before the access rights are set (needs administrator rights for -Protect).
	$file7b = Join-Path $root 'share.log'
	$open7b = Open-SelfXReportWriter -Path $file7b -TrustedOwnerSids @($me)
	try {
		$canRead = $false
		try { $r = [IO.File]::Open($file7b, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite); $r.Dispose(); $canRead = $true } catch { }
		Assert-Equal $canRead $true 'normal report: can be read while it is written'
	}
	finally { $open7b.Dispose() }
	if ($isAdmin) {
		$file7c = Join-Path $root 'noshare.log'
		$open7c = Open-SelfXReportWriter -Path $file7c -TrustedOwnerSids @($me) -Protect
		try {
			$canRead = $false
			try { $r = [IO.File]::Open($file7c, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite); $r.Dispose(); $canRead = $true } catch { }
			Assert-Equal $canRead $false 'protected report: no other handle while it is written (sharing violation)'
		}
		finally { $open7c.Dispose() }
	}

	# 7d. F36: the collector calls the writer with Continue and outside any try (a try around the call would already end the writer
	# at its first error), so this case runs in a runspace of its own. A planted file that cannot be removed (held open without
	# delete sharing) stops the writer at the failed removal: the rights of the planted file (or of whatever its name points to)
	# are not changed, and it is not written.
	$file7d = Join-Path $root 'held.log'
	Set-Content -LiteralPath $file7d -Value 'planted'
	$dacl7d = (Get-Acl -LiteralPath $file7d).GetSecurityDescriptorSddlForm('Access')
	$planted7d = New-Object System.IO.FileStream($file7d, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
	$ps7d = [PowerShell]::Create()
	try {
		$call7d = '$ErrorActionPreference = ''Continue''; $w = Open-SelfXReportWriter -Path $args[0] -TrustedOwnerSids @(''S-1-5-18-no-match'') -Protect; if ($w) { $w.Dispose() }'
		$null = $ps7d.AddScript($definition.Extent.Text + "`n" + $call7d).AddArgument($file7d)
		$error7d = $null
		try { $null = $ps7d.Invoke() } catch { $error7d = $_.Exception.GetBaseException() }
		if (-not $error7d -and $ps7d.Streams.Error.Count) { $error7d = $ps7d.Streams.Error[0].Exception.GetBaseException() }
		Assert-Equal ($error7d -is [IO.IOException]) $true 'planted file that cannot be removed: the writer stops at the failed removal (fail closed)'
		Assert-Equal ((Get-Acl -LiteralPath $file7d).GetSecurityDescriptorSddlForm('Access')) $dacl7d 'planted file that cannot be removed: its rights are not changed'
		$planted7d.Position = 0
		Assert-Equal ((New-Object System.IO.StreamReader($planted7d)).ReadToEnd().Trim()) 'planted' 'planted file that cannot be removed: it is not written'
	}
	finally { $ps7d.Dispose(); $planted7d.Dispose() }

	# 7e. F36: an existing default report of a trusted owner is overwritten and gets the same rights, set through its handle (needs
	# administrator rights).
	if ($isAdmin) {
		$file7e = Join-Path $root 'protected-old.log'
		Set-Content -LiteralPath $file7e -Value ('old content ' * 50)
		Write-Report $file7e @($me, 'S-1-5-32-544') -Protect
		Assert-Equal (Read-Text $file7e) 'new report' 'protected report: an existing file of a trusted owner is overwritten'
		$rules = @((Get-Acl -LiteralPath $file7e).Access)
		Assert-Equal (@($rules | Where-Object { $_.IsInherited }).Count) 0 'protected report (overwritten): no inherited rights'
		Assert-Equal (@($rules | ForEach-Object { $_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value } | Sort-Object -Unique) -join ',') 'S-1-5-18,S-1-5-32-544' 'protected report (overwritten): only SYSTEM and administrators'
	}

	# 8. The collector uses the function and passes -Protect only for the default location.
	$text = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\Scripts_to_run\Collect-DeviceLogs.ps1'))
	# Only a checked, kept file is overwritten; after a removal the report is created new (no gap in which a planted file is opened).
	Assert-Equal ($definition.Extent.Text.Contains('$mode = if ($overwrite) { [IO.FileMode]::Truncate } else { [IO.FileMode]::CreateNew }')) $true 'writer: Truncate only for a checked, kept file'
	Assert-Equal ($definition.Extent.Text.Contains('Test-Path -LiteralPath $Path) { [IO.FileMode]::Truncate }')) $false 'writer: the mode does not depend on a second look at the path'
	# F36: every error ends the writer (the collector runs with Continue), and the rights are never set by name.
	Assert-Equal ($definition.Extent.Text.Contains('$ErrorActionPreference = ''Stop''')) $true 'writer: every error ends it'
	Assert-Equal ($definition.Extent.Text.Contains('Set-Acl')) $false 'writer: the rights are never set by name (no Set-Acl)'
	Assert-Equal ($text.Contains('else { $writer = Open-SelfXReportWriter -Path $outFile -TrustedOwnerSids $trustedOwners }')) $true 'collector opens a report at a given path with Open-SelfXReportWriter'
	Assert-Equal ($text.Contains('$defaultReport = Open-SelfXDefaultReport -Path $outFile -TrustedOwnerSids $trustedOwners')) $true 'collector opens the default report with Open-SelfXDefaultReport'

	# 9. A default report (needs administrator rights): the normal name; a folder with that name (made by a user) or a file that is held is
	# not used and stops nothing, the report gets a new random name next to it.
	$defaultAst = [Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$null).Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Open-SelfXDefaultReport' }, $true)
	Assert-Equal ($null -ne $defaultAst) $true 'collector defines Open-SelfXDefaultReport'
	if ($defaultAst -and $isAdmin) {
		. ([scriptblock]::Create($defaultAst.Extent.Text))
		$file9 = Join-Path $root 'PC-DeviceLogs.log'
		$report9 = Open-SelfXDefaultReport -Path $file9 -TrustedOwnerSids @($me, 'S-1-5-32-544')
		try { $report9.Writer.Write('new report') } finally { $report9.Writer.Dispose() }
		Assert-Equal "$($report9.Path)|$(Read-Text $file9)" "$file9|new report" 'default report: the normal name'
		$file9b = Join-Path $root 'PC2-DeviceLogs.log'
		New-Item -ItemType Directory -Path $file9b | Out-Null
		$file9c = Join-Path $root 'PC3-DeviceLogs.log'
		Set-Content -LiteralPath $file9c -Value 'planted'
		$held9 = [IO.File]::Open($file9c, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
		try {
			foreach ($case in @(@($file9b, 'a folder with the name'), @($file9c, 'a held file'))) {
				$report9 = Open-SelfXDefaultReport -Path $case[0] -TrustedOwnerSids @($me, 'S-1-5-32-544') -WarningAction SilentlyContinue
				try { $report9.Writer.Write('new report') } finally { $report9.Writer.Dispose() }
				$name9 = [regex]::Escape([IO.Path]::GetFileNameWithoutExtension($case[0]))
				Assert-Equal ((Split-Path -Leaf $report9.Path) -match "^$name9-[0-9a-f]{32}\.log`$") $true "default report: $($case[1]) gives a new random name"
				Assert-Equal (Split-Path -Parent $report9.Path) $root "default report: $($case[1]): never inside a folder of a user"
				Assert-Equal (Read-Text $report9.Path) 'new report' "default report: $($case[1]) does not stop the report"
			}
		}
		finally { $held9.Dispose() }
		Assert-Equal @(Get-ChildItem -LiteralPath $file9b -Force).Count 0 'default report: nothing is written into the folder of a user'
	}
	Assert-Equal ($text.Contains('New-Object System.IO.StreamWriter($outFile')) $false 'collector no longer opens the report with a plain StreamWriter'
}
finally {
	if ($isAdmin) { & icacls.exe $root /grant "*S-1-5-32-544:(OI)(CI)F" /T /C 2>&1 | Out-Null }
	Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
