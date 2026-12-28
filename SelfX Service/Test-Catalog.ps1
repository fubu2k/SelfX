<#
.SYNOPSIS
    Static consistency checks of the action catalogue, Health_Config.xml and the scripts that run as SYSTEM.

.DESCRIPTION
    The SelfX service runs a script as SYSTEM when its plain file name is listed with Context=System in
    Sources\Issues_List.xml (or as a remediation in Sources\Health_Config.xml). Every signed-in user can send
    that request through the named pipe. This test keeps that whitelist safe for every release:

      - every action has a unique Id, a Context of exactly User, System, Link or Settings; User and System actions have a plain
        script file name (letters, digits, _ - . only, no path, no "..", ends with .ps1) that exists in Scripts_to_run;
        Link actions have no script and name a Tool_Config.xml key Link_<Name> with a valid https address (Link_OutOfOffice: also empty / Off, it is delivered empty);
        Settings actions have exactly one element Settings with a page of the fixed list of the catalogue (Get-SelfXCatalogSettingsUri)
        and none of Script, Link, TimeoutSeconds, OtherSessions, Disruptive, Post_Action and Environment; no other action has Settings;
        the list of the catalogue and the list of the device status stay apart (negative examples, injection);
      - no script is listed with both contexts (the service accepts a script when ANY entry says System);
      - every remediation of Health_Config.xml points to an existing plain file name, is not listed as a
        user action, and has a TimeoutSeconds between 1 and 7200 when it is set;
      - every script that can run as SYSTEM declares "Context : System" in its header, has no mandatory
        parameter in its script-level param block (the service starts it without parameters) and parses;
      - user scripts do not declare "Context : System" in their header;
      - every action (element TerminalServer) and every remediation (attribute TerminalServer) is classified Show or Hide,
        the same on every entry of a script (Environment_Mode TerminalServer); negative examples prove the rule.
      - the optional element Disruptive of an action is exactly True, only on an action with a script, and the same on every entry
        of a script (hint before disruptive actions); negative examples prove the rule.
      - the optional element Environment is exactly TerminalServer, only on a user action with a script, the same on every entry of a script;
        Post_Action MailSessionReport only with it; Client never offers such an entry; the session report entries are User, Show and
        Environment TerminalServer, the system actions Send device logs stay System and Hide; negative examples prove the rule.
      - the optional element Part_Of names an entry of Quick_Solution with the same script and the same rules; a note names a script with more than one row.

    Nothing is executed and nothing is changed: the files are only read and parsed.
    Run in Windows PowerShell 5.1: powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-Catalog.ps1

.PARAMETER SourcesFolder
    Folder with Issues_List.xml, Health_Config.xml and Scripts_to_run. Default: Sources next to this script.

.NOTES
    Name    : Test-Catalog.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator before building the package; not installed)
    Version : 3.1.10
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Remediation UserScript: plain file name, exists, declares 'Context : User', is not a SYSTEM
                                              script of the catalogue or of another remediation and has no mandatory parameter.
    3.1.0    2026-11-27  fubu2k               Required classification TerminalServer (Show or Hide) on every action and remediation, the same
                                              for every entry of a script, with negative examples
    3.1.0    2026-11-28  fubu2k               Optional element Disruptive: exactly True, only with a script, the same for every entry of a script (negative examples)
    3.1.0    2026-12-04  fubu2k               R8b: optional element Environment (TerminalServer), Post_Action MailSessionReport, session report entries and script (negative examples)
    3.1.3    2026-12-05  fubu2k               The two entries of each send-logs action have the same name in the catalogue and in every language file (the list shows the action once)
    3.1.4    2026-12-05  fubu2k               Comment only: the name of the system action in the R8b comment is the current one
    3.1.5    2026-12-09  fubu2k               Settings pages: Context Settings (field Settings, page of the fixed list of the catalogue; forbidden fields; negative examples
                                              and injection), the six delivered Settings actions, both lists of pages apart, Hide on a terminal server
    3.1.6    2026-12-10  fubu2k               F12: the keyboard action (SelfX_Keyboard_ResetLayout.ps1) runs as the user and is offered on a terminal server (Show)
    3.1.7    2026-12-10  fubu2k               F11: the setting of a link action is an element of Tool_Config.xml with a valid https address or empty / Off
                                              (only Link_OutOfOffice, the action is then not shown); the out-of-office action is a link
                                              action of the category Outlook and is offered on a terminal server (Show)
    3.1.8    2026-12-28  fubu2k               Optional element Part_Of: an entry of Quick_Solution with the same script and the same rules (negative examples);
                                              a note for a script with more than one row; every Id of version 3.1.6 that belongs to another entry is still there
    3.1.0    2026-11-28  fubu2k               Classification of Office licence reset, OneDrive reset and group policy update (Show) and of No sound (Hide) checked by name;
                                              what a terminal server offers is decided by Test-SelfXShownInEnvironment (the rule of the window)
    3.1.0    2026-11-28  fubu2k               OtherSessions the same on every remediation and System action of a script (the service applies the
                                              strictest entry)
    3.1.0    2026-11-29  fubu2k               Remediation Settings (opens a page of the Settings app): page of the fixed list, never with Script,
                                              UserScript, TimeoutSeconds or OtherSessions; the row Updates uses it and no script installs updates
    3.1.0    2026-11-29  fubu2k               Repair SearchIndex: one remediation SelfX_Search_ResetIndex.ps1 (SYSTEM, no parameter, Hide, Block,
                                              NotOK, 240 s, no Settings), not in the catalogue, code file of the package, not offered on a server
    3.1.0    2026-11-29  fubu2k               Plain-language texts and search words: every action names a text group (<Plain>), every repair button has Fix_<Id>;
                                              en.xml and de.xml have all groups and 6 to 40 valid search words per entry (Get-SelfXPlainKeywordProblem, negative examples)
    3.1.0    2026-11-30  fubu2k               UI text Plain_Explain_Button is required in en.xml and de.xml
    3.1.1    2026-12-03  fubu2k               Switches IME, Defender and BitLocker of Health_Config.xml: each at most once, Enabled only
                                              true or false (the shipped file has all three, switched on)
    3.1.2    2026-12-03  fubu2k               B54 review: the switch rule as Get-HealthSwitchProblems with negative examples (invalid value, two elements,
                                              element without Enabled = valid)
    3.1.9    2026-12-28  fubu2k               Requires can be EntraJoined; SelfX_Account_RepairSignIn.ps1 runs as the user and is not offered on a terminal server
    3.1.10   2026-12-28  fubu2k               Switch SecureBoot of Health_Config.xml; the row has no repair
#>
param(
	[string]$SourcesFolder = (Join-Path $PSScriptRoot 'Sources')
)

$ErrorActionPreference = 'Stop'
$scripts = Join-Path $SourcesFolder 'Scripts_to_run'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]

function Assert-True {
	param([bool]$Condition, [string]$Message)
	$script:checks++
	if (-not $Condition) { $script:errors.Add($Message) }
}

# Same rule as the service (ScriptNamePattern in SelfXService.cs): a plain file name only.
function Test-PlainScriptName {
	param([string]$Name)
	return ($Name -imatch '^[A-Za-z0-9_\-\.]{1,100}\.ps1\z') -and -not $Name.Contains('..')
}

function Get-ScriptInfo {
	param([string]$Name)
	$path = Join-Path $scripts $Name
	if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
	$text = [IO.File]::ReadAllText($path)
	$tokens = $null
	$parseErrors = $null
	$ast = [Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$parseErrors)
	$mandatory = @()
	if ($ast.ParamBlock) {
		foreach ($parameter in $ast.ParamBlock.Parameters) {
			foreach ($attribute in $parameter.Attributes) {
				if ($attribute -is [Management.Automation.Language.AttributeAst] -and $attribute.TypeName.Name -eq 'Parameter') {
					foreach ($argument in $attribute.NamedArguments) {
						if ($argument.ArgumentName -eq 'Mandatory' -and ($argument.ExpressionOmitted -or "$($argument.Argument.Extent.Text)" -notmatch '^\$false$')) { $mandatory += $parameter.Name.VariablePath.UserPath }
					}
				}
			}
		}
	}
	$header = if ($text.Contains('#>')) { $text.Substring(0, $text.IndexOf('#>')) } else { '' }
	$context = ''
	if ($header -match '(?m)^\s*Context\s*:\s*(\w+)') { $context = $Matches[1] }
	return [pscustomobject]@{ Name = $Name; ParseErrors = @($parseErrors).Count; MandatoryParameters = $mandatory; HeaderContext = $context }
}

$catalogPath = Join-Path $SourcesFolder 'Issues_List.xml'
$healthPath = Join-Path $SourcesFolder 'Health_Config.xml'
Assert-True (Test-Path -LiteralPath $catalogPath) "Issues_List.xml exists ($catalogPath)"
Assert-True (Test-Path -LiteralPath $healthPath) "Health_Config.xml exists ($healthPath)"
if ($script:errors.Count) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }

$catalog = [xml][IO.File]::ReadAllText($catalogPath)
$toolConfigPath = Join-Path $SourcesFolder 'Tool_Config.xml'
Assert-True (Test-Path -LiteralPath $toolConfigPath) "Tool_Config.xml exists ($toolConfigPath)"
$toolConfig = [xml][IO.File]::ReadAllText($toolConfigPath)
. (Join-Path $SourcesFolder 'SupportLinks.ps1')   # pure functions: Resolve-SelfXCatalogLink
$health = [xml][IO.File]::ReadAllText($healthPath)
. (Join-Path $SourcesFolder 'Localization.ps1')   # Get-SelfXPlainKeywordProblem: the same validator that SelfX uses

