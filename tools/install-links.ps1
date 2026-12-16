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
#>
[CmdletBinding(DefaultParameterSetName = 'Install')]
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

$bad = 0
foreach ($t in $targets) {
    if (-not (Test-Path -LiteralPath $t.Dir)) {
        Write-Output "MISSING-DIR  $($t.Dir)  ($($t.Engine))"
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
                [IO.Directory]::Delete($link, $false)
                Write-Output "REMOVED  $link"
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
        New-Item -ItemType Junction -Path $link -Target $s.FullName | Out-Null
        Write-Output "LINKED  $link -> $want"
    }
}

# Antigravity: drop junctions this script made earlier; they are never discovered.
if (Test-Path -LiteralPath $agyLegacyDir) {
    foreach ($s in $skills) {
        $link = Join-Path $agyLegacyDir $s.Name
        if (Test-OurLink $link (Get-Norm $s.FullName)) {
            if ($Check) {
                Write-Output "LEGACY  $link  (junction Antigravity ignores; run without -Check to remove)"
            } else {
                [IO.Directory]::Delete($link, $false)
                Write-Output "REMOVED  $link  (Antigravity ignores junctions)"
            }
        }
    }
}

# Antigravity: one entry for this package's skills folder in the global discovery manifest.
function Resolve-EntryPath([string]$Path) {
    if ($Path -match '^~([\\/]|$)') { $Path = $HomeDir.TrimEnd('\', '/') + $Path.Substring(1) }
    if (-not [IO.Path]::IsPathRooted($Path)) { $Path = Join-Path $agyConfig $Path }
    return Get-Norm $Path
}

$wantRoot = Get-Norm $skillsRoot
if (-not (Test-Path -LiteralPath $agyConfig)) {
    Write-Output "MISSING-DIR  $agyConfig  (Antigravity)"
    $bad++
} else {
    $manifest = $null
    $manifestOk = $true
    if (Test-Path -LiteralPath $agyManifest) {
        try {
            $raw = Get-Content -LiteralPath $agyManifest -Raw -Encoding utf8
            # ConvertFrom-Json can unwrap a single-element array into an object.
            if ([string]::IsNullOrWhiteSpace($raw) -or -not $raw.TrimStart().StartsWith('{')) {
                $manifestOk = $false
            } else {
                $options = @{}
                if ((Get-Command ConvertFrom-Json).Parameters.ContainsKey('DateKind')) {
                    $options.DateKind = 'String'
                }
                $manifest = ConvertFrom-Json -InputObject $raw @options
            }
        } catch {
            $manifestOk = $false
        }
        if ($manifestOk -and -not ($null -ne $manifest -and $manifest.GetType().FullName -eq 'System.Management.Automation.PSCustomObject')) {
            $manifestOk = $false
        }
        if ($manifestOk -and $manifest.PSObject.Properties['entries'] -and $null -ne $manifest.entries -and -not ($manifest.entries -is [array])) {
            $manifestOk = $false
        }
    }
    if (-not $manifestOk) {
        Write-Output "CONFLICT  $agyManifest  (invalid manifest; left untouched)"
        exit 1
    } else {
        if (-not $manifest) { $manifest = [pscustomobject]@{} }
        $entries = @()
        if ($manifest.PSObject.Properties['entries'] -and $null -ne $manifest.entries) { $entries = @($manifest.entries) }
        $ours = @($entries | Where-Object { $_.path -and (Resolve-EntryPath $_.path) -eq $wantRoot })
        $label = "$agyManifest  entry $($wantRoot.Replace('\', '/'))"
        $write = $false
        if ($Remove) {
            if ($ours.Count -gt 0) {
                $entries = @($entries | Where-Object { -not ($_.path -and (Resolve-EntryPath $_.path) -eq $wantRoot) })
                $write = $true
                Write-Output "REMOVED  $label"
            }
        } elseif ($ours.Count -gt 0) {
            Write-Output "OK  $label"
        } elseif ($Check) {
            Write-Output "ABSENT  $label"
            $bad++
        } else {
            $entries += [pscustomobject]@{ path = $wantRoot.Replace('\', '/') }
            $write = $true
            Write-Output "REGISTERED  $label"
        }
        if ($write) {
            if ($manifest.PSObject.Properties['entries']) {
                $manifest.entries = $entries
            } else {
                $manifest | Add-Member -NotePropertyName entries -NotePropertyValue $entries
            }
            $json = ConvertTo-Json -InputObject $manifest -Depth 100 -WarningAction Stop
            [IO.File]::WriteAllText($agyManifest, $json + "`n", (New-Object Text.UTF8Encoding $false))
        }
    }
}

if (-not $Remove -and $bad -gt 0) { exit 1 }
exit 0
