#Requires -Version 7.4
<#
.SYNOPSIS
    Draws the default icon of SelfX Service (Repair.ico and icon_systray.ico): a pink tile with a white wrench.

.DESCRIPTION
    The default icon is made, not painted: this tool draws it with the same drawing of the wrench as the window and the status icon
    (New-SelfXKeyIconBytes in SelfX Service\Sources\Branding.ps1, shape Pattern.Wrench of SelfX_Styles.xaml) on a rounded tile in
    Accent.Pink.Area of SelfX_Styles.xaml. The wrench is white (#FFFFFF). The icon holds the sizes 16, 20, 24, 32, 40, 48, 64, 128 and
    256 pixels as 32-bit PNG pictures; the tile has whole-pixel edges, so the small sizes are sharp.

    The tool writes exactly two files, Repair.ico and icon_systray.ico (the same bytes), into -OutputFolder and nothing else. It reads
    only Branding.ps1 and SelfX_Styles.xaml of this repository, uses no network and starts no process. The same input gives the same
    bytes (Test-DefaultIcon.ps1 checks that the delivered files equal the output of this tool).

    After a change of the wrench or of the pink: run the tool into a temporary folder, copy both files over
    SelfX Service\Sources\Repair.ico and icon_systray.ico and commit them; the package build lists them in SelfX.Code.json.

    Run on the build machine as a normal user in PowerShell 7 (the PNG encoder of WPF in PowerShell 7 makes the reference bytes):
    pwsh -NoProfile -ExecutionPolicy Bypass -File .\tools\New-SelfXDefaultIcon.ps1 -OutputFolder <folder>

.PARAMETER OutputFolder
    Existing folder for the two files (not a link). Files of the same name are replaced.

.NOTES
    Name    : New-SelfXDefaultIcon.ps1
    Package : tools
    Context : Build machine (normal user, not installed, never SYSTEM)
    Version : 3.1.2
    Exit code: 0 = written, 1 = error

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-03  fubu2k               Initial version: pink tile (Accent.Pink.Area) with a white wrench, sizes 16 to 256
    3.1.2    2026-12-04  fubu2k               Loads PresentationFramework: SelfX_Styles.xaml is read with XamlReader (Branding.ps1); without the
                                              assembly the reading failed whenever no other part of the process had loaded it
#>
[CmdletBinding()]
param(
	[Parameter(Mandatory = $true)][string]$OutputFolder
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

Try
	{
		$Target = Get-Item -LiteralPath $OutputFolder -Force -ErrorAction SilentlyContinue
		If((-not $Target) -or (-not $Target.PSIsContainer)) { throw 'The output folder does not exist.' }
		If($Target.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'The output folder is a link.' }

		# PresentationFramework holds XamlReader, which Import-SelfXStyleResources (Branding.ps1) uses to read SelfX_Styles.xaml.
		Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing
		$Sources = Join-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfX Service') 'Sources'
		. (Join-Path $Sources 'Branding.ps1')
		$Styles = Get-SelfXStyleResources
		If($null -eq $Styles) { throw 'SelfX_Styles.xaml is not usable.' }
		$Tile = $Styles['Accent.Pink.Area']
		If($Tile -isnot [System.Windows.Media.Color]) { throw 'Accent.Pink.Area is missing in SelfX_Styles.xaml.' }

		$Bytes = New-SelfXKeyIconBytes -KeyColor ([System.Windows.Media.Colors]::White) -TileColor $Tile
		If(($null -eq $Bytes) -or ($Bytes.Length -lt 6)) { throw 'The icon could not be drawn.' }
		foreach($Name in 'Repair.ico', 'icon_systray.ico')
			{
				$Path = Join-Path $Target.FullName $Name
				[IO.File]::WriteAllBytes($Path, $Bytes)
				Write-Output ('{0}: {1} bytes, SHA256 {2}' -f $Name, $Bytes.Length, (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash)
			}
		exit 0
	}
Catch
	{
		Write-Error ('New-SelfXDefaultIcon: {0}' -f $_.Exception.Message) -ErrorAction Continue
		exit 1
	}