# --- Catalogue ------------------------------------------------------------------------------------
$contexts = @{}       # script name (lower case) -> list of contexts
$seenIds = @{}
foreach ($action in @($catalog.SelectNodes('//Action'))) {
	$id = $action.GetAttribute('Id')
	$scriptName = "$($action.Script)".Trim()
	$context = "$($action.Context)".Trim()
	Assert-True ($id -ne '') 'Every action has an Id'
	Assert-True ("$($action.Requires)".Trim() -cin '', 'DomainJoined', 'EntraJoined') "Action $id has no Requires, DomainJoined or EntraJoined (found '$($action.Requires)')"
	Assert-True (-not $seenIds.ContainsKey($id)) "Action Id is unique: $id"
	$seenIds[$id] = $true
	Assert-True ($context -cin @('User', 'System', 'Link', 'Settings')) "Action $id has Context User, System, Link or Settings (found '$context')"
	# A Settings action opens a page of the Settings app as the user (no script, no service); its rules are checked below
	# (Get-SettingsActionProblems, after SelfXEnvironment.ps1 is loaded).
	if ($context -ceq 'Settings') { continue }
	if ($context -ceq 'Link') {
		# A link action opens an https address from Tool_Config.xml in the browser of the user: no script, no service, no OtherSessions.
		$linkKey = "$($action.Link)".Trim()
		Assert-True ($scriptName -eq '') "Link action $id has no Script (found '$scriptName')"
		Assert-True ("$($action.OtherSessions)".Trim() -eq '' -and "$($action.Post_Action)".Trim() -eq '' -and "$($action.TimeoutSeconds)".Trim() -eq '') "Link action $id has no OtherSessions, Post_Action or TimeoutSeconds"
		Assert-True ($linkKey -cmatch '^Link_[A-Za-z0-9]{1,40}$') "Link action ${id}: Link is a Tool_Config.xml key of the form Link_<Name> (found '$linkKey')"
		# The setting is an element of Tool_Config.xml: a valid https address, or empty / Off (then the window does not show the action).
		# Link_OutOfOffice depends on the mail server of the company and may stay empty (Test-SupportLinks.ps1 checks that it is delivered empty).
		$linkNode = $null
		if ($linkKey -cmatch '^Link_[A-Za-z0-9]{1,40}$') { $linkNode = $toolConfig.SelectSingleNode("/GUI_Config/$linkKey") }
		Assert-True ($null -ne $linkNode) "Link action ${id}: Tool_Config.xml has the setting $linkKey"
		$linkResult = Resolve-SelfXCatalogLink -Key $linkKey -Value "$(if ($linkNode) { $linkNode.InnerText })".Trim()
		$allowedStates = $(if ($linkKey -ceq 'Link_OutOfOffice') { @('Ok', 'Off') } else { @('Ok') })
		Assert-True ($linkResult.State -cin $allowedStates) "Link action ${id}: $linkKey is $($allowedStates -join ' or ') (state $($linkResult.State))"
		if ($id -ceq 'D_Outlook_OutOfOffice') {
			Assert-True ($linkKey -ceq 'Link_OutOfOffice' -and "$($action.Category)".Trim() -ceq 'Outlook' -and "$($action.TerminalServer)".Trim() -ceq 'Show' -and "$($action.Plain)".Trim() -ceq 'Outlook_OutOfOffice') 'D_Outlook_OutOfOffice: Link_OutOfOffice, category Outlook, TerminalServer Show, text group Outlook_OutOfOffice'
		}
		continue
	}
	Assert-True ("$($action.Link)".Trim() -eq '') "Action $id has no Link (only Context Link uses it)"
	Assert-True (Test-PlainScriptName $scriptName) "Action $id uses a plain script file name (found '$scriptName')"
	Assert-True (Test-Path -LiteralPath (Join-Path $scripts $scriptName) -PathType Leaf) "Action ${id}: script exists in Scripts_to_run ($scriptName)"
	$key = $scriptName.ToLowerInvariant()
	if (-not $contexts.ContainsKey($key)) { $contexts[$key] = New-Object System.Collections.Generic.List[string] }
	$contexts[$key].Add($context)
}
foreach ($key in $contexts.Keys) {
	Assert-True (@($contexts[$key] | Sort-Object -Unique).Count -eq 1) "$key is not listed with both contexts (the service accepts a script when any entry says System)"
}

# OtherSessions is optional, may only be Block, needs Context System and must be the same on every entry of a script
# (the service blocks when any System entry of the script says Block).
$sessionsByScript = @{}
foreach ($action in @($catalog.SelectNodes('//Action'))) {
	$sessions = "$($action.OtherSessions)".Trim()
	if ($sessions) {
		Assert-True ($sessions -ceq 'Block' -and "$($action.Context)".Trim() -ceq 'System') "Action $($action.Id) uses OtherSessions=Block only with Context System (found '$sessions')"
	}
	if ("$($action.Context)".Trim() -ceq 'System') {
		$scriptKey = "$($action.Script)".Trim().ToLowerInvariant()
		if (-not $sessionsByScript.ContainsKey($scriptKey)) { $sessionsByScript[$scriptKey] = New-Object System.Collections.Generic.List[string] }
		$sessionsByScript[$scriptKey].Add($sessions)
	}
}
foreach ($scriptKey in $sessionsByScript.Keys) {
	Assert-True (@($sessionsByScript[$scriptKey] | Sort-Object -Unique).Count -eq 1) "All System entries of $scriptKey have the same OtherSessions setting"
}
foreach ($remediation in @($health.SelectNodes('//Remediation[@OtherSessions]'))) {
	Assert-True ($remediation.GetAttribute('OtherSessions') -ceq 'Block') "Remediation $($remediation.GetAttribute('Script')) OtherSessions is Block (found '$($remediation.GetAttribute('OtherSessions'))')"
}
# The service applies Block when any entry of a script says Block (every remediation and every System action of the script): the
# entries must agree, otherwise the window would offer what the service refuses.
$remediationSessions = @{}
foreach ($remediation in @($health.SelectNodes('//Remediation[not(@Settings)]'))) {
	$scriptKey = "$($remediation.GetAttribute('Script'))".Trim().ToLowerInvariant()
	if (-not $remediationSessions.ContainsKey($scriptKey)) {
		$remediationSessions[$scriptKey] = New-Object System.Collections.Generic.List[string]
		if ($sessionsByScript.ContainsKey($scriptKey)) { foreach ($value in $sessionsByScript[$scriptKey]) { $remediationSessions[$scriptKey].Add($value) } }
	}
	$remediationSessions[$scriptKey].Add("$($remediation.GetAttribute('OtherSessions'))".Trim())
}
foreach ($scriptKey in $remediationSessions.Keys) {
	Assert-True (@($remediationSessions[$scriptKey] | Sort-Object -Unique).Count -eq 1) "All remediations and System actions of $scriptKey have the same OtherSessions setting (found $(@($remediationSessions[$scriptKey] | Sort-Object -Unique) -join ', '))"
}

# TerminalServer (Environment_Mode TerminalServer) is required on every action (one element) and every remediation (attribute): exactly
# Show or Hide, and the same on every entry of a script, also between the catalogue and Health_Config.xml. The service hides a System
# script when any of its entries is not Show; the window decides per entry, so different values would show what the service refuses.
function Get-TerminalServerProblems {
	param([xml]$Catalog, [xml]$Health)
	$problems = New-Object System.Collections.Generic.List[string]
	$byScript = @{}
	foreach ($action in @($Catalog.SelectNodes('//Action'))) {
		$nodes = @($action.SelectNodes('TerminalServer'))
		$value = if ($nodes.Count -eq 1) { "$($nodes[0].InnerText)".Trim() } else { '' }
		if ($nodes.Count -ne 1 -or $value -cnotin @('Show', 'Hide')) {
			$problems.Add("Action $($action.GetAttribute('Id')) has exactly one TerminalServer of Show or Hide (found $($nodes.Count) element(s), '$value')")
			continue
		}
		$scriptKey = "$($action.Script)".Trim().ToLowerInvariant()
		if (-not $scriptKey) { continue }
		if (-not $byScript.ContainsKey($scriptKey)) { $byScript[$scriptKey] = New-Object System.Collections.Generic.List[string] }
		$byScript[$scriptKey].Add($value)
	}
	foreach ($remediation in @($Health.SelectNodes('//Remediation'))) {
		$value = $remediation.GetAttribute('TerminalServer')
		if (-not $remediation.HasAttribute('TerminalServer') -or $value -cnotin @('Show', 'Hide')) {
			$problems.Add("Remediation $($remediation.GetAttribute('Id')) $($remediation.GetAttribute('Script')) has TerminalServer Show or Hide (found '$value')")
			continue
		}
		$scriptKey = "$($remediation.GetAttribute('Script'))".Trim().ToLowerInvariant()
		if (-not $byScript.ContainsKey($scriptKey)) { $byScript[$scriptKey] = New-Object System.Collections.Generic.List[string] }
		$byScript[$scriptKey].Add($value)
	}
	foreach ($scriptKey in $byScript.Keys) {
		$values = @($byScript[$scriptKey] | Sort-Object -Unique)
		if ($values.Count -ne 1) { $problems.Add("All entries of $scriptKey have the same TerminalServer value (found $($values -join ', '))") }
	}
	return $problems.ToArray()
}
$terminalServerProblems = @(Get-TerminalServerProblems $catalog $health)
Assert-True ($terminalServerProblems.Count -eq 0) ("Every action and remediation is classified TerminalServer Show or Hide, the same for every entry of a script" + $(if ($terminalServerProblems.Count) { ': ' + ($terminalServerProblems -join '; ') }))

