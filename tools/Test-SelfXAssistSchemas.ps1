<#
.SYNOPSIS
    Tests the JSON schemas of the AI gateway contract (docs\schemas) and the examples of the gateway requirements.

.DESCRIPTION
    Read only: loads docs\schemas\selfx_analyze_v1.input.json, selfx_analyze_v1.output.json and
    selfx_report_outcome_v1.input.json as JSON and checks them with a small validator of its own (the keywords of JSON Schema
    2020-12 that the files use; an unknown keyword fails the test). Nothing on the device is changed, nothing is sent.
    Checks:
      - static: the files parse, are plain ASCII, name JSON Schema 2020-12, have an object as root, use no $ref and no
        x-mcp-header, use only supported keywords, every object with properties has additionalProperties = false;
      - contract: aiGenerated (const true) and answerSource are required in the result, generator is optional; the patterns and
        limits are the ones of the client (actionId, sources by kind, Web source as host name only, generator, lengths, counts);
      - examples: every json block of docs\Assist-Gateway-Requirements.md and docs\de\Assist-Gateway-Anforderungen.md is valid
        against its schema (the examples of the concept 6.1, 6.2, 6.3 and 6.6), both documents have the same examples (three
        requests with the follow-up call, two results with the question, one outcome);
      - request: exactly the required blocks, the eight optional device blocks, history as object (actions, healthIssues),
        followUp; size at most 16 KB and at most 8 levels of data; follow-up questions: count, IDs, lengths, number of answers;
      - negative cases: missing or false aiGenerated, unknown or missing answerSource, case-changed field names, invalid generator,
        Web source with scheme, path, port or credentials, too many sources, KnowledgeBase or Web without source, foreign fields,
        too long texts, control characters (C0, C1, line separators, direction marks), final line breaks, Pseudonymized with identity, Identified without identity, FailedAction without ID,
        duplicate or too many offered actions, outcome with free text;
      - documents: first sentence, placeholder IDs only from 0 and 1, host names only of contoso.com and Microsoft, links in
        docs\Configuration.md (both languages) and both changelogs;
      - in PowerShell 7.4 or newer also Test-Json against the same files (informational when Test-Json cannot read the schema).
    Works in Windows PowerShell 5.1 and PowerShell 7.

.NOTES
    Name    : Test-SelfXAssistSchemas.ps1
    Package : tools
    Context : Build machine / CI (any user)
    Version : 3.1.0
    Exit code: 0 = all tests passed, 1 = at least one failed

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version
#>
$ErrorActionPreference = 'Stop'
$ScriptFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepositoryRoot = Split-Path -Parent $ScriptFolder
$Docs = Join-Path $RepositoryRoot 'docs'
$SchemaFolder = Join-Path $Docs 'schemas'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

$script:Failed = 0
function Assert {
    param([bool]$Condition, [string]$Name)
    if ($Condition) { Write-Host "  PASS $Name" } else { Write-Host "  FAIL $Name" -ForegroundColor Red; $script:Failed++ }
}

# ---------------------------------------------------------------- JSON helpers (case-sensitive member access)
function Get-JsonMember {
    param($Object, [string]$Name)
    foreach ($property in $Object.PSObject.Properties) {
        if ($property.MemberType -eq 'NoteProperty' -and $property.Name -ceq $Name) { return $property }
    }
    return $null
}
function Get-JsonMemberNames {
    param($Object)
    $names = New-Object System.Collections.Generic.List[string]
    foreach ($property in $Object.PSObject.Properties) { if ($property.MemberType -eq 'NoteProperty') { $names.Add($property.Name) } }
    return $names.ToArray()
}
function Get-JsonKind {
    param($Value)
    if ($null -eq $Value) { return 'null' }
    if ($Value -is [bool]) { return 'boolean' }
    if ($Value -is [string]) { return 'string' }
    if ($Value -is [System.Management.Automation.PSCustomObject]) { return 'object' }
    if ($Value -is [System.Collections.IList]) { return 'array' }
    if ($Value -is [int] -or $Value -is [long] -or $Value.GetType().FullName -eq 'System.Numerics.BigInteger' -or $Value -is [byte] -or $Value -is [int16]) { return 'integer' }
    if ($Value -is [double] -or $Value -is [decimal] -or $Value -is [single]) {
        if ([math]::Floor([double]$Value) -eq [double]$Value) { return 'integer' }
        return 'number'
    }
    throw "Unexpected JSON value of type $($Value.GetType().FullName)."
}
function Test-JsonEqual {
    param($Left, $Right)
    $leftKind = Get-JsonKind $Left
    $rightKind = Get-JsonKind $Right
    $numeric = @('integer', 'number')
    if ($leftKind -in $numeric -and $rightKind -in $numeric) { return ([double]$Left -eq [double]$Right) }
    if ($leftKind -ne $rightKind) { return $false }
    switch ($leftKind) {
        'null' { return $true }
        'boolean' { return ($Left -eq $Right) }
        'string' { return ($Left -ceq $Right) }
        default { throw "const and enum with $leftKind values are not supported by this validator." }
    }
}
function Get-CodePointCount {
    param([string]$Text)
    $count = 0
    foreach ($c in $Text.ToCharArray()) { if (-not [char]::IsLowSurrogate($c)) { $count++ } }
    return $count
}
function Test-JsonPattern {
    param([string]$Pattern, [string]$Text)
    # JSON Schema patterns are ECMA-262: '$' at the end matches only at the end of the text. In .NET it also matches before a
    # final line break, so the last '$' is checked as '\z'.
    if ($Pattern.EndsWith('$') -and -not $Pattern.EndsWith('\$')) { $Pattern = $Pattern.Substring(0, $Pattern.Length - 1) + '\z' }
    return [regex]::IsMatch($Text, $Pattern, [Text.RegularExpressions.RegexOptions]::CultureInvariant)
}
function Copy-Json {
    param($Value)
    return (ConvertTo-Json -InputObject $Value -Depth 30 -Compress | ConvertFrom-Json)
}
function Set-JsonMember {
    param($Object, [string]$Name, $Value)
    $existing = Get-JsonMember $Object $Name
    if ($existing) { $Object.PSObject.Properties.Remove($existing.Name) }
    Add-Member -InputObject $Object -NotePropertyName $Name -NotePropertyValue $Value
}
function Remove-JsonMember {
    param($Object, [string]$Name)
    $existing = Get-JsonMember $Object $Name
    if ($existing) { $Object.PSObject.Properties.Remove($existing.Name) }
}

# ---------------------------------------------------------------- validator (subset of JSON Schema 2020-12)
$script:KnownKeywords = @('$schema', 'title', 'description', 'type', 'const', 'enum', 'required', 'properties', 'additionalProperties',
    'items', 'minItems', 'maxItems', 'uniqueItems', 'minLength', 'maxLength', 'pattern', 'minimum', 'maximum', 'minProperties',
    'oneOf', 'anyOf', 'allOf', 'if', 'then', 'else')
$script:Annotations = @('$schema', 'title', 'description')

