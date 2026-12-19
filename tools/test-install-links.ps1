# Run with pwsh and Windows PowerShell 5.1. Never use the real home directory.
$ErrorActionPreference = 'Stop'
$installer = Join-Path $PSScriptRoot 'install-links.ps1'
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('sharpen-' + [guid]::NewGuid())
$folders = '.agents\skills', '.claude\skills', '.kiro\skills', '.gemini\config'
$manifest = Join-Path $fixture '.gemini\config\skills.json'
$utf8 = New-Object Text.UTF8Encoding $false

function Test-InstallResult([int]$Expected, [string[]]$Flags = @()) {
    $options = @{}
    foreach ($flag in $Flags) { $options[$flag] = $true }
    $output = & $installer -HomeDir $fixture @options
    if ($LASTEXITCODE -ne $Expected) { throw "Expected $Expected for [$Flags], got $LASTEXITCODE. $output" }
}

function Test-LinkCount([int]$Expected) {
    $links = @($folders | Where-Object { Test-Path -LiteralPath (Join-Path $fixture "$_\prompt-sharpen") })
    if ($links.Count -ne $Expected) { throw "Expected $Expected links, found $links" }
}

foreach ($folder in $folders) { [void][IO.Directory]::CreateDirectory((Join-Path $fixture $folder)) }
try {
    $arrayPath = '{"entries":[{"path":["bad"]}]}'
    foreach ($invalid in '[{}]', '{"entries":null}', '{"entries":{}}', '{"entries":[null]}',
        '{"entries":[{}]}', '{"entries":[{"path":" "}]}', $arrayPath) {
        [IO.File]::WriteAllText($manifest, $invalid, $utf8)
        Test-InstallResult 1
        Test-LinkCount 0
        if ([IO.File]::ReadAllText($manifest) -cne $invalid) { throw 'Changed invalid manifest' }
    }
    [IO.File]::WriteAllText($manifest, '{"entries":[{"path":"other","exclude":["demo"]}],"custom":1}', $utf8)
    Test-InstallResult 0
    Test-LinkCount 3
    $installed = [IO.File]::ReadAllText($manifest)
    Test-InstallResult 0 Check
    Test-InstallResult 0
    if ([IO.File]::ReadAllText($manifest) -cne $installed) { throw 'Non-idempotent install' }
    [IO.File]::WriteAllText($manifest, $arrayPath, $utf8)
    Test-InstallResult 1 Check
    Test-InstallResult 1 Remove
    Test-LinkCount 3
    if ([IO.File]::ReadAllText($manifest) -cne $arrayPath) { throw 'Changed invalid manifest on remove' }
    [IO.File]::WriteAllText($manifest, $installed, $utf8)
    Test-InstallResult 0 Remove
    Test-LinkCount 0
    Test-InstallResult 1 Check
    $result = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($manifest))
    if ($result.entries.Count -ne 1 -or $result.entries[0].path -ne 'other' -or
        $result.entries[0].exclude[0] -ne 'demo' -or $result.custom -ne 1) { throw 'Lost unrelated settings' }
    Write-Output "Install, check, reinstall, invalid entries and remove OK ($($PSVersionTable.PSVersion))"
} finally {
    # Delete only known fixture files and empty directories. Never traverse junctions.
    [IO.File]::Delete($manifest)
    foreach ($folder in $folders) {
        $dir = Join-Path $fixture $folder
        $link = Join-Path $dir 'prompt-sharpen'
        if ([IO.Directory]::Exists($link)) { [IO.Directory]::Delete($link, $false) }
        [IO.Directory]::Delete($dir, $false)
        [IO.Directory]::Delete((Split-Path $dir -Parent), $false)
    }
    [IO.Directory]::Delete($fixture, $false)
}
