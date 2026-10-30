<#
.SYNOPSIS
  Prepara la versión publicable de Windows: (opcional) corre las pruebas, exporta el juego, copia el LEEME y las licencias y arma el .zip.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File dev\build_release.ps1
  powershell -ExecutionPolicy Bypass -File dev\build_release.ps1 -SkipTests
  powershell -ExecutionPolicy Bypass -File dev\build_release.ps1 -Godot "D:\Godot\Godot_v4.7.2-stable_win64_console.exe"

Sale en build\release\ (carpeta lista para comprimir) y build\GrandTheoryAuto_CerroDePasco_v<versión>_win64.zip. La versión sale de
application/config/version de project.godot. Hacen falta las plantillas de exportación de Godot 4.7.2 (Editor > Administrar plantillas de exportación).
#>
param(
  [string]$Godot = "E:\Godot\Godot_v4.7.2-stable_win64_console.exe",
  [switch]$SkipTests
)

$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
Set-Location $project
if (-not (Test-Path $Godot)) { Write-Error "No encuentro Godot en $Godot (usa -Godot)"; exit 2 }

$versionLine = Select-String -Path "project.godot" -Pattern '^config/version="(.+)"' | Select-Object -First 1
if (-not $versionLine) { Write-Error "Falta application/config/version en project.godot"; exit 2 }
$version = $versionLine.Matches[0].Groups[1].Value
$name = "GrandTheoryAuto_CerroDePasco"
$out = Join-Path $project "build\release"
$zip = Join-Path $project "build\${name}_v${version}_win64.zip"
Write-Host "== $name v$version =="

# 0. FEATURE_RACE y demás interruptores en su valor de publicación
$race = Select-String -Path "scripts\race\race_save.gd" -Pattern '^const FEATURE_RACE := (true|false)'
Write-Host ("FEATURE_RACE = " + $race.Matches[0].Groups[1].Value)

# 1. Pruebas
if (-not $SkipTests) {
  Write-Host "== Pruebas =="
  & powershell -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "run_tests.ps1") -Godot $Godot
  if ($LASTEXITCODE -ne 0) { Write-Error "Fallaron pruebas: no se exporta."; exit 1 }
}

# 2. Importar y exportar
Write-Host "== Importando recursos =="
& $Godot --headless --path . --import 2>&1 | Out-Null
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory -Force $out | Out-Null
Write-Host "== Exportando (Windows, release) =="
& $Godot --headless --path . --export-release "Windows Desktop" (Join-Path $out "$name.exe") 2>&1 | Where-Object { $_ -match "ERROR|error|Error" -and $_ -notmatch "BUG: Unref|unref" } | ForEach-Object { Write-Host $_ }
$exe = Join-Path $out "$name.exe"
if (-not (Test-Path $exe)) { Write-Error "La exportación no produjo $exe (¿faltan las plantillas de exportación?)"; exit 1 }

# 3. LEEME y licencias
(Get-Content "docs\LEEME_JUGADOR.txt" -Raw -Encoding UTF8).Replace("__VERSION__", $version) | Set-Content (Join-Path $out "LEEME.txt") -Encoding UTF8
Copy-Item "docs\LICENCIAS.txt" (Join-Path $out "LICENCIAS.txt")

# 4. Zip y huella
if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path (Join-Path $out "*") -DestinationPath $zip -CompressionLevel Optimal
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash
$mb = [math]::Round((Get-Item $zip).Length / 1MB, 1)
Write-Host "== Listo =="
Write-Host "  $zip  ($mb MB)"
Write-Host "  SHA-256: $hash"
Set-Content (Join-Path $project "build\${name}_v${version}_win64.sha256") "$hash  ${name}_v${version}_win64.zip" -Encoding ASCII