function Test-SchemaNode {
    param($Schema, $Value, [string]$Path, [System.Collections.Generic.List[string]]$Errors)
    if ($Schema -is [bool]) {
        if (-not $Schema) { $Errors.Add("${Path}: no value allowed") }
        return
    }
    $kind = Get-JsonKind $Value
    foreach ($keyword in (Get-JsonMemberNames $Schema)) {
        $rule = (Get-JsonMember $Schema $keyword).Value
        if ($keyword -cnotin $script:KnownKeywords) { $Errors.Add("${Path}: unsupported keyword '$keyword'"); continue }
        if ($keyword -cin $script:Annotations -or $keyword -ceq 'then' -or $keyword -ceq 'else') { continue }
        if ($keyword -ceq 'type') {
            $types = @($rule)
            if (-not ($kind -in $types -or ($kind -eq 'integer' -and 'number' -in $types))) { $Errors.Add("${Path}: type $kind, expected $($types -join ' or ')") }
        }
        elseif ($keyword -ceq 'const') {
            if (-not (Test-JsonEqual $Value $rule)) { $Errors.Add("${Path}: not the constant value") }
        }
        elseif ($keyword -ceq 'enum') {
            $found = $false
            foreach ($item in @($rule)) { if (Test-JsonEqual $Value $item) { $found = $true; break } }
            if (-not $found) { $Errors.Add("${Path}: value not in the list") }
        }
        elseif ($keyword -ceq 'required') {
            if ($kind -eq 'object') { foreach ($name in @($rule)) { if (-not (Get-JsonMember $Value $name)) { $Errors.Add("${Path}: '$name' is missing") } } }
        }
        elseif ($keyword -ceq 'properties') {
            if ($kind -eq 'object') {
                foreach ($name in (Get-JsonMemberNames $rule)) {
                    $member = Get-JsonMember $Value $name
                    if ($member) { Test-SchemaNode -Schema (Get-JsonMember $rule $name).Value -Value $member.Value -Path "$Path.$name" -Errors $Errors }
                }
            }
        }
        elseif ($keyword -ceq 'additionalProperties') {
            if ($kind -eq 'object') {
                $declared = @()
                $properties = Get-JsonMember $Schema 'properties'
                if ($properties) { $declared = @(Get-JsonMemberNames $properties.Value) }
                foreach ($name in (Get-JsonMemberNames $Value)) {
                    if ($name -cin $declared) { continue }
                    if ($rule -is [bool]) { if (-not $rule) { $Errors.Add("${Path}: unknown field '$name'") } }
                    else { Test-SchemaNode -Schema $rule -Value (Get-JsonMember $Value $name).Value -Path "$Path.$name" -Errors $Errors }
                }
            }
        }
        elseif ($keyword -ceq 'items') {
            if ($kind -eq 'array') { for ($i = 0; $i -lt $Value.Count; $i++) { Test-SchemaNode -Schema $rule -Value $Value[$i] -Path "$Path[$i]" -Errors $Errors } }
        }
        elseif ($keyword -ceq 'minItems') { if ($kind -eq 'array' -and $Value.Count -lt $rule) { $Errors.Add("${Path}: fewer than $rule items") } }
        elseif ($keyword -ceq 'maxItems') { if ($kind -eq 'array' -and $Value.Count -gt $rule) { $Errors.Add("${Path}: more than $rule items") } }
        elseif ($keyword -ceq 'uniqueItems') {
            if ($kind -eq 'array' -and $rule) {
                for ($i = 0; $i -lt $Value.Count; $i++) { for ($j = $i + 1; $j -lt $Value.Count; $j++) { if (Test-JsonEqual $Value[$i] $Value[$j]) { $Errors.Add("${Path}: item $j repeats item $i") } } }
            }
        }
        elseif ($keyword -ceq 'minLength') { if ($kind -eq 'string' -and (Get-CodePointCount $Value) -lt $rule) { $Errors.Add("${Path}: shorter than $rule") } }
        elseif ($keyword -ceq 'maxLength') { if ($kind -eq 'string' -and (Get-CodePointCount $Value) -gt $rule) { $Errors.Add("${Path}: longer than $rule") } }
        elseif ($keyword -ceq 'pattern') { if ($kind -eq 'string' -and -not (Test-JsonPattern $rule $Value)) { $Errors.Add("${Path}: does not match the pattern") } }
        elseif ($keyword -ceq 'minimum') { if ($kind -in 'integer', 'number' -and [double]$Value -lt [double]$rule) { $Errors.Add("${Path}: below $rule") } }
        elseif ($keyword -ceq 'maximum') { if ($kind -in 'integer', 'number' -and [double]$Value -gt [double]$rule) { $Errors.Add("${Path}: above $rule") } }
        elseif ($keyword -ceq 'minProperties') { if ($kind -eq 'object' -and (Get-JsonMemberNames $Value).Count -lt $rule) { $Errors.Add("${Path}: fewer than $rule fields") } }
        elseif ($keyword -ceq 'oneOf' -or $keyword -ceq 'anyOf') {
            $passed = 0
            foreach ($branch in @($rule)) {
                $branchErrors = New-Object System.Collections.Generic.List[string]
                Test-SchemaNode -Schema $branch -Value $Value -Path $Path -Errors $branchErrors
                if ($branchErrors.Count -eq 0) { $passed++ }
            }
            if ($keyword -ceq 'oneOf' -and $passed -ne 1) { $Errors.Add("${Path}: matches $passed of the oneOf branches, expected 1") }
            if ($keyword -ceq 'anyOf' -and $passed -lt 1) { $Errors.Add("${Path}: matches none of the anyOf branches") }
        }
        elseif ($keyword -ceq 'allOf') {
            foreach ($branch in @($rule)) { Test-SchemaNode -Schema $branch -Value $Value -Path $Path -Errors $Errors }
        }
        elseif ($keyword -ceq 'if') {
            $conditionErrors = New-Object System.Collections.Generic.List[string]
            Test-SchemaNode -Schema $rule -Value $Value -Path $Path -Errors $conditionErrors
            $branch = if ($conditionErrors.Count -eq 0) { Get-JsonMember $Schema 'then' } else { Get-JsonMember $Schema 'else' }
            if ($branch) { Test-SchemaNode -Schema $branch.Value -Value $Value -Path $Path -Errors $Errors }
        }
    }
}
function Get-SchemaErrors {
    param($Schema, $Value)
    $errors = New-Object System.Collections.Generic.List[string]
    Test-SchemaNode -Schema $Schema -Value $Value -Path '$' -Errors $errors
    return , $errors
}
function Test-Valid {
    param($Schema, $Value)
    return ((Get-SchemaErrors $Schema $Value).Count -eq 0)
}
# All sub-schemas of a schema (for the static checks).
function Get-SchemaNodes {
    param($Schema, [System.Collections.Generic.List[object]]$Nodes)
    if ($null -eq $Schema -or $Schema -is [bool]) { return }
    $Nodes.Add($Schema)
    $properties = Get-JsonMember $Schema 'properties'
    if ($properties) { foreach ($name in (Get-JsonMemberNames $properties.Value)) { Get-SchemaNodes -Schema (Get-JsonMember $properties.Value $name).Value -Nodes $Nodes } }
    foreach ($keyword in 'items', 'additionalProperties', 'if', 'then', 'else') {
        $member = Get-JsonMember $Schema $keyword
        if ($member) { Get-SchemaNodes -Schema $member.Value -Nodes $Nodes }
    }
    foreach ($keyword in 'oneOf', 'anyOf', 'allOf') {
        $member = Get-JsonMember $Schema $keyword
        if ($member) { foreach ($branch in @($member.Value)) { Get-SchemaNodes -Schema $branch -Nodes $Nodes } }
    }
}