# Negative examples: the rule must find each mistake.
# The delivered classification of four actions that depend on the terminal server decision: Office licence reset, OneDrive reset and
# group policy update are offered on a terminal server (Show); No sound is not (Hide). All four run as the user, so the window decides
# what is offered (Test-SelfXShownInEnvironment, the rule of SelfXEnvironment.ps1); the service is not involved.
. (Join-Path $SourcesFolder 'SelfXEnvironment.ps1')
$expectedClassification = [ordered]@{
	'SelfX_Office_ResetLicence.ps1' = 'Show'
	'SelfX_OneDrive_Reset.ps1'      = 'Show'
	'SelfX_Device_GpUpdate.ps1'     = 'Show'
	'SelfX_Audio_Restore.ps1'       = 'Hide'
	'SelfX_Keyboard_ResetLayout.ps1' = 'Show'
	'SelfX_Account_RepairSignIn.ps1' = 'Hide'
}
foreach ($scriptName in $expectedClassification.Keys) {
	$entries = @($catalog.SelectNodes('//Action') | Where-Object { "$($_.Script)".Trim() -ceq $scriptName })
	Assert-True ($entries.Count -gt 0) "$scriptName is used by an action of the catalogue"
	foreach ($entry in $entries) {
		$classification = "$($entry.SelectSingleNode('TerminalServer').InnerText)".Trim()
		Assert-True ($classification -ceq $expectedClassification[$scriptName]) "$($entry.GetAttribute('Id')) ($scriptName) is classified $($expectedClassification[$scriptName]) (found '$classification')"
		Assert-True ("$($entry.Context)".Trim() -ceq 'User') "$($entry.GetAttribute('Id')) ($scriptName) runs as the user (the service is not involved)"
		$offeredOnServer = [bool](Test-SelfXShownInEnvironment 'TerminalServer' $classification)
		Assert-True ($offeredOnServer -eq ($expectedClassification[$scriptName] -ceq 'Show')) "$($entry.GetAttribute('Id')): offered on a terminal server = $($expectedClassification[$scriptName] -ceq 'Show')"
		Assert-True ([bool](Test-SelfXShownInEnvironment 'Client' $classification)) "$($entry.GetAttribute('Id')): always offered on Windows 11"
	}
}

function New-TerminalServerExample([string]$Actions, [string]$Remediations = '') {
	return [pscustomobject]@{
		Catalog = [xml]"<Actions><Quick_Solution>$Actions</Quick_Solution></Actions>"
		Health  = [xml]"<HealthConfig><Remediations>$Remediations</Remediations></HealthConfig>"
	}
}
$goodAction = '<Action Id="A"><Script>A.ps1</Script><Context>User</Context><TerminalServer>Show</TerminalServer></Action>'
$goodRemediation = '<Remediation Id="Disk" Script="B.ps1" TerminalServer="Hide" />'
$examples = [ordered]@{
	'a valid example'                          = @((New-TerminalServerExample ($goodAction + '<Action Id="L"><Link>Link_X</Link><Context>Link</Context><TerminalServer>Show</TerminalServer></Action>') $goodRemediation), 0)
	'an action without TerminalServer'         = @((New-TerminalServerExample '<Action Id="A"><Script>A.ps1</Script><Context>User</Context></Action>'), 1)
	'an empty TerminalServer'                  = @((New-TerminalServerExample '<Action Id="A"><Script>A.ps1</Script><Context>User</Context><TerminalServer> </TerminalServer></Action>'), 1)
	'show in lower case'                       = @((New-TerminalServerExample '<Action Id="A"><Script>A.ps1</Script><Context>User</Context><TerminalServer>show</TerminalServer></Action>'), 1)
	'two TerminalServer elements'              = @((New-TerminalServerExample '<Action Id="A"><Script>A.ps1</Script><Context>User</Context><TerminalServer>Show</TerminalServer><TerminalServer>Hide</TerminalServer></Action>'), 1)
	'Show and Hide for one script'             = @((New-TerminalServerExample ($goodAction + '<Action Id="A2"><Script>a.ps1</Script><Context>User</Context><TerminalServer>Hide</TerminalServer></Action>')), 1)
	'a remediation without the attribute'      = @((New-TerminalServerExample $goodAction '<Remediation Id="Disk" Script="B.ps1" />'), 1)
	'a remediation with another value'         = @((New-TerminalServerExample $goodAction '<Remediation Id="Disk" Script="B.ps1" TerminalServer="Maybe" />'), 1)
	'catalogue and remediation disagree'       = @((New-TerminalServerExample $goodAction '<Remediation Id="Disk" Script="A.ps1" TerminalServer="Hide" />'), 1)
}
foreach ($name in $examples.Keys) {
	$example = $examples[$name][0]
	$found = @(Get-TerminalServerProblems $example.Catalog $example.Health)
	Assert-True ($found.Count -eq $examples[$name][1]) "TerminalServer rule: $name gives $($examples[$name][1]) problem(s) (found $($found.Count): $($found -join '; '))"
}

# Disruptive (hint before disruptive actions) is optional. When it is there it is exactly True (never False, never empty, one element),
# belongs to an action with a script and is the same on every entry of that script: the window decides per entry, so different
# values would warn for one entry of a script and not for another.
function Get-DisruptiveProblems {
	param([xml]$Catalog)
	$problems = New-Object System.Collections.Generic.List[string]
	$byScript = @{}
	foreach ($action in @($Catalog.SelectNodes('//Action'))) {
		$nodes = @($action.SelectNodes('Disruptive'))
		$value = if ($nodes.Count -eq 1) { "$($nodes[0].InnerText)" } else { '' }
		$scriptKey = "$($action.Script)".Trim().ToLowerInvariant()
		if ($nodes.Count -gt 1 -or ($nodes.Count -eq 1 -and $value -cne 'True')) {
			$problems.Add("Action $($action.GetAttribute('Id')) has at most one Disruptive and it is exactly True (found $($nodes.Count) element(s), '$value')")
			continue
		}
		if ($nodes.Count -eq 1 -and -not $scriptKey) {
			$problems.Add("Action $($action.GetAttribute('Id')) is Disruptive but has no script")
			continue
		}
		if (-not $scriptKey) { continue }
		if (-not $byScript.ContainsKey($scriptKey)) { $byScript[$scriptKey] = New-Object System.Collections.Generic.List[string] }
		$byScript[$scriptKey].Add($(if ($nodes.Count -eq 1) { 'True' } else { '' }))
	}
	foreach ($scriptKey in $byScript.Keys) {
		if (@($byScript[$scriptKey] | Sort-Object -Unique).Count -ne 1) { $problems.Add("All entries of $scriptKey have the same Disruptive value") }
	}
	return $problems.ToArray()
}
$disruptiveProblems = @(Get-DisruptiveProblems $catalog)
Assert-True ($disruptiveProblems.Count -eq 0) ("Disruptive is True or absent, the same for every entry of a script" + $(if ($disruptiveProblems.Count) { ": $($disruptiveProblems -join '; ')" } else { '' }))
Assert-True (@($catalog.SelectNodes('//Action[Disruptive]')).Count -gt 0) 'The delivered catalogue marks at least one action Disruptive'
Assert-True (@($health.SelectNodes('//Remediation[@Disruptive]')).Count -eq 0) 'Remediations of Health_Config.xml have no Disruptive attribute (the restart repair has the hint without it)'
$disruptiveExamples = [ordered]@{
	'a valid example'                       = @('<Action Id="A"><Script>A.ps1</Script><Disruptive>True</Disruptive></Action><Action Id="A2"><Script>a.ps1</Script><Disruptive>True</Disruptive></Action><Action Id="B"><Script>B.ps1</Script></Action>', 0)
	'False'                                 = @('<Action Id="A"><Script>A.ps1</Script><Disruptive>False</Disruptive></Action>', 1)
	'lower case'                            = @('<Action Id="A"><Script>A.ps1</Script><Disruptive>true</Disruptive></Action>', 1)
	'empty'                                 = @('<Action Id="A"><Script>A.ps1</Script><Disruptive></Disruptive></Action>', 1)
	'two elements'                          = @('<Action Id="A"><Script>A.ps1</Script><Disruptive>True</Disruptive><Disruptive>True</Disruptive></Action>', 1)
	'True on one entry of a script only'    = @('<Action Id="A"><Script>A.ps1</Script><Disruptive>True</Disruptive></Action><Action Id="A2"><Script>a.ps1</Script></Action>', 1)
	'a link action'                         = @('<Action Id="L"><Link>Link_X</Link><Context>Link</Context><Disruptive>True</Disruptive></Action>', 1)
}
foreach ($name in $disruptiveExamples.Keys) {
	$found = @(Get-DisruptiveProblems ([xml]"<Actions><Quick_Solution>$($disruptiveExamples[$name][0])</Quick_Solution></Actions>"))
	Assert-True ($found.Count -eq $disruptiveExamples[$name][1]) "Disruptive rule: $name gives $($disruptiveExamples[$name][1]) problem(s) (found $($found.Count): $($found -join '; '))"
}

