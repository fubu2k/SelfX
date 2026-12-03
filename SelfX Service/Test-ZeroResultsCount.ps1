<#
.SYNOPSIS
    Checks Get-SelfXString with the arguments 0 and '' and the solution count for no, one and more hits, and that no text with a
    placeholder is shown without a format.
.DESCRIPTION
    Nothing is started, no window is shown and no device setting is read. Get-SelfXString (Sources\Localization.ps1) and
    Get-SelfXActionCountText (Sources\Self_X.ps1, taken from its syntax tree) are run with a small test language document.
      - Get-SelfXString: the argument 0, the empty string, $null, several arguments (also 0 in the second place), no argument,
        and a broken placeholder in a translation (no error, the text is returned as it is).
      - Get-SelfXActionCountText with 0, 1, 2 and 25 hits, with the delivered en.xml and de.xml: no "{0}" is left, the number
        shows from two hits, the text for no hit is short and has no placeholder.
      - Update-SelfXActionList calls Get-SelfXActionCountText (no second copy of the logic in the window).
      - Every language file has a text for Available_Actions_None and Available_Actions_One without placeholder, and keeps {0} in
        Available_Actions_Count.
      - Every call of Get-SelfXString with a key whose English text has a placeholder passes at least one argument. The calls
        are found in the syntax tree of every Sources\*.ps1 file (also calls over several lines). A call with a key in a variable
        or with a splatted argument list cannot be checked and is listed as NOTE, never skipped silently.
    Exit code 0 = all checks passed, 1 = at least one check failed.
.NOTES
    Name    : Test-ZeroResultsCount.ps1
    Package : SelfX Service (tests)
    Context : development PC, Windows PowerShell 5.1 or PowerShell 7 (changes nothing on the device)
    Version : 3.1.1

    Version  Date        Author  Change
    -------  ----------  ------  ------------------------------------------------------------
    3.1.1    2026-12-03  fubu2k  Initial version: zero, one and more hits of the solution count
    3.1.1    2026-12-03  fubu2k  Review fixes: Get-SelfXString with 0, '' and $null; the count text is run through Get-SelfXActionCountText;
                                 the calls are found in the syntax tree (several lines, key in a variable)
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
$Ast = [System.Management.Automation.Language.Parser]

# 1. Get-SelfXString with a single argument that is falsy
. (Join-Path $SourcesPath 'Localization.ps1')
$Script:SelfX_LanguageFallback = $null
$Script:SelfX_Language = [xml]'<SelfX_Language><UI><T_One>Value: {0}.</T_One><T_Two>First {0} second {1}.</T_Two><T_Plain>No placeholder.</T_Plain><T_Broken>Broken {0</T_Broken><T_Out>Out of range {1}.</T_Out></UI></SelfX_Language>'
Assert-Check ((Get-SelfXString 'T_One' 0) -ceq 'Value: 0.') 'Get-SelfXString: the argument 0 is formatted (B18)'
Assert-Check ((Get-SelfXString 'T_One' '') -ceq 'Value: .') "Get-SelfXString: the argument '' is formatted"
Assert-Check ((Get-SelfXString 'T_One' $null) -ceq 'Value: .') 'Get-SelfXString: a single $null is an argument'
Assert-Check ((Get-SelfXString 'T_One' ([double]0)) -ceq 'Value: 0.') 'Get-SelfXString: the argument [double]0 is formatted'
Assert-Check ((Get-SelfXString 'T_One' 7) -ceq 'Value: 7.') 'Get-SelfXString: the argument 7 is formatted'
Assert-Check ((Get-SelfXString 'T_Two' 3 0) -ceq 'First 3 second 0.') 'Get-SelfXString: several arguments, 0 in the second place'
Assert-Check ((Get-SelfXString 'T_Two' 0 0) -ceq 'First 0 second 0.') 'Get-SelfXString: several arguments, 0 in both places'
Assert-Check ((Get-SelfXString 'T_One') -ceq 'Value: {0}.') 'Get-SelfXString: no argument leaves the text as it is'
Assert-Check ((Get-SelfXString 'T_Plain' 0) -ceq 'No placeholder.') 'Get-SelfXString: an argument without a placeholder in the text'
Assert-Check ((Get-SelfXString 'T_Broken' 0) -ceq 'Broken {0') 'Get-SelfXString: a broken placeholder does not stop it, the text is returned as it is'
Assert-Check ((Get-SelfXString 'T_Out' 0) -ceq 'Out of range {1}.') 'Get-SelfXString: a placeholder without an argument does not stop it'
Assert-Check ((Get-SelfXString 'T_Missing' 0) -ceq 'T_Missing') 'Get-SelfXString: an unknown key returns the key'

