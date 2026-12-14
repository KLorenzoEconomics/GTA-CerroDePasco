<#
.SYNOPSIS
  Corre todas las pruebas de Godot en modo headless (y las de las herramientas en Python) y avisa de cualquier error.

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

# Nombre, escena, argumentos extra. Las pruebas con tiempos (intro, controles, taxi, sala...) necesitan --fixed-fps
# para simular rápido y con tiempos exactos.
$fixed = @("--fixed-fps", "60")
$tests = @(
  @{ Name = "Validar scripts";           Scene = "res://dev/Validate.tscn";                Extra = @() },
  @{ Name = "Datos de los diálogos";     Scene = "res://tests/TestDialogueData.tscn";      Extra = @() },
  @{ Name = "TERM_JALADORES (diálogo)";  Scene = "res://tests/TestJaladores.tscn";         Extra = @() },
  @{ Name = "TERM_JALADORES (trigger)";  Scene = "res://tests/TestJaladoresTrigger.tscn";  Extra = @() },
  @{ Name = "Intro completa y llegada";  Scene = "res://tests/TestIntroFlow.tscn";         Extra = $fixed },
  @{ Name = "Saltar la intro (ESPACIO)"; Scene = "res://tests/TestIntroSkip.tscn";         Extra = $fixed },
  @{ Name = "Controles (correr, saltar)"; Scene = "res://tests/TestControls.tscn";         Extra = $fixed },
  @{ Name = "Elecciones y apuestas";     Scene = "res://tests/TestChoices.tscn";           Extra = @() },
  @{ Name = "UI (retratos, llamada...)"; Scene = "res://tests/TestUiFlow.tscn";            Extra = @() },
  @{ Name = "Assets y MultiMesh";        Scene = "res://tests/TestSceneAssets.tscn";       Extra = @() },
  @{ Name = "Modelos (personajes, autos)"; Scene = "res://tests/TestModels.tscn";            Extra = $fixed },
  @{ Name = "NPC (cobradores, peatones)"; Scene = "res://tests/TestNpcs.tscn";                Extra = $fixed },
  @{ Name = "Mineros (animados, multitud)"; Scene = "res://tests/TestMiners.tscn";            Extra = $fixed },
  @{ Name = "Voces ambientales cobradores"; Scene = "res://tests/TestAmbientCallers.tscn";    Extra = $fixed; Voice = $true },
  @{ Name = "Cobradores del noreste";     Scene = "res://tests/TestJaladoresNE.tscn";        Extra = $fixed },
  @{ Name = "Sala: ventanal y protesta"; Scene = "res://tests/TestSala.tscn";              Extra = $fixed },
  @{ Name = "Habla sin rig facial";      Scene = "res://tests/TestSpeechMotion.tscn";      Extra = $fixed },
  @{ Name = "Panel de la Visión (Q, 8 s)"; Scene = "res://tests/TestStakesPanel.tscn";     Extra = $fixed },
  @{ Name = "HUD de Nash (mapa, radar)";  Scene = "res://tests/TestHudMap.tscn";            Extra = $fixed },
  @{ Name = "Carteles de la protesta";   Scene = "res://tests/TestSigns.tscn";             Extra = @() },
  @{ Name = "Final verdadero (Nash)";    Scene = "res://tests/TestEndingWalk.tscn";        Extra = $fixed },
  @{ Name = "Ruta del taxi (geometría)"; Scene = "res://tests/TestRoute.tscn";             Extra = @() },
  @{ Name = "Carga y créditos";          Scene = "res://tests/TestLoadingCredits.tscn";    Extra = $fixed },
  @{ Name = "Arranque y menú";            Scene = "res://tests/TestMenu.tscn";              Extra = $fixed },
  @{ Name = "Audio opcional";            Scene = "res://tests/TestMusic.tscn";             Extra = $fixed },
  @{ Name = "Ajustes (teclas, ratón)";    Scene = "res://tests/TestSettings.tscn";          Extra = @() },
  @{ Name = "Códigos secretos";           Scene = "res://tests/TestCheats.tscn";            Extra = @() },
  @{ Name = "Efectos de sonido";          Scene = "res://tests/TestSfx.tscn";               Extra = $fixed; Sfx = $true },
  @{ Name = "Epílogos (4 finales)";      Scene = "res://tests/TestEndings.tscn";           Extra = @() },
  @{ Name = "Tramo manejable del taxi";  Scene = "res://tests/TestDrive.tscn";             Extra = $fixed },
  @{ Name = "Recorrido completo taxi";   Scene = "res://tests/TestTaxiRide.tscn";          Extra = $fixed },
  @{ Name = "Reacciones de Wilmer";      Scene = "res://tests/TestTaxiReactions.tscn";     Extra = $fixed },
  @{ Name = "Truco: auto en el terminal"; Scene = "res://tests/TestCheatCar.tscn";        Extra = $fixed },
  @{ Name = "Sala: ramas tarde";         Scene = "res://tests/TestSalaLate.tscn";          Extra = @() },
  @{ Name = "Lourdes en la escalera";  Scene = "res://tests/TestLourdesWait.tscn";        Extra = @() },
  @{ Name = "Nash camina tras Lourdes"; Scene = "res://tests/TestWalkAfterLourdes.tscn";    Extra = @() },
  @{ Name = "QTE (3 pulsaciones)";       Scene = "res://tests/TestQte.tscn";               Extra = $fixed },
  @{ Name = "Reloj de la misión";        Scene = "res://tests/TestMissionClock.tscn";      Extra = $fixed },
  @{ Name = "Cámara de los diálogos";    Scene = "res://tests/TestDialogueCamera.tscn";    Extra = $fixed },
  @{ Name = "Voz y subtítulos";          Scene = "res://tests/TestVoiceSync.tscn";         Extra = $fixed },
  @{ Name = "Puesta en escena";           Scene = "res://tests/TestStaging.tscn";           Extra = $fixed },
  @{ Name = "Lucía: primera partida y nueva"; Scene = "res://tests/TestLuciaLook.tscn";       Extra = $fixed },
  @{ Name = "Daño de los vehículos";       Scene = "res://tests/TestCarDamage.tscn";         Extra = $fixed },
  @{ Name = "Avenida: tráfico y regreso"; Scene = "res://tests/TestAvenue.tscn";            Extra = $fixed },
  @{ Name = "Patio de Paragsha";          Scene = "res://tests/TestParagshaYard.tscn";       Extra = $fixed },
  @{ Name = "Manejo estilo GTA V";        Scene = "res://tests/TestDriveFeel.tscn";         Extra = $fixed },
  @{ Name = "Recorrido encadenado";       Scene = "res://tests/TestFullRun.tscn";           Extra = $fixed },
  @{ Name = "VUELTA AL TAJO (minijuego)";  Scene = "res://tests/TestRace.tscn";              Extra = $fixed },
  @{ Name = "VUELTA AL TAJO (escenario)";   Scene = "res://tests/TestRaceScenery.tscn";       Extra = $fixed },
  @{ Name = "Menú de pausa (Esc)";           Scene = "res://tests/TestPause.tscn";             Extra = @() },
  @{ Name = "Choque de frente (sin trabarse)"; Scene = "res://tests/TestHeadOn.tscn";          Extra = $fixed },
  @{ Name = "Oficina: corta a los mineros";  Scene = "res://tests/TestOfficeEntry.tscn";       Extra = @() },
  @{ Name = "Laberinto de mineros";           Scene = "res://tests/TestMinerMaze.tscn";         Extra = $fixed },
  @{ Name = "Voz: no se corta la línea";      Scene = "res://tests/TestVoiceHitch.tscn";        Extra = @(); Voice = $true },
  @{ Name = "Epílogo: sonido por final";     Scene = "res://tests/TestDawnSound.tscn";         Extra = $fixed; Sfx = $true }
)
$noise = 'leaked|_free_rids|BUG: Unreferenced|at: cleanup|ObjectDB|^\s*at: |Godot Engine v|^\s*$'

