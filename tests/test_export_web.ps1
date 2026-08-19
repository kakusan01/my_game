[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$sandbox = Join-Path ([System.IO.Path]::GetTempPath()) ("zhenqi-export-test-" + [guid]::NewGuid().ToString("N"))

try {
    $repository = Join-Path $sandbox "repository"
    $scripts = Join-Path $repository "scripts"
    $webOutput = Join-Path $repository "build\web"
    $neighborOutput = Join-Path $repository "build\keep"
    $argumentLog = Join-Path $sandbox "godot-arguments.txt"
    $fakeGodot = Join-Path $sandbox "fake-godot.cmd"

    New-Item -ItemType Directory -Path $scripts, $webOutput, $neighborOutput | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "..\scripts\export_web.ps1") -Destination $scripts
    Set-Content -LiteralPath (Join-Path $repository "project.godot") -Value "[application]"
    Set-Content -LiteralPath (Join-Path $repository "export_presets.cfg") -Value '[preset.0]'
    Set-Content -LiteralPath (Join-Path $webOutput "stale.txt") -Value "stale"
    Set-Content -LiteralPath (Join-Path $neighborOutput "keep.txt") -Value "keep"
    Set-Content -LiteralPath $fakeGodot -Value @(
        '@echo off'
        '@echo %* > "%FAKE_GODOT_ARGUMENT_LOG%"'
        '@exit /b 0'
    )

    $env:FAKE_GODOT_ARGUMENT_LOG = $argumentLog
    & (Join-Path $scripts "export_web.ps1") -GodotPath $fakeGodot

    if ($LASTEXITCODE -ne 0) {
        throw "The exporter returned exit code $LASTEXITCODE."
    }
    if (Test-Path -LiteralPath (Join-Path $webOutput "stale.txt")) {
        throw "The exporter did not clean stale build/web content."
    }
    if (-not (Test-Path -LiteralPath (Join-Path $neighborOutput "keep.txt") -PathType Leaf)) {
        throw "The exporter removed content outside build/web."
    }

    $arguments = Get-Content -Raw -LiteralPath $argumentLog
    if ($arguments -notmatch '--headless') {
        throw "The exporter did not request headless mode."
    }
    if ($arguments -notmatch '--export-release Web') {
        throw "The exporter did not request the Web release preset."
    }
    if ($arguments -notmatch [regex]::Escape((Join-Path $webOutput "index.html"))) {
        throw "The exporter did not target build/web/index.html."
    }

    Write-Host "export_web safety test passed"
}
finally {
    Remove-Item Env:\FAKE_GODOT_ARGUMENT_LOG -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $sandbox) {
        Remove-Item -LiteralPath $sandbox -Recurse -Force
    }
}