# Environment (an entry that exists only in one mode, R8b) is optional. When it is there it is exactly TerminalServer (one element), only on
# an action with Context User and a script, and the same on every entry of that script. Post_Action MailSessionReport belongs only to
# such an entry (the window opens the e-mail for a file in the own folder; a System action must never carry it).
function Get-EnvironmentProblems {
	param([xml]$Catalog)
	$problems = New-Object System.Collections.Generic.List[string]
	$byScript = @{}
	foreach ($action in @($Catalog.SelectNodes('//Action'))) {
		$id = $action.GetAttribute('Id')
		$nodes = @($action.SelectNodes('Environment'))
		$value = if ($nodes.Count -eq 1) { "$($nodes[0].InnerText)" } else { '' }
		$scriptKey = "$($action.Script)".Trim().ToLowerInvariant()
		$postAction = "$($action.Post_Action)".Trim()
		if ($nodes.Count -gt 1 -or ($nodes.Count -eq 1 -and $value -cne 'TerminalServer')) {
			$problems.Add("Action $id has at most one Environment and it is exactly TerminalServer (found $($nodes.Count) element(s), '$value')")
			continue
		}
		if ($nodes.Count -eq 1 -and (-not $scriptKey -or "$($action.Context)".Trim() -cne 'User')) {
			$problems.Add("Action $id uses Environment only with Context User and a script")
			continue
		}
		if ($postAction -ceq 'MailSessionReport' -and ($nodes.Count -ne 1 -or "$($action.Context)".Trim() -cne 'User')) {
			$problems.Add("Action $id uses Post_Action MailSessionReport only with Context User and Environment TerminalServer")
		}
		if (-not $scriptKey) { continue }
		if (-not $byScript.ContainsKey($scriptKey)) { $byScript[$scriptKey] = New-Object System.Collections.Generic.List[string] }
		$byScript[$scriptKey].Add($(if ($nodes.Count -eq 1) { 'TerminalServer' } else { '' }))
	}
	foreach ($scriptKey in $byScript.Keys) {
		if (@($byScript[$scriptKey] | Sort-Object -Unique).Count -ne 1) { $problems.Add("All entries of $scriptKey have the same Environment value") }
	}
	return $problems.ToArray()
}
$environmentProblems = @(Get-EnvironmentProblems $catalog)
Assert-True ($environmentProblems.Count -eq 0) ("Environment is TerminalServer or absent, only on user actions, the same for every entry of a script" + $(if ($environmentProblems.Count) { ": $($environmentProblems -join '; ')" } else { '' }))
$environmentExamples = [ordered]@{
	'a valid example'                       = @('<Action Id="A"><Script>A.ps1</Script><Context>User</Context><Environment>TerminalServer</Environment><Post_Action>MailSessionReport</Post_Action></Action><Action Id="A2"><Script>a.ps1</Script><Context>User</Context><Environment>TerminalServer</Environment></Action><Action Id="B"><Script>B.ps1</Script><Context>User</Context></Action>', 0)
	'Client as value'                       = @('<Action Id="A"><Script>A.ps1</Script><Context>User</Context><Environment>Client</Environment></Action>', 1)
	'lower case'                            = @('<Action Id="A"><Script>A.ps1</Script><Context>User</Context><Environment>terminalserver</Environment></Action>', 1)
	'empty'                                 = @('<Action Id="A"><Script>A.ps1</Script><Context>User</Context><Environment></Environment></Action>', 1)
	'two elements'                          = @('<Action Id="A"><Script>A.ps1</Script><Context>User</Context><Environment>TerminalServer</Environment><Environment>TerminalServer</Environment></Action>', 1)
	'a System action'                       = @('<Action Id="A"><Script>A.ps1</Script><Context>System</Context><Environment>TerminalServer</Environment></Action>', 1)
	'a link action'                         = @('<Action Id="L"><Link>Link_X</Link><Context>Link</Context><Environment>TerminalServer</Environment></Action>', 1)
	'on one entry of a script only'         = @('<Action Id="A"><Script>A.ps1</Script><Context>User</Context><Environment>TerminalServer</Environment></Action><Action Id="A2"><Script>a.ps1</Script><Context>User</Context></Action>', 1)
	'MailSessionReport without Environment' = @('<Action Id="A"><Script>A.ps1</Script><Context>User</Context><Post_Action>MailSessionReport</Post_Action></Action>', 1)
	'MailSessionReport on a System action'  = @('<Action Id="A"><Script>A.ps1</Script><Context>System</Context><Post_Action>MailSessionReport</Post_Action></Action>', 1)
}
foreach ($name in $environmentExamples.Keys) {
	$found = @(Get-EnvironmentProblems ([xml]"<Actions><Quick_Solution>$($environmentExamples[$name][0])</Quick_Solution></Actions>"))
	Assert-True ($found.Count -eq $environmentExamples[$name][1]) "Environment rule: $name gives $($environmentExamples[$name][1]) problem(s) (found $($found.Count): $($found -join '; '))"
}
# The rule of the window and the status icon: an entry with Environment TerminalServer is offered only in the mode TerminalServer; Client never offers it.
Assert-True (Test-SelfXEntryInEnvironment 'TerminalServer' 'TerminalServer') 'Environment TerminalServer is offered on a terminal server'
Assert-True (-not (Test-SelfXEntryInEnvironment 'Client' 'TerminalServer')) 'Environment TerminalServer is never offered on Windows 11 (Client)'
Assert-True ((Test-SelfXEntryInEnvironment 'Client' '') -and (Test-SelfXEntryInEnvironment 'TerminalServer' '')) 'An entry without Environment belongs to every mode'
Assert-True (-not (Test-SelfXEntryInEnvironment 'TerminalServer' 'Client') -and -not (Test-SelfXEntryInEnvironment 'TerminalServer' 'terminalserver') -and -not (Test-SelfXEntryInEnvironment 'Client' 'Other')) 'Any other Environment value is never offered (fail closed)'

# The session report of a terminal server (R8b): user context only; the system action "Collect the device logs and send them to the support by e-mail" stays hidden there.
foreach ($sessionId in 'Q_Device_SendSessionLogs', 'D_Device_SendSessionLogs') {
	$entry = $catalog.SelectSingleNode("//Action[@Id='$sessionId']")
	Assert-True ($null -ne $entry) "$sessionId exists in the catalogue"
	if (-not $entry) { continue }
	Assert-True ("$($entry.Script)".Trim() -ceq 'SelfX_Device_CollectSessionLogs.ps1') "$sessionId runs SelfX_Device_CollectSessionLogs.ps1"
	Assert-True ("$($entry.Context)".Trim() -ceq 'User') "$sessionId runs as the user (no service, no SYSTEM)"
	Assert-True ("$($entry.TerminalServer)".Trim() -ceq 'Show') "$sessionId is classified TerminalServer Show"
	Assert-True ("$($entry.Environment)".Trim() -ceq 'TerminalServer') "$sessionId has Environment TerminalServer (never offered on Windows 11)"
	Assert-True ("$($entry.Post_Action)".Trim() -ceq 'MailSessionReport') "$sessionId has Post_Action MailSessionReport"
	Assert-True ("$($entry.Plain)".Trim() -ceq 'Device_SendSessionLogs') "$sessionId uses the text group Device_SendSessionLogs"
	Assert-True ("$($entry.TimeoutSeconds)".Trim() -eq '' -and "$($entry.OtherSessions)".Trim() -eq '') "$sessionId has no TimeoutSeconds and no OtherSessions (only System actions use them)"
}
foreach ($systemId in 'Q_Device_SendLogs', 'D_Device_SendLogs') {
	$entry = $catalog.SelectSingleNode("//Action[@Id='$systemId']")
	Assert-True ($null -ne $entry -and "$($entry.Context)".Trim() -ceq 'System' -and "$($entry.TerminalServer)".Trim() -ceq 'Hide' -and "$($entry.Post_Action)".Trim() -ceq 'MailReport' -and "$($entry.Environment)".Trim() -eq '') "$systemId stays a System action, hidden on a terminal server, without Environment"
}
Assert-True (@($catalog.SelectNodes('//Action[Context="System"][Environment]')).Count -eq 0) 'No System action has an Environment element'
# The two entries of the send-logs actions (Quick_Solution and Detailed_Solution) have one name per script, in the catalogue and in every language file,
# so the list shows the action once (Get-SelfXActionView hides entries with the same name and script).
foreach ($pair in @(,@('Q_Device_SendLogs', 'D_Device_SendLogs')) + @(,@('Q_Device_SendSessionLogs', 'D_Device_SendSessionLogs'))) {
	$quickName = "$($catalog.SelectSingleNode("//Action[@Id='$($pair[0])']/Name").InnerText)".Trim()
	$detailedName = "$($catalog.SelectSingleNode("//Action[@Id='$($pair[1])']/Name").InnerText)".Trim()
	Assert-True ($quickName -ne '' -and $quickName -ceq $detailedName) "$($pair[0]) and $($pair[1]) have the same name in Issues_List.xml"
	foreach ($languageFile in @(Get-ChildItem -LiteralPath (Join-Path $SourcesFolder 'Languages') -Filter '*.xml')) {
		$languageCatalog = [xml][IO.File]::ReadAllText($languageFile.FullName)
		$quickNode = $languageCatalog.SelectSingleNode("//Action[@Id='$($pair[0])']/Name")
		$detailedNode = $languageCatalog.SelectSingleNode("//Action[@Id='$($pair[1])']/Name")
		if ($null -eq $quickNode -and $null -eq $detailedNode) { continue }
		Assert-True ($null -ne $quickNode -and $null -ne $detailedNode -and "$($quickNode.InnerText)".Trim() -ceq "$($detailedNode.InnerText)".Trim()) "$($pair[0]) and $($pair[1]) have the same name in $($languageFile.Name)"
	}
}

