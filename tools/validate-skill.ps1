<#
.SYNOPSIS
  Validate every skill package under ..\skills for cross-engine format, version sync,
  invocation-control parity, reference links, and 5-language table completeness.

.DESCRIPTION
  Checks rules that coding-agent engines enforce silently (often dropping invalid skills
  without an error):
  - LF-only line endings on SKILL.md, agents/openai.yaml, and references/*.md.
  - SKILL.md YAML frontmatter allowed keys, name matching folder and naming pattern,
    double-quoted description (<= 1024 chars, no < or >), and semver metadata.version.
  - README.md first-line version matches metadata.version.
  - User-only invocation pairing: SKILL.md disable-model-invocation: true matches
    agents/openai.yaml policy.allow_implicit_invocation: false.
  - agents/openai.yaml display_name, short_description (25..64 chars), and
    default_prompt containing $<skill-name>.
  - Every references/*.md path cited in SKILL.md exists on disk.
  - Every 5-language table in references/languages.md and references/vague-phrases.md
    has all columns filled.

.PARAMETER RootDir
  Repository root directory containing skills\ and README.md. Defaults to the parent
  of this script's directory.

.EXAMPLE
  pwsh -NoProfile -File tools/validate-skill.ps1
#>
[CmdletBinding()]
param(
    [string]$RootDir = ''
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($RootDir)) {
    $RootDir = Split-Path -Parent $PSScriptRoot
}
$RootDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($RootDir)
$skillsRoot = Join-Path $RootDir 'skills'
$readmePath = Join-Path $RootDir 'README.md'
$utf8 = New-Object Text.UTF8Encoding $false

$allowedFrontmatterKeys = @(
    'name', 'description', 'license', 'allowed-tools', 'metadata', 'disable-model-invocation'
)
$langCols = @(
    ([string][char]0xD55C + [char]0xAD6D + [char]0xC5B4),
    'English',
    ([string][char]0x65E5 + [char]0x672C + [char]0x8A9E),
    ([string][char]0x7B80 + [char]0x4F53),
    ([string][char]0x7E41 + [char]0x9AD4)
)

$failures = New-Object 'System.Collections.Generic.List[string]'

function Add-Failure([string]$Scope, [string]$Message) {
    $failures.Add("FAIL  $Scope  $Message")
}

function Test-LfOnly([string]$Path, [string]$Scope, [string]$Label) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    foreach ($b in $bytes) {
        if ($b -eq 13) {
            Add-Failure $Scope "$Label contains CR/CRLF line endings (LF required)"
            return $false
        }
    }
    return $true
}

function Unquote-YamlString([string]$Value) {
    $v = $Value.Trim()
    if ($v.Length -ge 2 -and $v.StartsWith('"') -and $v.EndsWith('"')) {
        return $v.Substring(1, $v.Length - 2).Replace('\"', '"').Replace('\\', '\')
    }
    if ($v.Length -ge 2 -and $v.StartsWith("'") -and $v.EndsWith("'")) {
        return $v.Substring(1, $v.Length - 2).Replace("''", "'")
    }
    return $v
}

function Split-MarkdownRow([string]$Line) {
    $trimmed = $Line.Trim()
    if (-not ($trimmed.StartsWith('|') -and $trimmed.EndsWith('|'))) { return $null }
    $inner = $trimmed.Substring(1, $trimmed.Length - 2)
    return @($inner -split '\|' | ForEach-Object { $_.Trim() })
}

function Test-FiveLanguageTables([string]$Path, [string]$Scope, [string]$Label) {
    $text = [IO.File]::ReadAllText($Path, $utf8)
    $lines = $text -split "`n"
    $tableCount = 0
    $i = 0
    while ($i -lt ($lines.Count - 1)) {
        $header = Split-MarkdownRow $lines[$i]
        $sep = $lines[$i + 1].Trim()
        if ($header -and $sep -match '^\|[\s:-]+(\|[\s:-]+)+\|$') {
            $hasAllLangs = $true
            foreach ($col in $langCols) {
                if ($header -notcontains $col) { $hasAllLangs = $false; break }
            }
            if ($hasAllLangs) {
                $tableCount++
                $rowIdx = $i + 2
                $dataRows = 0
                while ($rowIdx -lt $lines.Count) {
                    $rowLine = $lines[$rowIdx].Trim()
                    if (-not $rowLine.StartsWith('|')) { break }
                    $cells = Split-MarkdownRow $rowLine
                    $dataRows++
                    if (-not $cells -or $cells.Count -ne $header.Count) {
                        Add-Failure $Scope "$Label line $($rowIdx + 1) has wrong column count (expected $($header.Count))"
                    } else {
                        for ($c = 0; $c -lt $cells.Count; $c++) {
                            if ([string]::IsNullOrWhiteSpace($cells[$c])) {
                                Add-Failure $Scope "$Label line $($rowIdx + 1) has empty cell in column $($c + 1)"
                            }
                        }
                    }
                    $rowIdx++
                }
                if ($dataRows -eq 0) {
                    Add-Failure $Scope "$Label table at line $($i + 1) has no data rows"
                }
                $i = $rowIdx
                continue
            }
        }
        $i++
    }
    if ($tableCount -eq 0) {
        Add-Failure $Scope "$Label has no 5-language markdown table"
    }
}

if (-not (Test-Path -LiteralPath $skillsRoot -PathType Container)) {
    Write-Output "FAIL  package  skills directory not found: $skillsRoot"
    exit 1
}

$skillDirs = @(Get-ChildItem -LiteralPath $skillsRoot -Directory)
if ($skillDirs.Count -eq 0) {
    Write-Output "FAIL  package  no skill folders found under $skillsRoot"
    exit 1
}

$readmeVersion = $null
if (Test-Path -LiteralPath $readmePath -PathType Leaf) {
    $readmeFirstLine = ([IO.File]::ReadAllText($readmePath, $utf8) -split "`r?`n", 2)[0]
    if ($readmeFirstLine -match '\(v(\d+\.\d+\.\d+)\)') {
        $readmeVersion = $Matches[1]
    } else {
        Add-Failure 'README.md' 'first line must contain version formatted as (vX.Y.Z)'
    }
}

foreach ($dir in $skillDirs) {
    $scope = $dir.Name
    $startFailures = $failures.Count
    $skillPath = Join-Path $dir.FullName 'SKILL.md'
    $yamlPath = Join-Path $dir.FullName 'agents\openai.yaml'
    if (-not (Test-Path -LiteralPath $skillPath -PathType Leaf)) {
        Add-Failure $scope 'SKILL.md not found'
        continue
    }

    $null = Test-LfOnly $skillPath $scope 'SKILL.md'
    $skillBytes = ([IO.File]::ReadAllBytes($skillPath)).Length
    $skillText = [IO.File]::ReadAllText($skillPath, $utf8)
    $skillLines = ($skillText -replace "`r?`n\z", '') -split "`r?`n"

    # Parse YAML frontmatter.
    $fm = @{}
    $meta = @{}
    $bodyText = ''
    if ($skillLines.Count -lt 3 -or $skillLines[0] -cne '---') {
        Add-Failure $scope 'SKILL.md must begin with --- frontmatter delimiter'
    } else {
        $endIdx = -1
        for ($i = 1; $i -lt $skillLines.Count; $i++) {
            if ($skillLines[$i] -ceq '---') { $endIdx = $i; break }
        }
        if ($endIdx -lt 0) {
            Add-Failure $scope 'SKILL.md frontmatter is missing closing --- delimiter'
        } else {
            $section = $null
            for ($i = 1; $i -lt $endIdx; $i++) {
                $line = $skillLines[$i]
                if ([string]::IsNullOrWhiteSpace($line)) { continue }
                if ($line -match '^\s+([A-Za-z0-9_-]+):\s*(.*)$') {
                    if ($section -ne 'metadata') {
                        Add-Failure $scope "unexpected indented frontmatter line $($i + 1)"
                        continue
                    }
                    $mKey = $Matches[1]
                    if ($meta.ContainsKey($mKey)) {
                        Add-Failure $scope "duplicate metadata key: $mKey"
                    }
                    $meta[$mKey] = $Matches[2].Trim()
                } elseif ($line -match '^([A-Za-z0-9_-]+):\s*(.*)$') {
                    $k = $Matches[1]
                    $v = $Matches[2].Trim()
                    if ($allowedFrontmatterKeys -notcontains $k) {
                        Add-Failure $scope "disallowed frontmatter key: $k"
                    }
                    if ($fm.ContainsKey($k)) {
                        Add-Failure $scope "duplicate frontmatter key: $k"
                    }
                    $fm[$k] = $v
                    $section = if ($k -eq 'metadata' -and [string]::IsNullOrEmpty($v)) { 'metadata' } else { $null }
                } else {
                    Add-Failure $scope "unrecognized frontmatter line $($i + 1)"
                }
            }
            if ($endIdx + 1 -lt $skillLines.Count) {
                $bodyText = ($skillLines[($endIdx + 1)..($skillLines.Count - 1)] -join "`n").Trim()
            }
            if ([string]::IsNullOrWhiteSpace($bodyText)) {
                Add-Failure $scope 'SKILL.md body is empty'
            }
        }
    }

    # Validate name.
    if (-not $fm.ContainsKey('name') -or [string]::IsNullOrWhiteSpace($fm['name'])) {
        Add-Failure $scope 'frontmatter name is required'
    } else {
        $fmName = Unquote-YamlString $fm['name']
        if ($fmName -cne $scope) {
            Add-Failure $scope "frontmatter name '$fmName' does not match folder name '$scope'"
        }
        if ($fmName.Length -gt 64 -or $fmName -cnotmatch '^[a-z0-9]+(-[a-z0-9]+)*$') {
            Add-Failure $scope "frontmatter name '$fmName' must be lowercase hyphenated (1..64 chars)"
        }
    }

    # Validate description.
    if (-not $fm.ContainsKey('description') -or [string]::IsNullOrWhiteSpace($fm['description'])) {
        Add-Failure $scope 'frontmatter description is required'
    } else {
        $rawDesc = $fm['description']
        if (-not ($rawDesc.Length -ge 2 -and $rawDesc.StartsWith('"') -and $rawDesc.EndsWith('"'))) {
            Add-Failure $scope 'frontmatter description must be wrapped in double quotes'
        }
        $desc = Unquote-YamlString $rawDesc
        if ($desc.Length -eq 0 -or $desc.Length -gt 1024) {
            Add-Failure $scope "frontmatter description length must be 1..1024 (got $($desc.Length))"
        }
        if ($desc.IndexOf('<') -ge 0 -or $desc.IndexOf('>') -ge 0) {
            Add-Failure $scope 'frontmatter description must not contain < or >'
        }
    }

    # Validate disable-model-invocation.
    $dmiValue = $null
    if ($fm.ContainsKey('disable-model-invocation')) {
        $dmiValue = $fm['disable-model-invocation']
        if ($dmiValue -cne 'true' -and $dmiValue -cne 'false') {
            Add-Failure $scope "disable-model-invocation must be true or false (got '$dmiValue')"
        }
    }

    # Validate metadata.version and README.md version sync.
    $version = $null
    if (-not $meta.ContainsKey('version') -or [string]::IsNullOrWhiteSpace($meta['version'])) {
        Add-Failure $scope 'metadata.version is required'
    } else {
        $version = Unquote-YamlString $meta['version']
        if ($version -notmatch '^\d+\.\d+\.\d+$') {
            Add-Failure $scope "metadata.version must be semver X.Y.Z (got '$version')"
        } elseif ($readmeVersion -and $version -cne $readmeVersion) {
            Add-Failure $scope "metadata.version ($version) does not match README.md (v$readmeVersion)"
        }
    }

    # Validate agents/openai.yaml.
    if (-not (Test-Path -LiteralPath $yamlPath -PathType Leaf)) {
        Add-Failure $scope 'agents/openai.yaml not found'
    } else {
        $null = Test-LfOnly $yamlPath $scope 'agents/openai.yaml'
        $yamlLines = [IO.File]::ReadAllText($yamlPath, $utf8) -split "`r?`n"
        $yamlInterface = @{}
        $yamlPolicy = @{}
        $yamlSection = $null
        for ($i = 0; $i -lt $yamlLines.Count; $i++) {
            $line = $yamlLines[$i]
            if ([string]::IsNullOrWhiteSpace($line) -or $line.TrimStart().StartsWith('#')) { continue }
            if ($line -match '^([A-Za-z0-9_-]+):\s*$') {
                $yamlSection = $Matches[1]
            } elseif ($line -match '^\s+([A-Za-z0-9_-]+):\s*(.*)$') {
                if ($yamlSection -eq 'interface') {
                    $yamlInterface[$Matches[1]] = $Matches[2].Trim()
                } elseif ($yamlSection -eq 'policy') {
                    $yamlPolicy[$Matches[1]] = $Matches[2].Trim()
                } else {
                    Add-Failure $scope "agents/openai.yaml unexpected section '$yamlSection' at line $($i + 1)"
                }
            } else {
                Add-Failure $scope "agents/openai.yaml unrecognized line $($i + 1)"
            }
        }

        if (-not $yamlInterface.ContainsKey('display_name') -or
            [string]::IsNullOrWhiteSpace((Unquote-YamlString $yamlInterface['display_name']))) {
            Add-Failure $scope 'agents/openai.yaml interface.display_name is required'
        }

        if (-not $yamlInterface.ContainsKey('short_description')) {
            Add-Failure $scope 'agents/openai.yaml interface.short_description is required'
        } else {
            $shortDesc = Unquote-YamlString $yamlInterface['short_description']
            if ($shortDesc.Length -lt 25 -or $shortDesc.Length -gt 64) {
                Add-Failure $scope "agents/openai.yaml short_description length must be 25..64 (got $($shortDesc.Length))"
            }
        }

        if (-not $yamlInterface.ContainsKey('default_prompt')) {
            Add-Failure $scope 'agents/openai.yaml interface.default_prompt is required'
        } else {
            $defaultPrompt = Unquote-YamlString $yamlInterface['default_prompt']
            $wantToken = '$' + $scope
            if ($defaultPrompt.IndexOf($wantToken, [StringComparison]::Ordinal) -lt 0) {
                Add-Failure $scope "agents/openai.yaml default_prompt must contain $wantToken"
            }
        }

        $allowImplicit = $null
        if ($yamlPolicy.ContainsKey('allow_implicit_invocation')) {
            $allowImplicit = $yamlPolicy['allow_implicit_invocation']
            if ($allowImplicit -cne 'true' -and $allowImplicit -cne 'false') {
                Add-Failure $scope "agents/openai.yaml policy.allow_implicit_invocation must be true or false (got '$allowImplicit')"
            }
        }

        $dmiTrue = ($dmiValue -ceq 'true')
        $implicitFalse = ($allowImplicit -ceq 'false')
        if ($dmiTrue -ne $implicitFalse) {
            Add-Failure $scope 'user-only flags mismatch: disable-model-invocation: true must pair with policy.allow_implicit_invocation: false'
        }
    }

    # Validate referenced relative files and references/*.md LF + multilingual tables.
    $refMatches = [regex]::Matches($bodyText, 'references/[A-Za-z0-9._/-]+\.md')
    $seenRefs = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($m in $refMatches) {
        if ($seenRefs.Add($m.Value)) {
            $refFull = Join-Path $dir.FullName ($m.Value -replace '/', '\')
            if (-not (Test-Path -LiteralPath $refFull -PathType Leaf)) {
                Add-Failure $scope "referenced file not found: $($m.Value)"
            }
        }
    }

    $refsDir = Join-Path $dir.FullName 'references'
    if (Test-Path -LiteralPath $refsDir -PathType Container) {
        foreach ($refFile in @(Get-ChildItem -LiteralPath $refsDir -Filter '*.md' -File)) {
            $rel = 'references/' + $refFile.Name
            $null = Test-LfOnly $refFile.FullName $scope $rel
            if ($refFile.Name -in 'languages.md', 'vague-phrases.md') {
                Test-FiveLanguageTables $refFile.FullName $scope $rel
            }
        }
    }

    if ($failures.Count -eq $startFailures) {
        Write-Output "OK  $scope  (v$version, SKILL.md $($skillLines.Count) lines / $skillBytes bytes)"
    }
}

if ($failures.Count -gt 0) {
    foreach ($f in $failures) { Write-Output $f }
    exit 1
}
exit 0