# Levels of data (objects and arrays) that a schema describes: the measure of the 8-level limit of the client, not the
# nesting of the schema document.
function Get-SchemaDataDepth {
    param($Schema)
    if ($null -eq $Schema -or $Schema -is [bool]) { return 0 }
    $depth = 0
    $properties = Get-JsonMember $Schema 'properties'
    if ($properties) {
        $inner = 0
        foreach ($name in (Get-JsonMemberNames $properties.Value)) { $d = Get-SchemaDataDepth (Get-JsonMember $properties.Value $name).Value; if ($d -gt $inner) { $inner = $d } }
        $depth = 1 + $inner
    }
    $items = Get-JsonMember $Schema 'items'
    if ($items) { $d = 1 + (Get-SchemaDataDepth $items.Value); if ($d -gt $depth) { $depth = $d } }
    foreach ($keyword in 'oneOf', 'anyOf', 'allOf') {
        $member = Get-JsonMember $Schema $keyword
        if ($member) { foreach ($branch in @($member.Value)) { $d = Get-SchemaDataDepth $branch; if ($d -gt $depth) { $depth = $d } } }
    }
    $type = Get-JsonMember $Schema 'type'
    if ($depth -eq 0 -and $type -and (@($type.Value) | Where-Object { $_ -in 'object', 'array' })) { $depth = 1 }
    return $depth
}

# ---------------------------------------------------------------- the schema files
$files = [ordered]@{
    AnalyzeInput  = 'selfx_analyze_v1.input.json'
    AnalyzeOutput = 'selfx_analyze_v1.output.json'
    OutcomeInput  = 'selfx_report_outcome_v1.input.json'
}
$texts = @{}
$schemas = @{}
Write-Host 'Schema files'
foreach ($key in @($files.Keys)) {
    $path = Join-Path $SchemaFolder $files[$key]
    Assert (Test-Path -LiteralPath $path -PathType Leaf) "$($files[$key]) exists"
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { continue }
    $bytes = [IO.File]::ReadAllBytes($path)
    Assert (@($bytes | Where-Object { $_ -gt 127 }).Count -eq 0) "$($files[$key]) is plain ASCII (no byte order mark)"
    $texts[$key] = $Utf8.GetString($bytes)
    $parsed = $null
    try { $parsed = ConvertFrom-Json -InputObject $texts[$key] } catch { $parsed = $null }
    Assert ($null -ne $parsed) "$($files[$key]) is valid JSON"
    if ($null -eq $parsed) { continue }
    $schemas[$key] = $parsed
    Assert ($bytes.Length -le 16384) "$($files[$key]) is at most 16 KB ($($bytes.Length) bytes)"
    $dataDepth = Get-SchemaDataDepth $parsed
    Assert ($dataDepth -ge 1 -and $dataDepth -le 8) "$($files[$key]) describes at most 8 levels of data ($dataDepth)"
    Assert ((Get-JsonMember $parsed '$schema').Value -ceq 'https://json-schema.org/draft/2020-12/schema') "$($files[$key]) names JSON Schema 2020-12"
    Assert ((Get-JsonMember $parsed 'type').Value -ceq 'object' -and (Get-JsonMember $parsed 'additionalProperties').Value -eq $false) "$($files[$key]): the root is an object without unknown fields (MCP needs an object as inputSchema)"
    Assert (-not ($texts[$key] -match '"\$ref"|"\$dynamicRef"|"\$id"|x-mcp-header')) "$($files[$key]): no `$ref, `$dynamicRef, `$id and no x-mcp-header"
    $nodes = New-Object System.Collections.Generic.List[object]
    Get-SchemaNodes -Schema $parsed -Nodes $nodes
    $unknown = @(foreach ($node in $nodes) { foreach ($name in (Get-JsonMemberNames $node)) { if ($name -cnotin $script:KnownKeywords) { $name } } })
    Assert ($unknown.Count -eq 0) "$($files[$key]): only keywords this test can check ($($unknown -join ', '))"
    $open = @(foreach ($node in $nodes) {
            $type = Get-JsonMember $node 'type'
            if ((Get-JsonMember $node 'properties') -and $type -and 'object' -in @($type.Value) -and (Get-JsonMember $node 'additionalProperties').Value -ne $false) { $node }
        })
    Assert ($open.Count -eq 0) "$($files[$key]): every object with properties refuses unknown fields ($($open.Count) open)"
}
if ($schemas.Count -ne 3) { Write-Host "FAILED: the schema files could not be read." -ForegroundColor Red; exit 1 }
$in = $schemas.AnalyzeInput
$out = $schemas.AnalyzeOutput
$outcome = $schemas.OutcomeInput

# ---------------------------------------------------------------- contract (same rules as the client)
Write-Host 'Contract'
$patternActionId = '^[A-Za-z0-9_.-]{1,64}$'
$patternReference = '^[A-Za-z0-9_.-]{1,32}$'
$patternHost = '^(?=.{1,253}$)[a-z0-9-]{1,63}(\.[a-z0-9-]{1,63})+$'
$patternGenerator = '^[\p{L}\p{N} ._:/()-]{1,60}$'
$patternFollowUpId = '^[a-z0-9_]{1,32}$'
$patternText = '^[^\u0000-\u001F\u007F-\u009F\u061C\u200E\u200F\u2028\u2029\u202A-\u202E\u2066-\u2069]*$'
$patternGuid = '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
function Get-SchemaAt {
    param($Schema, [string[]]$Path)
    $node = $Schema
    foreach ($step in $Path) {
        if ($step -match '^\d+$') { $node = @($node)[[int]$step] } else { $member = Get-JsonMember $node $step; if (-not $member) { return $null }; $node = $member.Value }
    }
    return $node
}
$required = @((Get-JsonMember $out 'required').Value)
Assert ('aiGenerated' -cin $required -and 'answerSource' -cin $required) 'aiGenerated and answerSource are required in the result'
Assert ('generator' -cnotin $required -and $null -ne (Get-SchemaAt $out 'properties', 'generator')) 'generator is optional in the result'
Assert ((Get-SchemaAt $out 'properties', 'aiGenerated', 'const') -eq $true -and (Get-SchemaAt $out 'properties', 'aiGenerated', 'type') -ceq 'boolean') 'aiGenerated must be true'
Assert ((@(Get-SchemaAt $out 'properties', 'answerSource', 'enum') -join ',') -ceq 'KnowledgeBase,Web,Mixed,Model') 'answerSource: KnowledgeBase, Web, Mixed, Model'
Assert ((Get-SchemaAt $out 'properties', 'generator', 'properties', 'service', 'pattern') -ceq $patternGenerator -and (Get-SchemaAt $out 'properties', 'generator', 'properties', 'model', 'pattern') -ceq $patternGenerator) 'generator: pattern of the client'
Assert ((Get-SchemaAt $out 'properties', 'generator', 'properties', 'service', 'maxLength') -eq 40 -and (Get-SchemaAt $out 'properties', 'generator', 'properties', 'model', 'maxLength') -eq 60) 'generator: service at most 40, model at most 60 characters'
Assert ((Get-SchemaAt $out 'properties', 'sources', 'maxItems') -eq 5) 'at most 5 sources'
Assert ((@(Get-SchemaAt $out 'properties', 'sources', 'items', 'oneOf', '0', 'properties', 'kind', 'enum') -join ',') -ceq 'KnowledgeBase,Document' -and (Get-SchemaAt $out 'properties', 'sources', 'items', 'oneOf', '0', 'properties', 'reference', 'pattern') -ceq $patternReference) 'KnowledgeBase and Document: reference pattern of the client'
Assert ((Get-SchemaAt $out 'properties', 'sources', 'items', 'oneOf', '1', 'properties', 'kind', 'const') -ceq 'Web' -and (Get-SchemaAt $out 'properties', 'sources', 'items', 'oneOf', '1', 'properties', 'reference', 'pattern') -ceq $patternHost) 'Web: host name pattern of the client'
Assert ((Get-SchemaAt $out 'properties', 'sources', 'items', 'oneOf', '0', 'properties', 'title', 'maxLength') -eq 120) 'source title at most 120 characters'
Assert ((Get-SchemaAt $out 'properties', 'suggestedActions', 'maxItems') -eq 3 -and (Get-SchemaAt $out 'properties', 'suggestedActions', 'items', 'properties', 'actionId', 'pattern') -ceq $patternActionId) 'at most 3 suggestions with the actionId pattern of the client'
Assert ((Get-SchemaAt $out 'properties', 'summary', 'maxLength') -eq 600 -and (Get-SchemaAt $out 'properties', 'steps', 'maxItems') -eq 5 -and (Get-SchemaAt $out 'properties', 'steps', 'items', 'maxLength') -eq 200) 'summary 600, at most 5 steps of 200 characters'
Assert ((Get-SchemaAt $out 'properties', 'ticketHint', 'maxLength') -eq 500 -and (Get-SchemaAt $out 'properties', 'suggestedActions', 'items', 'properties', 'reason', 'maxLength') -eq 200) 'ticketHint 500, reason 200 characters'
Assert ((Get-SchemaAt $in 'properties', 'catalog', 'properties', 'offeredActionIds', 'items', 'pattern') -ceq $patternActionId -and (Get-SchemaAt $in 'properties', 'history', 'properties', 'actions', 'items', 'properties', 'actionId', 'pattern') -ceq $patternActionId -and (Get-SchemaAt $in 'properties', 'problem', 'properties', 'failedActionId', 'pattern') -ceq $patternActionId -and (Get-SchemaAt $outcome 'properties', 'executedActions', 'items', 'properties', 'actionId', 'pattern') -ceq $patternActionId) 'the same actionId pattern in request, history and outcome'
Assert ((Get-SchemaAt $in 'properties', 'catalog', 'properties', 'offeredActionIds', 'maxItems') -eq 100) 'at most 100 offered actions'
Assert ((Get-SchemaAt $in 'properties', 'requestId', 'pattern') -ceq $patternGuid -and (Get-SchemaAt $out 'properties', 'analysisId', 'pattern') -ceq $patternGuid -and (Get-SchemaAt $outcome 'properties', 'analysisId', 'pattern') -ceq $patternGuid) 'requestId and analysisId are GUIDs'
Assert ((@(Get-SchemaAt $in 'properties', 'dataMode', 'enum') -join ',') -ceq 'Pseudonymized,Identified') 'dataMode: Pseudonymized, Identified'
$textFields = @(
    @($out, @('properties', 'summary')), @($out, @('properties', 'steps', 'items')), @($out, @('properties', 'suggestedActions', 'items', 'properties', 'reason')),
    @($out, @('properties', 'sources', 'items', 'oneOf', '0', 'properties', 'title')), @($out, @('properties', 'sources', 'items', 'oneOf', '1', 'properties', 'title')),
    @($out, @('properties', 'ticketHint')), @($in, @('properties', 'problem', 'properties', 'description')),
    @($in, @('properties', 'device', 'properties', 'health', 'items', 'properties', 'detail')), @($in, @('properties', 'device', 'properties', 'apps', 'items', 'properties', 'name')),
    @($out, @('properties', 'followUpQuestions', 'items', 'properties', 'text')), @($out, @('properties', 'followUpQuestions', 'items', 'properties', 'answers', 'items', 'properties', 'text')))