# Part_Of (the entry has no row of its own, the named one stands for it) is optional: one element on an entry of Detailed_Solution, the Id
# of an entry of Quick_Solution without Part_Of, with the same script and the same value of every field that decides where, how and when
# the script runs.
function Get-PartOfProblems {
	param([xml]$Catalog)
	$problems = New-Object System.Collections.Generic.List[string]
	foreach ($action in @($Catalog.SelectNodes('//Action[Part_Of]'))) {
		$id = $action.GetAttribute('Id')
		$nodes = @($action.SelectNodes('Part_Of'))
		$value = "$($nodes[0].InnerText)"
		if ($nodes.Count -ne 1 -or $value -cnotmatch '^[A-Za-z0-9_]{1,80}\z') { $problems.Add("Action $id has one Part_Of with a plain Id"); continue }
		if ($action.ParentNode.LocalName -cne 'Detailed_Solution') { $problems.Add("Action $id uses Part_Of only in Detailed_Solution"); continue }
		$owner = $Catalog.SelectSingleNode("/Actions/Quick_Solution/Action[@Id='$value']")
		if ($null -eq $owner -or $null -ne $owner.SelectSingleNode('Part_Of')) { $problems.Add("Action ${id}: $value is an entry of Quick_Solution without Part_Of"); continue }
		if (-not "$($action.Script)".Trim()) { $problems.Add("Action $id uses Part_Of only with a script"); continue }
		foreach ($field in 'Script', 'Context', 'TerminalServer', 'Environment', 'Requires', 'Disruptive', 'OtherSessions', 'TimeoutSeconds', 'Post_Action', 'Plain') {
			if ("$($action.$field)".Trim() -cne "$($owner.$field)".Trim()) { $problems.Add("Action $id and $value have the same $field") }
		}
	}
	return $problems
}
foreach ($problem in @(Get-PartOfProblems $catalog)) { Assert-True $false $problem }
$partOwner = '<Action Id="Q"><Script>A.ps1</Script><Context>User</Context></Action>'
$partExamples = [ordered]@{
	'same script'                 = @('<Action Id="D"><Script>A.ps1</Script><Context>User</Context><Part_Of>Q</Part_Of></Action>', 0)
	'no element'                  = @('<Action Id="D"><Script>B.ps1</Script><Context>User</Context></Action>', 0)
	'another script'              = @('<Action Id="D"><Script>B.ps1</Script><Context>User</Context><Part_Of>Q</Part_Of></Action>', 1)
	'another Context'             = @('<Action Id="D"><Script>A.ps1</Script><Context>System</Context><Part_Of>Q</Part_Of></Action>', 1)
	'another TerminalServer'      = @('<Action Id="D"><Script>A.ps1</Script><Context>User</Context><TerminalServer>Hide</TerminalServer><Part_Of>Q</Part_Of></Action>', 1)
	'unknown Id'                  = @('<Action Id="D"><Script>A.ps1</Script><Context>User</Context><Part_Of>X</Part_Of></Action>', 1)
	'an entry of the same list'   = @('<Action Id="D"><Script>A.ps1</Script><Context>User</Context><Part_Of>D</Part_Of></Action>', 1)
	'no script'                   = @('<Action Id="D"><Link>Link_X</Link><Context>Link</Context><Part_Of>Q</Part_Of></Action>', 1)
	'empty'                       = @('<Action Id="D"><Script>A.ps1</Script><Context>User</Context><Part_Of></Part_Of></Action>', 1)
	'two elements'                = @('<Action Id="D"><Script>A.ps1</Script><Context>User</Context><Part_Of>Q</Part_Of><Part_Of>Q</Part_Of></Action>', 1)
}
foreach ($name in $partExamples.Keys) {
	$found = @(Get-PartOfProblems ([xml]"<Actions><Quick_Solution>$partOwner</Quick_Solution><Detailed_Solution>$($partExamples[$name][0])</Detailed_Solution></Actions>"))
	Assert-True ($found.Count -eq $partExamples[$name][1]) "Part_Of rule: $name gives $($partExamples[$name][1]) problem(s) (found $($found.Count): $($found -join '; '))"
}
Assert-True (@(Get-PartOfProblems ([xml]"<Actions><Quick_Solution>$partOwner<Action Id=""Q2""><Script>A.ps1</Script><Context>User</Context><Part_Of>Q</Part_Of></Action></Quick_Solution></Actions>")).Count -eq 1) 'Part_Of rule: not in Quick_Solution'
# One row per script: every script has one entry without Part_Of, or two with the same name (Quick_Solution and Detailed_Solution).
# Only a note, because a company may give an entry its own row; Test-GuidedStart.ps1 checks the delivered catalogue.
$rowNames = @{}
foreach ($action in @($catalog.SelectNodes('//Action[Script][not(Part_Of)]'))) {
	$scriptKey = "$($action.Script)".Trim().ToLowerInvariant()
	if (-not $rowNames.ContainsKey($scriptKey)) { $rowNames[$scriptKey] = "$($action.SelectSingleNode('Name').InnerText)" }
	if ($rowNames[$scriptKey] -cne "$($action.SelectSingleNode('Name').InnerText)") { Write-Output "NOTE: $scriptKey has more than one row in the list (a further entry without Part_Of: $($action.GetAttribute('Id')))" }
}
# The Ids stay: the policy BlockedActions and the text files of companies use them.
$partIds = @(@('Connection', 'ProfilePicture', 'Loading', 'Sync', 'DoesNotOpen', 'AudioFreeze', 'Camera', 'SendFailed', 'MeetingDisplay', 'NoConnect', 'StatusOffline', 'CallWindow', 'MessageContent',
	'PasswordChange', 'Tabs', 'StatusWrong', 'MeetingOpen', 'SoundCuts', 'OutlookMeeting', 'OneDriveSync' | ForEach-Object { "D_Teams_$_" }) +
	@('Restart', 'Sync_Step1', 'RedCross', 'ClosesItself', 'WhiteCross', 'PasswordChange', 'CannotOpen', 'Error_8004def4', 'Memory', 'TeamsSync', 'Reset', 'Chkdsk', 'ReparsePoint', 'Error_80071129' | ForEach-Object { "D_OneDrive_$_" }) + 'D_Intune_Sync')
foreach ($partId in $partIds) { Assert-True ($seenIds.ContainsKey($partId)) "The Id $partId is still in the catalogue" }
$sessionInfo = Get-ScriptInfo 'SelfX_Device_CollectSessionLogs.ps1'
Assert-True ($null -ne $sessionInfo) 'SelfX_Device_CollectSessionLogs.ps1 exists'
if ($sessionInfo) {
	Assert-True ($sessionInfo.HeaderContext -ceq 'User' -and $sessionInfo.ParseErrors -eq 0 -and $sessionInfo.MandatoryParameters.Count -eq 0) 'The session report script declares Context User, parses and has no mandatory parameter'
}

# --- Switches of the built-in checks (Health_Config.xml) ------------------------------------------
# HealthStatus.ps1 keeps a check on for a missing or invalid value; here an invalid value fails early, before a package is built.
function Get-HealthSwitchProblems {
	param([xml]$Health)
	$problems = New-Object System.Collections.Generic.List[string]
	foreach ($switchId in 'IME', 'Defender', 'BitLocker', 'SecureBoot') {
		$switchNodes = @($Health.SelectNodes("/HealthConfig/$switchId"))
		if ($switchNodes.Count -gt 1) { $problems.Add("Health_Config.xml has the element $switchId more than once ($($switchNodes.Count))") }
		foreach ($switchNode in $switchNodes) {
			if (-not $switchNode.HasAttribute('Enabled')) { continue }
			if ($switchNode.GetAttribute('Enabled') -cnotin @('true', 'false')) { $problems.Add("Health_Config.xml: Enabled of $switchId is not true or false ('$($switchNode.GetAttribute('Enabled'))')") }
		}
	}
	return $problems.ToArray()
}
$switchProblems = @(Get-HealthSwitchProblems $health)
Assert-True ($switchProblems.Count -eq 0) ("The switches IME, Defender, BitLocker and SecureBoot are each there at most once, Enabled true or false" + $(if ($switchProblems.Count) { ": $($switchProblems -join '; ')" } else { '' }))
$switchExamples = [ordered]@{
	'a valid example'                       = @('<IME Enabled="false" /><Defender Enabled="true" /><BitLocker Enabled="false" />', 0)
	'an element without Enabled (= on)'     = @('<IME /><Defender />', 0)
	'no element (= on)'                     = @('', 0)
	'False'                                 = @('<IME Enabled="False" />', 1)
	'empty'                                 = @('<Defender Enabled="" />', 1)
	'0'                                     = @('<BitLocker Enabled="0" />', 1)
	'no (SecureBoot)'                       = @('<SecureBoot Enabled="no" />', 1)
	'two elements'                          = @('<IME Enabled="false" /><IME Enabled="true" />', 1)
	'two elements, one of them invalid'     = @('<BitLocker Enabled="no" /><BitLocker Enabled="true" />', 2)
}
foreach ($name in $switchExamples.Keys) {
	$found = @(Get-HealthSwitchProblems ([xml]"<HealthConfig>$($switchExamples[$name][0])</HealthConfig>"))
	Assert-True ($found.Count -eq $switchExamples[$name][1]) "Switch rule: $name gives $($switchExamples[$name][1]) problem(s) (found $($found.Count): $($found -join '; '))"
}

