# Rode ANTES de "flutter build apk" se der erro ao apagar merged_native_libs (arquivo em uso).
# Feche emulador Android, "Run" do Flutter no IDE e tente de novo.

$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

Write-Host "Parando Gradle..."
& "$root\android\gradlew.bat" --stop -p "$root\android" 2>$null

$paths = @(
    "$root\android\app\build",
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

Write-Host "Pronto. Agora: flutter pub get && flutter build apk --release"
