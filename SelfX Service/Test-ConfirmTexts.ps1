<#
.SYNOPSIS
    Tests the texts of the confirmation button ("Yes, ...") and the title "What does this solution do?" in all language files.

.DESCRIPTION
    Every text group of Catalog/Plain in en.xml is the text of one action (a script, a link or a repair button), so every group
    needs a text for the confirmation button (element Yes), unless it is listed in $groupsWithoutAction (a group that has no action of its
    own). The test checks, for all language files of Sources\Languages:

      - every group of en.xml has the element Yes with a text, and the UI text Plain_Explain_Button exists (the same new ids in every file);
      - no empty value, no < or > in a text, no line break, the placeholders {n} equal to en.xml;
      - Yes starts with the word of the "Yes" answer of en.xml and de.xml (checked for en and de) and has at most 40 characters in en and de
        (at most 60 in the other languages, so that a button never grows without a limit);
      - the explanation of a group (What, Why, Keeps, Loses) exists in every group of en.xml and de.xml (Loses may be empty with Nothing="true");
      - a text that is missing in a language falls back to English (Get-SelfXPlainText, Get-SelfXString), without an error;
      - a group Id outside the allowed characters is refused by Get-SelfXPlainText (display only, the Id comes from the catalogue).

    Nothing is executed and nothing is changed: the files are only read.
    Run: pwsh -NoProfile -File .\Test-ConfirmTexts.ps1   or   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-ConfirmTexts.ps1

.PARAMETER SourcesFolder
    Folder with Languages. Default: Sources next to this script.

.NOTES
    Name    : Test-ConfirmTexts.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator before building the package; not installed)
    Version : 3.1.0
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-30  fubu2k               Initial version: Yes of every text group and UI text Plain_Explain_Button in all language files
#>
param(
	[string]$SourcesFolder = (Join-Path $PSScriptRoot 'Sources')
)

$ErrorActionPreference = 'Stop'
trap { [Console]::Out.WriteLine("ERROR: $($_.Exception.GetType().FullName): $($_.Exception.Message)`n$($_.ScriptStackTrace)"); break }
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-True($Condition, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if (-not $Condition) { $script:errors.Add($Message) }
}
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if ("$Actual" -cne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}
function Get-Placeholders([string]$Text) {
	return (([regex]::Matches("$Text", '\{\d+(:[^}]*)?\}') | ForEach-Object { $_.Value } | Sort-Object) -join ' ')
}

. (Join-Path $SourcesFolder 'Localization.ps1')

# Groups of en.xml that have no action of their own (no button to confirm). None today: a group that exists only as a placeholder
# would be named here with the reason, and then needs no Yes text.
$groupsWithoutAction = @()
$maxLengthEnDe = 40
$maxLengthOther = 60
$startWord = @{ en = 'Yes, '; de = 'Ja, ' }
$languageFolder = Join-Path $SourcesFolder 'Languages'

$files = @(Get-ChildItem -LiteralPath $languageFolder -Filter '*.xml' | Sort-Object Name)
Assert-Equal $files.Count 24 'there are 24 language files'

$documents = @{}
foreach ($file in $files) {
	$document = Read-SelfXLanguageFile -Path $file.FullName
	Assert-True ($null -ne $document) "$($file.Name) loads"
	if ($null -ne $document) { $documents[$file.BaseName] = $document }
}
Assert-True ($documents.ContainsKey('en') -and $documents.ContainsKey('de')) 'en.xml and de.xml are loaded'
if (-not ($documents.ContainsKey('en') -and $documents.ContainsKey('de'))) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	exit 1
}

$reference = $documents['en']
$referenceGroups = @($reference.SelectNodes('/SelfX_Language/Catalog/Plain/Group'))
Assert-True ($referenceGroups.Count -gt 0) 'en.xml has text groups'
$expectedYes = @($referenceGroups | ForEach-Object { $_.GetAttribute('Id') } | Where-Object { $groupsWithoutAction -cnotcontains $_ })
$referenceExplain = "$($reference.SelectSingleNode('/SelfX_Language/UI/Plain_Explain_Button').InnerText)"
Assert-True (-not [string]::IsNullOrWhiteSpace($referenceExplain)) 'en.xml has the title Plain_Explain_Button'
foreach ($id in $groupsWithoutAction) {
	Assert-True ($null -eq $reference.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='$id']/Yes")) "group $id has no action and no Yes text"
}

