param(
    [string]$GodotPath = $env:GODOT_PATH
)

if ([string]::IsNullOrWhiteSpace($GodotPath)) {
    throw "Set GODOT_PATH or pass -GodotPath with the Godot executable path."
}

if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw "Godot executable was not found: $GodotPath"
}

$projectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$outputPath = Join-Path $projectPath "build\web\index.html"

& $GodotPath --headless --path $projectPath --export-release "Web" $outputPath
exit $LASTEXITCODE
