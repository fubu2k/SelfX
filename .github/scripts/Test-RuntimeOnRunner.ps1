<#
.SYNOPSIS
    CI only: installs, updates and removes SelfX Service on a runner with and without the .NET runtime.

.DESCRIPTION
    The runner is thrown away after the job, so this is the one place where the real Install.ps1, Uninstall.ps1 and the real service run. Needs the built
    folder 'SelfX Service\Bin' and the .NET runtime of Install-DotNetRuntime.ps1.
    1. Without .NET (the folder is renamed): both programs do not start, also not with DOTNET_ROOT; Install.ps1 ends with 1618 and changes nothing.
    2. The released version 3.1.2 (brings its own runtime) is installed; Install.ps1 of this build ends with 1618 and 3.1.2 keeps running.
    3. With .NET: a runtime that users can change gives 1; an error after the exchange puts 3.1.2 back; then the update works, the service names its
       runtime and holds the files of PowerShell 7 (nobody can lock them), Detection.ps1 detects; the rights of App, Config, System and of the event log are the expected ones.
    4. A newer patch (a copy of the version folder) appears: the service restarts by itself and uses it, without a failure in the event log. Then users
       get a right on the runtime it runs with: within the check interval the service writes event 4021, refuses to start anything as SYSTEM, and uses
       the runtime again when the right is gone.
    5. Without .NET again: the service does not start, Detection.ps1 does not detect, -ConfigOnly ends with 1618; while the lock of Install.ps1 is held,
       Uninstall.ps1 ends with 1618 and changes nothing; then it ends with 0, removes the program and keeps the data folder with its rights and .NET.

.NOTES
    Name    : Test-RuntimeOnRunner.ps1
    Context : GitHub-hosted Windows runner (administrator), PowerShell 7; the scripts of SelfX start in Windows PowerShell 5.1 as with Intune
#>
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') { throw 'This script installs and removes software: it runs only on a GitHub-hosted runner.' }

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$work = Join-Path $env:RUNNER_TEMP 'selfx-runtime'
[void][IO.Directory]::CreateDirectory($work)
$dotnet = Join-Path $env:ProgramFiles 'dotnet'
$hidden = Join-Path $env:ProgramFiles 'dotnet.hidden'
$frameworks = Join-Path $dotnet 'shared\Microsoft.NETCore.App'
$program = Join-Path $env:ProgramFiles 'SelfXService'
$former = Join-Path $env:ProgramFiles 'SelfX'
$data = Join-Path $env:ProgramData 'SelfXService'
$serviceLog = Join-Path $data 'Logs\SelfXService.log'
$windowsPowerShell = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'

