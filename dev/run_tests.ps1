<#
.SYNOPSIS
  Corre todas las pruebas de Godot en modo headless y avisa de cualquier error de script.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File dev\run_tests.ps1
  powershell -ExecutionPolicy Bypass -File dev\run_tests.ps1 -Godot "D:\Godot\Godot_v4.7.2-stable_win64_console.exe"

Una prueba pasa si Godot sale con código 0 Y no imprime "ERROR:" / "SCRIPT ERROR" (se ignoran los avisos
de fugas al cerrar, que el modo headless siempre produce).
#>
param(
  [string]$Godot = "E:\Godot\Godot_v4.7.2-stable_win64_console.exe",
  [int]$TimeoutSeconds = 300
)

$project = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path $Godot)) { Write-Error "No encuentro Godot en $Godot (usa -Godot)"; exit 2 }

# Nombre, escena, argumentos extra. TestDrive y TestTaxiRide necesitan --fixed-fps para simular rápido y con tiempos exactos.
$tests = @(
  @{ Name = "Validar scripts";           Scene = "res://dev/Validate.tscn";                Extra = @() },
  @{ Name = "TERM_JALADORES (diálogo)";  Scene = "res://tests/TestJaladores.tscn";         Extra = @() },
  @{ Name = "TERM_JALADORES (trigger)";  Scene = "res://tests/TestJaladoresTrigger.tscn";  Extra = @() },
  @{ Name = "Intro (llamada de Lucía)"; Scene = "res://tests/TestIntroFlow.tscn";           Extra = @() },
  @{ Name = "Elecciones y apuestas";     Scene = "res://tests/TestChoices.tscn";           Extra = @() },
  @{ Name = "UI (retratos, llamada...)"; Scene = "res://tests/TestUiFlow.tscn";            Extra = @() },
  @{ Name = "Assets y MultiMesh";        Scene = "res://tests/TestSceneAssets.tscn";       Extra = @() },
  @{ Name = "Epílogos (4 finales)";      Scene = "res://tests/TestEndings.tscn";           Extra = @() },
  @{ Name = "Tramo manejable del taxi";  Scene = "res://tests/TestDrive.tscn";             Extra = @("--fixed-fps", "60") },
  @{ Name = "Recorrido completo taxi";   Scene = "res://tests/TestTaxiRide.tscn";          Extra = @("--fixed-fps", "60") }
)
$noise = 'leaked|_free_rids|BUG: Unreferenced|at: cleanup|ObjectDB|^\s*at: |Godot Engine v|^\s*$'

$failed = 0
foreach ($t in $tests) {
  $out = Join-Path $env:TEMP ("gtest_" + [guid]::NewGuid().ToString("N") + ".txt")
  $err = $out + ".err"
  $args = @("--headless", "--path", "`"$project`"") + $t.Extra + @($t.Scene)
  $p = Start-Process -FilePath $Godot -ArgumentList $args -RedirectStandardOutput $out -RedirectStandardError $err -NoNewWindow -PassThru
  $null = $p.Handle  # en PowerShell 5.1 hay que tocar el Handle para que ExitCode no quede vacío
  $timedOut = -not $p.WaitForExit($TimeoutSeconds * 1000)
  if ($timedOut) { $p.Kill() }
  $p.WaitForExit()  # sin tiempo límite: así ExitCode queda disponible
  $raw = @(Get-Content $out -Encoding UTF8 -ErrorAction SilentlyContinue) + @(Get-Content $err -Encoding UTF8 -ErrorAction SilentlyContinue)
  $lines = @($raw | Where-Object { $_ -notmatch $noise })
  Remove-Item $out, $err -ErrorAction SilentlyContinue

  $errors = @($lines | Where-Object { $_ -cmatch 'ERROR' })  # -cmatch: distingue mayúsculas ("0 con errores" no cuenta)
  $ok = (-not $timedOut) -and ($p.ExitCode -eq 0) -and ($errors.Count -eq 0)
  $summary = ($lines | Where-Object { $_ -match '^(PASS|FAIL|validate_scripts)' } | Select-Object -First 1)
  if ($ok) { Write-Host ("[ OK ] {0,-28} {1}" -f $t.Name, $summary) -ForegroundColor Green }
  else {
    $failed++
    Write-Host ("[FAIL] {0,-28} exit={1}{2}" -f $t.Name, $p.ExitCode, $(if ($timedOut) { " (timeout)" } else { "" })) -ForegroundColor Red
    $lines | Select-Object -First 12 | ForEach-Object { Write-Host "         $_" -ForegroundColor DarkYellow }
  }
}
Write-Host ""
if ($failed -eq 0) { Write-Host "Todas las pruebas pasaron ($($tests.Count))." -ForegroundColor Green; exit 0 }
Write-Host "$failed prueba(s) fallaron." -ForegroundColor Red
exit 1
