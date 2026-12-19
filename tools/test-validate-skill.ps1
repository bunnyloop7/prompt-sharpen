# Run with pwsh and Windows PowerShell 5.1. Uses isolated temp copies for negative cases.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$validator = Join-Path $PSScriptRoot 'validate-skill.ps1'
$utf8 = New-Object Text.UTF8Encoding $false

function Invoke-Validate([string]$TargetRoot, [int]$Expected, [string]$CaseName, [string]$MustContain = '') {
    $out = & $validator -RootDir $TargetRoot
    $text = ($out -join "`n")
    if ($LASTEXITCODE -ne $Expected) {
        throw "[$CaseName] Expected exit $Expected, got $LASTEXITCODE. Output:`n$text"
    }
    if ($MustContain -and $text.IndexOf($MustContain, [StringComparison]::OrdinalIgnoreCase) -lt 0) {
        throw "[$CaseName] Expected output to contain '$MustContain'. Output:`n$text"
    }
}

function Copy-RepoFixture([string]$Dest) {
    [void][IO.Directory]::CreateDirectory($Dest)
    Copy-Item -LiteralPath (Join-Path $root 'README.md') -Destination (Join-Path $Dest 'README.md')
    Copy-Item -LiteralPath (Join-Path $root 'skills') -Destination (Join-Path $Dest 'skills') -Recurse
}

# 1. Live repository must pass.
Invoke-Validate $root 0 'live-repo' 'OK  prompt-sharpen'

$cases = @(
    @{
        Name = 'crlf-skill'
        Match = 'CRLF'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\SKILL.md'
            $t = ([IO.File]::ReadAllText($p, $utf8)) -replace "`n", "`r`n"
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'disallowed-frontmatter-key'
        Match = 'disallowed frontmatter key'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\SKILL.md'
            $t = ([IO.File]::ReadAllText($p, $utf8)) -replace '(?m)^disable-model-invocation:', "unknown-key: 1`ndisable-model-invocation:"
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'angle-bracket-description'
        Match = '< or >'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\SKILL.md'
            $t = ([IO.File]::ReadAllText($p, $utf8)) -replace '(?m)^description:\s*"[^"]+"', 'description: "bad <tag> description"'
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'unquoted-description'
        Match = 'double quotes'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\SKILL.md'
            $t = ([IO.File]::ReadAllText($p, $utf8)) -replace '(?m)^description:\s*"([^"]+)"', 'description: $1'
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'too-long-description'
        Match = '1..1024'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\SKILL.md'
            $long = 'a' * 1025
            $t = ([IO.File]::ReadAllText($p, $utf8)) -replace '(?m)^description:\s*"[^"]+"', ('description: "' + $long + '"')
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'name-folder-mismatch'
        Match = 'does not match folder name'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\SKILL.md'
            $t = ([IO.File]::ReadAllText($p, $utf8)) -replace '(?m)^name:\s*prompt-sharpen', 'name: other-skill'
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'invocation-pair-mismatch'
        Match = 'user-only flags mismatch'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\agents\openai.yaml'
            $t = ([IO.File]::ReadAllText($p, $utf8)) -replace 'allow_implicit_invocation:\s*false', 'allow_implicit_invocation: true'
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'short-description-too-short'
        Match = '25..64'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\agents\openai.yaml'
            $t = ([IO.File]::ReadAllText($p, $utf8)) -replace '(?m)short_description:\s*"[^"]+"', 'short_description: "too short"'
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'missing-default-prompt-token'
        Match = 'must contain $prompt-sharpen'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\agents\openai.yaml'
            $t = ([IO.File]::ReadAllText($p, $utf8)) -replace '\$prompt-sharpen', 'prompt-sharpen'
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'version-readme-mismatch'
        Match = 'does not match README.md'
        Mutate = {
            param($d)
            $p = Join-Path $d 'README.md'
            $t = ([IO.File]::ReadAllText($p, $utf8)) -replace '\(v\d+\.\d+\.\d+\)', '(v9.9.9)'
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'missing-reference-file'
        Match = 'referenced file not found'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\SKILL.md'
            $t = ([IO.File]::ReadAllText($p, $utf8)) + "`nSee ``references/missing.md``.`n"
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'empty-language-cell'
        Match = 'empty cell'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\references\languages.md'
            $t = ([IO.File]::ReadAllText($p, $utf8)).TrimEnd("`r", "`n") + "`n| 6 | a | b | c | d |  |`n"
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    },
    @{
        Name = 'empty-vague-phrase-cell'
        Match = 'empty cell'
        Mutate = {
            param($d)
            $p = Join-Path $d 'skills\prompt-sharpen\references\vague-phrases.md'
            $t = ([IO.File]::ReadAllText($p, $utf8)).TrimEnd("`r", "`n") + "`n| x | a | b | c | d |  | g |`n"
            [IO.File]::WriteAllText($p, $t, $utf8)
        }
    }
)

foreach ($case in $cases) {
    $fixture = Join-Path ([IO.Path]::GetTempPath()) ('validate-test-' + [guid]::NewGuid().ToString('N'))
    try {
        Copy-RepoFixture $fixture
        & $case.Mutate $fixture
        Invoke-Validate $fixture 1 $case.Name $case.Match
    } finally {
        if (Test-Path -LiteralPath $fixture) {
            Remove-Item -LiteralPath $fixture -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

Write-Output "Validate live repo and $($cases.Count) negative cases OK ($($PSVersionTable.PSVersion))"
