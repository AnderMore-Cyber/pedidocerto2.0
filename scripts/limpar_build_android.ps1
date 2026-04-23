# Projeto Flutter Web: pasta `android/` não faz parte do repositório.
# Remove artefatos locais de build (útil se algo ficar preso no disco).

$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$paths = @(
    "$root\build",
    "$root\.dart_tool\flutter_build"
)
foreach ($p in $paths) {
    if (Test-Path $p) {
        Write-Host "Removendo: $p"
        cmd /c "rmdir /s /q `"$p`"" 2>$null
        if (Test-Path $p) {
            Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

Write-Host "Pronto. Ex.: flutter pub get && flutter build web --release"