Assert-True (@($health.SelectNodes('//Remediation[@Id="SecureBoot"]')).Count -eq 0) 'SecureBoot: the row has no repair (the renewal writes to the firmware)'

# --- Remediations of Health_Config.xml -------------------------------------------------------------
$remediationScripts = New-Object System.Collections.Generic.List[string]
foreach ($remediation in @($health.SelectNodes('//Remediation'))) {
	if ($remediation.HasAttribute('Settings')) {
		# Opens a page of the Settings app as the user: only a page of the fixed list, nothing for the service.
		$page = $remediation.GetAttribute('Settings')
		Assert-True ([bool](Get-SelfXSettingsUri $page)) "Remediation $($remediation.GetAttribute('Id')) Settings is a page of the fixed list (found '$page')"
		foreach ($attribute in 'Script', 'UserScript', 'TimeoutSeconds', 'OtherSessions') {
			Assert-True (-not $remediation.HasAttribute($attribute)) "Remediation $($remediation.GetAttribute('Id')) with Settings has no $attribute"
		}
		continue
	}
	$scriptName = $remediation.GetAttribute('Script')
	Assert-True (Test-PlainScriptName $scriptName) "Remediation $($remediation.GetAttribute('Id')) uses a plain script file name (found '$scriptName')"
	Assert-True (Test-Path -LiteralPath (Join-Path $scripts $scriptName) -PathType Leaf) "Remediation script exists: $scriptName"
	Assert-True (-not ($contexts.ContainsKey($scriptName.ToLowerInvariant()) -and $contexts[$scriptName.ToLowerInvariant()] -contains 'User')) "Remediation $scriptName is not also listed as a user action"
	if ($remediation.HasAttribute('TimeoutSeconds')) {
		$seconds = 0
		$valid = [int]::TryParse($remediation.GetAttribute('TimeoutSeconds'), [ref]$seconds) -and $seconds -ge 1 -and $seconds -le 7200
		Assert-True $valid "Remediation $scriptName TimeoutSeconds is a number from 1 to 7200 (found '$($remediation.GetAttribute('TimeoutSeconds'))')"
	}
	$remediationScripts.Add($scriptName)
}
# Row Updates: SelfX opens "Check for updates" of the Settings app; no script installs updates as SYSTEM.
$updatesRemediation = @($health.SelectNodes("//Remediation[@Id='Updates']"))
Assert-True ($updatesRemediation.Count -eq 1 -and $updatesRemediation[0].GetAttribute('Settings') -ceq 'windowsupdate-action') 'Remediation Updates opens the page windowsupdate-action of the Settings app'
Assert-True (-not (Test-Path -LiteralPath (Join-Path $scripts 'SelfX_Updates_Install.ps1'))) 'No script SelfX_Updates_Install.ps1 is delivered'
Assert-True ((Get-SelfXSettingsUri 'windowsupdate-action') -ceq 'ms-settings:windowsupdate-action') 'Settings page windowsupdate-action gives ms-settings:windowsupdate-action'
foreach ($badPage in @('', 'WindowsUpdate-Action', ' windowsupdate-action', 'windowsupdate-action ', 'ms-settings:windowsupdate-action', 'windowsupdate', 'https://example.com', 'windowsupdate-action;calc', '..\x')) {
	Assert-True ((Get-SelfXSettingsUri $badPage) -ceq '') "Settings page '$badPage' is not on the fixed list"
}