$wrongText = @($textFields | Where-Object { (Get-SchemaAt $_[0] $_[1] | ForEach-Object { (Get-JsonMember $_ 'pattern').Value }) -cne $patternText })
Assert ($wrongText.Count -eq 0) "every displayed text uses the text pattern without control and direction characters ($($wrongText.Count) different)"
Assert ((@((Get-JsonMember $outcome 'properties').Value | ForEach-Object { Get-JsonMemberNames $_ }) -join ',') -ceq 'schemaVersion,analysisId,helped,executedActions,escalatedToTicket') 'the outcome has no field for free text or device data'
Assert ((@((Get-JsonMember $in 'required').Value) -join ',') -ceq 'schemaVersion,requestId,client,dataMode,identity,problem,history,catalog') 'request: exactly the required blocks of the concept (device and followUp optional)'
Assert ((@(Get-JsonMemberNames (Get-SchemaAt $in 'properties', 'device', 'properties')) -join ',') -ceq 'windows,uptimeDays,disks,health,security,network,apps,updates') 'request: the eight optional device blocks of the concept'
Assert ((@((Get-SchemaAt $in 'properties', 'history', 'required')) -join ',') -ceq 'actions,healthIssues' -and (Get-SchemaAt $in 'properties', 'history', 'type') -ceq 'object') 'history is an object with actions and healthIssues'
Assert ((Get-SchemaAt $in 'properties', 'history', 'properties', 'actions', 'maxItems') -eq 10 -and (Get-SchemaAt $in 'properties', 'history', 'properties', 'healthIssues', 'maxItems') -eq 5) 'history: at most 10 actions and 5 health issues'
Assert ((@(Get-SchemaAt $in 'properties', 'history', 'properties', 'actions', 'items', 'properties', 'result', 'enum') -join ',') -ceq 'Success,Failed,Cancelled' -and (@(Get-SchemaAt $in 'properties', 'history', 'properties', 'actions', 'items', 'properties', 'origin', 'enum') -join ',') -ceq 'User,AiSuggestion') 'history.actions: result Success/Failed/Cancelled, origin User/AiSuggestion'
Assert ((Get-SchemaAt $in 'properties', 'history', 'properties', 'actions', 'items', 'properties', 'minutesAgo', 'maximum') -eq 10080 -and (Get-SchemaAt $in 'properties', 'history', 'properties', 'healthIssues', 'items', 'properties', 'minutesAgo', 'maximum') -eq 10080) 'history: minutesAgo at most 10080 (7 days)'
Assert ((Get-SchemaAt $in 'properties', 'followUp', 'properties', 'answers', 'maxItems') -eq 3 -and (Get-SchemaAt $in 'properties', 'followUp', 'properties', 'answers', 'items', 'properties', 'questionId', 'pattern') -ceq $patternFollowUpId -and (Get-SchemaAt $in 'properties', 'followUp', 'properties', 'answers', 'items', 'properties', 'answerId', 'pattern') -ceq $patternFollowUpId) 'followUp: at most 3 answers with the ID pattern of the client'
Assert ('followUpQuestions' -cnotin $required -and (Get-SchemaAt $out 'properties', 'followUpQuestions', 'maxItems') -eq 3) 'followUpQuestions optional, at most 3'
Assert ((Get-SchemaAt $out 'properties', 'followUpQuestions', 'items', 'properties', 'id', 'pattern') -ceq $patternFollowUpId -and (Get-SchemaAt $out 'properties', 'followUpQuestions', 'items', 'properties', 'text', 'maxLength') -eq 150) 'question: ID pattern, text at most 150 characters'
Assert ((Get-SchemaAt $out 'properties', 'followUpQuestions', 'items', 'properties', 'answers', 'minItems') -eq 2 -and (Get-SchemaAt $out 'properties', 'followUpQuestions', 'items', 'properties', 'answers', 'maxItems') -eq 4 -and (Get-SchemaAt $out 'properties', 'followUpQuestions', 'items', 'properties', 'answers', 'items', 'properties', 'id', 'pattern') -ceq $patternFollowUpId -and (Get-SchemaAt $out 'properties', 'followUpQuestions', 'items', 'properties', 'answers', 'items', 'properties', 'text', 'maxLength') -eq 40) 'answers: 2 to 4, ID pattern, text at most 40 characters'
Assert ($null -eq (Get-SchemaAt $out 'properties', 'knowledgeRefs')) 'no knowledgeRefs (replaced by sources)'

