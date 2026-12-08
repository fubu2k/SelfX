<#
.SYNOPSIS
    Checks Network_Test_Config.xml and optionally runs the network measurements of SelfX once on this computer.

.DESCRIPTION
    For administrators, before the package is distributed. Reads Network_Test_Config.xml (default: the one in
    SelfX Service\Sources), prints the settings, the targets and the entries that are not valid. With -Run the
    measurements are made (default gateway, name lookup, TCP connection time) and the result lines are printed
    as they appear in the System information of SelfX, with the four traffic-light rows (Local, Internet, Microsoft,
    Company) and the one-sentence verdict. Without -Run nothing is measured.
    With Drives="True" the file servers of the remembered network drives (HKCU\Network) are checked too; the path of a drive that is not
    remembered needs SelfXNative.dll, which only the window and the status icon load.
    Runs in the context of the current user, only reads, changes nothing.

.PARAMETER ConfigPath
    Network_Test_Config.xml to check.

.PARAMETER Run
    Make the measurements. Switched-off measurements (Enabled="False") are measured too, to test targets
    before they are enabled.

.EXAMPLE
    .\Test-SelfXNetworkMeasure.ps1 -Run

.NOTES
    Name    : Test-SelfXNetworkMeasure.ps1
    Package : tools
    Context : Build machine or test device (any user)
    Version : 3.1.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Prints Microsoft, HostNames, group and kind of the targets; -Run also prints the rows and the verdict
    3.1.1    2026-12-07  fubu2k               F5: prints Drives; -Run also checks the file servers of the network drives when Drives is on
#>
[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\SelfX Service\Sources\Network_Test_Config.xml'),
    [switch]$Run
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\SelfX Service\Sources\SystemInfo.ps1')
$config = Read-SelfXNetworkTestConfig -Path $ConfigPath
Write-Output "File: $ConfigPath"
foreach ($message in $config.Errors) { Write-Warning $message }
Write-Output ("Enabled: {0}, gateway: {1}, Microsoft targets: {2}, host names in the report: {3}, network drives: {4}, samples: {5}, timeout: {6} ms, targets: {7}" -f $config.Enabled, $config.Gateway, $config.Microsoft, $config.HostNames, $config.Drives, $config.Samples, $config.TimeoutMs, @($config.Targets).Count)
foreach ($target in @($config.Targets)) {
    $port = $(if ($target.Port) { ":$($target.Port)" } else { '' })
    $group = $(if ($target.Group) { " [$($target.Group)$(if ($target.Kind) { ', ' + $target.Kind })]" } else { '' })
    Write-Output ("  {0}: {1}{2}{3}" -f $target.Label, $target.Host, $port, $group)
}
if (-not $Run) { return }
$config.Enabled = $true
$gateways = @(Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = True' | ForEach-Object { $_.DefaultIPGateway } | Where-Object { $_ })
# The Internet test of the system information counts as one Internet target (same default host and port as Get-SelfXSystemInfo).
$drives = @(if ($config.Drives) { Get-SelfXNetworkDrives -Paths })
$internetReachable = [bool](Test-SelfXTcpConnection -HostName 'www.msftconnecttest.com' -Port 80)
foreach ($item in @(Get-SelfXNetworkMeasureItems -Category 'Network' -Config $config -Gateways $gateways -InternetTestReachable $internetReachable -Drives $drives)) {
    $mark = $(if ($item.Status) { " [$($item.Status)]" } else { '' })
    Write-Output ("{0,-34}: {1}{2}" -f $item.Property, $item.Value, $mark)
}
