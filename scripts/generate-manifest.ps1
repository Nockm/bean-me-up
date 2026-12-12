# Windows PowerShell 5.1 or later. No Node.js or third-party modules needed.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$coffeeRoot = Join-Path $root 'coffees'
$versionPatterns = [ordered]@{
    'index.html'   = '(?<=<span class="app-version">Version )[0-9]+(?=</span>)'
    'sw.js'        = "(?<=const CACHE = 'bean-me-up-v)[0-9]+(?=';)"
    'package.json' = '(?<="version": "[0-9]+\.[0-9]+\.)[0-9]+(?=")'
}
$updates = [ordered]@{}
$originals = @{}
$written = @()
$encoding = New-Object Text.UTF8Encoding($false)
try {
    $version = 0
    foreach ($file in $versionPatterns.Keys) {
        $path = Join-Path $root $file
        $originals[$path] = [IO.File]::ReadAllText($path)
        $matchesInFile = [regex]::Matches($originals[$path], $versionPatterns[$file])
        if ($matchesInFile.Count -ne 1) { throw "Expected one version number in $file." }
        $version = [Math]::Max($version, [int]$matchesInFile[0].Value)
    }
    $version++
    foreach ($file in $versionPatterns.Keys) {
        $path = Join-Path $root $file
        $updates[$path] = [regex]::Replace($originals[$path], $versionPatterns[$file], [string]$version)
    }

    $coffees = @(
        foreach ($folder in (Get-ChildItem -LiteralPath $coffeeRoot -Directory | Where-Object { -not $_.Name.StartsWith('.') } | Sort-Object Name)) {
            $images = @(
                Get-ChildItem -LiteralPath $folder.FullName -File |
                    Where-Object { -not $_.Name.StartsWith('.') -and $_.Extension -match '^\.(avif|gif|jpe?g|png|svg|webp)$' } |
                    Sort-Object Name |
                    ForEach-Object { 'coffees/' + [Uri]::EscapeDataString($folder.Name) + '/' + [Uri]::EscapeDataString($_.Name) }
            )
            if ($images.Count -gt 0) {
                $coffee = [ordered]@{ title = $folder.Name; images = $images }
                $details = Join-Path $folder.FullName 'card.json'
                if (Test-Path -LiteralPath $details -PathType Leaf) {
                    try {
                        $coffee['facts'] = Get-Content -LiteralPath $details -Raw -Encoding UTF8 | ConvertFrom-Json
                    } catch {
                        throw "Could not read ${details}: $_"
                    }
                }
                [pscustomobject]$coffee
            }
        }
    )
    $json = ConvertTo-Json -InputObject $coffees -Depth 5
    $destination = Join-Path $root 'coffees.json'
    $temporary = Join-Path $root ('coffees-' + [guid]::NewGuid().ToString() + '.tmp')
    [IO.File]::WriteAllText($temporary, $json + [Environment]::NewLine, $encoding)
    foreach ($path in $updates.Keys) {
        [IO.File]::WriteAllText($path, $updates[$path], $encoding)
        $written += $path
    }
    Move-Item -LiteralPath $temporary -Destination $destination -Force
    Write-Host ('Updated coffees.json: ' + $coffees.Count + ' available coffees.')
    Write-Host "Updated to Version $version (offline cache v$version, package patch $version)."
} catch {
    foreach ($path in $written) {
        try {
            [IO.File]::WriteAllText($path, $originals[$path], $encoding)
        } catch {
            Write-Warning "Could not restore ${path}: $_"
        }
    }
    Write-Error -ErrorAction Continue $_
    exit 1
} finally {
    if ($temporary -and (Test-Path -LiteralPath $temporary)) { Remove-Item -LiteralPath $temporary -Force }
}
