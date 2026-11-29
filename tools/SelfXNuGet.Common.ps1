<#
.SYNOPSIS
    Shared function for the package source of the build: checks NuGet.config in the repository root.

.DESCRIPTION
    Dot-sourced by Build-SelfXBinaries.ps1 and Test-SelfXNuGetConfig.ps1. Defines functions only; it changes nothing and
    loads nothing from the internet.

    The build loads its NuGet packages from nuget.org. The integrity of every package rests on the repository signature of
    nuget.org (signatureValidationMode=require, trusted repository nuget.org, owners Microsoft and ModelContextProtocol) and, for the packages of the
    lock files, also on their contentHash. Test-SelfXNuGetConfig makes sure that NuGet.config still says exactly that.

.NOTES
    Name    : SelfXNuGet.Common.ps1
    Package : tools
    Context : Build machine / CI (any user)
    Version : 3.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version (replaces SelfXOfflineFeed.Common.ps1; the offline feed was removed).
    3.1.0    2026-11-29  fubu2k               Second owner ModelContextProtocol (MCP C# SDK of SelfX.Assist.exe); the owner list must match exactly.
#>

# The only package source and the only trusted repository of the build.
$script:SelfXNuGetServiceIndex = 'https://api.nuget.org/v3/index.json'
# The owners of nuget.org whose packages are accepted, as NuGet.config writes them: Microsoft and ModelContextProtocol (the account
# of the official MCP C# SDK, ModelContextProtocol.Core, used by SelfX.Assist.exe). The value must match exactly; any other or
# additional owner is refused.
$script:SelfXNuGetOwner = 'Microsoft;ModelContextProtocol'

# The element children of a node (comments and white space do not count). The getter methods (get_Name(), get_ChildNodes() ...)
# are used on purpose: the XML adapter of PowerShell lets an attribute or child element called "name" hide the property Name.
function Get-SelfXXmlElementChildren {
    param([Parameter(Mandatory = $true)]$Node)
    return , @($Node.get_ChildNodes() | Where-Object { $_.get_NodeType() -eq [System.Xml.XmlNodeType]::Element })
}

# Throws unless the node has exactly these element children, in this order, with exactly these names (case-sensitive).
function Assert-SelfXXmlChildren {
    param([Parameter(Mandatory = $true)]$Node, [Parameter(Mandatory = $true)][string[]]$Names, [Parameter(Mandatory = $true)][string]$Where)
    $children = Get-SelfXXmlElementChildren -Node $Node
    $found = @($children | ForEach-Object { $_.get_Name() })
    if (($found -join '|') -cne ($Names -join '|')) {
        throw "NuGet.config: $Where must contain exactly <$($Names -join '>, <')> in this order (found: <$($found -join '>, <')>)."
    }
    # The comma keeps a single child an array for the caller.
    return , $children
}

# Throws unless the element has exactly these attributes (names case-sensitive) with exactly these values (case-sensitive).
function Assert-SelfXXmlAttributes {
    param([Parameter(Mandatory = $true)]$Element, [Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.IDictionary]$Expected, [Parameter(Mandatory = $true)][string]$Where)
    $names = @($Element.get_Attributes() | ForEach-Object { $_.get_Name() } | Sort-Object)
    $wanted = @($Expected.Keys | Sort-Object)
    if (($names -join '|') -cne ($wanted -join '|')) { throw "NuGet.config: $Where must have exactly the attributes $($wanted -join ', ')." }
    foreach ($key in $Expected.Keys) {
        $value = $Expected[$key]
        if ($null -eq $value) { continue }
        if ($Element.GetAttribute($key) -cne $value) { throw "NuGet.config: $Where must have $key=""$value""." }
    }
}

# Checks NuGet.config against the one allowed shape. Throws with a clear text at the first difference; returns the number of
# trusted certificates when everything is in order. Fail securely, and by allow list: NuGet merges every section in document
# order and lets a later <clear /> or <add> undo an earlier one, so anything that is not exactly the expected element is an
# error, never something that is ignored.
function Test-SelfXNuGetConfig {
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw 'NuGet.config is missing in the repository root.' }
    if ((Get-Item -LiteralPath $Path).Length -gt 64KB) { throw 'NuGet.config is unexpectedly large.' }
    $xml = New-Object System.Xml.XmlDocument
    $xml.XmlResolver = $null
    $settings = New-Object System.Xml.XmlReaderSettings
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $reader = [System.Xml.XmlReader]::Create($Path, $settings)
    try { $xml.Load($reader) }
    catch { throw "NuGet.config is not valid XML: $($_.Exception.Message)" }
    finally { $reader.Dispose() }

    $root = $xml.DocumentElement
    if (-not $root -or $root.get_Name() -cne 'configuration' -or $root.get_Attributes().Count -ne 0) { throw 'NuGet.config has no element configuration (without attributes).' }

    # The five sections, each exactly once and in this order. Any other section (credentials, disabled sources, audit sources,
    # a second config section, a different spelling) is refused.
    $sections = Assert-SelfXXmlChildren -Node $root -Names @('packageSources', 'packageSourceMapping', 'fallbackPackageFolders', 'config', 'trustedSigners') -Where '<configuration>'
    foreach ($section in $sections) { if ($section.get_Attributes().Count -ne 0) { throw "NuGet.config: <$($section.get_Name())> must have no attributes." } }

    # Exactly one source: nuget.org over https, after a <clear /> of the sources of the user and the machine.
    $items = Assert-SelfXXmlChildren -Node $sections[0] -Names @('clear', 'add') -Where '<packageSources>'
    Assert-SelfXXmlAttributes -Element $items[0] -Expected @{} -Where '<packageSources><clear>'
    Assert-SelfXXmlAttributes -Element $items[1] -Expected @{ key = 'nuget.org'; value = $script:SelfXNuGetServiceIndex; protocolVersion = '3' } -Where 'the package source'

    # Every package comes from the source nuget.org.
    $items = Assert-SelfXXmlChildren -Node $sections[1] -Names @('clear', 'packageSource') -Where '<packageSourceMapping>'
    Assert-SelfXXmlAttributes -Element $items[0] -Expected @{} -Where '<packageSourceMapping><clear>'
    Assert-SelfXXmlAttributes -Element $items[1] -Expected @{ key = 'nuget.org' } -Where '<packageSourceMapping><packageSource>'
    $patterns = Assert-SelfXXmlChildren -Node $items[1] -Names @('package') -Where '<packageSource key="nuget.org">'
    Assert-SelfXXmlAttributes -Element $patterns[0] -Expected @{ pattern = '*' } -Where 'the package pattern'

    # No fallback folder: a package from such a folder is not downloaded and so its signature is not checked.
    $items = Assert-SelfXXmlChildren -Node $sections[2] -Names @('clear') -Where '<fallbackPackageFolders>'
    Assert-SelfXXmlAttributes -Element $items[0] -Expected @{} -Where '<fallbackPackageFolders><clear>'

    # Signatures are required. The section holds this one setting and nothing else: a <clear /> after it would remove it.
    $items = Assert-SelfXXmlChildren -Node $sections[3] -Names @('add') -Where '<config>'
    Assert-SelfXXmlAttributes -Element $items[0] -Expected @{ key = 'signatureValidationMode'; value = 'require' } -Where 'signatureValidationMode'

    # Trusted signers: after a <clear />, only the repository nuget.org with SHA256 certificates and the owners Microsoft and ModelContextProtocol.
    $items = Assert-SelfXXmlChildren -Node $sections[4] -Names @('clear', 'repository') -Where '<trustedSigners>'
    Assert-SelfXXmlAttributes -Element $items[0] -Expected @{} -Where '<trustedSigners><clear>'
    $repository = $items[1]
    Assert-SelfXXmlAttributes -Element $repository -Expected @{ name = 'nuget.org'; serviceIndex = $script:SelfXNuGetServiceIndex } -Where 'the trusted repository'
    $entries = Get-SelfXXmlElementChildren -Node $repository
    $certificates = @($entries | Where-Object { $_.get_Name() -ceq 'certificate' })
    if ($certificates.Count -eq 0) { throw 'NuGet.config lists no certificate of the repository nuget.org.' }
    $names = @($certificates | ForEach-Object { 'certificate' }) + @('owners')
    [void](Assert-SelfXXmlChildren -Node $repository -Names $names -Where 'the trusted repository nuget.org (certificates, then <owners>)')
    foreach ($certificate in $certificates) {
        Assert-SelfXXmlAttributes -Element $certificate -Expected ([ordered]@{ fingerprint = $null; hashAlgorithm = 'SHA256'; allowUntrustedRoot = 'false' }) -Where 'every certificate of nuget.org'
        if ($certificate.GetAttribute('fingerprint') -cnotmatch '^[0-9A-F]{64}$') { throw "NuGet.config: '$($certificate.GetAttribute('fingerprint'))' is not a SHA256 fingerprint (64 hex digits, upper case)." }
        if ($certificate.get_ChildNodes().Count -ne 0) { throw 'NuGet.config: a certificate entry must be empty.' }
    }
    $owners = $entries[-1]
    if ($owners.get_Attributes().Count -ne 0 -or $owners.get_InnerText().Trim() -cne $script:SelfXNuGetOwner) { throw "NuGet.config must restrict the repository nuget.org to the owners $script:SelfXNuGetOwner." }
    return $certificates.Count
}

