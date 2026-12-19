# Run with pwsh and Windows PowerShell 5.1. Never use the real home directory.
$ErrorActionPreference = 'Stop'
$installer = Join-Path $PSScriptRoot 'install-links.ps1'
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('sharpen-' + [guid]::NewGuid())
$folders = '.agents\skills', '.claude\skills', '.kiro\skills', '.gemini\config'
$manifest = Join-Path $fixture '.gemini\config\skills.json'
$utf8 = New-Object Text.UTF8Encoding $false
$utf8Bom = New-Object Text.UTF8Encoding $true

function Test-InstallResult([int]$Expected, [string[]]$Flags = @(), [string]$MustContain = '') {
    $options = @{}
    foreach ($flag in $Flags) { $options[$flag] = $true }
    $output = & $installer -HomeDir $fixture @options
    $text = ($output -join "`n")
    if ($LASTEXITCODE -ne $Expected) { throw "Expected $Expected for [$Flags], got $LASTEXITCODE. $text" }
    if ($MustContain -and $text.IndexOf($MustContain, [StringComparison]::OrdinalIgnoreCase) -lt 0) {
        throw "Expected [$Flags] output to contain '$MustContain'. $text"
    }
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

    # Fresh install when skills.json is absent + -WhatIf dry-run + remove last entry.
    [IO.File]::Delete($manifest)
    Test-InstallResult 0 @('WhatIf')
    Test-LinkCount 0
    if (Test-Path -LiteralPath $manifest) { throw '-WhatIf created manifest' }
    Test-InstallResult 0
    Test-LinkCount 3
    Test-InstallResult 0 Check
    $freshInstalled = [IO.File]::ReadAllText($manifest, $utf8)
    Test-InstallResult 0 @('Remove', 'WhatIf')
    Test-LinkCount 3
    if ([IO.File]::ReadAllText($manifest, $utf8) -cne $freshInstalled) { throw '-Remove -WhatIf changed manifest' }
    Test-InstallResult 0 Remove
    Test-LinkCount 0
    Test-InstallResult 1 Check
    $emptyAfterRemove = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($manifest, $utf8))
    if ($emptyAfterRemove.entries.Count -ne 0) { throw 'Expected empty entries after removing sole entry' }
    $leftoverTmp = @(Get-ChildItem -LiteralPath (Split-Path -Parent $manifest) -Filter '.skills.json.*.tmp' -Force)
    if ($leftoverTmp.Count -ne 0) { throw "Leftover temp files: $leftoverTmp" }

    # UTF-8 BOM + non-ASCII path preservation across install and remove.
    $koreanPath = 'C:/Users/' + ([string][char]0xD64D + [char]0xAE38 + [char]0xB3D9) + '/skills'
    [IO.File]::WriteAllText($manifest, "{`"entries`":[{`"path`":`"$koreanPath`"}]}", $utf8Bom)
    Test-InstallResult 0
    Test-InstallResult 0 Remove
    $bomResult = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($manifest, $utf8))
    if ($bomResult.entries.Count -ne 1 -or $bomResult.entries[0].path -cne $koreanPath) {
        throw 'Failed to preserve UTF-8 non-ASCII entry path'
    }

    # Non-directory file occupying an engine dir reports CONFLICT cleanly instead of throwing.
    $kiroDir = Join-Path $fixture '.kiro\skills'
    [IO.Directory]::Delete($kiroDir, $false)
    [IO.File]::WriteAllText($kiroDir, 'file-blocker', $utf8)
    Test-InstallResult 1 @() 'CONFLICT'
    if ([IO.File]::ReadAllText($kiroDir, $utf8) -cne 'file-blocker') { throw 'Modified blocking file at .kiro\skills' }
    Test-InstallResult 0 Remove
    [IO.File]::Delete($kiroDir)
    [void][IO.Directory]::CreateDirectory($kiroDir)

    $agyDir = Join-Path $fixture '.gemini\config'
    [IO.File]::Delete($manifest)
    [IO.Directory]::Delete($agyDir, $false)
    [IO.File]::WriteAllText($agyDir, 'config-blocker', $utf8)
    Test-InstallResult 1 @() 'CONFLICT'
    if ([IO.File]::ReadAllText($agyDir, $utf8) -cne 'config-blocker') { throw 'Modified blocking file at .gemini\config' }
    Test-InstallResult 0 Remove
    [IO.File]::Delete($agyDir)
    [void][IO.Directory]::CreateDirectory($agyDir)

    Write-Output "Install, check, reinstall, WhatIf, BOM/UTF-8, file-conflict, invalid entries and remove OK ($($PSVersionTable.PSVersion))"
} finally {
    # Delete only known fixture files and empty directories. Never traverse junctions.
    if ([IO.File]::Exists($manifest)) { [IO.File]::Delete($manifest) }
    foreach ($folder in $folders) {
        $dir = Join-Path $fixture $folder
        if ([IO.File]::Exists($dir)) {
            [IO.File]::Delete($dir)
        } elseif ([IO.Directory]::Exists($dir)) {
            $link = Join-Path $dir 'prompt-sharpen'
            if ([IO.Directory]::Exists($link)) { [IO.Directory]::Delete($link, $false) }
            [IO.Directory]::Delete($dir, $false)
        }
        $parent = Split-Path $dir -Parent
        if ([IO.Directory]::Exists($parent)) { [IO.Directory]::Delete($parent, $false) }
    }
    if ([IO.Directory]::Exists($fixture)) { [IO.Directory]::Delete($fixture, $false) }
}
