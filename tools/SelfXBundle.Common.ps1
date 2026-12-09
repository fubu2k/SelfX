<#
.SYNOPSIS
    Reads the table of contents of a single-file .NET program and checks that it brings no .NET runtime.

.DESCRIPTION
    SelfXService.exe and SelfX.exe use the .NET 10 runtime that is installed on the device. tools\Build-SelfXBinaries.ps1 checks every built
    program with these functions, so a runtime that a changed project or SDK would put into the file stops the build. The check reads the
    list of the embedded files, not only the size of the program.

    Layout of the file (bundle version 6, .NET 6 and newer): the native starter holds a fixed signature (32 bytes); the 8 bytes before it are
    the offset of the list. The list holds the version, the number of files, an ID, the place of deps.json and runtimeconfig.json, flags, and
    for every file offset, size, compressed size, type and name. Another version is an error: the check never guesses.
    The type byte is the enum FileType of the bundler in dotnet/runtime (src/installer/managed/Microsoft.NET.HostModel/Bundle/FileType.cs):
    0 Unknown, 1 Assembly, 2 NativeBinary, 3 DepsJson, 4 RuntimeConfigJson, 5 Symbols. A program of SelfX holds only assemblies, its deps.json
    and its runtimeconfig.json: every other type stops the build, the places of deps.json and runtimeconfig.json in the head of the list must be
    those of the entries with these names, and no two entries may share bytes.

    Not in the bundle and so not checked here: where the native starter looks for .NET (AppHostDotNetSearch=Global). It is written into the
    starter itself; Test-DotNetRuntime.ps1 checks the project files and the CI job "Install, update and remove with and without .NET" starts
    both programs with DOTNET_ROOT set and without .NET in its default place.

    This file only defines functions. Windows PowerShell 5.1 and PowerShell 7.

.NOTES
    Name    : SelfXBundle.Common.ps1
    Package : tools
    Context : Build machine / CI (any user)
    Version : 1.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2026-12-09  fubu2k               First version
    1.1.0    2026-12-09  fubu2k               Type of every entry, places of deps.json and runtimeconfig.json in the head, no overlapping entries
#>

# The type bytes of the entries (FileType of the bundler, see above) that a program of SelfX may hold.
$script:SelfXBundleTypeAssembly = 1
$script:SelfXBundleTypeDepsJson = 3
$script:SelfXBundleTypeRuntimeConfig = 4

# SHA256 of ".net core bundle": the mark of the native starter.
$script:SelfXBundleSignature = [byte[]](0x8b, 0x12, 0x02, 0xb9, 0x6a, 0x61, 0x20, 0x38, 0x72, 0x7b, 0x93, 0x02, 0x14, 0xd7, 0xa0, 0x32, 0x13, 0xf5, 0xb9, 0xe6, 0xef, 0xae, 0x33, 0x18, 0xee, 0x3b, 0x2d, 0xce, 0x24, 0xb3, 0x6a, 0xae)

function Get-SelfXBundleInfo {
    # Returns Files (names in the program, in order), Entries (Name, Offset, Size, Type), DepsJson and ConfigJson (Offset and Size from the head of
    # the list), RuntimeConfig (text) and Length. Throws for a file without a list or of another form.
    param([Parameter(Mandatory = $true)][string]$Path)
    $name = Split-Path -Leaf $Path
    $bytes = [IO.File]::ReadAllBytes($Path)
    # One character per byte, so the search is a plain ordinal text search.
    $latin1 = [Text.Encoding]::GetEncoding(28591)
    $text = $latin1.GetString($bytes)
    $mark = $latin1.GetString($script:SelfXBundleSignature)
    $first = $text.IndexOf($mark, [StringComparison]::Ordinal)
    if ($first -lt 8 -or $text.IndexOf($mark, $first + 1, [StringComparison]::Ordinal) -ge 0) { throw "$name is no single-file program with exactly one list of files." }
    $offset = [BitConverter]::ToInt64($bytes, $first - 8)
    if ($offset -le 0 -or $offset -ge $bytes.Length) { throw "$name holds no list of files." }
    $stream = New-Object IO.MemoryStream(, $bytes)
    $reader = New-Object IO.BinaryReader($stream, (New-Object Text.UTF8Encoding($false)))
    try {
        $stream.Position = $offset
        $major = $reader.ReadUInt32()
        $minor = $reader.ReadUInt32()
        if ($major -ne 6 -or $minor -ne 0) { throw "$name has the bundle version $major.$minor; only 6.0 is known." }
        $count = $reader.ReadInt32()
        if ($count -lt 1 -or $count -gt 1000) { throw "$name names $count embedded files." }
        [void]$reader.ReadString()
        $depsOffset = $reader.ReadInt64()
        $depsSize = $reader.ReadInt64()
        $configOffset = $reader.ReadInt64()
        $configSize = $reader.ReadInt64()
        [void]$reader.ReadUInt64()
        $files = New-Object System.Collections.Generic.List[string]
        $entries = New-Object System.Collections.Generic.List[object]
        for ($i = 0; $i -lt $count; $i++) {
            $fileOffset = $reader.ReadInt64()
            $size = $reader.ReadInt64()
            [void]$reader.ReadInt64()
            $type = $reader.ReadByte()
            $entry = $reader.ReadString()
            if ($fileOffset -lt 0 -or $size -lt 0 -or ($fileOffset + $size) -gt $bytes.Length) { throw "$name has a wrong entry for $entry." }
            $files.Add($entry)
            $entries.Add([pscustomobject]@{ Name = $entry; Offset = $fileOffset; Size = $size; Type = [int]$type })
        }
        if ($configOffset -le 0 -or $configSize -le 0 -or ($configOffset + $configSize) -gt $bytes.Length) { throw "$name holds no runtimeconfig.json." }
        $config = [Text.Encoding]::UTF8.GetString($bytes, [int]$configOffset, [int]$configSize)
    }
    finally { $reader.Dispose() }
    return [pscustomobject]@{ Files = $files.ToArray(); Entries = $entries.ToArray(); DepsJson = [pscustomobject]@{ Offset = $depsOffset; Size = $depsSize }; ConfigJson = [pscustomobject]@{ Offset = $configOffset; Size = $configSize }; RuntimeConfig = $config; Length = $bytes.Length }
}