# --- Settings actions of the catalogue --------------------------------------------------------------
# Context Settings opens a page of the Settings app as the user. The element Settings only chooses a page of the fixed list of the
# catalogue (Get-SelfXCatalogSettingsUri, compared exactly); the fields of scripts and links are not allowed there, and no other action
# has Settings. The service is never asked: a Settings action has no script.
function Get-SettingsActionProblems {
	param([xml]$Catalog)
	$problems = New-Object System.Collections.Generic.List[string]
	foreach ($action in @($Catalog.SelectNodes('//Action'))) {
		$id = $action.GetAttribute('Id')
		$nodes = @($action.SelectNodes('Settings'))
		if ("$($action.Context)".Trim() -cne 'Settings') {
			if ($nodes.Count) { $problems.Add("Action $id has Settings only with Context Settings") }
			continue
		}
		if ($nodes.Count -ne 1) { $problems.Add("Settings action $id has exactly one element Settings (found $($nodes.Count))"); continue }
		if ($nodes[0].Attributes.Count -or @($nodes[0].ChildNodes | Where-Object { $_.NodeType -ne [System.Xml.XmlNodeType]::Text }).Count) {
			$problems.Add("Settings action ${id}: Settings is plain text without attributes or elements")
			continue
		}
		if (-not (Get-SelfXCatalogSettingsUri $nodes[0].InnerText)) { $problems.Add("Settings action ${id}: Settings is a page of the fixed list (found '$($nodes[0].InnerText)')") }
		foreach ($field in 'Script', 'Link', 'TimeoutSeconds', 'OtherSessions', 'Disruptive', 'Post_Action', 'Environment') {
			if (@($action.SelectNodes($field)).Count) { $problems.Add("Settings action $id has no $field") }
		}
	}
	return $problems.ToArray()
}
$settingsProblems = @(Get-SettingsActionProblems $catalog)
Assert-True ($settingsProblems.Count -eq 0) ("Settings actions: one page of the fixed list, none of the fields of scripts and links" + $(if ($settingsProblems.Count) { ": $($settingsProblems -join '; ')" } else { '' }))
$settingsGood = '<Action Id="S"><Settings>bluetooth</Settings><Context>Settings</Context><TerminalServer>Hide</TerminalServer></Action>'
$settingsEveryPage = (@('privacy-microphone', 'privacy-webcam', 'bluetooth', 'printers', 'display', 'signinoptions') | ForEach-Object { "<Action Id=""S_$_""><Settings>$_</Settings><Context>Settings</Context></Action>" }) -join ''
$settingsExamples = [ordered]@{
	'a valid example'                       = @($settingsGood, 0)
	'every page of the list'                = @($settingsEveryPage, 0)
	'no Settings'                           = @('<Action Id="S"><Context>Settings</Context></Action>', 1)
	'two Settings'                          = @('<Action Id="S"><Settings>bluetooth</Settings><Settings>display</Settings><Context>Settings</Context></Action>', 1)
	'empty'                                 = @('<Action Id="S"><Settings></Settings><Context>Settings</Context></Action>', 1)
	'with the protocol'                     = @('<Action Id="S"><Settings>ms-settings:bluetooth</Settings><Context>Settings</Context></Action>', 1)
	'an https address'                      = @('<Action Id="S"><Settings>https://example.com</Settings><Context>Settings</Context></Action>', 1)
	'a parameter (?)'                       = @('<Action Id="S"><Settings>bluetooth?x=1</Settings><Context>Settings</Context></Action>', 1)
	'a parameter (&)'                       = @('<Action Id="S"><Settings>bluetooth&amp;x</Settings><Context>Settings</Context></Action>', 1)
	'a path (..)'                           = @('<Action Id="S"><Settings>..\bluetooth</Settings><Context>Settings</Context></Action>', 1)
	'a space'                               = @('<Action Id="S"><Settings> bluetooth</Settings><Context>Settings</Context></Action>', 1)
	'another case'                          = @('<Action Id="S"><Settings>Bluetooth</Settings><Context>Settings</Context></Action>', 1)
	'a page of the device status'           = @('<Action Id="S"><Settings>windowsupdate-action</Settings><Context>Settings</Context></Action>', 1)
	'a page that is not on the list'        = @('<Action Id="S"><Settings>about</Settings><Context>Settings</Context></Action>', 1)
	'a very long value'                     = @("<Action Id=""S""><Settings>$('b' * 5000)</Settings><Context>Settings</Context></Action>", 1)
	'an element inside'                     = @('<Action Id="S"><Settings><x>bluetooth</x></Settings><Context>Settings</Context></Action>', 1)
	'an attribute'                          = @('<Action Id="S"><Settings Uri="https://example.com">bluetooth</Settings><Context>Settings</Context></Action>', 1)
	'with a Script'                         = @('<Action Id="S"><Settings>bluetooth</Settings><Script>A.ps1</Script><Context>Settings</Context></Action>', 1)
	'with a Link'                           = @('<Action Id="S"><Settings>bluetooth</Settings><Link>Link_X</Link><Context>Settings</Context></Action>', 1)
	'with TimeoutSeconds'                   = @('<Action Id="S"><Settings>bluetooth</Settings><TimeoutSeconds>60</TimeoutSeconds><Context>Settings</Context></Action>', 1)
	'with OtherSessions'                    = @('<Action Id="S"><Settings>bluetooth</Settings><OtherSessions>Block</OtherSessions><Context>Settings</Context></Action>', 1)
	'with Disruptive'                       = @('<Action Id="S"><Settings>bluetooth</Settings><Disruptive>True</Disruptive><Context>Settings</Context></Action>', 1)
	'with Post_Action'                      = @('<Action Id="S"><Settings>bluetooth</Settings><Post_Action>MailReport</Post_Action><Context>Settings</Context></Action>', 1)
	'with Environment'                      = @('<Action Id="S"><Settings>bluetooth</Settings><Environment>TerminalServer</Environment><Context>Settings</Context></Action>', 1)
	'with an empty Script'                  = @('<Action Id="S"><Settings>bluetooth</Settings><Script></Script><Context>Settings</Context></Action>', 1)
	'all forbidden fields'                  = @('<Action Id="S"><Settings>bluetooth</Settings><Script>A.ps1</Script><Link>Link_X</Link><TimeoutSeconds>9</TimeoutSeconds><OtherSessions>Block</OtherSessions><Disruptive>True</Disruptive><Post_Action>MailReport</Post_Action><Environment>TerminalServer</Environment><Context>Settings</Context></Action>', 7)
	'Settings on a User action'             = @('<Action Id="U"><Script>A.ps1</Script><Settings>bluetooth</Settings><Context>User</Context></Action>', 1)
	'Settings on a System action'           = @('<Action Id="Y"><Script>A.ps1</Script><Settings>bluetooth</Settings><Context>System</Context></Action>', 1)
	'Settings on a Link action'             = @('<Action Id="L"><Link>Link_X</Link><Settings>bluetooth</Settings><Context>Link</Context></Action>', 1)
	'Context in lower case'                 = @('<Action Id="S"><Settings>bluetooth</Settings><Context>settings</Context></Action>', 1)
}
foreach ($name in $settingsExamples.Keys) {
	$found = @(Get-SettingsActionProblems ([xml]"<Actions><Detailed_Solution>$($settingsExamples[$name][0])</Detailed_Solution></Actions>"))
	Assert-True ($found.Count -eq $settingsExamples[$name][1]) "Settings rule: $name gives $($settingsExamples[$name][1]) problem(s) (found $($found.Count): $($found -join '; '))"
}
# The two lists of pages stay apart: the device status opens only windowsupdate-action, the catalogue only its six pages.
$catalogPages = @('privacy-microphone', 'privacy-webcam', 'bluetooth', 'printers', 'display', 'signinoptions')
Assert-True ((@($script:SelfXCatalogSettingsPages) -join ',') -ceq ($catalogPages -join ',')) "The fixed list of the catalogue has exactly the six pages (found $(@($script:SelfXCatalogSettingsPages) -join ', '))"
Assert-True ((@($script:SelfXSettingsPages) -join ',') -ceq 'windowsupdate-action') "The list of the device status is unchanged: windowsupdate-action only (found $(@($script:SelfXSettingsPages) -join ', '))"
foreach ($page in $catalogPages) {
	Assert-True ((Get-SelfXCatalogSettingsUri $page) -ceq "ms-settings:$page") "Catalogue page $page gives ms-settings:$page"
	Assert-True ((Get-SelfXSettingsUri $page) -ceq '') "Catalogue page $page is not a page of the device status"
}
Assert-True ((Get-SelfXCatalogSettingsUri 'windowsupdate-action') -ceq '') 'The page of the device status is not a page of the catalogue'
# Invisible characters: the comparison is ordinal, a name with a zero width space or a soft hyphen is no page (of either list).
foreach ($hidden in [char]0x200B, [char]0x00AD, [char]0x200D, [char]0xFEFF) {
	Assert-True ((Get-SelfXCatalogSettingsUri "blue$($hidden)tooth") -ceq '' -and (Get-SelfXCatalogSettingsUri "bluetooth$hidden") -ceq '') "Catalogue page with the invisible character U+$(([int]$hidden).ToString('X4')) is not on the fixed list"
	Assert-True ((Get-SelfXSettingsUri "windows$($hidden)update-action") -ceq '') "Page of the device status with the invisible character U+$(([int]$hidden).ToString('X4')) is not on the list"
}
foreach ($badPage in @($null, '', ' ', 'ms-settings:', 'ms-settings:bluetooth', 'https://example.com', 'https:bluetooth', 'bluetooth?', 'bluetooth?x=1', 'bluetooth&x', '&', '?',
		'..', '..\bluetooth', '../bluetooth', 'bluetooth\..', ' bluetooth', 'bluetooth ', 'blue tooth', "bluetooth`t", "bluetooth`n", 'Bluetooth', 'BLUETOOTH', 'Privacy-Microphone',
		'bluetooth;calc', 'bluetooth calc.exe', 'calc.exe', 'cmd /c', '%WINDIR%', 'file:///C:/Windows', '\\server\share', ('b' * 5000), ('bluetooth' * 100), "blue$([char]0x200B)tooth", "bluetoot$([char]0x0127)")) {
	Assert-True ((Get-SelfXCatalogSettingsUri $badPage) -ceq '') "Catalogue page '$("$badPage".Substring(0, [Math]::Min(40, "$badPage".Length)))' is not on the fixed list"
}
# The delivered actions: the table of the plan, TerminalServer Hide (on a terminal server the window does not offer them).
$expectedSettingsActions = [ordered]@{
	'D_Device_Microphone' = 'privacy-microphone'; 'D_Device_Webcam' = 'privacy-webcam'; 'D_Device_Bluetooth' = 'bluetooth'
	'D_Device_Scanner' = 'printers'; 'D_Device_Monitor' = 'display'; 'D_Account_WindowsHello' = 'signinoptions'
}
$deliveredSettings = @($catalog.SelectNodes("//Action[Context='Settings']"))
Assert-True ($deliveredSettings.Count -eq $expectedSettingsActions.Count) "The catalogue has exactly $($expectedSettingsActions.Count) Settings actions (found $($deliveredSettings.Count))"
foreach ($id in $expectedSettingsActions.Keys) {
	$entry = $catalog.SelectSingleNode("//Action[@Id='$id']")
	Assert-True ($null -ne $entry) "Settings action $id is in the catalogue"
	if ($null -eq $entry) { continue }
	Assert-True ("$($entry.Context)" -ceq 'Settings' -and "$($entry.Settings)" -ceq $expectedSettingsActions[$id]) "$id opens the page $($expectedSettingsActions[$id]) (found '$($entry.Settings)')"
	Assert-True ("$($entry.TerminalServer)" -ceq 'Hide') "$id is classified TerminalServer Hide"
	Assert-True (-not (Test-SelfXShownInEnvironment 'TerminalServer' "$($entry.TerminalServer)") -and (Test-SelfXShownInEnvironment 'Client' "$($entry.TerminalServer)")) "${id}: not offered on a terminal server, offered on Windows 11"
	Assert-True ($null -ne $entry.SelectSingleNode('parent::Detailed_Solution')) "$id is a more specific solution (Detailed_Solution)"
}

# --- Scripts that can run as SYSTEM ----------------------------------------------------------------
$systemScripts = @($contexts.Keys | Where-Object { $contexts[$_] -contains 'System' }) + @($remediationScripts | ForEach-Object { $_.ToLowerInvariant() })
foreach ($name in ($systemScripts | Sort-Object -Unique)) {
	$file = Get-ChildItem -LiteralPath $scripts -Filter '*.ps1' | Where-Object { $_.Name -ieq $name } | Select-Object -First 1
	if (-not $file) { continue }   # reported above
	$info = Get-ScriptInfo $file.Name
	Assert-True ($info.ParseErrors -eq 0) "$($file.Name) parses"
	Assert-True ($info.HeaderContext -ceq 'System') "$($file.Name) declares 'Context : System' in its header (found '$($info.HeaderContext)')"
	Assert-True ($info.MandatoryParameters.Count -eq 0) "$($file.Name) has no mandatory script parameter, the service starts it without parameters (found: $($info.MandatoryParameters -join ', '))"
}

# --- Parts of the user of two-part repairs (Health_Config.xml UserScript) ----------------------------
# SelfX starts them with the rights of the user; one script has one context, so a UserScript is never a SYSTEM script.
foreach ($remediation in @($health.SelectNodes('//Remediation[@UserScript]'))) {
	$userName = $remediation.GetAttribute('UserScript')
	Assert-True (Test-PlainScriptName $userName) "Remediation $($remediation.GetAttribute('Id')) UserScript is a plain script file name (found '$userName')"
	Assert-True ($systemScripts -notcontains $userName.ToLowerInvariant()) "UserScript $userName is not a SYSTEM script (catalogue or remediation)"
	$file = Get-ChildItem -LiteralPath $scripts -Filter '*.ps1' | Where-Object { $_.Name -ieq $userName } | Select-Object -First 1
	Assert-True ([bool]$file) "UserScript exists: $userName"
	if (-not $file) { continue }
	$info = Get-ScriptInfo $file.Name
	Assert-True ($info.HeaderContext -ceq 'User') "UserScript $($file.Name) declares 'Context : User' in its header (found '$($info.HeaderContext)')"
	Assert-True ($info.MandatoryParameters.Count -eq 0) "UserScript $($file.Name) has no mandatory parameter (found: $($info.MandatoryParameters -join ', '))"
}

# --- User scripts ----------------------------------------------------------------------------------
foreach ($key in $contexts.Keys) {
	if ($contexts[$key] -notcontains 'User' -or $systemScripts -contains $key) { continue }
	$file = Get-ChildItem -LiteralPath $scripts -Filter '*.ps1' | Where-Object { $_.Name -ieq $key } | Select-Object -First 1
	if (-not $file) { continue }
	$info = Get-ScriptInfo $file.Name
	Assert-True ($info.HeaderContext -cne 'System') "User script $($file.Name) does not declare 'Context : System'"
}

