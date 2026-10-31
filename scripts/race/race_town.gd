extends "res://scripts/distant_town.gd"
## El pueblo de Pasco que rodea el circuito de VUELTA AL TAJO: barrios de casas que trepan los cerros en anillos, con sus ventanas encendidas, calles con
## faroles de sodio (arcos de camino que dan la vuelta por las lomas) y autos con los faros prendidos que las recorren. Es el mismo pueblo del fondo de Paragsha
## (scripts/distant_town.gd; todo MultiMesh que se llena en `_ready`) con otro reparto: anillos de barrios entre los 230 y los 420 m del centro, sobre el terreno
## de RaceTrack (así las casas apoyan en el cerro que dibuja dev/build_race.gd) y lejos del Castillo de Lourdes.

const RaceTrack := preload("res://scripts/race/race_track.gd")
## Anillos de barrios: [radio, cantidad de barrios, desfase en grados].
const RINGS := [[236.0, 14, 3.0], [296.0, 18, 11.0], [358.0, 22, 6.0], [424.0, 26, 15.0]]
## Anillos de calles con faroles: radio y los arcos (grados) por donde pasan (dejan huecos: una calle no da la vuelta entera).
const ROAD_RINGS := [[214.0, [[10.0, 150.0], [190.0, 340.0]]], [270.0, [[30.0, 200.0], [225.0, 355.0]]], [330.0, [[0.0, 120.0], [150.0, 290.0]]],
		[392.0, [[20.0, 170.0], [200.0, 330.0]]]]


func _ready() -> void:
	bounds = AABB(Vector3(-520, -40, -520), Vector3(1040, 260, 1040))
	castle_xz = RaceTrack.CASTLE_XZ
	keep_clear = 190.0
	min_ground = 3.0
	clusters = []
	for ring: Array in RINGS:
		var count: int = ring[1]
		for k in count:
			var a := deg_to_rad(float(ring[2]) + 360.0 * float(k) / float(count))
			var radius: float = ring[0]
			clusters.append([radius * cos(a), -radius * sin(a), 40.0])
	roads = []
	for ring: Array in ROAD_RINGS:
		for arc: Array in ring[1]:
			var points := []
			var a := float(arc[0])
			while a <= float(arc[1]):
				var t := deg_to_rad(a)
				var wobble := 1.0 + 0.03 * sin(t * 3.0 + float(ring[0]) * 0.1)  # una calle de cerro no es un círculo perfecto
				points.append([float(ring[0]) * wobble * cos(t), -float(ring[0]) * wobble * sin(t)])
				a += 8.0
			roads.append(points)
	super._ready()


func _ground(x: float, z: float) -> float:
	return RaceTrack.terrain_height(x, z)
