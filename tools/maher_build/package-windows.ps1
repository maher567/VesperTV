# SPDX-License-Identifier: GPL-3.0-only
# Local test package only. No upload, installer registration or release signing.
[CmdletBinding()]
param([switch]$SkipBuild)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
Push-Location $root
try {
    $revision = (& git rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or $revision -notmatch '^[0-9a-f]{40}$') {
        throw 'Cannot identify the source revision.'
    }
    function Assert-CleanSource {
        $dirty = & git status --porcelain --untracked-files=no
        if ($LASTEXITCODE -ne 0 -or $dirty) {
            throw 'Tracked files changed; commit or restore them before packaging.'
        }
    }
    Assert-CleanSource
    if (-not $SkipBuild) {
        & flutter pub get
        if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
        & flutter build windows --release
        if ($LASTEXITCODE -ne 0) { throw 'Windows build failed.' }
    }
    Assert-CleanSource
    $bundle = Join-Path $root 'build/windows/x64/runner/Release'
    foreach ($required in @('MaherStreamPro.exe','flutter_windows.dll','data/flutter_assets','data/app.so')) {
        if (-not (Test-Path -LiteralPath (Join-Path $bundle $required))) {
            throw "Incomplete Windows bundle: $required"
        }
    }
    $output = Join-Path $root 'build/maher-preview'
    New-Item -ItemType Directory -Path $output -Force | Out-Null
    $short = $revision.Substring(0,12)
    $zip = Join-Path $output "MaherStreamPro-windows-x64-preview-$short.zip"
    if (Test-Path -LiteralPath $zip) { throw "Preview already exists: $zip" }
    $stage = Join-Path $output ("stage-" + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $stage | Out-Null
    try {
        Get-ChildItem -LiteralPath $bundle -Force | Copy-Item -Destination $stage -Recurse -Force
        foreach ($notice in @('LICENSE','TRADEMARKS.md','APP_STORE_EXCEPTION.md')) {
            if (Test-Path -LiteralPath $notice) { Copy-Item -LiteralPath $notice -Destination $stage }
        }
        @(
            'Maher Stream Pro - LOCAL TEST PREVIEW, not a signed release.'
            'Based on VesperTV; original authorship and license retained.'
            'Source: https://github.com/maher567/VesperTV'
            "Revision: $revision"
            'Extract the entire archive before running MaherStreamPro.exe.'
            'No bundled playlists or accounts. Automatic updates disabled by default.'
        ) | Set-Content -LiteralPath (Join-Path $stage 'SOURCE.txt') -Encoding UTF8
        $files = @(Get-ChildItem -LiteralPath $stage -Recurse -File | Sort-Object FullName | ForEach-Object {
            [ordered]@{
                path = $_.FullName.Substring($stage.Length + 1).Replace('\','/')
                sha256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
                bytes = $_.Length
            }
        })
        [ordered]@{
            product = 'Maher Stream Pro'
            revision = $revision
            platform = 'windows-x64'
            status = 'local-test-preview'
            files = $files
        } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $stage 'preview-manifest.json') -Encoding UTF8
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::CreateFromDirectory($stage, $zip)
        $archive = [IO.Compression.ZipFile]::OpenRead($zip)
        try {
            foreach ($entry in @('MaherStreamPro.exe','preview-manifest.json','LICENSE','SOURCE.txt')) {
                if ($null -eq $archive.GetEntry($entry)) { throw "ZIP missing $entry" }
            }
        } finally { $archive.Dispose() }
        $hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
        "$hash  $([IO.Path]::GetFileName($zip))" | Set-Content -LiteralPath "$zip.sha256" -Encoding ASCII
        Write-Output "Local preview: $zip"
        Write-Output "SHA256: $hash"
    } finally {
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
} finally {
    Pop-Location
}