function Assert-That([bool]$Condition, [string]$Text) {
    if (-not $Condition) { throw "FAILED: $Text" }
    Write-Output "ok: $Text"
}
function Move-DotNet([string]$From, [string]$To) {
    for ($i = 0; $i -lt 30; $i++) {
        try { [IO.Directory]::Move($From, $To); return } catch [IO.IOException] { Start-Sleep -Seconds 2 }
    }
    throw "'$From' could not be renamed."
}
function Invoke-Script([string]$Path, [string[]]$Arguments = @()) {
    # Windows PowerShell 5.1 with its own module path, as Intune starts it. Returns exit code and output.
    $start = [Diagnostics.ProcessStartInfo]::new($windowsPowerShell)
    foreach ($argument in @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $Path) + $Arguments) { $start.ArgumentList.Add($argument) }
    $start.UseShellExecute = $false
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.Environment['PSModulePath'] = [Environment]::GetEnvironmentVariable('PSModulePath', 'Machine')
    $process = [Diagnostics.Process]::Start($start)
    $output = $process.StandardOutput.ReadToEndAsync()
    $errors = $process.StandardError.ReadToEndAsync()
    if (-not $process.WaitForExit(600000)) { $process.Kill($true); throw "$Path did not end within 10 minutes." }
    $result = [pscustomobject]@{ Code = $process.ExitCode; Output = $output.GetAwaiter().GetResult().Trim(); Error = $errors.GetAwaiter().GetResult().Trim() }
    Write-Host "::group::$(Split-Path -Leaf $Path) $($Arguments -join ' ') -> $($result.Code)"
    Write-Host $result.Output
    Write-Host $result.Error
    Write-Host '::endgroup::'
    return $result
}
function Get-ServiceProcess { return [int](Get-CimInstance Win32_Service -Filter "Name='SelfXService'" -ErrorAction SilentlyContinue).ProcessId }
function Get-DeviceState {
    # Files with hash and rights, registry, service and shortcuts: everything that Install.ps1 can change. Logs and caches of a running service are left out.
    $lines = [System.Collections.Generic.List[string]]::new()
    foreach ($folder in @(Get-ChildItem -LiteralPath $env:ProgramFiles -Directory -Force | Where-Object Name -like 'SelfX*')) {
        foreach ($item in @($folder) + @(Get-ChildItem -LiteralPath $folder.FullName -Recurse -Force)) {
            $lines.Add("$($item.FullName)|$((Get-Acl -LiteralPath $item.FullName).Sddl)|$(if (-not $item.PSIsContainer) { (Get-FileHash -LiteralPath $item.FullName).Hash })")
        }
    }
    foreach ($folder in @(Get-ChildItem -LiteralPath $env:ProgramData -Directory -Force | Where-Object Name -like 'SelfX*')) {
        foreach ($item in @($folder) + @(Get-ChildItem -LiteralPath $folder.FullName -Directory -Force)) { $lines.Add("$($item.FullName)|$((Get-Acl -LiteralPath $item.FullName).Sddl)") }
        $installLog = Join-Path $folder.FullName 'Logs\Install.log'
        if (Test-Path -LiteralPath $installLog) { $lines.Add("$installLog|$((Get-FileHash -LiteralPath $installLog).Hash)") }
    }
    foreach ($key in 'HKLM\SOFTWARE\SelfX', 'HKLM\SYSTEM\CurrentControlSet\Services\SelfXService', 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\SelfX', 'HKLM\SYSTEM\CurrentControlSet\Services\EventLog\SelfX') {
        $lines.Add((@(& reg.exe query $key /s 2>&1 | ForEach-Object { "$_" }) -join "`n"))
    }
    foreach ($folder in (Join-Path $env:PUBLIC 'Desktop'), (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs')) { $lines.Add((@(Get-ChildItem -LiteralPath $folder -Filter '*SelfX*' | ForEach-Object { $_.FullName }) -join '|')) }
    $lines.Add("service process $(Get-ServiceProcess)")
    return ($lines -join "`n")
}
function Get-ProgramExitCode([string]$Path, [string[]]$Arguments, [hashtable]$Variables = @{}) {
    $start = [Diagnostics.ProcessStartInfo]::new($Path)
    foreach ($argument in $Arguments) { $start.ArgumentList.Add($argument) }
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    foreach ($name in $Variables.Keys) { $start.Environment[$name] = $Variables[$name] }
    $process = [Diagnostics.Process]::Start($start)
    if (-not $process.WaitForExit(30000)) { $process.Kill($true); return 'no end within 30 s (a message box?)' }
    return ('0x{0:X8}' -f $process.ExitCode)
}
function Wait-ForText([string]$Path, [string]$Text, [int]$Seconds) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt $Seconds) {
        if (Test-Path -LiteralPath $Path) {
            $stream = [IO.FileStream]::new($Path, 'Open', 'Read', 'ReadWrite, Delete')
            $reader = [IO.StreamReader]::new($stream)
            try { if ($reader.ReadToEnd().Contains($Text)) { return $true } } finally { $reader.Dispose() }
        }
        Start-Sleep -Seconds 2
    }
    return $false
}

