<#
.SYNOPSIS
  Make every skill under ..\skills visible to each agent engine: Windows junctions for engines
  that follow them, and a discovery-manifest entry for Antigravity, which skips junctions.

.DESCRIPTION
  The package folder is the single source. Each engine reads it in place, so an edit here is seen
  by every engine in its next session.
  - Codex, OpenCode (~/.agents/skills), Claude Code (~/.claude/skills), Kiro (~/.kiro/skills):
    one junction per skill. Existing entries that are not links to this package are reported as
    CONFLICT and left untouched.
  - Antigravity (App, CLI, IDE): skill folders reached through a junction are not discovered
    (checked 2026-12-15 with agy 1.5.31). The package's skills folder is registered as an entry
    in the global discovery manifest ~/.gemini/config/skills.json instead; other manifest content
    is kept. A junction this script made there earlier is removed.
  Engine folders that do not exist are not created.

.PARAMETER Check
  Report only; change nothing. Exit 1 if any link or manifest entry is absent, wrong or conflicting.

.PARAMETER Remove
  Remove only the junctions that point into this package and this package's manifest entry
  (targets are never touched). An unreadable or invalid manifest returns exit code 1.

.PARAMETER HomeDir
  Home folder to install into. Defaults to $HOME; meant for tests.

.EXAMPLE
  pwsh -NoProfile -File tools/install-links.ps1 -Check
.EXAMPLE
  pwsh -NoProfile -File tools/install-links.ps1 -WhatIf
#>
[CmdletBinding(DefaultParameterSetName = 'Install', SupportsShouldProcess = $true)]
param(
    [Parameter(ParameterSetName = 'Check', Mandatory)]
    [switch]$Check,
    [Parameter(ParameterSetName = 'Remove', Mandatory)]
    [switch]$Remove,
    [string]$HomeDir = $HOME
)

$ErrorActionPreference = 'Stop'
$HomeDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($HomeDir)
$root = Split-Path -Parent $PSScriptRoot
$skillsRoot = Join-Path $root 'skills'
$skills = @(Get-ChildItem -LiteralPath $skillsRoot -Directory |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'SKILL.md') })
$targets = @(
    @{ Engine = 'Codex, OpenCode'; Dir = (Join-Path $HomeDir '.agents\skills') },
    @{ Engine = 'Claude Code, OpenCode'; Dir = (Join-Path $HomeDir '.claude\skills') },
    @{ Engine = 'Kiro'; Dir = (Join-Path $HomeDir '.kiro\skills') }
)
$agyConfig = Join-Path $HomeDir '.gemini\config'
$agyManifest = Join-Path $agyConfig 'skills.json'
$agyLegacyDir = Join-Path $agyConfig 'skills'

