<#
.SYNOPSIS
    Tests that every image of the documentation is linked and that every image link points to an existing file.

.DESCRIPTION
    Isolated: reads files only, changes nothing, needs no internet and no Git. Works in Windows PowerShell 5.1 and PowerShell 7.
    Scope: all Markdown files of the repository (README.md, README.de.md, docs\, docs\de\) and all image files below docs\.
    The images of the program itself (SelfX Service\Sources, logos and icons) are not documentation images and are not looked at.
    Checks:
    - every image link (Markdown ![alt](path) and HTML <img src="path">) points to an existing file, spelled exactly like the
      file name on disk (GitHub is case sensitive, Windows is not);
    - every image link has an alt text;
    - every image below docs\ is linked from at least one Markdown file;
    - the file name follows the pattern selfx-<motif>-<de|en>.png and the file is a PNG;
    - the German pages (README.de.md, docs\de\) link German images and all other pages link English images;
    - every German image has an English counterpart and the other way round.
    The rules are checked with the repository and with small temporary trees that break one rule each (negative tests).

.NOTES
    Name    : Test-SelfXDocImages.ps1
    Package : tools
    Context : Build machine / CI (any user)
    Version : 3.1.0
    Exit code: 0 = all tests passed, 1 = at least one failed

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-12-01  fubu2k               Initial version (new screenshots, step 10).
#>
$ErrorActionPreference = 'Stop'
$ScriptFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepositoryRoot = Split-Path -Parent $ScriptFolder

$script:Failed = 0
function Assert {
    param([bool]$Condition, [string]$Name)
    if ($Condition) { Write-Host "  PASS $Name" } else { Write-Host "  FAIL $Name" -ForegroundColor Red; $script:Failed++ }
}

