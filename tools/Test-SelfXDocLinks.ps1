<#
.SYNOPSIS
    Tests that every link between the Markdown files of the repository points to an existing file and anchor.

.DESCRIPTION
    Isolated: reads files only, changes nothing, needs no internet and no Git. Works in Windows PowerShell 5.1 and PowerShell 7.
    Scope: the Markdown files in the root of the repository, below docs\ and in the root of SelfX Service\.
    Checks every relative link [text](target) (images are checked by Test-SelfXDocImages.ps1):
    - the target file or folder exists, spelled exactly like on disk (GitHub is case sensitive, Windows is not);
    - an anchor (#name) exists in the target Markdown file: as a heading (GitHub rules: lower case, punctuation removed,
      spaces become hyphens, repeated headings get -1, -2, ...) or as an explicit <a id="name"> / <a name="name">.
    Links to web addresses (http, https, mailto) are not checked. Examples inside fenced code blocks and inline code are
    not links, with LF and with CRLF line ends. The rules are checked with the repository and with small temporary trees
    that break one rule each.

.NOTES
    Name    : Test-SelfXDocLinks.ps1
    Package : tools
    Context : Build machine / CI (any user)
    Version : 3.1.1
    Exit code: 0 = all tests passed, 1 = at least one failed

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-01  fubu2k               Initial version (rewrite of the documentation, step T).
#>
$ErrorActionPreference = 'Stop'
$ScriptFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepositoryRoot = Split-Path -Parent $ScriptFolder

$script:Failed = 0
function Assert {
    param([bool]$Condition, [string]$Name)
    if ($Condition) { Write-Host "  PASS $Name" } else { Write-Host "  FAIL $Name" -ForegroundColor Red; $script:Failed++ }
}

# Removes fenced code blocks and inline code: examples there are not links and not headings.
function Remove-SelfXMarkdownCode {
    param([string]$Text)
    # Line ends are made LF first: with (?m) .NET matches $ only before LF, so a CRLF fence line would never close.
    $Text = $Text.Replace("`r`n", "`n")
    $Text = [regex]::Replace($Text, '(?ms)^[ \t]*(```|~~~).*?^[ \t]*\1[ \t]*$', '')
    return [regex]::Replace($Text, '`[^`\r\n]*`', '``')
}

# Anchors of one Markdown file, as GitHub creates them, plus explicit <a id> / <a name>.
function Get-SelfXMarkdownAnchor {
    param([Parameter(Mandatory = $true)][string]$Path)
    $raw = [IO.File]::ReadAllText($Path).Replace("`r`n", "`n")
    $anchors = @{}
    foreach ($m in [regex]::Matches($raw, '<a\s+(?:id|name)\s*=\s*["''](?<v>[^"'']+)["'']')) { $anchors[$m.Groups['v'].Value] = $true }
    $text = [regex]::Replace($raw, '(?ms)^[ \t]*(```|~~~).*?^[ \t]*\1[ \t]*$', '')
    $seen = @{}
    foreach ($m in [regex]::Matches($text, '(?m)^[ ]{0,3}#{1,6}[ \t]+(?<h>.+?)[ \t]*#*[ \t]*$')) {
        $heading = $m.Groups['h'].Value
        $heading = [regex]::Replace($heading, '!?\[(?<t>[^\]]*)\]\([^)]*\)', '${t}')
        $heading = [regex]::Replace($heading, '<[^>]+>', '')
        $heading = $heading.Replace('`', '').Replace('*', '')
        $slug = [regex]::Replace($heading.ToLowerInvariant(), '[^\p{L}\p{Mn}\p{Nd}\p{Pc} -]', '')
        $slug = $slug.Replace(' ', '-')
        if ($seen.ContainsKey($slug)) { $seen[$slug]++; $anchors["$slug-$($seen[$slug])"] = $true }
        else { $seen[$slug] = 0; $anchors[$slug] = $true }
    }
    return $anchors
}

