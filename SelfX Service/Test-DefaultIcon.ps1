<#
.SYNOPSIS
    Checks the delivered default icon (Sources\Repair.ico and Sources\icon_systray.ico): a pink tile with a white wrench.
.DESCRIPTION
    Runs tools\New-SelfXDefaultIcon.ps1 twice into temporary folders and checks, without showing anything:
      - the tool writes the same bytes twice (deterministic) and only into the given folder;
      - Repair.ico and icon_systray.ico of the package are byte for byte the output of the tool;
      - the icon has exactly the sizes 16, 20, 24, 32, 40, 48, 64, 128 and 256 pixels, each as a 32-bit PNG picture;
      - in every size: the corners are transparent, the tile is Accent.Pink.Area of SelfX_Styles.xaml (#D6336C), the wrench is white
        (#FFFFFF), no other opaque color than these two (edges of the shapes are blends of them), and white on the tile reaches 4.5:1;
      - the tool reads no network source and starts no process (static checks).
    Run in PowerShell 7: pwsh -NoProfile -ExecutionPolicy Bypass -File .\Test-DefaultIcon.ps1
.NOTES
    Name    : Test-DefaultIcon.ps1
    Package : SelfX Service
    Context : Test (any user; not installed)
    Version : 3.1.2
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-03  fubu2k               Initial version: pink default icon made by tools\New-SelfXDefaultIcon.ps1
    3.1.2    2026-12-04  fubu2k               Loads PresentationFramework (XamlReader for SelfX_Styles.xaml); without it the test failed whenever
                                              the process had not loaded the assembly otherwise
#>
$ErrorActionPreference = 'Stop'
# PresentationFramework holds XamlReader, which Import-SelfXStyleResources (Branding.ps1) uses to read SelfX_Styles.xaml.
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$sources = Join-Path $PSScriptRoot 'Sources'
$tool = Join-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'tools') 'New-SelfXDefaultIcon.ps1'
. (Join-Path $sources 'Branding.ps1')

$script:assertions = 0
function Assert-True([bool]$Condition, [string]$Message) {
    $script:assertions++
    if (-not $Condition) { throw "FAIL: $Message" }
}

# Pictures of an .ico file: size -> BGRA bytes (32 bits per pixel).
function Read-TestIcon([byte[]]$Bytes) {
    Assert-True ($Bytes.Length -gt 6 -and [BitConverter]::ToUInt16($Bytes, 0) -eq 0 -and [BitConverter]::ToUInt16($Bytes, 2) -eq 1) 'The file is an icon (ICONDIR type 1)'
    $count = [BitConverter]::ToUInt16($Bytes, 4)
    $result = [ordered]@{}
    for ($i = 0; $i -lt $count; $i++) {
        $entry = 6 + (16 * $i)
        $size = [int]$Bytes[$entry]; if ($size -eq 0) { $size = 256 }
        $length = [BitConverter]::ToUInt32($Bytes, $entry + 8)
        $offset = [BitConverter]::ToUInt32($Bytes, $entry + 12)
        Assert-True ($Bytes[$offset] -eq 0x89 -and $Bytes[$offset + 1] -eq 0x50) "Picture $size is a PNG picture"
        $stream = New-Object IO.MemoryStream(, $Bytes[$offset..($offset + $length - 1)])
        try { $frame = [System.Windows.Media.Imaging.BitmapFrame]::Create($stream, 'None', 'OnLoad') } finally { $stream.Dispose() }
        Assert-True ($frame.PixelWidth -eq $size -and $frame.PixelHeight -eq $size) "Picture $size has $size x $size pixels"
        $pixels = New-Object byte[] ($size * $size * 4)
        (New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($frame, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)).CopyPixels($pixels, $size * 4, 0)
        # String keys: an [ordered] dictionary takes an int as a position, not as a key.
        $result["$size"] = $pixels
    }
    return $result
}
function Get-TestPixel([byte[]]$Pixels, [int]$Size, [int]$X, [int]$Y) {
    $i = (($Y * $Size) + $X) * 4
    return [pscustomobject]@{ B = $Pixels[$i]; G = $Pixels[$i + 1]; R = $Pixels[$i + 2]; A = $Pixels[$i + 3] }
}
function Test-TestColor($Pixel, $Color) {
    return ($Pixel.A -ge 250 -and [Math]::Abs($Pixel.R - $Color.R) -le 3 -and [Math]::Abs($Pixel.G - $Color.G) -le 3 -and [Math]::Abs($Pixel.B - $Color.B) -le 3)
}

$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXDefaultIcon-' + [guid]::NewGuid().ToString('N'))
try {
    Assert-True (Test-Path -LiteralPath $tool -PathType Leaf) 'tools\New-SelfXDefaultIcon.ps1 exists'
    $first = Join-Path $temp 'first'
    $second = Join-Path $temp 'second'
    foreach ($folder in $first, $second) {
        [void](New-Item -ItemType Directory -Path $folder)
        & pwsh -NoProfile -ExecutionPolicy Bypass -File $tool -OutputFolder $folder | Out-Null
        Assert-True ($LASTEXITCODE -eq 0) "The tool ends with exit code 0 ($folder)"
    }
    $written = @(Get-ChildItem -LiteralPath $first -Recurse -File | ForEach-Object { $_.Name } | Sort-Object)
    Assert-True (($written -join ',') -eq 'icon_systray.ico,Repair.ico') "The tool writes only Repair.ico and icon_systray.ico into the given folder ($($written -join ', '))"
    $made = [IO.File]::ReadAllBytes((Join-Path $first 'Repair.ico'))
    Assert-True ([Convert]::ToBase64String($made) -eq [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $second 'Repair.ico')))) 'The tool is deterministic: the same bytes twice'
    Assert-True ([Convert]::ToBase64String($made) -eq [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $first 'icon_systray.ico')))) 'icon_systray.ico is the same file as Repair.ico'
    foreach ($name in 'Repair.ico', 'icon_systray.ico') {
        $delivered = [IO.File]::ReadAllBytes((Join-Path $sources $name))
        Assert-True ([Convert]::ToBase64String($delivered) -eq [Convert]::ToBase64String($made)) "Sources\$name is byte for byte the output of tools\New-SelfXDefaultIcon.ps1 (run the tool again after a change)"
    }

    $styles = Get-SelfXStyleResources
    Assert-True ($null -ne $styles) 'SelfX_Styles.xaml is usable'
    $tile = $styles['Accent.Pink.Area']
    $white = [System.Windows.Media.Colors]::White
    Assert-True (('#{0:X2}{1:X2}{2:X2}' -f $tile.R, $tile.G, $tile.B) -eq '#D6336C') 'The tile color is Accent.Pink.Area (#D6336C)'
    $ratio = Get-SelfXContrastRatio $white $tile
    Assert-True ($ratio -ge 4.5) "White on the tile reaches 4.5:1 ($([Math]::Round($ratio, 2)):1)"

    $pictures = Read-TestIcon $made
    Assert-True ((@($pictures.Keys) -join ',') -eq '16,20,24,32,40,48,64,128,256') "Sizes 16 to 256 ($(@($pictures.Keys) -join ', '))"
    foreach ($key in $pictures.Keys) {
        $size = [int]$key
        $p = $pictures[$key]
        foreach ($corner in @(@(0, 0), @(($size - 1), 0), @(0, ($size - 1)), @(($size - 1), ($size - 1)))) {
            Assert-True ((Get-TestPixel $p $size $corner[0] $corner[1]).A -eq 0) "Size $size`: corner $($corner -join ',') is transparent"
        }
        # The wrench runs from the lower left to the upper right corner: the upper left part of the tile shows the tile color.
        $inside = [int][Math]::Round($size * 0.28)
        Assert-True (Test-TestColor (Get-TestPixel $p $size $inside $inside) $tile) "Size $size`: the tile is #D6336C at $inside,$inside"
        $whiteCount = 0; $foreign = 0
        for ($i = 0; $i -lt $p.Length; $i += 4) {
            if ($p[$i + 3] -lt 250) { continue }
            $px = [pscustomobject]@{ B = $p[$i]; G = $p[$i + 1]; R = $p[$i + 2]; A = $p[$i + 3] }
            if (Test-TestColor $px $white) { $whiteCount++; continue }
            if (Test-TestColor $px $tile) { continue }
            # An opaque edge pixel is a blend of tile and white: every channel lies between the two values.
            $between = ($px.R -ge ($tile.R - 3)) -and ($px.G -ge ($tile.G - 3)) -and ($px.B -ge ($tile.B - 3))
            if (-not $between) { $foreign++ }
        }
        Assert-True ($whiteCount -ge [Math]::Max(6, [int]($size * $size * 0.04))) "Size $size`: the white wrench is there ($whiteCount white pixels)"
        Assert-True ($foreign -eq 0) "Size $size`: no other opaque color than tile, wrench and their blend ($foreign pixels)"
    }

    $toolText = [IO.File]::ReadAllText($tool)
    foreach ($pattern in 'Invoke-WebRequest', 'Invoke-RestMethod', 'Net\.WebClient', 'HttpClient', 'Start-Process', 'Invoke-Expression', 'iex ') {
        Assert-True (-not ($toolText -match $pattern)) "The tool does not use $pattern"
    }
    Assert-True ($toolText -match 'New-SelfXKeyIconBytes') 'The tool draws with New-SelfXKeyIconBytes of Branding.ps1 (one drawing source for the wrench)'
}
finally {
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Output "PASS: $script:assertions assertions."