# ---------------------------------------------------------------- examples of the documents
Write-Host 'Examples of the documents'
$docEn = Join-Path $Docs 'Assist-Gateway-Requirements.md'
$docDe = Join-Path (Join-Path $Docs 'de') 'Assist-Gateway-Anforderungen.md'
$examples = @{}
foreach ($doc in @($docEn, $docDe)) {
    $name = $doc.Substring($RepositoryRoot.Length + 1)
    Assert (Test-Path -LiteralPath $doc -PathType Leaf) "$name exists"
    if (-not (Test-Path -LiteralPath $doc -PathType Leaf)) { continue }
    $text = [IO.File]::ReadAllText($doc, $Utf8)
    $blocks = @([regex]::Matches($text, '(?s)```json\r?\n(.*?)```') | ForEach-Object { $_.Groups[1].Value.Trim() })
    $examples[$doc] = $blocks
    $counts = @{ AnalyzeInput = 0; AnalyzeOutput = 0; OutcomeInput = 0 }
    $index = 0
    foreach ($block in $blocks) {
        $index++
        $value = $null
        try { $value = ConvertFrom-Json -InputObject $block } catch { $value = $null }
        Assert ($null -ne $value) "${name}: json block $index is valid JSON"
        if ($null -eq $value) { continue }
        $key = if (Get-JsonMember $value 'problem') { 'AnalyzeInput' } elseif (Get-JsonMember $value 'helped') { 'OutcomeInput' } else { 'AnalyzeOutput' }
        $counts[$key]++
        $errors = Get-SchemaErrors $schemas[$key] $value
        Assert ($errors.Count -eq 0) "${name}: json block $index is valid against $($files[$key]) ($($errors -join '; '))"
        if ($key -eq 'AnalyzeInput') { Assert ($Utf8.GetByteCount((ConvertTo-Json -InputObject $value -Depth 30 -Compress)) -le 16384) "${name}: json block $index is at most 16 KB" }
    }
    Assert ($counts.AnalyzeInput -eq 3 -and $counts.AnalyzeOutput -eq 2 -and $counts.OutcomeInput -eq 1) "${name}: three requests (with the follow-up call), two results (with the question), one outcome"
}
if ($examples.Count -eq 2) { Assert ((@($examples[$docEn]) -join "`n") -ceq (@($examples[$docDe]) -join "`n")) 'both documents have the same examples' }

# Base values for the negative cases: the examples of the English document (the examples of the concept).
$base = @{}
foreach ($block in @($examples[$docEn])) {
    $value = ConvertFrom-Json -InputObject $block
    if (Get-JsonMember $value 'followUp') { $base.FollowUpCall = $value }
    elseif (Get-JsonMember $value 'problem') { if ((Get-JsonMember $value 'dataMode').Value -ceq 'Pseudonymized') { $base.Pseudo = $value } else { $base.Identified = $value } }
    elseif (Get-JsonMember $value 'helped') { $base.Outcome = $value }
    elseif (@($value.followUpQuestions).Count -gt 0) { $base.Question = $value }
    else { $base.Result = $value }
}
if ($base.Count -ne 6) { Write-Host "FAILED: the examples of $docEn are missing." -ForegroundColor Red; exit 1 }

# ---------------------------------------------------------------- result: positive and negative cases
Write-Host 'Result (selfx_analyze_v1.output.json)'
function Test-ResultCase {
    param([scriptblock]$Change, [bool]$Expected, [string]$Name)
    $value = Copy-Json $base.Result
    & $Change $value
    $errors = Get-SchemaErrors $out $value
    Assert (($errors.Count -eq 0) -eq $Expected) "$Name ($(if ($errors.Count) { $errors -join '; ' } else { 'valid' }))"
}
Test-ResultCase { param($v) } $true 'the example is valid'
Test-ResultCase { param($v) Remove-JsonMember $v 'generator' } $true 'without generator: valid'
Test-ResultCase { param($v) Set-JsonMember $v 'answerSource' 'Model'; Set-JsonMember $v 'sources' @() } $true 'Model without sources: valid'
Test-ResultCase { param($v) Set-JsonMember $v 'answerSource' 'Model'; Remove-JsonMember $v 'sources' } $true 'Model without the field sources: valid'
Test-ResultCase { param($v) Remove-JsonMember $v 'steps'; Remove-JsonMember $v 'suggestedActions'; Remove-JsonMember $v 'escalate'; Remove-JsonMember $v 'ticketHint'; Remove-JsonMember $v 'confidence' } $true 'only the required fields: valid'
Test-ResultCase { param($v) Set-JsonMember $v 'generator' ([pscustomobject]@{ service = 'Gateway (Rechenzentrum)'; model = 'example-model:7b/q4' }) } $true 'generator with letters, digits, space and ._:/()-: valid'
Test-ResultCase { param($v) Remove-JsonMember $v 'aiGenerated' } $false 'aiGenerated missing: refused'
Test-ResultCase { param($v) Set-JsonMember $v 'aiGenerated' $false } $false 'aiGenerated false: refused'
Test-ResultCase { param($v) Set-JsonMember $v 'aiGenerated' 'true' } $false 'aiGenerated as text: refused'
Test-ResultCase { param($v) Remove-JsonMember $v 'aiGenerated'; Set-JsonMember $v 'AiGenerated' $true } $false 'AiGenerated (other case) instead of aiGenerated: refused'
Test-ResultCase { param($v) Remove-JsonMember $v 'answerSource' } $false 'answerSource missing: refused'
Test-ResultCase { param($v) Set-JsonMember $v 'answerSource' 'Guess' } $false 'unknown answerSource: refused'
Test-ResultCase { param($v) Set-JsonMember $v 'answerSource' 'model' } $false 'answerSource in other case: refused'
Test-ResultCase { param($v) Set-JsonMember $v 'answerSource' 'KnowledgeBase'; Set-JsonMember $v 'sources' @() } $false 'KnowledgeBase without a source: refused'
Test-ResultCase { param($v) Set-JsonMember $v 'answerSource' 'Web'; Remove-JsonMember $v 'sources' } $false 'Web without the field sources: refused'
Test-ResultCase { param($v) Set-JsonMember $v 'schemaVersion' 2 } $false 'schemaVersion 2: refused'
Test-ResultCase { param($v) Set-JsonMember $v 'analysisId' 'a7c0e1f2' } $false 'analysisId not a GUID: refused'
Test-ResultCase { param($v) Set-JsonMember $v 'extra' 'x' } $false 'unknown field: refused'
Test-ResultCase { param($v) $v.generator.service = 'S' * 41 } $false 'generator.service with 41 characters: refused'
Test-ResultCase { param($v) $v.generator.model = 'M' * 61 } $false 'generator.model with 61 characters: refused'
Test-ResultCase { param($v) $v.generator.model = "model`tname" } $false 'generator with a control character: refused'
Test-ResultCase { param($v) $v.generator.model = '<b>model</b>' } $false 'generator with markup: refused'
Test-ResultCase { param($v) $v.generator.model = "model`n" } $false 'generator with a final line break: refused'
Test-ResultCase { param($v) Remove-JsonMember $v.generator 'model' } $false 'generator without model: refused'
Test-ResultCase { param($v) Set-JsonMember $v.generator 'version' '1' } $false 'generator with an unknown field: refused'
Test-ResultCase { param($v) $v.sources[1].reference = 'https://learn.microsoft.com' } $false 'Web source with scheme: refused'
Test-ResultCase { param($v) $v.sources[1].reference = 'learn.microsoft.com/de-de/microsoftteams' } $false 'Web source with path: refused'
Test-ResultCase { param($v) $v.sources[1].reference = 'learn.microsoft.com:443' } $false 'Web source with port: refused'
Test-ResultCase { param($v) $v.sources[1].reference = 'user:pass@learn.microsoft.com' } $false 'Web source with credentials: refused'
Test-ResultCase { param($v) $v.sources[1].reference = 'localhost' } $false 'Web source without a dot: refused'
Test-ResultCase { param($v) $v.sources[1].reference = 'Learn.Microsoft.com' } $false 'Web source with capitals: refused'
Test-ResultCase { param($v) $v.sources[1].reference = ('a' * 63 + '.') * 4 + 'com' } $false 'Web source longer than 253 characters: refused'
Test-ResultCase { param($v) $v.sources[0].reference = 'KB 0123' } $false 'KnowledgeBase reference with a space: refused'
Test-ResultCase { param($v) $v.sources[0].reference = 'K' * 33 } $false 'KnowledgeBase reference with 33 characters: refused'
Test-ResultCase { param($v) $v.sources[0].kind = 'Ticket' } $false 'unknown source kind: refused'
Test-ResultCase { param($v) $v.sources[0].title = 'T' * 121 } $false 'source title with 121 characters: refused'
Test-ResultCase { param($v) Set-JsonMember $v.sources[0] 'url' 'https://kb.contoso.com/0123' } $false 'source with a link field: refused'
Test-ResultCase { param($v) Set-JsonMember $v 'sources' @($v.sources[0], $v.sources[0], $v.sources[0], $v.sources[0], $v.sources[0], $v.sources[0]) } $false 'six sources: refused'
Test-ResultCase { param($v) $v.suggestedActions[0].actionId = 'Teams Reset' } $false 'actionId with a space: refused'
Test-ResultCase { param($v) $v.suggestedActions[0].actionId = '..\Teams_Reset' } $false 'actionId with a path: refused'
Test-ResultCase { param($v) $v.suggestedActions[0].actionId = 'A' * 65 } $false 'actionId with 65 characters: refused'
Test-ResultCase { param($v) $a = $v.suggestedActions[0]; Set-JsonMember $v 'suggestedActions' @($a, $a, $a, $a) } $false 'four suggestions: refused'
Test-ResultCase { param($v) Set-JsonMember $v.suggestedActions[0] 'label' 'Run now' } $false 'suggestion with its own label: refused'
Test-ResultCase { param($v) $v.summary = 'S' * 601 } $false 'summary with 601 characters: refused'
Test-ResultCase { param($v) $v.summary = "Line 1`r`nLine 2" } $false 'summary with a line break: refused'
Test-ResultCase { param($v) $v.summary = "Text $([char]0x202E)txeT" } $false 'summary with a character that changes the reading direction: refused'
Test-ResultCase { param($v) $v.summary = '' } $false 'empty summary: refused'
Test-ResultCase { param($v) $v.summary = "Line 1$([char]0x85)Line 2" } $false 'summary with NEL (C1 line break): refused'
Test-ResultCase { param($v) $v.summary = "Text $([char]0x200F)RLM" } $false 'summary with a right-to-left mark: refused'
Test-ResultCase { param($v) $v.summary = "Line 1$([char]0x2028)Line 2" } $false 'summary with a line separator: refused'
Test-ResultCase { param($v) $v.summary = "Text`n" } $false 'summary with a final line break: refused'
Test-ResultCase { param($v) $v.sources[0].title = "Title$([char]0x9B)31m" } $false 'source title with a C1 control character: refused'
Test-ResultCase { param($v) $v.suggestedActions[0].actionId = "Teams_Reset`n" } $false 'actionId with a final line break: refused'
Test-ResultCase { param($v) $v.analysisId = "$($v.analysisId)`n" } $false 'analysisId with a final line break: refused'
Test-ResultCase { param($v) $v.sources[1].reference = "learn.microsoft.com`n" } $false 'Web source with a final line break: refused'
Test-ResultCase { param($v) Set-JsonMember $v 'steps' @('1', '2', '3', '4', '5', '6') } $false 'six steps: refused'
Test-ResultCase { param($v) $v.steps[0] = 'S' * 201 } $false 'step with 201 characters: refused'
Test-ResultCase { param($v) $v.ticketHint = 'T' * 501 } $false 'ticketHint with 501 characters: refused'
Test-ResultCase { param($v) $v.confidence = 'Certain' } $false 'unknown confidence: refused'
Test-ResultCase { param($v) $v.escalate = 'false' } $false 'escalate as text: refused'

