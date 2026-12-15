<#
.SYNOPSIS
  Link every skill under ..\skills into each agent engine's global skill folder (Windows junctions).

.DESCRIPTION
  The package folder is the single source. Each engine reads a junction, so an edit here is seen
  by every engine in its next session. Existing entries that are not links to this package are
  reported as CONFLICT and left untouched. Engine folders that do not exist are not created.

.PARAMETER Check
  Report only; change nothing. Exit 1 if any link is absent, wrong or conflicting.

.PARAMETER Remove
  Remove only the junctions that point into this package (targets are never touched).

.EXAMPLE
  pwsh -NoProfile -File tools/install-links.ps1 -Check
#>
param(
    [switch]$Check,
    [switch]$Remove
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$skills = @(Get-ChildItem -LiteralPath (Join-Path $root 'skills') -Directory |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'SKILL.md') })
$targets = @(
    @{ Engine = 'Codex, OpenCode'; Dir = (Join-Path $HOME '.agents\skills') },
    @{ Engine = 'Claude Code, OpenCode'; Dir = (Join-Path $HOME '.claude\skills') },
    @{ Engine = 'Antigravity'; Dir = (Join-Path $HOME '.gemini\config\skills') },
    @{ Engine = 'Kiro'; Dir = (Join-Path $HOME '.kiro\skills') }
)

function Get-Norm([string]$Path) {
    return [IO.Path]::GetFullPath($Path).TrimEnd('\')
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
        $isOurs = $false
        if ($item -and $item.LinkType) {
            $dest = @($item.Target)[0]
            if ($dest -and (Get-Norm $dest) -eq $want) { $isOurs = $true }
        }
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

if ($Check -and $bad -gt 0) { exit 1 }
if (-not $Check -and -not $Remove -and $bad -gt 0) { exit 1 }
exit 0