$failed = 0
foreach ($t in $tests) {
  $out = Join-Path $env:TEMP ("gtest_" + [guid]::NewGuid().ToString("N") + ".txt")
  $err = $out + ".err"
  $userArgs = if ($t.Voice) { @() } else { @("--", "--no-voice") }  # Voice = $true: la prueba necesita las voces reales
  # Sin ventana ni tarjeta de sonido los efectos (Sfx) arrancan apagados (los playbacks vivos al cerrar dan "resources still in use");
  # Sfx = $true: la prueba los necesita (TestSfx)
  if ($t.Sfx) { $userArgs = if ($userArgs.Count -gt 0) { $userArgs + @("--sfx") } else { @("--", "--sfx") } }
  $args = @("--headless", "--path", "`"$project`"") + $t.Extra + @($t.Scene) + $userArgs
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
# Herramientas en Python (trim_audio.py y estimate_runtime.py); no necesitan Godot ni ffmpeg.
$python = Get-Command python -ErrorAction SilentlyContinue
$pythonTests = 0
if ($python) {
  $pythonTests = 1
  $out = & $python.Source -m unittest discover -s (Join-Path $project "tests") -p "test_*.py" 2>&1 | ForEach-Object { "$_" }
  $code = $LASTEXITCODE
  $summary = ($out | Where-Object { $_ -match '^(Ran \d+ tests?|OK|FAILED)' }) -join " "
  if ($code -eq 0) { Write-Host ("[ OK ] {0,-28} {1}" -f "Herramientas Python", $summary) -ForegroundColor Green }
  else {
    $failed++
    Write-Host ("[FAIL] {0,-28} exit={1}" -f "Herramientas Python", $code) -ForegroundColor Red
    $out | Select-Object -Last 15 | ForEach-Object { Write-Host "         $_" -ForegroundColor DarkYellow }
  }
} else {
  Write-Host "[SKIP] Herramientas Python        python no está en el PATH" -ForegroundColor Yellow
}
Write-Host ""
$total = $tests.Count + $pythonTests
if ($failed -eq 0) { Write-Host "Todas las pruebas pasaron ($total)." -ForegroundColor Green; exit 0 }
Write-Host "$failed prueba(s) fallaron." -ForegroundColor Red
exit 1