# 2. The count text, run with the delivered language files
$WindowFile = Join-Path $SourcesPath 'Self_X.ps1'
$WindowAst = $Ast::ParseFile($WindowFile, [ref]$null, [ref]$null)
function Get-FunctionAst([string]$Name)
{
	return $WindowAst.Find({ param($Node) $Node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $Node.Name -eq $Name }, $true)
}
$CountFunction = Get-FunctionAst 'Get-SelfXActionCountText'
Assert-Check ($null -ne $CountFunction) 'window: Get-SelfXActionCountText exists'
if($null -ne $CountFunction)
{
	. ([scriptblock]::Create($CountFunction.Extent.Text))
	foreach($Culture in @('en', 'de'))
	{
		$Script:SelfX_Language = [xml](Get-Content -LiteralPath (Join-Path $LanguagePath "$Culture.xml") -Raw -Encoding UTF8)
		$NoneText = Get-SelfXActionCountText -Count 0
		$OneText = Get-SelfXActionCountText -Count 1
		$TwoText = Get-SelfXActionCountText -Count 2
		$ManyText = Get-SelfXActionCountText -Count 25
		Assert-Check ($NoneText -and -not $NoneText.Contains('{') -and $NoneText.Length -le 60) "count $Culture`: no hit gives a short text without a placeholder ($NoneText)"
		Assert-Check ($OneText -and -not $OneText.Contains('{') -and $OneText -match '1') "count $Culture`: one hit gives the text for one ($OneText)"
		Assert-Check ($TwoText -match '\b2\b' -and -not $TwoText.Contains('{')) "count $Culture`: two hits show the number ($TwoText)"
		Assert-Check ($ManyText -match '\b25\b' -and -not $ManyText.Contains('{')) "count $Culture`: 25 hits show the number ($ManyText)"
		Assert-Check (($NoneText -cne $OneText) -and ($OneText -cne $TwoText)) "count $Culture`: no hit, one hit and more hits read differently"
	}
}
$ListFunction = Get-FunctionAst 'Update-SelfXActionList'
Assert-Check ($null -ne $ListFunction) 'window: Update-SelfXActionList exists'
if($null -ne $ListFunction)
{
	$Calls = @($ListFunction.FindAll({ param($Node) $Node -is [System.Management.Automation.Language.CommandAst] -and $Node.GetCommandName() -ceq 'Get-SelfXActionCountText' }, $true))
	Assert-Check ($Calls.Count -eq 1) 'window: Update-SelfXActionList calls Get-SelfXActionCountText once'
	$Direct = @($ListFunction.FindAll({ param($Node) $Node -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $Node.Value -like 'Available_Actions_*' }, $true))
	Assert-Check ($Direct.Count -eq 0) 'window: Update-SelfXActionList has no copy of the count logic'
}