# Environment variables that would bypass NuGet.config. MSBuild takes every environment variable as a property, and NuGet reads
# some of them directly: a fallback folder skips the signature check, other sources or a package folder replace the source,
# NoWarn can hide the audit, an offline revocation mode weakens the certificate check, and the Custom* imports load other
# MSBuild files into every project. The build stops when one of them is set (fail securely); it never just ignores them.
$script:SelfXUnsafeBuildVariables = @(
    'RestoreSources', 'RestoreAdditionalProjectSources', 'RestoreFallbackFolders', 'RestoreAdditionalProjectFallbackFolders',
    'RestorePackagesPath', 'RestoreConfigFile', 'NUGET_FALLBACK_PACKAGES', 'NUGET_CERT_REVOCATION_MODE',
    'DOTNET_NUGET_SIGNATURE_VERIFICATION', 'NoWarn',
    'CustomBeforeMicrosoftCommonProps', 'CustomAfterMicrosoftCommonProps', 'CustomBeforeMicrosoftCommonTargets', 'CustomAfterMicrosoftCommonTargets'
)

# Returns the names of the variables of $script:SelfXUnsafeBuildVariables that are set in this process (any letter case; an
# empty value counts as not set). Reads only; changes nothing.
function Get-SelfXUnsafeBuildVariable {
    $set = @()
    foreach ($entry in [Environment]::GetEnvironmentVariables().GetEnumerator()) {
        $name = "$($entry.Key)"
        if ("$($entry.Value)" -eq '') { continue }
        foreach ($unsafe in $script:SelfXUnsafeBuildVariables) {
            if ($name -ieq $unsafe) { $set += $name }
        }
    }
    return , @($set | Sort-Object -Unique)
}
