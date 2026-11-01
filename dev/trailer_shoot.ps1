# Graba los sets del tráiler con Movie Maker. Deja override.cfg solo mientras graba (calidad por encima del presupuesto de la Vega 11).
#   powershell -File dev\trailer_shoot.ps1 -Sets race_taxi,sala [-Preview] [-Only a,b] [-Fps 120]
# -Preview: 640x360 a 30 fps en build\trailer\preview, para revisar encuadres rápido.
param([string[]]$Sets, [switch]$Preview, [string]$Only = "", [int]$Fps = 120)

$godot = "E:\Godot\Godot_v4.7.2-stable_win64_console.exe"
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$width = 1920; $height = 1080; $dir = "$root\build\trailer\raw"; $limit = 80000
if ($Preview) { $width = 640; $height = 360; $Fps = 30; $dir = "$root\build\trailer\preview"; $limit = 12000 }
New-Item -ItemType Directory -Force $dir | Out-Null

@"
[display]

window/size/window_width_override=$width
window/size/window_height_override=$height

[editor]

movie_writer/mjpeg_quality=0.95
movie_writer/video_quality=0.95

[rendering]

scaling_3d/mode=0
scaling_3d/scale=1.0
anti_aliasing/quality/msaa_3d=2
anti_aliasing/quality/screen_space_aa=0
lights_and_shadows/directional_shadow/size=4096
lights_and_shadows/directional_shadow/soft_shadow_filter_quality=2
lights_and_shadows/positional_shadow/soft_shadow_filter_quality=2
lights_and_shadows/positional_shadow/atlas_size=2048
"@ | Out-File override.cfg -Encoding ascii

try {
	foreach ($set in ($Sets -join ",").Split(",")) {
		$suffix = if ($Only) { "_retake" } else { "" }
		$t = Get-Date
		$extra = @("--set=$set", "--fps=$Fps", "--out=$($dir -replace '\\','/')", "--no-voice")
		if ($Only) { $extra += "--only=$Only"; $extra += "--tag=_retake" }
		& $godot --path . --write-movie "$dir\$set$suffix.avi" --fixed-fps $Fps --quit-after $limit res://dev/Trailer.tscn -- @extra 2>&1 |
			Select-String -Pattern "PLANO|TRAILER|SCRIPT ERROR|ERROR:|at: |frames at" | Where-Object { $_ -notmatch "resources still in use" } | ForEach-Object { "$_" }
		"== $set listo en {0:N0} s" -f ((Get-Date) - $t).TotalSeconds
	}
} finally {
	Remove-Item override.cfg -ErrorAction SilentlyContinue
}