function Repair-DesktopCheck([string]$Path) {
    # Install.ps1 of 3.1.2 reads only the value ServerGuiShell; Windows Server 2022 and 2025 with Desktop Experience have Server-Gui-Shell, so it stops on
    # every server. Only the copy of 3.1.2 gets the real name; everything else of it is unchanged. Install.ps1 of this build reads both names itself.
    $content = [IO.File]::ReadAllText($Path)
    [IO.File]::WriteAllText($Path, $content.Replace('-Name ServerGuiShell -ErrorAction Stop).ServerGuiShell', "-Name 'Server-Gui-Shell' -ErrorAction Stop).'Server-Gui-Shell'"), [Text.UTF8Encoding]::new($true))
}

function Get-LockAnswer([string]$Name) {
    # Can somebody lock this file of PowerShell 7 (open it without sharing)? Nobody uses this text file otherwise.
    try { [IO.File]::Open((Join-Path $env:ProgramFiles "PowerShell\7\$Name"), 'Open', 'Read', 'None').Dispose(); return 'possible' } catch [IO.IOException] { return 'refused' }
}

# --- The packages ---
$package = Join-Path $work 'package'
$detection = Join-Path $work 'Detection.ps1'
. (Join-Path $root 'tools\SelfXPackage.Common.ps1')
$null = New-SelfXPayloadFromRepository -SourceFolder (Join-Path $root 'SelfX Service') -Target $package
$null = New-SelfXDetectionScript -Stage $package -Target $detection
$install = Join-Path $package 'Install.ps1'

# The last release whose programs bring their own runtime.
$oldZip = Join-Path $work 'old.zip'
Invoke-WebRequest -Uri 'https://github.com/fubu2k/SelfX/releases/download/v3.1.2/SelfX-Service-3.1.2-payload.zip' -OutFile $oldZip
if ((Get-FileHash -LiteralPath $oldZip -Algorithm SHA256).Hash -ne 'ad0d2d88e89af8e56377e2af64408908ea299914ad91b8b2b4b6933df19fbe0d') { throw 'The payload archive of 3.1.2 has another SHA256.' }
$oldPackage = Join-Path $work 'old'
Expand-Archive -LiteralPath $oldZip -DestinationPath $oldPackage
Repair-DesktopCheck (Join-Path $oldPackage 'Install.ps1')

# The same package with an error at the end of the step Apply: the files are exchanged and the new version is registered and started by then. The way back
# does not use this step.
$brokenPackage = Join-Path $work 'broken'
Copy-Item -LiteralPath $package -Destination $brokenPackage -Recurse
$brokenInstall = Join-Path $brokenPackage 'Install.ps1'
$text = [IO.File]::ReadAllText($brokenInstall)
$apply = [regex]'(?m)^(\t\tApply = \{ Install-SelfXRegistration [^\r\n]*) \}(\r?)$'
if ($apply.Matches($text).Count -ne 1) { throw 'Install.ps1 has no step Apply in the expected form.' }
[IO.File]::WriteAllText($brokenInstall, $apply.Replace($text, "`$1; throw 'CI: error after the exchange' }`$2"), [Text.UTF8Encoding]::new($true))

Write-Output '=== 1. Without .NET on a clean device'
$newest = (Get-ChildItem -LiteralPath $frameworks -Directory | Where-Object Name -match '^10\.0\.\d+$' | Sort-Object { [version]$_.Name } | Select-Object -Last 1).Name
Move-DotNet $dotnet $hidden
$clean = Get-DeviceState
foreach ($case in @(@('SelfXService.exe', @('/runtimeprobe')), @('SelfX.exe', @()))) {
    $exe = Join-Path $package "Bin\$($case[0])"
    Assert-That ((Get-ProgramExitCode $exe $case[1]) -eq '0x80008083') "$($case[0]) does not start without .NET"
    Assert-That ((Get-ProgramExitCode $exe $case[1] @{ DOTNET_ROOT = $hidden; DOTNET_ROOT_X64 = $hidden }) -eq '0x80008083') "$($case[0]) does not take the runtime of DOTNET_ROOT"
}
Assert-That (@(& (Join-Path $hidden 'dotnet.exe') --list-runtimes | Where-Object { $_ -like "Microsoft.NETCore.App $newest *" }).Count -eq 1) "the runtime in that folder is usable ($newest)"
$result = Invoke-Script $install
Assert-That ($result.Code -eq 1618 -and $result.Output.Contains('10.0.16')) 'Install.ps1 ends with 1618 and names the minimum version'
Assert-That ((Get-DeviceState) -ceq $clean) 'nothing was changed'