function Get-Norm([string]$Path) {
    $full = [IO.Path]::GetFullPath($Path)
    if ($full.Length -gt 3) { return $full.TrimEnd('\') }
    return $full
}

function Test-OurLink([string]$Link, [string]$Want) {
    $item = Get-Item -LiteralPath $Link -Force -ErrorAction SilentlyContinue
    if (-not ($item -and $item.LinkType -eq 'Junction')) { return $false }
    $dest = @($item.Target)[0]
    return [bool]($dest -and (Get-Norm $dest) -eq $Want)
}

function Resolve-EntryPath([string]$Path) {
    if ($Path -match '^~([\\/]|$)') { $Path = $HomeDir.TrimEnd('\', '/') + $Path.Substring(1) }
    if (-not [IO.Path]::IsPathRooted($Path)) { $Path = Join-Path $agyConfig $Path }
    return Get-Norm $Path
}

function Write-ManifestAtomic([string]$Path, [string]$Content) {
    $dir = Split-Path -Parent $Path
    $tmp = Join-Path $dir ('.skills.json.' + [guid]::NewGuid().ToString('N') + '.tmp')
    $utf8 = New-Object Text.UTF8Encoding $false
    try {
        [IO.File]::WriteAllText($tmp, $Content, $utf8)
        if ([IO.File]::Exists($Path)) {
            [IO.File]::Replace($tmp, $Path, [NullString]::Value)
        } else {
            [IO.File]::Move($tmp, $Path)
        }
    } finally {
        if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) }
    }
}

# Validate before changing junctions. PowerShell can coerce an array to a path string.
$manifest = [pscustomobject]@{}
$entries = @()
if (Test-Path -LiteralPath $agyManifest) {
    try {
        $raw = Get-Content -LiteralPath $agyManifest -Raw -Encoding utf8
        # ConvertFrom-Json can unwrap a single-element array into an object.
        if ([string]::IsNullOrWhiteSpace($raw) -or -not $raw.TrimStart().StartsWith('{')) {
            throw 'Expected a JSON object'
        }
        $options = @{}
        if ((Get-Command ConvertFrom-Json).Parameters.ContainsKey('DateKind')) {
            $options.DateKind = 'String'
        }
        $manifest = ConvertFrom-Json -InputObject $raw @options
        if ($manifest -isnot [System.Management.Automation.PSCustomObject]) { throw 'Expected a JSON object' }
        if ($manifest.PSObject.Properties['entries']) {
            if ($manifest.entries -isnot [array]) { throw 'Expected an entries array' }
            $entries = $manifest.entries
            foreach ($entry in $entries) {
                if ($entry -isnot [System.Management.Automation.PSCustomObject] -or
                    $entry.path -isnot [string] -or
                    [string]::IsNullOrWhiteSpace($entry.path)) {
                    throw 'Expected an entry with a nonempty path'
                }
                $null = Resolve-EntryPath $entry.path
            }
        }
    } catch {
        Write-Output "CONFLICT  $agyManifest  (invalid manifest; left untouched)"
        exit 1
    }
}

$bad = 0
foreach ($t in $targets) {
    if (-not (Test-Path -LiteralPath $t.Dir)) {
        Write-Output "MISSING-DIR  $($t.Dir)  ($($t.Engine))"
        $bad++
        continue
    }
    if (-not (Test-Path -LiteralPath $t.Dir -PathType Container)) {
        Write-Output "CONFLICT  $($t.Dir)  (not a directory; $($t.Engine))"
        $bad++
        continue
    }
    foreach ($s in $skills) {
        $link = Join-Path $t.Dir $s.Name
        $want = Get-Norm $s.FullName
        $item = Get-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue
        $isOurs = Test-OurLink $link $want
        if ($Remove) {
            if ($isOurs) {
                if ($PSCmdlet.ShouldProcess($link, 'Remove junction')) {
                    [IO.Directory]::Delete($link, $false)
                    Write-Output "REMOVED  $link"
                }
            }
            continue
        }
        if ($isOurs) {
            Write-Output "OK  $link"
            continue
        }
        if ($item) {
            Write-Output "CONFLICT  $link  (exists, not a link to $want)"
            $bad++
            continue
        }
        if ($Check) {
            Write-Output "ABSENT  $link"
            $bad++
            continue
        }
        if ($PSCmdlet.ShouldProcess($link, "Create junction -> $want")) {
            New-Item -ItemType Junction -Path $link -Target $s.FullName -WhatIf:$false -Confirm:$false | Out-Null
            Write-Output "LINKED  $link -> $want"
        }
    }
}

# Antigravity: drop junctions this script made earlier; they are never discovered.
if (Test-Path -LiteralPath $agyLegacyDir -PathType Container) {
    foreach ($s in $skills) {
        $link = Join-Path $agyLegacyDir $s.Name
        if (Test-OurLink $link (Get-Norm $s.FullName)) {
            if ($Check) {
                Write-Output "LEGACY  $link  (junction Antigravity ignores; run without -Check to remove)"
            } elseif ($PSCmdlet.ShouldProcess($link, 'Remove legacy Antigravity junction')) {
                [IO.Directory]::Delete($link, $false)
                Write-Output "REMOVED  $link  (Antigravity ignores junctions)"
            }
        }
    }
}

# Antigravity: one entry for this package's skills folder in the global discovery manifest.
$wantRoot = Get-Norm $skillsRoot
if (-not (Test-Path -LiteralPath $agyConfig)) {
    Write-Output "MISSING-DIR  $agyConfig  (Antigravity)"
    $bad++
} elseif (-not (Test-Path -LiteralPath $agyConfig -PathType Container)) {
    Write-Output "CONFLICT  $agyConfig  (not a directory; Antigravity)"
    $bad++
} else {
    $ours = @($entries | Where-Object { (Resolve-EntryPath $_.path) -eq $wantRoot })
    $label = "$agyManifest  entry $($wantRoot.Replace('\', '/'))"
    $write = $false
    $action = $null
    $writeMsg = $null
    if ($Remove) {
        if ($ours.Count -gt 0) {
            $entries = @($entries | Where-Object { (Resolve-EntryPath $_.path) -ne $wantRoot })
            $write = $true
            $action = 'Remove manifest entry'
            $writeMsg = "REMOVED  $label"
        }
    } elseif ($ours.Count -gt 0) {
        Write-Output "OK  $label"
    } elseif ($Check) {
        Write-Output "ABSENT  $label"
        $bad++
    } else {
        $entries += [pscustomobject]@{ path = $wantRoot.Replace('\', '/') }
        $write = $true
        $action = 'Register manifest entry'
        $writeMsg = "REGISTERED  $label"
    }
    if ($write) {
        if ($PSCmdlet.ShouldProcess($agyManifest, $action)) {
            if ($manifest.PSObject.Properties['entries']) {
                $manifest.entries = $entries
            } else {
                $manifest | Add-Member -NotePropertyName entries -NotePropertyValue $entries
            }
            $json = ConvertTo-Json -InputObject $manifest -Depth 100 -WarningAction Stop
            Write-ManifestAtomic $agyManifest ($json + "`n")
            Write-Output $writeMsg
        }
    }
}

if (-not $Remove -and $bad -gt 0) { exit 1 }
exit 0