# --- Rebuild of the Windows search (row SearchIndex) ----------------------------------------------------------------------------
# On the whitelist only as the repair of the row: one remediation, a SYSTEM script without mandatory parameters, not in the
# catalogue, part of the code files of the package, hidden and refused on a terminal server, OtherSessions Block, never Settings.
$searchRepairs = @($health.SelectNodes('//Remediation[@Id="SearchIndex"]'))
Assert-True ($searchRepairs.Count -eq 1) "SearchIndex: exactly one remediation (found $($searchRepairs.Count))"
if ($searchRepairs.Count -eq 1) {
	$searchRepair = $searchRepairs[0]
	Assert-True ($searchRepair.GetAttribute('Script') -ceq 'SelfX_Search_ResetIndex.ps1') 'SearchIndex: the remediation runs SelfX_Search_ResetIndex.ps1'
	Assert-True ($searchRepair.GetAttribute('TerminalServer') -ceq 'Hide' -and $searchRepair.GetAttribute('OtherSessions') -ceq 'Block' -and $searchRepair.GetAttribute('When') -ceq 'NotOK' -and $searchRepair.GetAttribute('TimeoutSeconds') -ceq '240') 'SearchIndex: TerminalServer Hide, OtherSessions Block, When NotOK, TimeoutSeconds 240'
	Assert-True (-not $searchRepair.HasAttribute('Settings') -and -not $searchRepair.HasAttribute('UserScript')) 'SearchIndex: never together with Settings or UserScript'
	$searchClassification = @{ 'selfx_search_resetindex.ps1' = [bool](Test-SelfXShownInEnvironment 'TerminalServer' $searchRepair.GetAttribute('TerminalServer')) }
	Assert-True (-not (Test-SelfXRemediationOffered -Mode 'TerminalServer' -Script 'SelfX_Search_ResetIndex.ps1' -Classification $searchClassification)) 'SearchIndex: the repair is not offered on a terminal server'
	Assert-True (Test-SelfXRemediationOffered -Mode 'Client' -Script 'SelfX_Search_ResetIndex.ps1' -Classification $searchClassification) 'SearchIndex: the repair is offered on Windows 11'
}
Assert-True (@($catalog.SelectNodes('//Action[Script="SelfX_Search_ResetIndex.ps1"]')).Count -eq 0) 'SearchIndex: SelfX_Search_ResetIndex.ps1 is no catalogue action (only the repair of the row)'
$searchInfo = Get-ScriptInfo 'SelfX_Search_ResetIndex.ps1'
Assert-True ($searchInfo.HeaderContext -ceq 'System' -and $searchInfo.MandatoryParameters.Count -eq 0) 'SearchIndex: the script declares Context System and has no mandatory parameter'
$packageCommon = [IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\SelfXPackage.Common.ps1'))
Assert-True ($packageCommon.Contains("'Scripts_to_run/SelfX_Search_ResetIndex.ps1'")) 'SearchIndex: the script is a code file of the package (SelfX.Code.json)'

# --- Plain-language texts and search words (26b) -----------------------------------------------------------------------------------
# Every action names a text group (<Plain>) and every repair button of Health_Config.xml has the group and the search words Fix_<Id>.
# en.xml and de.xml must hold all of them. The texts are only displayed; the search words only fill the search (nothing is started).
$languageDocuments = @{}
foreach ($culture in 'en', 'de') {
	$languagePath = Join-Path (Join-Path $SourcesFolder 'Languages') "$culture.xml"
	Assert-True (Test-Path -LiteralPath $languagePath) "Language file $culture.xml exists"
	if (Test-Path -LiteralPath $languagePath) { $languageDocuments[$culture] = [xml][IO.File]::ReadAllText($languagePath) }
}
$groupBySript = @{}
$expectedGroups = New-Object System.Collections.Generic.List[string]
$expectedSearchIds = New-Object System.Collections.Generic.List[string]
foreach ($action in @($catalog.SelectNodes('//Action'))) {
	$id = $action.GetAttribute('Id')
	$plainNodes = @($action.SelectNodes('Plain'))
	Assert-True ($plainNodes.Count -eq 1) "Action $id has exactly one Plain element (found $($plainNodes.Count))"
	if ($plainNodes.Count -ne 1) { continue }
	$group = "$($plainNodes[0].InnerText)".Trim()
	Assert-True ($group -cmatch '^[A-Za-z0-9_]{1,60}$') "Action ${id}: Plain is a text group Id (found '$group')"
	Assert-True (-not $group.StartsWith('Fix_')) "Action ${id}: Plain is not a repair group (Fix_...)"
	$scriptKey = "$($action.Script)$($action.Link)$($action.Settings)".Trim().ToLowerInvariant()
	if (-not $groupBySript.ContainsKey($scriptKey)) { $groupBySript[$scriptKey] = $group }
	Assert-True ($groupBySript[$scriptKey] -ceq $group) "Action ${id}: every entry of $scriptKey uses the same text group (found '$group', expected '$($groupBySript[$scriptKey])')"
	$expectedGroups.Add($group)
	$expectedSearchIds.Add($id)
}
foreach ($remediation in @($health.SelectNodes('//Remediation'))) {
	$fixId = "Fix_$($remediation.GetAttribute('Id'))"
	$expectedGroups.Add($fixId)
	$expectedSearchIds.Add($fixId)
}
foreach ($culture in $languageDocuments.Keys) {
	$languageDocument = $languageDocuments[$culture]
	foreach ($group in @($expectedGroups | Sort-Object -Unique)) {
		$node = $languageDocument.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='$group']")
		Assert-True ($null -ne $node) "$culture.xml has the plain-language text group $group"
		if ($null -eq $node) { continue }
		foreach ($field in 'What', 'Why', 'Keeps', 'Duration', 'Running', 'Success', 'Failure') {
			Assert-True (-not [string]::IsNullOrWhiteSpace("$($node.SelectSingleNode($field).InnerText)")) "$culture.xml group ${group}: $field has a text"
		}
		$loses = $node.SelectSingleNode('Loses')
		Assert-True ($null -ne $loses -and (($loses.GetAttribute('Nothing') -ceq 'true' -and [string]::IsNullOrWhiteSpace($loses.InnerText)) -or ($loses.GetAttribute('Nothing') -ne 'true' -and -not [string]::IsNullOrWhiteSpace($loses.InnerText)))) "$culture.xml group ${group}: Loses has a text, or is empty with Nothing=true"
	}
	foreach ($searchId in @($expectedSearchIds | Sort-Object -Unique)) {
		$words = @($languageDocument.SelectNodes("/SelfX_Language/Catalog/Search/Entry[@Id='$searchId']/Keyword") | ForEach-Object { $_.InnerText })
		Assert-True ($words.Count -ge 6 -and $words.Count -le 40) "$culture.xml search words of ${searchId}: 6 to 40 (found $($words.Count))"
		Assert-True (@($words | ForEach-Object { $_.ToLowerInvariant() } | Sort-Object -Unique).Count -eq $words.Count) "$culture.xml search words of ${searchId} have no duplicates"
		foreach ($word in $words) {
			$problem = Get-SelfXPlainKeywordProblem -Text $word
			Assert-True ($null -eq $problem) "$culture.xml search word of ${searchId} is valid ('$word': $problem)"
		}
	}
	foreach ($entry in @($languageDocument.SelectNodes('/SelfX_Language/Catalog/Search/Entry'))) {
		Assert-True ($expectedSearchIds -ccontains $entry.GetAttribute('Id')) "$culture.xml search entry $($entry.GetAttribute('Id')) belongs to an action or repair button"
	}
	foreach ($key in 'Plain_What_Label', 'Plain_Why_Label', 'Plain_Keeps_Label', 'Plain_Loses_Label', 'Plain_Loses_Nothing', 'Plain_Duration_Label', 'Plain_Phase_Preparing', 'Plain_Phase_Running', 'Plain_Phase_Waiting', 'Plain_Phase_Checking', 'Plain_NoCancel', 'Plain_Result_Success_Title', 'Plain_Result_Failure_Title', 'Plain_Explain_Button', 'Also_For_Label') {
		Assert-True (-not [string]::IsNullOrWhiteSpace("$($languageDocument.SelectSingleNode("/SelfX_Language/UI/$key").InnerText)")) "$culture.xml has the text $key"
	}
}
# Negative examples of the search word validator (the loader and the language file test use the same function)
$badWords = @(
	@('', 'empty'), @('a', 'too short'), @(('x' * 61), 'too long'), @(' Teams', 'leading space'), @("Teams`tstartet", 'control character'),
	@("Teams`nstartet", 'line feed'), @('Teams <b>', 'markup'), @("Tea$([char]0x200B)ms", 'format character'), @("Tea$([char]0xE000)ms", 'private use')
)
foreach ($pair in $badWords) {
	Assert-True ($null -ne (Get-SelfXPlainKeywordProblem -Text $pair[0])) "Search word validator refuses: $($pair[1])"
}
foreach ($goodWord in 'Teams startet nicht', 'kein Ton', 'Q&A', ('x' * 60), "$([char]0x0645)$([char]0x06CC)$([char]0x200C)$([char]0x062E)") {
	Assert-True ($null -eq (Get-SelfXPlainKeywordProblem -Text $goodWord)) "Search word validator accepts: $goodWord"
}

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "FAILED: $($script:errors.Count) of $script:checks checks."
	exit 1
}
Write-Output "PASS: $script:checks checks. Catalogue, Health_Config.xml and the SYSTEM scripts are consistent; nothing was executed."
exit 0
