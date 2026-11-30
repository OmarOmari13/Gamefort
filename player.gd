class_name Player
extends CharacterBody3D

var move_input := Vector2.ZERO
var speed := 6.0
var capacity := 4
var carry := {"stone": 0, "wood": 0}
var celebrating := false
var build_t := 0.0
var model: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var carry_node: Node3D
var t := 0.0

func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.4
	sh.height = 1.7
	cs.shape = sh
	cs.position.y = 0.85
	add_child(cs)
	model = Node3D.new()
	add_child(model)
	var blue := Color(0.2, 0.45, 0.95)
	var skin := Color(1.0, 0.8, 0.62)
	var boot := Color(0.4, 0.24, 0.1)
	var cm := CapsuleMesh.new()
	cm.radius = 0.36
	cm.height = 1.0
	Util.part(model, cm, blue, Vector3(0, 0.95, 0))
	var hm := SphereMesh.new()
	hm.radius = 0.3
	hm.height = 0.6
	Util.part(model, hm, skin, Vector3(0, 1.65, 0))
	Util.part(model, Util.box(Vector3(0.62, 0.14, 0.66)), blue, Vector3(0, 1.92, 0.02))
	leg_l = _limb(Vector3(-0.17, 0.5, 0), Vector3(0.24, 0.5, 0.28), boot)
	leg_r = _limb(Vector3(0.17, 0.5, 0), Vector3(0.24, 0.5, 0.28), boot)
	arm_l = _limb(Vector3(-0.46, 1.3, 0), Vector3(0.17, 0.5, 0.17), blue)
	arm_r = _limb(Vector3(0.46, 1.3, 0), Vector3(0.17, 0.5, 0.17), blue)
	carry_node = Node3D.new()
	carry_node.position = Vector3(0, 2.2, 0)
	add_child(carry_node)

func _limb(pivot_pos: Vector3, size: Vector3, col: Color) -> Node3D:
	var p := Node3D.new()
	p.position = pivot_pos
	model.add_child(p)
	Util.part(p, Util.box(size), col, Vector3(0, -size.y / 2.0, 0))
	return p

func refresh_carry() -> void:
	for c in carry_node.get_children():
		c.queue_free()
	var y := 0.0
	for i in carry["stone"]:
		Util.part(carry_node, Util.box(Vector3(0.5, 0.22, 0.5)), Color(0.74, 0.75, 0.78), Vector3(0, y, 0))
		y += 0.24
	for i in carry["wood"]:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.12
		cyl.bottom_radius = 0.12
		cyl.height = 0.7
		var mi := Util.part(carry_node, cyl, Color(0.55, 0.34, 0.16), Vector3(0, y, 0))
		mi.rotation_degrees.z = 90
		y += 0.26

func hammer() -> void:
	build_t = 0.35

func _physics_process(delta: float) -> void:
	t += delta
	if celebrating:
		velocity = Vector3.ZERO
		model.position.y = absf(sin(t * 7.0)) * 0.5
		arm_l.rotation.x = -3.0
		arm_r.rotation.x = -3.0
		return
	var v := move_input
	var k := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if k.length() > 0.1:
		v = k
	var dir := Vector3(v.x, 0, v.y)
	velocity = dir * speed
	move_and_slide()
	position.y = 0.0
	position.x = clampf(position.x, -19.0, 19.0)
	position.z = clampf(position.z, -8.0, 21.0)
	var moving := dir.length() > 0.1
	var carrying: bool = (carry["stone"] + carry["wood"]) > 0
	model.position.y = 0.0
	if moving:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), 14.0 * delta)
		var sw := sin(t * 13.0) * 0.8
		leg_l.rotation.x = sw
		leg_r.rotation.x = -sw
		model.position.y = absf(sin(t * 13.0)) * 0.08
	else:
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, 10.0 * delta)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, 10.0 * delta)
	if build_t > 0.0:
		build_t -= delta
		arm_l.rotation.x = -1.6 + sin(t * 28.0) * 0.7
		arm_r.rotation.x = -1.6 - sin(t * 28.0) * 0.7
	elif carrying:
		arm_l.rotation.x = -2.5
		arm_r.rotation.x = -2.5
	elif moving:
		arm_l.rotation.x = -sin(t * 13.0) * 0.8
		arm_r.rotation.x = sin(t * 13.0) * 0.8
	else:
		arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.0, 10.0 * delta)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.0, 10.0 * delta)
