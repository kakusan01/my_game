[CmdletBinding()]
param(
    [string]$GodotPath = $env:GODOT_PATH
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

if ([string]::IsNullOrWhiteSpace($GodotPath)) {
    throw "Set GODOT_PATH or pass -GodotPath with the Godot executable path."
}

if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw "Godot executable was not found: $GodotPath"
}

$projectPath = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot ".."))
$projectFile = Join-Path $projectPath "project.godot"
$presetFile = Join-Path $projectPath "export_presets.cfg"
if (-not (Test-Path -LiteralPath $projectFile -PathType Leaf)) {
    throw "The exporter must run from a Godot repository containing project.godot: $projectPath"
}
if (-not (Test-Path -LiteralPath $presetFile -PathType Leaf)) {
    throw "The Web export preset is missing: $presetFile"
}

$buildPath = [System.IO.Path]::GetFullPath((Join-Path $projectPath "build"))
$outputDirectory = [System.IO.Path]::GetFullPath((Join-Path $buildPath "web"))
$expectedOutputDirectory = [System.IO.Path]::GetFullPath((Join-Path $projectPath "build\web"))
if (-not $outputDirectory.Equals($expectedOutputDirectory, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing to clean an unexpected export directory: $outputDirectory"
}

$repositoryPrefix = $projectPath.TrimEnd([char[]]@('\', '/')) + [System.IO.Path]::DirectorySeparatorChar
if (-not $outputDirectory.StartsWith($repositoryPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing to clean a directory outside the repository: $outputDirectory"
}

if (Test-Path -LiteralPath $buildPath) {
    $buildItem = Get-Item -LiteralPath $buildPath -Force
    if (($buildItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Refusing to export through a linked build directory: $buildPath"
    }
}

if (Test-Path -LiteralPath $outputDirectory) {
    $outputItem = Get-Item -LiteralPath $outputDirectory -Force
    if (($outputItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Refusing to clean a linked build/web directory: $outputDirectory"
    }
    Remove-Item -LiteralPath $outputDirectory -Recurse -Force
}
New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null

$outputPath = Join-Path $outputDirectory "index.html"
Write-Host "Exporting Web release to $outputPath"

& $GodotPath --headless --path $projectPath --export-release "Web" $outputPath
$exportExitCode = $LASTEXITCODE
if ($exportExitCode -ne 0) {
    throw "Godot Web export failed with exit code $exportExitCode."
}

Write-Host "Web export completed: $outputPath"