Write-Output '=== 2. Without .NET with the installed version 3.1.2'
$result = Invoke-Script (Join-Path $oldPackage 'Install.ps1')
Assert-That ($result.Code -eq 0 -and (Get-Service SelfXService).Status -eq 'Running') '3.1.2 is installed and runs without .NET'
$old = Get-DeviceState
$result = Invoke-Script $install
Assert-That ($result.Code -eq 1618) 'the update ends with 1618'
Assert-That ((Get-DeviceState) -ceq $old) '3.1.2 is unchanged and the same service process runs'

Write-Output '=== 3. With .NET'
Assert-That ((Get-LockAnswer 'LICENSE.txt') -eq 'possible') 'a file of PowerShell 7 can be locked before this version runs'
Move-DotNet $hidden $dotnet
$null = & icacls.exe $frameworks /grant '*S-1-5-32-545:(M)'
$result = Invoke-Script $install
Assert-That ($result.Code -eq 1 -and $result.Output.Contains('S-1-5-32-545')) 'a runtime that users can change: exit code 1'
Assert-That ((Get-DeviceState) -ceq $old) '3.1.2 is unchanged'
$null = & icacls.exe $frameworks /remove:g '*S-1-5-32-545'
$oldExe = (Get-CimInstance Win32_Service -Filter "Name='SelfXService'").PathName
$oldHash = (Get-FileHash -LiteralPath $oldExe.Trim('"')).Hash
$result = Invoke-Script $brokenInstall
Assert-That ($result.Code -eq 1 -and $result.Output.Contains('CI: error after the exchange')) 'an error after the exchange ends with 1'
Assert-That ((Get-Service SelfXService).Status -eq 'Running') 'the way back: the service runs again'
Assert-That ((Get-FileHash -LiteralPath (Get-CimInstance Win32_Service -Filter "Name='SelfXService'").PathName.Trim('"')).Hash -eq $oldHash) 'the way back: it is the program of 3.1.2'
foreach ($name in 'DOTNET_ROOT', 'DOTNET_STARTUP_HOOKS') { [Environment]::SetEnvironmentVariable($name, (Join-Path $work 'nothing')) }
$result = Invoke-Script $install
foreach ($name in 'DOTNET_ROOT', 'DOTNET_STARTUP_HOOKS') { [Environment]::SetEnvironmentVariable($name, [NullString]::Value) }
Assert-That ($result.Code -eq 0 -and (Get-Service SelfXService).Status -eq 'Running') 'the update works, also with DOTNET_ROOT and DOTNET_STARTUP_HOOKS set'
Assert-That (-not (Test-Path -LiteralPath $former)) 'the program folder of 3.1.2 is gone'
Assert-That (Wait-ForText $serviceLog ".NET runtime $newest (" 30) "the service names the runtime $newest"
Assert-That (Wait-ForText $serviceLog 'PowerShell 7 is held open for reading (' 120) 'the service holds the files of PowerShell 7'
Assert-That ((Get-LockAnswer 'LICENSE.txt') -eq 'refused') 'nobody can lock a file of PowerShell 7 while the service runs'
$result = Invoke-Script $detection
Assert-That ($result.Code -eq 0 -and $result.Output.Length -gt 0) 'Detection.ps1 detects'
# The rights after the exchange: the work folders give users no right, the installed folders do.
$usersSid = 'S-1-5-32-545'
$readable = {
    param($Path)
    $rules = (Get-Acl -LiteralPath $Path).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])
    $mask = 0; foreach ($rule in $rules) { if ($rule.IdentityReference.Value -eq $usersSid -and $rule.AccessControlType -eq 'Allow') { $mask = $mask -bor [int]$rule.FileSystemRights } }
    return $mask
}
$entries = @(foreach ($part in 'App', 'Config') { Get-Item -LiteralPath (Join-Path $program $part); Get-ChildItem -LiteralPath (Join-Path $program $part) -Recurse -Force })
$wrong = @($entries | Where-Object { $mask = & $readable $_.FullName; ($mask -band 0x1200A9) -ne 0x1200A9 -or ($mask -band 0xD0156) -ne 0 } | ForEach-Object { $_.FullName })
Assert-That ($entries.Count -gt 50 -and $wrong.Count -eq 0) "users can read and not change App and Config ($($entries.Count) entries; wrong: $($wrong -join ', '))"
$private = @(Get-Item -LiteralPath (Join-Path $program 'System'); Get-ChildItem -LiteralPath (Join-Path $program 'System') -Recurse -Force)
$open = @($private | Where-Object { @((Get-Acl -LiteralPath $_.FullName).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) | Where-Object { $_.IdentityReference.Value -notin 'S-1-5-18', 'S-1-5-32-544' }).Count -gt 0 } | ForEach-Object { $_.FullName })
Assert-That ($private.Count -gt 50 -and $open.Count -eq 0) "only SYSTEM and administrators can open System ($($private.Count) entries; wrong: $($open -join ', '))"
$logRights = [Security.AccessControl.RawSecurityDescriptor]::new([Diagnostics.Eventing.Reader.EventLogConfiguration]::new('SelfX').SecurityDescriptor)
$logWriters = @($logRights.DiscretionaryAcl | Where-Object { ($_.AccessMask -band 0x6) -ne 0 } | ForEach-Object { $_.SecurityIdentifier.Value } | Sort-Object -Unique) -join ','
Assert-That ($logWriters -eq 'S-1-5-18,S-1-5-32-544') "only SYSTEM and administrators write to the event log SelfX ($logWriters)"