function Get-SelfXBundleProblem {
    # '' when the program holds exactly ExpectedFiles and asks for the runtime MinimumRuntime of the device, otherwise the reason.
    param(
        [Parameter(Mandatory = $true)]$Info,
        [Parameter(Mandatory = $true)][string[]]$ExpectedFiles,
        [Parameter(Mandatory = $true)][string]$MinimumRuntime
    )
    $difference = @(Compare-Object -ReferenceObject @($ExpectedFiles) -DifferenceObject @($Info.Files) -CaseSensitive | ForEach-Object { $_.InputObject })
    if ($difference.Count -gt 0 -or @($Info.Files).Count -ne @($ExpectedFiles).Count) { return "it does not hold exactly the expected files ($(@($difference | Select-Object -First 5) -join ', '))" }
    # The type of every entry follows from its name; a native library, symbols or an unknown type is refused.
    foreach ($entry in @($Info.Entries)) {
        $wanted = $(if ($entry.Name -clike '*.runtimeconfig.json') { $script:SelfXBundleTypeRuntimeConfig } elseif ($entry.Name -clike '*.deps.json') { $script:SelfXBundleTypeDepsJson } elseif ($entry.Name -clike '*.dll') { $script:SelfXBundleTypeAssembly } else { -1 })
        if ($entry.Type -ne $wanted) { return "the entry $($entry.Name) has the type $($entry.Type)" }
    }
    # The head names the entries of these names, and only those.
    foreach ($part in @(@('runtimeconfig.json', '*.runtimeconfig.json', $Info.ConfigJson), @('deps.json', '*.deps.json', $Info.DepsJson))) {
        $named = @($Info.Entries | Where-Object { $_.Name -clike $part[1] })
        if ($named.Count -gt 1) { return "it holds more than one $($part[0])" }
        if ($named.Count -eq 0) {
            if ($part[2].Offset -ne 0 -or $part[2].Size -ne 0) { return "the head names a $($part[0]) that is no entry" }
            continue
        }
        if ($part[2].Offset -ne $named[0].Offset -or $part[2].Size -ne $named[0].Size) { return "the $($part[0]) of the head is not the entry $($named[0].Name)" }
    }
    # No two entries share bytes (sorted by place; an empty entry shares nothing).
    $previous = $null
    foreach ($entry in @($Info.Entries | Where-Object { $_.Size -gt 0 } | Sort-Object Offset)) {
        if ($null -ne $previous -and $entry.Offset -lt ($previous.Offset + $previous.Size)) { return "the entries $($previous.Name) and $($entry.Name) overlap" }
        $previous = $entry
    }
    try { $options = ($Info.RuntimeConfig | ConvertFrom-Json).runtimeOptions } catch { return 'runtimeconfig.json cannot be read' }
    if ($null -eq $options) { return 'runtimeconfig.json has no runtimeOptions' }
    if ($null -ne $options.PSObject.Properties['includedFrameworks']) { return 'it brings its own .NET runtime (includedFrameworks)' }
    if ($null -ne $options.PSObject.Properties['frameworks']) { return 'it needs more than the .NET runtime (frameworks)' }
    if ("$($options.framework.name)" -cne 'Microsoft.NETCore.App') { return "it needs the framework '$($options.framework.name)'" }
    if ("$($options.framework.version)" -cne $MinimumRuntime) { return "it asks for the runtime '$($options.framework.version)' instead of $MinimumRuntime" }
    if ("$($options.rollForward)" -cne 'LatestPatch') { return "its rollForward is '$($options.rollForward)' instead of LatestPatch" }
    if ($options.configProperties.'System.StartupHookProvider.IsSupported' -ne $false -or $null -eq $options.configProperties.PSObject.Properties['System.StartupHookProvider.IsSupported']) { return 'startup hooks (DOTNET_STARTUP_HOOKS) are not switched off' }
    return ''
}

function Get-SelfXMinimumRuntime {
    # The one value SelfXMinimumRuntime of Service\Projects\Directory.Build.props (a stable 10.0.x).
    param([Parameter(Mandatory = $true)][string]$ProjectsFolder)
    $text = [IO.File]::ReadAllText((Join-Path $ProjectsFolder 'Directory.Build.props'))
    $found = [regex]::Matches($text, '<SelfXMinimumRuntime>([^<]*)</SelfXMinimumRuntime>')
    if ($found.Count -ne 1 -or $found[0].Groups[1].Value -cnotmatch '^10\.0\.(0|[1-9][0-9]{0,4})\z') { throw 'Directory.Build.props names no single stable SelfXMinimumRuntime (10.0.x).' }
    return $found[0].Groups[1].Value
}
