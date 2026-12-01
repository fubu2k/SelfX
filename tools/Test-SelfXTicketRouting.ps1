<#
.SYNOPSIS
    Shows which assignment and recipient the ticket e-mail of SelfX would use for a given group tag, OU and category.

.DESCRIPTION
    For administrators, before the package is distributed. Reads Ticket_Config.xml (default: the one in
    SelfX Service\Sources) and prints the entries that are not valid, the assignments that are listed twice (same source,
    same value, same category), the number of support contacts (units) and rules, and the result for the given values: the
    rule that matched, whether it matched with or without a category, and the field "Assignment" of the ticket. Nothing is sent, nothing is changed, no registry value is read: the
    values are the parameters. -OU is the OU part of the distinguished name, without the computer name.

.EXAMPLE
    .\Test-SelfXTicketRouting.ps1 -GroupTag 'DE-IT1-BER' -Category 'Kiosk'

.EXAMPLE
    .\Test-SelfXTicketRouting.ps1 -OU 'OU=Hamburg,OU=Sites,DC=contoso,DC=com'

.NOTES
    Name    : Test-SelfXTicketRouting.ps1
    Package : tools
    Context : Build machine (any user)
    Version : 3.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-12-01  fubu2k               Shows whether the rule matched with or without a category, Phone and Hours; lists
                                              assignments that are listed twice (same source, value and category) as a warning;
                                              shows the field "Assignment" of the ticket
#>
[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\SelfX Service\Sources\Ticket_Config.xml'),
    [string]$GroupTag,
    [string]$Category,
    [string]$OU
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\SelfX Service\Sources\TicketMail.ps1')
$config = Read-SelfXTicketConfig -Path $ConfigPath
Write-Output "File: $ConfigPath"
Write-Output ("Units: {0}, rules: {1}" -f @($config.Units.Keys).Count, @($config.Rules).Count)
foreach ($message in $config.Errors) { Write-Warning $message }

# The same assignment twice: only the first of them can ever match. Values are compared as the routing does (case is ignored,
# an OU by its components, a Regex by its text).
$seen = @{}
$duplicates = 0
foreach ($rule in @($config.Rules)) {
    if ($rule.Regex) {
        $value = 'Regex:' + $rule.Regex.ToString()
    } elseif ($rule.Source -eq 'OU') {
        $value = 'Match:' + ((@($rule.MatchParts) | ForEach-Object { "$($_.Type)=$($_.Value)" }) -join ',')
    } else {
        $value = 'Match:' + $rule.Match.Trim()
    }
    $key = ('{0}|{1}|{2}' -f $rule.Source, $value, $rule.Category).ToUpperInvariant()
    if ($seen.ContainsKey($key)) {
        Write-Warning ("Rule {0} is the same assignment as rule {1} (source, value and category): it never matches." -f $rule.Index, $seen[$key])
        $duplicates++
    } else {
        $seen[$key] = $rule.Index
    }
}

$result = Resolve-SelfXTicketUnit -Config $config -GroupTag $GroupTag -Category $Category -OU $OU
if ($result) {
    $kind = if ($result.WithCategory) { 'with category' } else { 'without category' }
    Write-Output "Unit:  $($result.Unit)"
    Write-Output "To:    $($result.Mail)"
    Write-Output "Cc:    $($result.Cc)"
    Write-Output "Phone: $($result.Phone)"
    Write-Output "Hours: $($result.Hours)"
    Write-Output "By:    $($result.Source), $kind"
    Write-Output "Ticket: Assignment: $(ConvertTo-SelfXTicketAssignmentText -Unit $result.Unit -Source $result.Source)"
} else {
    Write-Output 'No rule matches: the e-mail goes to Ticket_Mail (or Support_Mail) of Tool_Config.xml.'
}
if ($config.Errors.Count -or $duplicates) { exit 1 }