# ---------------------------------------------------------------- follow-up questions (concept 6.6)
Write-Host 'Follow-up questions (selfx_analyze_v1.output.json)'
function Test-QuestionCase {
    param([scriptblock]$Change, [bool]$Expected, [string]$Name)
    $value = Copy-Json $base.Question
    & $Change $value
    $errors = Get-SchemaErrors $out $value
    Assert (($errors.Count -eq 0) -eq $Expected) "$Name ($(if ($errors.Count) { $errors -join '; ' } else { 'valid' }))"
}
Test-QuestionCase { param($v) } $true 'the example with a question (empty summary) is valid'
Test-QuestionCase { param($v) $q = $v.followUpQuestions[0]; Set-JsonMember $v 'followUpQuestions' @($q, $q, $q) } $true 'three questions: valid'
Test-QuestionCase { param($v) $q = $v.followUpQuestions[0]; Set-JsonMember $v 'followUpQuestions' @($q, $q, $q, $q) } $false 'four questions: refused'
Test-QuestionCase { param($v) Set-JsonMember $v.followUpQuestions[0] 'answers' @($v.followUpQuestions[0].answers[0]) } $false 'a question with one answer: refused'
Test-QuestionCase { param($v) $a = $v.followUpQuestions[0].answers[0]; Set-JsonMember $v.followUpQuestions[0] 'answers' @($a, $a, $a, $a, $a) } $false 'a question with five answers: refused'
Test-QuestionCase { param($v) $v.followUpQuestions[0].id = 'Browser' } $false 'question ID with a capital letter: refused'
Test-QuestionCase { param($v) $v.followUpQuestions[0].id = 'q' * 33 } $false 'question ID with 33 characters: refused'
Test-QuestionCase { param($v) $v.followUpQuestions[0].text = 'Q' * 151 } $false 'question text with 151 characters: refused'
Test-QuestionCase { param($v) $v.followUpQuestions[0].text = "Line 1`nLine 2" } $false 'question text with a line break: refused'
Test-QuestionCase { param($v) $v.followUpQuestions[0].answers[0].text = 'A' * 41 } $false 'answer text with 41 characters: refused'
Test-QuestionCase { param($v) $v.followUpQuestions[0].answers[0].id = 'y-es' } $false 'answer ID with a hyphen: refused'
Test-QuestionCase { param($v) Set-JsonMember $v.followUpQuestions[0] 'freeText' $true } $false 'question with free input: refused'
Test-QuestionCase { param($v) Set-JsonMember $v.followUpQuestions[0].answers[0] 'action' 'Teams_Reset' } $false 'answer that carries an action: refused'
Test-QuestionCase { param($v) Set-JsonMember $v 'followUpQuestions' @() } $false 'empty summary without questions: refused'
Test-QuestionCase { param($v) Remove-JsonMember $v 'aiGenerated' } $false 'question without aiGenerated: refused'
Test-QuestionCase { param($v) Set-JsonMember $v 'knowledgeRefs' @('KB-0123') } $false 'knowledgeRefs (old field): refused'