# Returns the problems of one repository tree (an empty list when the tree is fine).
function Get-SelfXDocImageProblem {
    param([Parameter(Mandatory = $true)][string]$Root)

    $problems = New-Object System.Collections.Generic.List[string]
    $rootFull = [IO.Path]::GetFullPath($Root).TrimEnd('\', '/')
    $docsFolder = Join-Path $rootFull 'docs'
    $germanFolder = Join-Path $docsFolder 'de'
    $imageExtensions = '.png', '.jpg', '.jpeg', '.gif', '.svg', '.webp'

    function Get-RelativeName([string]$Path) { $Path.Substring($rootFull.Length).TrimStart('\', '/').Replace('\', '/') }

    # Image files of the documentation.
    $images = @()
    if (Test-Path -LiteralPath $docsFolder) {
        $images = @(Get-ChildItem -LiteralPath $docsFolder -Recurse -File | Where-Object { $imageExtensions -contains $_.Extension.ToLowerInvariant() })
    }

    # Markdown files: the two READMEs and everything below docs\.
    $markdown = @()
    foreach ($name in 'README.md', 'README.de.md') {
        $path = Join-Path $rootFull $name
        if (Test-Path -LiteralPath $path) { $markdown += Get-Item -LiteralPath $path }
    }
    if (Test-Path -LiteralPath $docsFolder) { $markdown += @(Get-ChildItem -LiteralPath $docsFolder -Recurse -File -Filter '*.md') }

    $linked = @{}
    foreach ($file in $markdown) {
        $text = [IO.File]::ReadAllText($file.FullName)
        # Examples inside fenced code blocks are not links.
        $text = [regex]::Replace($text, '(?ms)^[ \t]*(```|~~~).*?^[ \t]*\1[ \t]*$', '')
        $isGerman = ($file.FullName -eq (Join-Path $rootFull 'README.de.md')) -or $file.FullName.StartsWith($germanFolder + [IO.Path]::DirectorySeparatorChar)
        $found = New-Object System.Collections.Generic.List[object]
        foreach ($m in [regex]::Matches($text, '!\[(?<alt>[^\]]*)\]\((?<target>[^)\s]+)(?:\s+"[^"]*")?\)')) {
            $found.Add([pscustomobject]@{ Alt = $m.Groups['alt'].Value; Target = $m.Groups['target'].Value })
        }
        foreach ($m in [regex]::Matches($text, '<img\b[^>]*>')) {
            $tag = $m.Value
            $src = [regex]::Match($tag, '\bsrc\s*=\s*["''](?<v>[^"'']+)["'']')
            $alt = [regex]::Match($tag, '\balt\s*=\s*["''](?<v>[^"'']*)["'']')
            $found.Add([pscustomobject]@{ Alt = $(if ($alt.Success) { $alt.Groups['v'].Value } else { '' }); Target = $(if ($src.Success) { $src.Groups['v'].Value } else { '' }) })
        }
        foreach ($item in $found) {
            $target = $item.Target
            if ($target -match '^(?i:https?:|data:|mailto:)' -or $target -eq '') { continue }
            $target = [Uri]::UnescapeDataString(($target -split '[#?]')[0])
            $location = Get-RelativeName $file.FullName
            if ([string]::IsNullOrWhiteSpace($item.Alt)) { $problems.Add("${location}: image link without alt text: $target") }
            $full = [IO.Path]::GetFullPath((Join-Path $file.DirectoryName $target))
            $directory = Split-Path -Parent $full
            $leaf = Split-Path -Leaf $full
            $onDisk = $null
            if (Test-Path -LiteralPath $directory) { $onDisk = Get-ChildItem -LiteralPath $directory -File | Where-Object { $_.Name -ceq $leaf } | Select-Object -First 1 }
            if (-not $onDisk) {
                $problems.Add("${location}: image link to a missing file (or with other upper/lower case): $target")
                continue
            }
            $linked[$onDisk.FullName] = $true
            $language = [regex]::Match($leaf, '-(de|en)\.png$').Groups[1].Value
            if ($language -ne '' -and (($isGerman -and $language -ne 'de') -or (-not $isGerman -and $language -ne 'en'))) {
                $problems.Add("${location}: links the image '$leaf' of the other language")
            }
        }
    }

    foreach ($image in $images) {
        $location = Get-RelativeName $image.FullName
        if (-not $linked.ContainsKey($image.FullName)) { $problems.Add("${location}: image is not linked from any Markdown file") }
        if ($image.Name -cnotmatch '^selfx-[a-z0-9]+(-[a-z0-9]+)*-(de|en)\.png$') { $problems.Add("${location}: file name does not follow selfx-<motif>-<de|en>.png") }
        else {
            $bytes = [IO.File]::ReadAllBytes($image.FullName)
            $signature = 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A
            $isPng = $bytes.Length -gt 8
            for ($i = 0; $isPng -and $i -lt 8; $i++) { if ($bytes[$i] -ne $signature[$i]) { $isPng = $false } }
            if (-not $isPng) { $problems.Add("${location}: file is not a PNG") }
            $other = $image.Name -replace '-(de|en)\.png$', $(if ($image.Name -match '-de\.png$') { '-en.png' } else { '-de.png' })
            if (-not (Test-Path -LiteralPath (Join-Path $image.DirectoryName $other))) { $problems.Add("${location}: counterpart in the other language is missing ($other)") }
        }
    }
    return $problems.ToArray()
}

# --- The repository ---
Write-Host 'Repository'
$problems = @(Get-SelfXDocImageProblem -Root $RepositoryRoot)
foreach ($p in $problems) { Write-Host "    $p" -ForegroundColor Red }
Assert ($problems.Count -eq 0) 'every image is linked, every link points to a file, alt text, names and languages are right'
$imageCount = @(Get-ChildItem -LiteralPath (Join-Path $RepositoryRoot 'docs') -Recurse -File | Where-Object { '.png', '.jpg', '.jpeg', '.gif', '.svg', '.webp' -contains $_.Extension.ToLowerInvariant() }).Count
Assert ($imageCount -gt 0) "the documentation has images ($imageCount)"

# --- Negative tests: small trees that break one rule each ---
Write-Host 'Negative tests'
$work = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-DocImages-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $png = [byte[]](0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0)
    $script:Case = 0
    # Builds a tree: README.md, README.de.md, docs\images\<images>; $Readme and $ReadmeDe are the texts.
    function New-Tree {
        param([string]$Readme, [string]$ReadmeDe, [string[]]$Images)
        $script:Case++
        $root = Join-Path $work ('case' + $script:Case)
        New-Item -ItemType Directory -Path (Join-Path $root 'docs\images') -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $root 'README.md'), $Readme)
        [IO.File]::WriteAllText((Join-Path $root 'README.de.md'), $ReadmeDe)
        foreach ($name in $Images) { [IO.File]::WriteAllBytes((Join-Path $root "docs\images\$name"), $png) }
        return $root
    }
    $okEn = '![Alt](docs/images/selfx-home-en.png)'
    $okDe = '![Alt](docs/images/selfx-home-de.png)'
    $both = 'selfx-home-en.png', 'selfx-home-de.png'

    $root = New-Tree $okEn $okDe $both
    Assert (@(Get-SelfXDocImageProblem -Root $root).Count -eq 0) 'a correct tree has no problem'

    $root = New-Tree '![Alt](docs/images/selfx-gone-en.png)' $okDe $both
    Assert ((@(Get-SelfXDocImageProblem -Root $root) -join "`n") -match 'missing file') 'a link to a missing file is found'

    $root = New-Tree '![Alt](docs/images/Selfx-home-en.png)' $okDe $both
    Assert ((@(Get-SelfXDocImageProblem -Root $root) -join "`n") -match 'missing file') 'a link with other upper/lower case is found'

    $root = New-Tree $okEn $okDe ($both + 'selfx-extra-en.png', 'selfx-extra-de.png')
    Assert ((@(Get-SelfXDocImageProblem -Root $root) -join "`n") -match 'not linked') 'an image that nobody links is found'

    $root = New-Tree '![](docs/images/selfx-home-en.png)' $okDe $both
    Assert ((@(Get-SelfXDocImageProblem -Root $root) -join "`n") -match 'without alt text') 'a Markdown image without alt text is found'

    $root = New-Tree '<img src="docs/images/selfx-home-en.png">' $okDe $both
    Assert ((@(Get-SelfXDocImageProblem -Root $root) -join "`n") -match 'without alt text') 'an HTML image without alt text is found'

    $root = New-Tree '![Alt](docs/images/selfx-home-de.png)' $okDe $both
    Assert ((@(Get-SelfXDocImageProblem -Root $root) -join "`n") -match 'other language') 'a German image on an English page is found'

    $root = New-Tree $okEn '![Alt](docs/images/selfx-home-en.png)' $both
    Assert ((@(Get-SelfXDocImageProblem -Root $root) -join "`n") -match 'other language') 'an English image on a German page is found'

    $root = New-Tree ($okEn + "`n![Alt](docs/images/selfx-other.png)") $okDe ($both + 'selfx-other.png')
    Assert ((@(Get-SelfXDocImageProblem -Root $root) -join "`n") -match 'file name does not follow') 'a file name without language suffix is found'

    $root = New-Tree ($okEn + "`n![Alt](docs/images/selfx-solo-en.png)") $okDe ($both + 'selfx-solo-en.png')
    Assert ((@(Get-SelfXDocImageProblem -Root $root) -join "`n") -match 'counterpart') 'an image without counterpart in the other language is found'

    $root = New-Tree ($okEn + "`n``````markdown`n![Alt](docs/images/selfx-example-en.png)`n``````") $okDe $both
    Assert (@(Get-SelfXDocImageProblem -Root $root).Count -eq 0) 'an example inside a code block is not a link'

    $root = New-Tree ($okEn + "`n![Alt](https://example.org/a.png)") $okDe $both
    Assert (@(Get-SelfXDocImageProblem -Root $root).Count -eq 0) 'an external link is not checked'

    $root = New-Tree $okEn $okDe $both
    [IO.File]::WriteAllText((Join-Path $root 'docs\images\selfx-home-en.png'), 'not a png at all')
    Assert ((@(Get-SelfXDocImageProblem -Root $root) -join "`n") -match 'not a PNG') 'a file that is no PNG is found'
}
finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }

if ($script:Failed -gt 0) { Write-Host "$script:Failed test(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All tests passed.'
exit 0