Write-Output '=== 4. A newer patch while the service runs'
$parts = $newest.Split('.')
$next = "10.0.$([int]$parts[2] + 1)"
$before = Get-ServiceProcess
$since = Get-Date
Copy-Item -LiteralPath (Join-Path $frameworks $newest) -Destination (Join-Path $frameworks $next) -Recurse
(Get-Item -LiteralPath (Join-Path $frameworks $next)).LastWriteTimeUtc = [datetime]::UtcNow.AddMinutes(-10)
$restarted = Wait-ForText $serviceLog ".NET runtime $next (" 1200
Get-Content -LiteralPath $serviceLog -Tail 15
Assert-That $restarted "the service restarted by itself and uses $next"
Start-Sleep -Seconds 5
$after = Get-ServiceProcess
Assert-That ($after -gt 0 -and $after -ne $before -and (Get-Service SelfXService).Status -eq 'Running') 'it is a new process and it runs'
$failures = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Service Control Manager'; Id = 7031, 7034; StartTime = $since } -ErrorAction SilentlyContinue | Where-Object { $_.Message -like '*SelfX*' })
Assert-That ($failures.Count -eq 0) 'the service control manager saw no failure'
Assert-That (-not (Test-Path -LiteralPath "$program.InstallLock")) 'the lock of the restart is gone'
Assert-That ((Invoke-Script $detection).Output.Length -gt 0) 'Detection.ps1 still detects'