# Exact-case check of every path segment below the root.
function Test-SelfXExactPath {
    param([string]$Root, [string]$FullPath)
    if (-not (Test-Path -LiteralPath $FullPath)) { return $false }
    $relative = $FullPath.Substring($Root.Length).TrimStart('\', '/')
    $current = $Root
    foreach ($segment in ($relative -split '[\\/]')) {
        if ($segment -eq '') { continue }
        $match = Get-ChildItem -LiteralPath $current -Force | Where-Object { $_.Name -ceq $segment } | Select-Object -First 1
        if (-not $match) { return $false }
        $current = $match.FullName
    }
    return $true
}

# Returns the problems of one repository tree (an empty list when the tree is fine).
function Get-SelfXDocLinkProblem {
    param([Parameter(Mandatory = $true)][string]$Root)

    $problems = New-Object System.Collections.Generic.List[string]
    $rootFull = [IO.Path]::GetFullPath($Root).TrimEnd('\', '/')
    $markdown = @(Get-ChildItem -LiteralPath $rootFull -File -Filter '*.md')
    $docs = Join-Path $rootFull 'docs'
    if (Test-Path -LiteralPath $docs) { $markdown += @(Get-ChildItem -LiteralPath $docs -Recurse -File -Filter '*.md') }
    $package = Join-Path $rootFull 'SelfX Service'
    if (Test-Path -LiteralPath $package) { $markdown += @(Get-ChildItem -LiteralPath $package -File -Filter '*.md') }

    $anchorCache = @{}
    foreach ($file in $markdown) {
        $location = $file.FullName.Substring($rootFull.Length).TrimStart('\', '/').Replace('\', '/')
        $text = Remove-SelfXMarkdownCode ([IO.File]::ReadAllText($file.FullName))
        foreach ($m in [regex]::Matches($text, '(?<!!)\[[^\]\r\n]*\]\((?<t>[^)\s]+)(?:\s+"[^"]*")?\)')) {
            $target = $m.Groups['t'].Value
            if ($target -match '^(?i:https?:|mailto:|data:)') { continue }
            $parts = $target -split '#', 2
            $pathPart = [Uri]::UnescapeDataString($parts[0])
            $anchor = $null
            if ($parts.Count -gt 1) { $anchor = [Uri]::UnescapeDataString($parts[1]) }
            if ($pathPart -eq '') { $targetFile = $file.FullName }
            else {
                $targetFile = [IO.Path]::GetFullPath((Join-Path $file.DirectoryName $pathPart)).TrimEnd('\', '/')
                if (-not $targetFile.StartsWith($rootFull, [StringComparison]::OrdinalIgnoreCase)) {
                    $problems.Add("${location}: link leaves the repository: $target"); continue
                }
                if (-not (Test-SelfXExactPath -Root $rootFull -FullPath $targetFile)) {
                    $problems.Add("${location}: link to a missing file (or with other upper/lower case): $target"); continue
                }
            }
            if ($null -ne $anchor -and $anchor -ne '') {
                if (-not $targetFile.EndsWith('.md', [StringComparison]::OrdinalIgnoreCase) -or (Test-Path -LiteralPath $targetFile -PathType Container)) { continue }
                if (-not $anchorCache.ContainsKey($targetFile)) { $anchorCache[$targetFile] = Get-SelfXMarkdownAnchor -Path $targetFile }
                if (-not $anchorCache[$targetFile].ContainsKey($anchor)) { $problems.Add("${location}: anchor not found: $target") }
            }
        }
    }
    return $problems.ToArray()
}

# --- The repository ---
Write-Host 'Repository'
$problems = @(Get-SelfXDocLinkProblem -Root $RepositoryRoot)
foreach ($p in $problems) { Write-Host "    $p" -ForegroundColor Red }
Assert ($problems.Count -eq 0) 'every link between the Markdown files points to an existing file and anchor'

# --- Negative tests: small trees that break one rule each ---
Write-Host 'Negative tests'
$work = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-DocLinks-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $script:Case = 0
    # Builds a tree with README.md (text $Readme) and docs\Guide.md (text $Guide).
    function New-Tree {
        param([string]$Readme, [string]$Guide)
        $script:Case++
        $root = Join-Path $work ('case' + $script:Case)
        New-Item -ItemType Directory -Path (Join-Path $root 'docs') -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $root 'README.md'), $Readme)
        [IO.File]::WriteAllText((Join-Path $root 'docs\Guide.md'), $Guide)
        return $root
    }
    $guide = "# Guide`n`n## Step 2: Create the package`n`n## Notes`n`n## Notes`n`n<a id=`"multi-org`"></a>`n## Mehrere Organisationen (Ticket)`n"

    $root = New-Tree '[a](docs/Guide.md) [b](docs/Guide.md#step-2-create-the-package) [c](docs/Guide.md#notes-1) [d](docs/Guide.md#multi-org) [e](docs/Guide.md#mehrere-organisationen-ticket) [f](#top) <a id="top"></a>' $guide
    Assert (@(Get-SelfXDocLinkProblem -Root $root).Count -eq 0) 'a correct tree has no problem (headings, repeated heading, explicit anchor, umlaut)'

    $root = New-Tree '[a](docs/Missing.md)' $guide
    Assert ((@(Get-SelfXDocLinkProblem -Root $root) -join "`n") -match 'missing file') 'a link to a missing file is found'

    $root = New-Tree '[a](docs/guide.md)' $guide
    Assert ((@(Get-SelfXDocLinkProblem -Root $root) -join "`n") -match 'missing file') 'a link with other upper/lower case is found'

    $root = New-Tree '[a](docs/Guide.md#step-3)' $guide
    Assert ((@(Get-SelfXDocLinkProblem -Root $root) -join "`n") -match 'anchor not found') 'a missing anchor in another file is found'

    $root = New-Tree '[a](#nowhere)' $guide
    Assert ((@(Get-SelfXDocLinkProblem -Root $root) -join "`n") -match 'anchor not found') 'a missing anchor in the same file is found'

    $root = New-Tree '[a](docs/Guide.md#notes-2)' $guide
    Assert ((@(Get-SelfXDocLinkProblem -Root $root) -join "`n") -match 'anchor not found') 'a repeated heading counts only as often as it exists'

    $root = New-Tree "``````text`n[a](docs/Missing.md)`n```````n``[b](docs/Missing.md)``" $guide
    Assert (@(Get-SelfXDocLinkProblem -Root $root).Count -eq 0) 'examples in code are not links'

    $root = New-Tree "``````text`r`n[a](docs/Missing.md)`r`n```````r`n" $guide
    Assert (@(Get-SelfXDocLinkProblem -Root $root).Count -eq 0) 'examples in code are not links, also with CRLF line ends'

    $root = New-Tree '[a](docs/Guide.md#comment-in-code)' ("# Guide`r`n`r`n``````powershell`r`n# Comment in code`r`n```````r`n")
    Assert ((@(Get-SelfXDocLinkProblem -Root $root) -join "`n") -match 'anchor not found') 'a comment line in a CRLF code block is no heading'

    $root = New-Tree '[a](https://example.org/x.md) [b](mailto:support@example.org)' $guide
    Assert (@(Get-SelfXDocLinkProblem -Root $root).Count -eq 0) 'web addresses are not checked'

    $root = New-Tree '[a](../outside.md)' $guide
    Assert ((@(Get-SelfXDocLinkProblem -Root $root) -join "`n") -match 'leaves the repository') 'a link outside the repository is found'
}
finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }

if ($script:Failed -gt 0) { Write-Host "$script:Failed test(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All tests passed.'
exit 0
