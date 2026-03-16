# Aplica o tema de cursores Slime Rancher 2 no Windows (todas as seleções)
# Execute: PowerShell -ExecutionPolicy Bypass -File "f:\pedidocerto2.0\aplicar_cursor_slime_rancher.ps1"

$origem = "C:\Users\fabianoeugenio\Downloads\slime-rancher-2-cursors"
$destino = "C:\Users\fabianoeugenio\AppData\Local\SlimeRancher2Cursors"

if (-not (Test-Path $origem)) {
    Write-Host "Pasta nao encontrada: $origem" -ForegroundColor Red
    Write-Host "Extraia o zip slime-rancher-2-1.zip em Downloads primeiro." -ForegroundColor Yellow
    exit 1
}

New-Item -ItemType Directory -Path $destino -Force | Out-Null
Copy-Item (Join-Path $origem "*.cur") $destino -Force
Copy-Item (Join-Path $origem "*.ani") $destino -Force

$arquivos = @(Get-ChildItem -Path $destino -File | Where-Object { $_.Extension -match '\.(cur|ani)$' })
$cursors = @{}

foreach ($a in $arquivos) {
    $nome = $a.Name
    $path = $a.FullName
    if ($nome -match "normal")              { $cursors["Arrow"] = $path }
    if ($nome -match "ayuda")               { $cursors["Help"] = $path }
    if ($nome -match "Ocupado")              { $cursors["Wait"] = $path; if (-not $cursors["AppStarting"]) { $cursors["AppStarting"] = $path } }
    if ($nome -match "segundo|Trabajando")   { $cursors["AppStarting"] = $path }
    if ($nome -match "presici|precision|ubicaci") { $cursors["Crosshair"] = $path }
    if ($nome -match "texto")               { $cursors["IBeam"] = $path }
    if ($nome -match "manual|Escritura")     { $cursors["NWPen"] = $path }
    if ($nome -match "disponible")          { $cursors["No"] = $path }
    if ($nome -match "vertical")            { $cursors["SizeNS"] = $path }
    if ($nome -match "horizontal")          { $cursors["SizeWE"] = $path }
    if ($nome -match "diagonal.*1")          { $cursors["SizeNWSE"] = $path }
    if ($nome -match "diagonal.*2")          { $cursors["SizeNESW"] = $path }
    if ($nome -match "Mover")                { $cursors["SizeAll"] = $path }
    if ($nome -match "alternativa")         { $cursors["UpArrow"] = $path }
    if ($nome -match "nculo|persona")        { $cursors["Hand"] = $path }
}

if (-not $cursors["AppStarting"]) { $cursors["AppStarting"] = $cursors["Wait"] }

$regPath = "HKCU:\Control Panel\Cursors"
if (-not (Test-Path $regPath)) { New-Item -Path $regPath -Force | Out-Null }

$schemeName = "Slime Rancher 2"
foreach ($key in @("Arrow","Help","AppStarting","Wait","Crosshair","IBeam","NWPen","No","SizeNS","SizeWE","SizeNWSE","SizeNESW","SizeAll","UpArrow","Hand")) {
    $valor = if ($cursors[$key]) { $cursors[$key] } else { "" }
    Set-ItemProperty -Path $regPath -Name $key -Value $valor -Type String -Force -ErrorAction SilentlyContinue
}
Set-ItemProperty -Path $regPath -Name "(Default)" -Value $schemeName -Type String -Force

# Aplicar imediatamente
$SPI_SETCURSORS = 0x0057
$SPIF_UPDATEINIFILE = 0x01
$SPIF_SENDCHANGE = 0x02
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class CursorHelper {
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Auto)]
    public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, IntPtr pvParam, uint fWinIni);
}
"@ -ErrorAction SilentlyContinue
try {
    [CursorHelper]::SystemParametersInfo($SPI_SETCURSORS, 0, [IntPtr]::Zero, $SPIF_UPDATEINIFILE -bor $SPIF_SENDCHANGE) | Out-Null
} catch { }

Write-Host "Tema Slime Rancher 2 aplicado." -ForegroundColor Green
Write-Host "Cursores: Arrow=$($cursors['Arrow'] -ne $null), Help=$($cursors['Help'] -ne $null), Wait=$($cursors['Wait'] -ne $null), ..." -ForegroundColor Cyan
Write-Host "Pasta: $destino" -ForegroundColor Cyan
Write-Host "Se o cursor nao mudar: Configuracoes > Acessibilidade > Curso do mouse ou reinicie a sessao." -ForegroundColor Yellow