# ---------------------------------------------------------------- request: positive and negative cases
Write-Host 'Request (selfx_analyze_v1.input.json)'
function Test-RequestCase {
    param([string]$From, [scriptblock]$Change, [bool]$Expected, [string]$Name)
    $value = Copy-Json $base[$From]
    & $Change $value
    $errors = Get-SchemaErrors $in $value
    Assert (($errors.Count -eq 0) -eq $Expected) "$Name ($(if ($errors.Count) { $errors -join '; ' } else { 'valid' }))"
}
Test-RequestCase 'Pseudo' { param($v) } $true 'the Pseudonymized example is valid'
Test-RequestCase 'Identified' { param($v) } $true 'the Identified example is valid'
Test-RequestCase 'Pseudo' { param($v) Set-JsonMember $v 'device' ([pscustomobject]@{}); Set-JsonMember $v 'history' ([pscustomobject]@{ actions = @(); healthIssues = @() }) } $true 'empty device facts and history: valid'
Test-RequestCase 'Pseudo' { param($v) Remove-JsonMember $v 'device' } $true 'without device (the gateway asks for no block): valid'
Test-RequestCase 'Pseudo' { param($v) Set-JsonMember $v.device 'updates' ([pscustomobject]@{ pending = @('KB5000001'); rebootPending = $true }) } $true 'block updates with pending KB and restart: valid'
Test-RequestCase 'Pseudo' { param($v) Set-JsonMember $v.device 'browserHistory' @('x') } $false 'unknown device block: refused'
Test-RequestCase 'Pseudo' { param($v) Set-JsonMember $v.device 'pendingUpdates' @('KB5000001') } $false 'old field pendingUpdates outside the block updates: refused'
Test-RequestCase 'Pseudo' { param($v) Remove-JsonMember $v 'history' } $false 'history missing: refused'
Test-RequestCase 'Pseudo' { param($v) Set-JsonMember $v 'history' @($v.history.actions[0]) } $false 'history as a list (old form): refused'
Test-RequestCase 'Pseudo' { param($v) $v.history.actions[0].result = 'Cancelled'; Remove-JsonMember $v.history.actions[0] 'exitCode' } $true 'cancelled action without exit code: valid'
Test-RequestCase 'Pseudo' { param($v) $v.history.actions[0].origin = 'AiSuggestion' } $true 'action started from a suggestion: valid'
Test-RequestCase 'Pseudo' { param($v) $v.history.actions[0].origin = 'Gateway' } $false 'unknown origin: refused'
Test-RequestCase 'Pseudo' { param($v) $v.history.actions[0].minutesAgo = 10081 } $false 'action older than 7 days: refused'
Test-RequestCase 'Pseudo' { param($v) Remove-JsonMember $v.history.actions[0] 'minutesAgo' } $false 'action without minutesAgo: refused'
Test-RequestCase 'Pseudo' { param($v) Set-JsonMember $v.history.actions[0] 'description' 'free text' } $false 'action with free text: refused'
Test-RequestCase 'Pseudo' { param($v) $v.history.healthIssues[0].status = 'OK' } $false 'health issue with status OK: refused'
Test-RequestCase 'Pseudo' { param($v) $i = $v.history.healthIssues[0]; Set-JsonMember $v.history 'healthIssues' @($i, $i, $i, $i, $i, $i) } $false 'six health issues: refused'
Test-RequestCase 'FollowUpCall' { param($v) } $true 'the follow-up call of the document is valid'
Test-RequestCase 'FollowUpCall' { param($v) $v.followUp.answers[0].answerId = 'No' } $false 'follow-up answer ID with a capital letter: refused'
Test-RequestCase 'FollowUpCall' { param($v) $v.followUp.answers[0].answerId = 'free text answer' } $false 'follow-up with free text instead of an ID: refused'
Test-RequestCase 'FollowUpCall' { param($v) $a = $v.followUp.answers[0]; Set-JsonMember $v.followUp 'answers' @($a, $a, $a, $a) } $false 'four follow-up answers: refused'
Test-RequestCase 'FollowUpCall' { param($v) Set-JsonMember $v.followUp 'answers' @() } $false 'follow-up without answers: refused'
Test-RequestCase 'FollowUpCall' { param($v) Remove-JsonMember $v.followUp 'analysisId' } $false 'follow-up without analysisId: refused'
Test-RequestCase 'Pseudo' { param($v) $v.problem.trigger = 'Help'; Remove-JsonMember $v.problem 'failedActionId' } $true 'Help without failedActionId: valid'
Test-RequestCase 'Pseudo' { param($v) Set-JsonMember $v 'identity' ([pscustomobject]@{ computerName = 'PC-0001' }) } $false 'Pseudonymized with identity data: refused'
Test-RequestCase 'Identified' { param($v) Set-JsonMember $v 'identity' $null } $false 'Identified without identity: refused'
Test-RequestCase 'Identified' { param($v) Set-JsonMember $v 'identity' ([pscustomobject]@{}) } $false 'Identified with an empty identity: refused'
Test-RequestCase 'Identified' { param($v) Set-JsonMember $v.identity 'password' 'x' } $false 'identity with an unknown field: refused'
Test-RequestCase 'Identified' { param($v) $v.identity.userPrincipalName = "user1@contoso.com`r`nX-Header: 1" } $false 'UPN with a line break: refused'
Test-RequestCase 'Pseudo' { param($v) Remove-JsonMember $v 'identity' } $false 'identity missing: refused'
Test-RequestCase 'Pseudo' { param($v) $v.dataMode = 'Raw' } $false 'unknown dataMode: refused'
Test-RequestCase 'Pseudo' { param($v) $v.client.audience = 'System' } $false 'unknown audience: refused'
Test-RequestCase 'Pseudo' { param($v) $v.client.product = 'Other' } $false 'other product: refused'
Test-RequestCase 'Pseudo' { param($v) Set-JsonMember $v 'script' 'Get-Process' } $false 'unknown field: refused'
Test-RequestCase 'Pseudo' { param($v) Remove-JsonMember $v.problem 'failedActionId' } $false 'FailedAction without failedActionId: refused'
Test-RequestCase 'Pseudo' { param($v) $v.problem.description = "Teams$([char]0)" } $false 'description with a NUL character: refused'
Test-RequestCase 'Pseudo' { param($v) $v.problem.description = 'D' * 2001 } $false 'description with 2001 characters: refused'
Test-RequestCase 'Pseudo' { param($v) $v.catalog.offeredActionIds = @('Teams_Reset', 'Teams_Reset') } $false 'an offered action twice: refused'
Test-RequestCase 'Pseudo' { param($v) $v.catalog.offeredActionIds = @(1..101 | ForEach-Object { "Action_$_" }) } $false '101 offered actions: refused'
Test-RequestCase 'Pseudo' { param($v) $v.catalog.offeredActionIds = @('C:\Temp\x.ps1') } $false 'offered action with a path: refused'
Test-RequestCase 'Pseudo' { param($v) $h = $v.history.actions[0]; Set-JsonMember $v.history 'actions' @(1..11 | ForEach-Object { $h }) } $false 'eleven history actions: refused'
Test-RequestCase 'Pseudo' { param($v) $v.device.disks[0].usedPercent = 101 } $false 'disk used 101 percent: refused'
Test-RequestCase 'Pseudo' { param($v) $v.device.disks[0].usedPercent = 70.5 } $false 'disk used as a fraction: refused'
Test-RequestCase 'Pseudo' { param($v) $v.device.health[0].status = 'Fine' } $false 'unknown health status: refused'
Test-RequestCase 'Pseudo' { param($v) $v.device.network.proxy = 'http://proxy.contoso.com:8080' } $false 'proxy address in the proxy kind: refused'
Test-RequestCase 'Pseudo' { param($v) Set-JsonMember $v.device 'userName' 'user1' } $false 'unknown device field: refused'
Test-RequestCase 'Pseudo' { param($v) $v.requestId = 'not-a-guid' } $false 'requestId not a GUID: refused'

