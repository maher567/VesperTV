# SPDX-License-Identifier: GPL-3.0-only
# Local test package only. No upload, installer registration or release signing.
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
Push-Location $root
try {
    $revision = (& git rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or $revision -notmatch '^[0-9a-f]{40}$') {
        throw 'Cannot identify the source revision.'
    }
    function Get-TrackedChanges {
        $names = @(& git -c core.quotepath=false diff --name-only HEAD)
        if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect tracked source changes.' }
        return $names
    }
    $initial = @(& git status --porcelain --untracked-files=normal)
    if ($LASTEXITCODE -ne 0 -or $initial.Count -ne 0) {
        $initial | Write-Output
        throw 'Start with a clean checkout before building the preview.'
    }
    & flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Locked dependency resolution failed.' }
    & flutter build windows --release --no-pub
    if ($LASTEXITCODE -ne 0) { throw 'Windows build failed.' }

    # Flutter may regenerate these tracked registrants. Nothing else is
    # allowed to change, including the dependency lockfile and app source.
    $generatedOnly = @(
        'linux/flutter/generated_plugin_registrant.cc',
        'linux/flutter/generated_plugin_registrant.h',
        'linux/flutter/generated_plugins.cmake',
        'macos/Flutter/GeneratedPluginRegistrant.swift',
        'windows/flutter/generated_plugin_registrant.cc',
        'windows/flutter/generated_plugin_registrant.h',
        'windows/flutter/generated_plugins.cmake'
    )
    $changes = @(Get-TrackedChanges)
    $unexpected = @($changes | Where-Object { $_ -cnotin $generatedOnly })
    if ($unexpected.Count -ne 0) {
        $unexpected | Write-Output
        throw 'Unexpected tracked source changes after build.'
    }
    $generated = @($changes | Sort-Object | ForEach-Object {
        if (-not (Test-Path -LiteralPath $_ -PathType Leaf)) {
            throw "Generated file was removed: $_"
        }
        [ordered]@{
            path = $_
            sha256 = (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash.ToLowerInvariant()
        }
    })
    $untracked = @(& git ls-files --others --exclude-standard)
    if ($LASTEXITCODE -ne 0 -or $untracked.Count -ne 0) {
        $untracked | Write-Output
        throw 'Unexpected untracked files after build.'
    }
    $builtRevision = (& git rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or $builtRevision -cne $revision) {
        throw 'Source revision changed during build.'
    }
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
    if ((Test-Path -LiteralPath $zip) -or (Test-Path -LiteralPath "$zip.sha256")) { throw "Preview already exists: $zip" }
    $pendingZip = "$zip.partial"
    if (Test-Path -LiteralPath $pendingZip) { throw "Incomplete previous package: $pendingZip" }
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
            generatedSourceChanges = $generated
            files = $files
        } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $stage 'preview-manifest.json') -Encoding UTF8
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::CreateFromDirectory($stage, $pendingZip)
        $archive = [IO.Compression.ZipFile]::OpenRead($pendingZip)
        try {
            foreach ($entry in @('MaherStreamPro.exe','preview-manifest.json','LICENSE','SOURCE.txt')) {
                if ($null -eq $archive.GetEntry($entry)) { throw "ZIP missing $entry" }
            }
            if ($archive.Entries.Count -lt $files.Count + 1) {
                throw 'Archive entry count is incomplete.'
            }
            foreach ($item in $files) {
                $entry = $archive.GetEntry($item.path)
                if ($null -eq $entry -or $entry.Length -ne $item.bytes) {
                    throw "Archive entry missing or truncated: $($item.path)"
                }
                $stream = $entry.Open()
                try {
                    $actual = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash.ToLowerInvariant()
                    if ($actual -cne $item.sha256) { throw "Archive hash mismatch: $($item.path)" }
                } finally { $stream.Dispose() }
            }
        } finally { $archive.Dispose() }
        $hash = (Get-FileHash -LiteralPath $pendingZip -Algorithm SHA256).Hash.ToLowerInvariant()
        Move-Item -LiteralPath $pendingZip -Destination $zip
        "$hash  $([IO.Path]::GetFileName($zip))" | Set-Content -LiteralPath "$zip.sha256" -Encoding ASCII
        Write-Output "Local preview: $zip"
        Write-Output "SHA256: $hash"
    } finally {
        if (Test-Path -LiteralPath $pendingZip) { Remove-Item -LiteralPath $pendingZip -Force }
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
} finally {
    Pop-Location
}