# 3. Language files
$Languages = @(Get-ChildItem -LiteralPath $LanguagePath -Filter '*.xml')
Assert-Check ($Languages.Count -eq 24) "languages: 24 language files found (found $($Languages.Count))"
foreach($File in $Languages)
{
	[xml]$Doc = Get-Content -LiteralPath $File.FullName -Raw -Encoding UTF8
	$NoneNode = $Doc.SelectSingleNode('/SelfX_Language/UI/Available_Actions_None')
	$OneNode = $Doc.SelectSingleNode('/SelfX_Language/UI/Available_Actions_One')
	$CountNode = $Doc.SelectSingleNode('/SelfX_Language/UI/Available_Actions_Count')
	$Name = $File.BaseName
	Assert-Check ($null -ne $NoneNode -and $NoneNode.InnerText.Trim().Length -gt 0 -and -not $NoneNode.InnerText.Contains('{')) "language $Name`: Available_Actions_None has a text without placeholder"
	Assert-Check ($null -ne $OneNode -and $OneNode.InnerText.Trim().Length -gt 0 -and -not $OneNode.InnerText.Contains('{')) "language $Name`: Available_Actions_One has a text without placeholder"
	Assert-Check ($null -ne $CountNode -and $CountNode.InnerText.Contains('{0}')) "language $Name`: Available_Actions_Count keeps {0}"
}

# 4. Every call with a key whose text has a placeholder passes an argument
$English = [xml](Get-Content -LiteralPath (Join-Path $LanguagePath 'en.xml') -Raw -Encoding UTF8)
# Mail_Cut_Text is passed without arguments on purpose: TicketSend.ps1 and SupportReport.ps1 replace {0} with the file name themselves.
$PlaceholderExempt = @('Mail_Cut_Text')
$PlaceholderKeys = @{}
foreach($Node in $English.SelectNodes('/SelfX_Language/UI/*'))
{
	if($Node.InnerText -match '\{\d' -and $PlaceholderExempt -notcontains $Node.LocalName) { $PlaceholderKeys[$Node.LocalName] = $true }
}
Assert-Check ($PlaceholderKeys.Count -gt 0) "placeholders: $($PlaceholderKeys.Count) UI texts with a placeholder in en.xml"
$Problems = New-Object System.Collections.Generic.List[string]
$Notes = New-Object System.Collections.Generic.List[string]
$Checked = 0
foreach($Source in @(Get-ChildItem -LiteralPath $SourcesPath -Filter '*.ps1'))
{
	$FileAst = $Ast::ParseFile($Source.FullName, [ref]$null, [ref]$null)
	$FoundCalls = @($FileAst.FindAll({ param($Node) $Node -is [System.Management.Automation.Language.CommandAst] -and $Node.GetCommandName() -ceq 'Get-SelfXString' }, $true))
	foreach($Call in $FoundCalls)
	{
		$Elements = @($Call.CommandElements)
		$Where = "$($Source.Name):$($Call.Extent.StartLineNumber)"
		if($Elements.Count -lt 2) { continue }
		$Splat = @($Elements | Where-Object { $_ -is [System.Management.Automation.Language.VariableExpressionAst] -and $_.Splatted })
		$KeyElement = $Elements[1]
		if($KeyElement -is [System.Management.Automation.Language.StringConstantExpressionAst])
		{
			if(-not $PlaceholderKeys.ContainsKey($KeyElement.Value)) { continue }
			$Checked++
			$Arguments = @($Elements | Select-Object -Skip 2 | Where-Object { $_ -isnot [System.Management.Automation.Language.CommandParameterAst] })
			if($Arguments.Count -eq 0 -and $Splat.Count -eq 0) { $Problems.Add("$Where $($KeyElement.Value)") }
			elseif($Splat.Count -gt 0) { $Notes.Add("$Where $($KeyElement.Value) (splatted arguments, not checked)") }
		}
		else { $Notes.Add("$Where key in an expression: $($KeyElement.Extent.Text) (not checked)") }
	}
}
foreach($Note in $Notes) { Write-Output "NOTE $Note" }
Assert-Check ($Checked -gt 0) "placeholders: $Checked calls with a placeholder text were checked"
Assert-Check ($Problems.Count -eq 0) ('placeholders: every call passes an argument' + $(if($Problems.Count -gt 0) { ' - ' + ($Problems -join '; ') } else { '' }))

if($Script:Failures -gt 0) { Write-Output "$Script:Failures check(s) failed."; exit 1 }
Write-Output 'All checks passed.'
exit 0