# ---------------------------------------------------------------- outcome: positive and negative cases
Write-Host 'Outcome (selfx_report_outcome_v1.input.json)'
function Test-OutcomeCase {
    param([scriptblock]$Change, [bool]$Expected, [string]$Name)
    $value = Copy-Json $base.Outcome
    & $Change $value
    $errors = Get-SchemaErrors $outcome $value
    Assert (($errors.Count -eq 0) -eq $Expected) "$Name ($(if ($errors.Count) { $errors -join '; ' } else { 'valid' }))"
}
Test-OutcomeCase { param($v) } $true 'the example is valid'
Test-OutcomeCase { param($v) $v.helped = $false; $v.executedActions = @(); $v.escalatedToTicket = $true } $true 'did not help, no action, ticket: valid'
Test-OutcomeCase { param($v) Set-JsonMember $v 'description' 'free text' } $false 'free text: refused'
Test-OutcomeCase { param($v) Set-JsonMember $v 'device' ([pscustomobject]@{ uptimeDays = 1 }) } $false 'device data: refused'
Test-OutcomeCase { param($v) $v.helped = 'yes' } $false 'helped as text: refused'
Test-OutcomeCase { param($v) Remove-JsonMember $v 'analysisId' } $false 'analysisId missing: refused'
Test-OutcomeCase { param($v) $a = $v.executedActions[0]; Set-JsonMember $v 'executedActions' @($a, $a, $a, $a) } $false 'four executed actions: refused'
Test-OutcomeCase { param($v) $v.executedActions[0].result = 'Unknown' } $false 'unknown result: refused'
Test-OutcomeCase { param($v) Set-JsonMember $v.executedActions[0] 'output' 'text' } $false 'executed action with output: refused'

# ---------------------------------------------------------------- documents
Write-Host 'Documents'
$textEn = [IO.File]::ReadAllText($docEn, $Utf8)
$textDe = [IO.File]::ReadAllText($docDe, $Utf8)
Assert ($textEn.Contains('SelfX delivers only the client; the gateway is built and run by the data centre.')) 'English: the first sentence says that SelfX delivers only the client'
Assert ($textDe.Contains('SelfX liefert nur den Client; das Gateway baut und betreibt das Rechenzentrum.')) 'German: the first sentence says that SelfX delivers only the client'
$all = $textEn + "`n" + $textDe + "`n" + ($texts.Values -join "`n")
$guids = @([regex]::Matches($all, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}') | ForEach-Object { $_.Value } | Where-Object { $_ -notmatch '^[01-]+$' })
Assert ($guids.Count -eq 0) "example IDs only of zeros and ones ($($guids -join ', '))"
$allowedHosts = @('contoso.com', 'microsoft.com', 'microsoftonline.com', 'json-schema.org')
$hosts = @([regex]::Matches($all, '(?i)\b(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+(?:com|net|org|io|de|eu|local|lan|corp|intern|internal)\b') | ForEach-Object { $_.Value.ToLowerInvariant() } | Sort-Object -Unique)
$foreign = @($hosts | Where-Object { $h = $_; -not @($allowedHosts | Where-Object { $h -eq $_ -or $h.EndsWith(".$_") }) })
Assert ($foreign.Count -eq 0) "host names only of contoso.com and Microsoft ($($foreign -join ', '))"
Assert (-not ($textEn -match '(?i)\b(gpt-|llama|mistral|qwen|gemma|phi-|claude|deepseek)')) 'English: no model name'
Assert (-not ($textDe -match '(?i)\b(gpt-|llama|mistral|qwen|gemma|phi-|claude|deepseek)')) 'German: no model name'
$configEn = [IO.File]::ReadAllText((Join-Path $Docs 'Configuration.md'), $Utf8)
$configDe = [IO.File]::ReadAllText((Join-Path (Join-Path $Docs 'de') 'Configuration.md'), $Utf8)
Assert ($configEn.Contains('(Assist-Gateway-Requirements.md)') -and $configEn.Contains('(schemas/)')) 'docs\Configuration.md links the requirements and the schemas'
Assert ($configDe.Contains('(Assist-Gateway-Anforderungen.md)') -and $configDe.Contains('(../schemas/)')) 'docs\de\Configuration.md links the requirements and the schemas'
foreach ($log in 'CHANGELOG.en.md', 'CHANGELOG.md') {
    $logText = [IO.File]::ReadAllText((Join-Path $RepositoryRoot $log), $Utf8)
    Assert ($logText.Contains('docs\schemas') -and $logText.Contains('Test-SelfXAssistSchemas.ps1')) "$log names the schemas and this test"
}

# ---------------------------------------------------------------- second opinion: Test-Json (PowerShell 7.4 or newer)
$testJson = Get-Command -Name Test-Json -ErrorAction SilentlyContinue
if ($testJson -and $PSVersionTable.PSVersion -ge [version]'7.4') {
    Write-Host 'Test-Json (second opinion)'
    $cases = @(
        @{ Schema = 'AnalyzeOutput'; Value = $base.Result; Expected = $true; Name = 'result example' },
        @{ Schema = 'AnalyzeInput'; Value = $base.Pseudo; Expected = $true; Name = 'Pseudonymized request example' },
        @{ Schema = 'AnalyzeInput'; Value = $base.Identified; Expected = $true; Name = 'Identified request example' },
        @{ Schema = 'OutcomeInput'; Value = $base.Outcome; Expected = $true; Name = 'outcome example' },
        @{ Schema = 'AnalyzeOutput'; Value = $base.Question; Expected = $true; Name = 'example with a question' },
        @{ Schema = 'AnalyzeInput'; Value = $base.FollowUpCall; Expected = $true; Name = 'follow-up call example' }
    )
    $noSummary = Copy-Json $base.Question; Set-JsonMember $noSummary 'followUpQuestions' @()
    $cases += @{ Schema = 'AnalyzeOutput'; Value = $noSummary; Expected = $false; Name = 'empty summary without questions' }
    $noMark = Copy-Json $base.Result; Remove-JsonMember $noMark 'aiGenerated'
    $badHost = Copy-Json $base.Result; $badHost.sources[1].reference = 'https://learn.microsoft.com'
    $pseudoIdentity = Copy-Json $base.Pseudo; Set-JsonMember $pseudoIdentity 'identity' ([pscustomobject]@{ computerName = 'PC-0001' })
    $cases += @{ Schema = 'AnalyzeOutput'; Value = $noMark; Expected = $false; Name = 'result without aiGenerated' }
    $cases += @{ Schema = 'AnalyzeOutput'; Value = $badHost; Expected = $false; Name = 'Web source with scheme' }
    $cases += @{ Schema = 'AnalyzeInput'; Value = $pseudoIdentity; Expected = $false; Name = 'Pseudonymized with identity' }
    foreach ($case in $cases) {
        try {
            $json = ConvertTo-Json -InputObject $case.Value -Depth 30
            $result = Test-Json -Json $json -Schema $texts[$case.Schema] -ErrorAction SilentlyContinue
            Assert ([bool]$result -eq $case.Expected) "Test-Json: $($case.Name) ($(if ($case.Expected) { 'valid' } else { 'refused' }))"
        }
        catch {
            Write-Host "  INFO Test-Json could not check '$($case.Name)': $($_.Exception.Message)"
        }
    }
}
else {
    Write-Host 'Test-Json (second opinion): not available in this PowerShell, skipped.'
}

if ($script:Failed) { Write-Host "FAILED: $script:Failed test(s)." -ForegroundColor Red; exit 1 }
Write-Host 'PASS: the gateway schemas follow the contract of the client, and the examples of both documents are valid.'
exit 0
