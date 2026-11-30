class_name Ship
extends Node3D

signal fired
signal sunk

var hp := 4
var stop_z := -16.0
var speed := 3.5
var cd := 2.0
var t := 0.0
var dead := false
var body: Node3D

func _ready() -> void:
	body = Node3D.new()
	add_child(body)
	var brown := Color(0.45, 0.27, 0.13)
	Util.part(body, Util.box(Vector3(2.6, 1.0, 6.0)), brown, Vector3(0, 0.5, 0))
	var bow := Util.part(body, Util.box(Vector3(1.84, 1.0, 1.84)), brown, Vector3(0, 0.5, 3.0))
	bow.rotation_degrees.y = 45
	Util.part(body, Util.box(Vector3(2.2, 0.1, 5.6)), Color(0.72, 0.5, 0.28), Vector3(0, 1.02, 0), false)
	var mast := CylinderMesh.new()
	mast.top_radius = 0.12
	mast.bottom_radius = 0.16
	mast.height = 5.5
	Util.part(body, mast, Color(0.35, 0.2, 0.1), Vector3(0, 3.6, 0))
	Util.part(body, Util.box(Vector3(3.0, 2.6, 0.1)), Color(0.95, 0.92, 0.82), Vector3(0, 3.8, 0.3))
	Util.part(body, Util.box(Vector3(1.0, 0.6, 0.06)), Color(0.08, 0.08, 0.1), Vector3(0.55, 6.1, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.2, 1.2]:
			var c := CylinderMesh.new()
			c.top_radius = 0.16
			c.bottom_radius = 0.2
			c.height = 0.8
			var mi := Util.part(body, c, Color(0.15, 0.15, 0.18), Vector3(sx * 1.3, 0.85, sz))
			mi.rotation_degrees.z = -90.0 * sx

func _process(delta: float) -> void:
	t += delta
	if position.z < stop_z:
		position.z += speed * delta
	else:
		cd -= delta
		if cd <= 0.0:
			cd = 3.2
			fired.emit()
	position.y = -0.1 + sin(t * 2.0) * 0.15
	rotation.z = sin(t * 1.5) * 0.05

func hit(d: int) -> void:
	if dead:
		return
	hp -= d
	var tw := create_tween()
	tw.tween_property(body, "scale", Vector3(1.08, 0.92, 1.08), 0.06)
	tw.tween_property(body, "scale", Vector3.ONE, 0.12)
	if hp <= 0:
		dead = true
		set_process(false)
		sunk.emit()
		var tw2 := create_tween()
		tw2.set_parallel(true)
		tw2.tween_property(self, "position:y", -4.0, 2.0)
		tw2.tween_property(self, "rotation:x", 0.5, 2.0)
		tw2.chain().tween_callback(queue_free)