Write-Output '=== 4b. The runtime of the service becomes changeable by users'
$running = Join-Path $frameworks $next
$since = Get-Date
$null = & icacls.exe $running /grant '*S-1-5-32-545:(M)'
try {
    Assert-That (Wait-ForText $serviceLog 'The .NET runtime of the service is not protected' 420) 'the service finds the unprotected runtime within the check interval'
    $unprotected = @(Get-WinEvent -FilterHashtable @{ LogName = 'SelfX'; Id = 4021; StartTime = $since } -ErrorAction SilentlyContinue)
    Assert-That ($unprotected.Count -eq 1) 'event 4021 is written once'
}
finally { $null = & icacls.exe $running /remove:g '*S-1-5-32-545' }
Assert-That (Wait-ForText $serviceLog 'The .NET runtime of the service is protected again.' 420) 'the service uses the runtime again when the right is gone'

Write-Output '=== 5. Without .NET with this version'
Stop-Service SelfXService
Assert-That ((Get-LockAnswer 'LICENSE.txt') -eq 'possible') 'the stopped service holds nothing'
Move-DotNet $dotnet $hidden
$started = $true
try { Start-Service SelfXService } catch { $started = $false }
Assert-That (-not $started) 'the service does not start without .NET'
$result = Invoke-Script $detection
Assert-That ($result.Code -eq 0 -and $result.Output.Length -eq 0) 'Detection.ps1 does not detect (no output, exit code 0)'
$programBefore = @(Get-ChildItem -LiteralPath $program -Recurse -File -Force | Get-FileHash | ForEach-Object { "$($_.Path)|$($_.Hash)" }) -join "`n"
Assert-That ((Invoke-Script $install @('-ConfigOnly')).Code -eq 1618) 'Install.ps1 -ConfigOnly ends with 1618'
Assert-That ((@(Get-ChildItem -LiteralPath $program -Recurse -File -Force | Get-FileHash | ForEach-Object { "$($_.Path)|$($_.Hash)" }) -join "`n") -ceq $programBefore) 'the program folder is unchanged'
$dataRights = (Get-Acl -LiteralPath $data).Sddl
# Another run holds the lock (as Install.ps1 or the restart helper would): the uninstallation changes nothing and ends with 1618.
$lock = [IO.File]::Open("$program.InstallLock", 'CreateNew', 'ReadWrite', 'None')
try {
    $result = Invoke-Script (Join-Path $package 'Uninstall.ps1') @('-RemoveLogs')
    Assert-That ($result.Code -eq 1618) 'Uninstall.ps1 ends with 1618 while the lock is held'
    Assert-That ((Get-Service SelfXService -ErrorAction SilentlyContinue) -and ((@(Get-ChildItem -LiteralPath $program -Recurse -File -Force | Get-FileHash | ForEach-Object { "$($_.Path)|$($_.Hash)" }) -join "`n") -ceq $programBefore)) 'the service and the program are unchanged'
}
finally { $lock.Dispose(); [IO.File]::Delete("$program.InstallLock") }
$result = Invoke-Script (Join-Path $package 'Uninstall.ps1') @('-RemoveLogs')
Assert-That ($result.Code -eq 0) 'Uninstall.ps1 ends with 0'
Assert-That ($null -eq (Get-Service SelfXService -ErrorAction SilentlyContinue) -and -not (Test-Path -LiteralPath $program)) 'the service and the program are gone'
Assert-That (@(Get-ChildItem -LiteralPath $env:ProgramFiles -Force | Where-Object Name -like 'SelfX*').Count -eq 0) 'no work folder is left'
Assert-That ((Test-Path -LiteralPath $serviceLog) -and (Get-Acl -LiteralPath $data).Sddl -ceq $dataRights) 'the data folder is kept with its rights'
Assert-That ($result.Output.Contains('was kept with its rights')) 'Uninstall.ps1 says so'
Assert-That (Test-Path -LiteralPath (Join-Path $hidden "shared\Microsoft.NETCore.App\$newest\coreclr.dll")) 'the .NET runtime is still there'
Move-DotNet $hidden $dotnet
Write-Output 'All steps passed.'