foreach ($culture in ($documents.Keys | Sort-Object)) {
	$document = $documents[$culture]
	$title = $document.SelectSingleNode('/SelfX_Language/UI/Plain_Explain_Button')
	Assert-True (($null -ne $title) -and -not [string]::IsNullOrWhiteSpace($title.InnerText)) "$culture.xml has the title Plain_Explain_Button"
	if (($null -ne $title) -and -not [string]::IsNullOrWhiteSpace($title.InnerText)) {
		Assert-True ($title.InnerText -notmatch '[<>]') "$culture.xml Plain_Explain_Button has no < or >"
		Assert-Equal (Get-Placeholders $title.InnerText) (Get-Placeholders $referenceExplain) "$culture.xml Plain_Explain_Button has the placeholders of en.xml"
	}
	foreach ($id in $expectedYes) {
		$node = $document.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='$id']/Yes")
		$text = ''
		if ($null -ne $node) { $text = "$($node.InnerText)" }
		Assert-True ($text.Trim().Length -gt 0) "$culture.xml group ${id}: Yes has a text"
		if ($text.Trim().Length -eq 0) { continue }
		Assert-True ($text -notmatch '[<>]') "$culture.xml group ${id}: Yes has no < or >"
		Assert-True ($text -notmatch '[\r\n]') "$culture.xml group ${id}: Yes is one line"
		Assert-True ($text -ceq $text.Trim()) "$culture.xml group ${id}: Yes has no space at the start or the end"
		Assert-Equal (Get-Placeholders $text) (Get-Placeholders "$($reference.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='$id']/Yes").InnerText)") "$culture.xml group ${id}: Yes has the placeholders of en.xml"
		if (($culture -eq 'en') -or ($culture -eq 'de')) {
			Assert-True ($text.Length -le $maxLengthEnDe) "$culture.xml group ${id}: Yes has at most $maxLengthEnDe characters (found $($text.Length))"
			Assert-True ($text.StartsWith($startWord[$culture], [System.StringComparison]::Ordinal)) "$culture.xml group ${id}: Yes starts with '$($startWord[$culture])'"
		}
		else {
			Assert-True ($text.Length -le $maxLengthOther) "$culture.xml group ${id}: Yes has at most $maxLengthOther characters (found $($text.Length))"
		}
	}
	foreach ($node in @($document.SelectNodes('/SelfX_Language/Catalog/Plain/Group/Yes'))) {
		$id = $node.ParentNode.GetAttribute('Id')
		Assert-True ($expectedYes -ccontains $id) "$culture.xml group ${id}: the Yes text belongs to a group of en.xml with an action"
	}
}

# The explanation of a group ("What does this solution do?"): what happens, why, what stays, what can be lost - in en.xml and de.xml
foreach ($culture in 'en', 'de') {
	foreach ($id in $expectedYes) {
		$group = $documents[$culture].SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='$id']")
		if ($null -eq $group) { Assert-True $false "$culture.xml has the group $id"; continue }
		foreach ($field in 'What', 'Why', 'Keeps') {
			Assert-True (-not [string]::IsNullOrWhiteSpace("$($group.SelectSingleNode($field).InnerText)")) "$culture.xml group ${id}: $field has a text"
		}
		$loses = $group.SelectSingleNode('Loses')
		$nothing = ($null -ne $loses) -and ($loses.GetAttribute('Nothing') -ceq 'true')
		Assert-True (($null -ne $loses) -and ($nothing -or -not [string]::IsNullOrWhiteSpace($loses.InnerText))) "$culture.xml group ${id}: Loses has a text or Nothing=true"
	}
}

# Fallback to English: a language without the Yes text (or without the title) shows the English text; no error, no empty text
$english = $documents['en']
$german = $documents['de']
$gap = [xml]$german.OuterXml
$yesNode = $gap.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='$($expectedYes[0])']/Yes")
[void]$yesNode.ParentNode.RemoveChild($yesNode)
$emptyId = $expectedYes[1]
$gap.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='$emptyId']/Yes").InnerText = '  '
$gapTitle = $gap.SelectSingleNode('/SelfX_Language/UI/Plain_Explain_Button')
[void]$gapTitle.ParentNode.RemoveChild($gapTitle)

$Script:SelfX_LanguageFallback = $english
$Script:SelfX_Language = $gap
$englishYes0 = "$($english.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='$($expectedYes[0])']/Yes").InnerText)"
$englishYes1 = "$($english.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='$emptyId']/Yes").InnerText)"
$germanYes2 = "$($german.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='$($expectedYes[2])']/Yes").InnerText)"
Assert-Equal (Get-SelfXPlainText -Group $expectedYes[0] -Field Yes) $englishYes0 'a missing Yes falls back to the English text'
Assert-Equal (Get-SelfXPlainText -Group $expectedYes[1] -Field Yes) $englishYes1 'an empty Yes falls back to the English text'
Assert-Equal (Get-SelfXPlainText -Group $expectedYes[2] -Field Yes) $germanYes2 'a present Yes of the selected language is used'
Assert-Equal (Get-SelfXString -Id 'Plain_Explain_Button') $referenceExplain 'a missing Plain_Explain_Button falls back to the English text'

# Without any text: no error, the caller gets $null (no empty button)
$Script:SelfX_Language = $null
$Script:SelfX_LanguageFallback = $null
Assert-True ($null -eq (Get-SelfXPlainText -Group $expectedYes[0] -Field Yes)) 'no language loaded: Get-SelfXPlainText returns $null without an error'
$Script:SelfX_LanguageFallback = $english
$Script:SelfX_Language = $german

# Negative: group Ids and fields outside the allowed set are refused before they reach the XPath
foreach ($badGroup in "Teams'] | //*[@x='", '..\evil', 'a b', ('x' * 61)) {
	$refused = $false
	try { [void](Get-SelfXPlainText -Group $badGroup -Field Yes) } catch { $refused = $_.Exception -is [System.Management.Automation.ParameterBindingException] }
	Assert-True $refused "Get-SelfXPlainText refuses the group Id '$badGroup'"
}
$refused = $false
try { [void](Get-SelfXPlainText -Group $expectedYes[0] -Field 'Yes/../Why') } catch { $refused = $_.Exception -is [System.Management.Automation.ParameterBindingException] }
Assert-True $refused 'Get-SelfXPlainText refuses a field outside the list'

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
