<#
.SYNOPSIS
    Checks the solution count of the window for zero, one and more hits, and that no text with a placeholder is shown without a format.
.DESCRIPTION
    Static checks on Sources\Self_X.ps1 and the language files. Nothing is started, no window is shown and no device setting is read.
      - Update-SelfXActionList uses Available_Actions_None for zero hits, Available_Actions_One for one hit and
        Available_Actions_Count with the number for every other count.
      - Every language file has a non-empty text for all three keys. The zero text and the one text have no placeholder, the
        count text keeps {0}.
      - Every call of Get-SelfXString for a text with a placeholder passes at least one argument (the call is scanned in
        every Sources\*.ps1 file).
    Exit code 0 = all checks passed, 1 = at least one check failed.
.NOTES
    Name    : Test-ZeroResultsCount.ps1
    Package : SelfX Service (tests)
    Context : development PC, Windows PowerShell 5.1 or PowerShell 7
    Version : 3.1.1

    Version  Date        Author  Change
    -------  ----------  ------  ------------------------------------------------------------
    3.1.1    2026-12-03  fubu2k Initial version: zero, one and more hits of the solution count
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$Script:Failures = 0

function Assert-Check
{
	param([bool]$Condition, [string]$Message)
	if($Condition) { Write-Output "PASS $Message" }
	else { $Script:Failures++; Write-Output "FAIL $Message" }
}

$SourcesPath = Join-Path $PSScriptRoot 'Sources'
$LanguagePath = Join-Path $SourcesPath 'Languages'
$WindowFile = Join-Path $SourcesPath 'Self_X.ps1'

# 1. Window: three branches for the count
$WindowText = Get-Content -LiteralPath $WindowFile -Raw -Encoding UTF8
$FunctionMatch = [regex]::Match($WindowText, 'Function Update-SelfXActionList[\s\S]*?\r?\n\t\}')
Assert-Check $FunctionMatch.Success 'window: Update-SelfXActionList is found'
$FunctionText = $FunctionMatch.Value
Assert-Check ($FunctionText.Contains("Get-SelfXString 'Available_Actions_None'")) 'window: zero hits use Available_Actions_None'
Assert-Check ($FunctionText.Contains("Get-SelfXString 'Available_Actions_One'")) 'window: one hit uses Available_Actions_One'
Assert-Check ($FunctionText -match [regex]::Escape("Get-SelfXString 'Available_Actions_Count' `$ShownCount")) 'window: other counts pass the number as argument'
Assert-Check ($FunctionText -match '\$ShownCount -eq 0') 'window: the zero branch compares the count with 0'

# 2. Language files: all three texts, placeholder rules
$Languages = @(Get-ChildItem -LiteralPath $LanguagePath -Filter '*.xml')
Assert-Check ($Languages.Count -eq 24) "languages: 24 language files found (found $($Languages.Count))"
foreach($File in $Languages)
{
	[xml]$Doc = Get-Content -LiteralPath $File.FullName -Raw -Encoding UTF8
	$None = $Doc.SelectSingleNode('/SelfX_Language/UI/Available_Actions_None')
	$One = $Doc.SelectSingleNode('/SelfX_Language/UI/Available_Actions_One')
	$Count = $Doc.SelectSingleNode('/SelfX_Language/UI/Available_Actions_Count')
	$Name = $File.BaseName
	Assert-Check ($null -ne $None -and $None.InnerText.Trim().Length -gt 0) "language $Name`: Available_Actions_None has a text"
	Assert-Check ($null -ne $One -and $One.InnerText.Trim().Length -gt 0) "language $Name`: Available_Actions_One has a text"
	Assert-Check ($null -ne $Count -and $Count.InnerText.Contains('{0}')) "language $Name`: Available_Actions_Count keeps {0}"
	if($null -ne $None) { Assert-Check (-not $None.InnerText.Contains('{')) "language $Name`: the zero text has no placeholder" }
	if($null -ne $One) { Assert-Check (-not $One.InnerText.Contains('{')) "language $Name`: the one text has no placeholder" }
}

# 3. Every text with a placeholder is passed to Get-SelfXString with an argument
$English = [xml](Get-Content -LiteralPath (Join-Path $LanguagePath 'en.xml') -Raw -Encoding UTF8)
# Mail_Cut_Text is passed without arguments on purpose: TicketSend.ps1 and SupportReport.ps1 replace {0} with the file name themselves.
$PlaceholderExempt = @('Mail_Cut_Text')
$PlaceholderKeys = @($English.SelectNodes('/SelfX_Language/UI/*') | Where-Object { $_.InnerText -match '\{\d' -and $PlaceholderExempt -notcontains $_.LocalName } | ForEach-Object { $_.LocalName })
Assert-Check ($PlaceholderKeys.Count -gt 0) "placeholders: $($PlaceholderKeys.Count) UI texts with a placeholder in en.xml"
$Problems = @()
foreach($Source in @(Get-ChildItem -LiteralPath $SourcesPath -Filter '*.ps1'))
{
	$Lines = @(Get-Content -LiteralPath $Source.FullName -Encoding UTF8)
	for($Index = 0; $Index -lt $Lines.Count; $Index++)
	{
		foreach($Key in $PlaceholderKeys)
		{
			$Match = [regex]::Match($Lines[$Index], "Get-SelfXString\s+'" + [regex]::Escape($Key) + "'")
			if(-not $Match.Success) { continue }
			$After = $Lines[$Index].Substring($Match.Index + $Match.Length)
			# A following argument starts with a space and then a character that is not a closing bracket, a separator or a pipe.
			if($After -notmatch '^\s+[^\s\)\};|]') { $Problems += "$($Source.Name):$($Index + 1) $Key" }
		}
	}
}
Assert-Check ($Problems.Count -eq 0) ("placeholders: every call passes an argument" + $(if($Problems.Count -gt 0) { ' - ' + ($Problems -join '; ') } else { '' }))

if($Script:Failures -gt 0) { Write-Output "$Script:Failures check(s) failed."; exit 1 }
Write-Output 'All checks passed.'
exit 0
