extends Node3D

# n = fort size (cells per side), rows = wall height in brick rows,
# towers / cannons / ships = objectives for the level.
const LEVELS := [
	{"n": 3, "rows": 3, "towers": 0, "cannons": 0, "ships": 0},
	{"n": 4, "rows": 3, "towers": 1, "cannons": 0, "ships": 0},
	{"n": 5, "rows": 3, "towers": 1, "cannons": 0, "ships": 0},
	{"n": 5, "rows": 3, "towers": 1, "cannons": 2, "ships": 0},
	{"n": 5, "rows": 4, "towers": 1, "cannons": 2, "ships": 1},
	{"n": 6, "rows": 4, "towers": 2, "cannons": 2, "ships": 1},
	{"n": 6, "rows": 4, "towers": 2, "cannons": 3, "ships": 2},
	{"n": 7, "rows": 4, "towers": 2, "cannons": 4, "ships": 2},
	{"n": 7, "rows": 5, "towers": 2, "cannons": 4, "ships": 3},
	{"n": 8, "rows": 5, "towers": 2, "cannons": 5, "ships": 4},
]
const STONE := Color(0.74, 0.75, 0.78)
const WOOD := Color(0.55, 0.34, 0.16)
const ROW_H := 0.6
const RANGE_WALL := 2.6

var rng := RandomNumberGenerator.new()
var cfg: Dictionary
var player: Player
var cam: Camera3D
var hud: Hud
var world: Node3D
var tasks: Array = []
var piles: Array = []
var cannons: Array = []
var ships: Array = []
var phase := 0
var level := 0
var max_level := 0
var coins := 0
var state := "play"
var work_cd := 0.0
var fort_hp := 10.0
var fort_max := 10.0
var ships_spawned := 0
var sunk_count := 0
var spawn_cd := 4.0
var cannon_dmg := 1
var upg := {"cap": 0, "dmg": 0, "spd": 0}
var shake := 0.0
var wall_h := 1.8

func _ready() -> void:
	_setup_sky_and_light()
	cam = Camera3D.new()
	cam.fov = 58.0
	add_child(cam)
	player = Player.new()
	add_child(player)
	hud = Hud.new()
	add_child(hud)
	hud.fire_pressed.connect(fire_cannons)
	hud.upgrade_pressed.connect(buy)
	hud.next_pressed.connect(func(): load_level((level + 1) % LEVELS.size()))
	hud.retry_pressed.connect(func(): load_level(level))
	load_game()
	apply_upgrades()
	load_level(clampi(max_level, 0, LEVELS.size() - 1))

# ---------------------------------------------------------------- setup
func _setup_sky_and_light() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.65, 0.95)
	sm.sky_horizon_color = Color(0.78, 0.92, 1.0)
	sm.ground_horizon_color = Color(0.78, 0.92, 1.0)
	sm.ground_bottom_color = Color(0.7, 0.88, 1.0)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -30, 0)
	sun.light_color = Color(1.0, 0.95, 0.82)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

func load_level(i: int) -> void:
	level = i
	cfg = LEVELS[i]
	if world:
		world.queue_free()
	world = Node3D.new()
	add_child(world)
	tasks.clear()
	piles.clear()
	cannons.clear()
	ships.clear()
	phase = 0
	state = "play"
	ships_spawned = 0
	sunk_count = 0
	spawn_cd = 5.0
	work_cd = 0.0
	rng.seed = 1234 + i
	wall_h = int(cfg.rows) * ROW_H
	fort_max = 10.0 + i * 2.0
	fort_hp = fort_max
	_build_environment()
	_build_sites()
	_make_pile(Vector3(-6, 0, 11), "stone")
	_make_pile(Vector3(6, 0, 11), "wood")
	player.position = Vector3(0, 0, 13)
	player.carry = {"stone": 0, "wood": 0}
	player.celebrating = false
	player.refresh_carry()
	var n: int = cfg.n
	cam.position = player.position + Vector3(0, 10.0 + n * 0.7, 8.0 + n * 0.5)
	_refresh_ghosts()
	_hud()
	hud.show_banner("Carry stone from the pile to the blue squares!")

func _build_environment() -> void:
	var ocean := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	ocean.mesh = pm
	var om := Util.mat(Color(0.1, 0.78, 0.85))
	om.roughness = 0.25
	ocean.material_override = om
	ocean.position = Vector3(0, -0.3, -60)
	world.add_child(ocean)
	var sand := Util.part(world, Util.box(Vector3(44, 0.6, 32)), Color(0.96, 0.86, 0.56), Vector3(0, -0.3, 7), false)
	sand.name = "Sand"
	var foam := Util.part(world, Util.box(Vector3(44, 0.05, 0.7)), Color(1, 1, 1), Vector3(0, 0.02, -9.3), false)
	var tw := foam.create_tween().set_loops()
	tw.tween_property(foam, "position:z", -10.2, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(foam, "position:z", -9.2, 1.6).set_trans(Tween.TRANS_SINE)
	for p in [Vector3(-16, 0, -4), Vector3(16, 0, -2), Vector3(-17, 0, 8), Vector3(17, 0, 10),
			Vector3(-15, 0, 17), Vector3(15, 0, 18), Vector3(-11, 0, 20), Vector3(11, 0, 21)]:
		_make_palm(p)
	for p in [Vector3(-12, 0, -6), Vector3(13, 0, -7), Vector3(2, 0, 17), Vector3(-9, 0, 15)]:
		var sm := SphereMesh.new()
		sm.radius = 0.7
		sm.height = 1.0
		var r := Util.part(world, sm, Color(0.55, 0.55, 0.58), p + Vector3(0, 0.1, 0))
		r.scale = Vector3(1.3, 0.7, 1.0)

func _make_palm(pos: Vector3) -> void:
	var g := Node3D.new()
	g.position = pos
	world.add_child(g)
	var tm := CylinderMesh.new()
	tm.top_radius = 0.15
	tm.bottom_radius = 0.26
	tm.height = 3.2
	var trunk := Util.part(g, tm, Color(0.6, 0.4, 0.2), Vector3(0, 1.6, 0))
	trunk.rotation.z = rng.randf_range(-0.15, 0.15)
	var top := Node3D.new()
	top.position = Vector3(0, 3.2, 0)
	g.add_child(top)
	for i in 5:
		var piv := Node3D.new()
		piv.rotation.y = i * TAU / 5.0
		top.add_child(piv)
		var leaf := Util.part(piv, Util.box(Vector3(2.2, 0.08, 0.6)), Color(0.2, 0.7, 0.25), Vector3(1.0, -0.2, 0))
		leaf.rotation.z = -0.35

func _build_sites() -> void:
	var n: int = cfg.n
	var half := (n - 1) / 2.0
	for i in n:
		for j in n:
			var border := i == 0 or j == 0 or i == n - 1 or j == n - 1
			if not border:
				continue
			if j == n - 1 and i == n / 2:
				continue  # main entrance
			var p := Vector3((i - half) * 2.0, 0, (j - half) * 2.0)
			_add_task({"kind": "wall", "pos": p, "res": "stone", "need": 1, "phase": 0, "range": RANGE_WALL,
				"ghost_size": Vector3(2, wall_h, 2), "ghost_y": 0.0})
	# gate posts
	var gx := (n / 2 - half) * 2.0
	var gz := (n - 1 - half) * 2.0
	for s in [-1.0, 1.0]:
		Util.part(world, Util.box(Vector3(0.4, wall_h + 0.8, 0.4)), WOOD, Vector3(gx + s * 0.95, (wall_h + 0.8) / 2.0, gz))
	# towers
	for k in int(cfg.towers):
		var side := -1.0 if k == 0 else 1.0
		var tp := Vector3(side * (n + 2.5), 0, -2.0)
		var parts := _make_tower(tp)
		_add_task({"kind": "tower", "pos": tp, "res": "wood", "need": 7, "phase": 1, "range": 3.4,
			"ghost_size": Vector3(3.2, 0.15, 3.2), "ghost_y": 0.0, "parts": parts, "label_y": 2.5})
	# cannons on the north wall
	var c: int = cfg.cannons
	for k in c:
		var ci := int(round((k + 0.5) * n / float(c) - 0.5))
		var cp := Vector3((ci - half) * 2.0, wall_h, -(n - 1.0))
		_add_task({"kind": "cannon", "pos": cp, "res": "stone", "need": 2, "phase": 2, "range": 3.0,
			"ghost_size": Vector3(0.9, 0.6, 0.9), "ghost_y": wall_h, "label_y": wall_h + 1.3})

func _add_task(tk: Dictionary) -> void:
	tk["got"] = 0
	tk["done"] = false
	var gs: Vector3 = tk.ghost_size
	var gm := MeshInstance3D.new()
	gm.mesh = Util.box(gs)
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.4, 0.8, 1.0, 0.38)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.material_override = mt
	var pos: Vector3 = tk.pos
	gm.position = Vector3(pos.x, float(tk.ghost_y) + gs.y / 2.0, pos.z)
	world.add_child(gm)
	tk["ghost"] = gm
	if tk.has("label_y"):
		var lb := Label3D.new()
		lb.text = "0/%d" % int(tk.need)
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.font_size = 64
		lb.pixel_size = 0.012
		lb.outline_size = 12
		lb.position = Vector3(pos.x, float(tk.label_y), pos.z)
		world.add_child(lb)
		tk["label"] = lb
	tasks.append(tk)

func _make_tower(pos: Vector3) -> Array:
	var t := Node3D.new()
	t.position = pos
	world.add_child(t)
	var parts: Array = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Node3D.new()
			t.add_child(p)
			Util.part(p, Util.box(Vector3(0.35, 5.0, 0.35)), WOOD, Vector3(sx * 1.2, 2.5, sz * 1.2))
			p.visible = false
			parts.append(p)
	var plat := Node3D.new()
	t.add_child(plat)
	Util.part(plat, Util.box(Vector3(3.2, 0.3, 3.2)), Color(0.7, 0.48, 0.25), Vector3(0, 3.2, 0))
	plat.visible = false
	parts.append(plat)
	var stairs := Node3D.new()
	t.add_child(stairs)
	for i in 5:
		Util.part(stairs, Util.box(Vector3(1.2, 0.22, 0.7)), Color(0.7, 0.48, 0.25), Vector3(0, 0.4 + i * 0.7, 3.6 - i * 0.5))
	stairs.visible = false
	parts.append(stairs)
	var roof := Node3D.new()
	t.add_child(roof)
	var pr := PrismMesh.new()
	pr.size = Vector3(3.9, 1.3, 3.9)
	Util.part(roof, pr, Color(0.85, 0.25, 0.2), Vector3(0, 5.65, 0))
	roof.visible = false
	parts.append(roof)
	return parts

func _make_pile(pos: Vector3, res: String) -> void:
	var g := Node3D.new()
	g.position = pos
	world.add_child(g)
	if res == "stone":
		for k in 6:
			var c := 0.68 + rng.randf() * 0.12
			Util.part(g, Util.box(Vector3(0.8, 0.5, 0.8)), Color(c, c, c + 0.03), Vector3(((k % 3) - 1) * 0.85, 0.25 + (k / 3) * 0.5, 0))
	else:
		for k in 5:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.25
			cyl.bottom_radius = 0.25
			cyl.height = 1.6
			var offs := [Vector3(0, 0.25, -0.55), Vector3(0, 0.25, 0.0), Vector3(0, 0.25, 0.55), Vector3(0, 0.7, -0.27), Vector3(0, 0.7, 0.27)]
			var mi := Util.part(g, cyl, WOOD, offs[k])
			mi.rotation_degrees.z = 90
	var lb := Label3D.new()
	lb.text = res.to_upper()
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.font_size = 64
	lb.pixel_size = 0.012
	lb.outline_size = 14
	lb.position = Vector3(0, 2.3, 0)
	g.add_child(lb)
	piles.append({"pos": pos, "res": res})

# ---------------------------------------------------------------- loop
static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _physics_process(delta: float) -> void:
	var n: int = cfg.n
	player.move_input = hud.joy.vec if state == "play" else Vector2.ZERO
	var target := player.position + Vector3(0, 10.0 + n * 0.7, 8.0 + n * 0.5)
	cam.position = cam.position.lerp(target, clampf(5.0 * delta, 0.0, 1.0))
	cam.look_at(player.position + Vector3(0, 0.5, -1.5))
	shake = maxf(0.0, shake - delta)
	cam.h_offset = rng.randf_range(-1, 1) * shake * 0.5
	cam.v_offset = rng.randf_range(-1, 1) * shake * 0.5
	if state != "play":
		return
	for c in cannons:
		c.cd = maxf(0.0, c.cd - delta)
	work_cd -= delta
	if work_cd <= 0.0:
		_do_work()
	if phase == 3 and ships_spawned < int(cfg.ships):
		spawn_cd -= delta
		if spawn_cd <= 0.0:
			spawn_cd = 8.0
			_spawn_ship()

func _do_work() -> void:
	for p in piles:
		if _flat(player.position, p.pos) < 2.4 and player.carry[p.res] < player.capacity:
			player.carry[p.res] += 1
			player.refresh_carry()
			work_cd = 0.18
			_hud()
			return
	var best = null
	var bd := 999.0
	for tk in tasks:
		if tk.phase != phase or tk.done:
			continue
		if player.carry[tk.res] <= 0:
			continue
		var d := _flat(player.position, tk.pos)
		if d < tk.range and d < bd:
			best = tk
			bd = d
	if best != null:
		_deposit(best)
		work_cd = 0.22

func _pop(node: Node3D) -> void:
	var target := node.scale
	node.scale = Vector3(target.x, 0.01, target.z)
	var tw := node.create_tween()
	tw.tween_property(node, "scale", target, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _deposit(tk: Dictionary) -> void:
	player.carry[tk.res] -= 1
	player.refresh_carry()
	player.hammer()
	tk.got += 1
	if tk.has("label"):
		tk.label.text = "%d/%d" % [tk.got, tk.need]
	match tk.kind:
		"wall":
			_make_wall(tk.pos)
		"tower":
			var part: Node3D = tk.parts[tk.got - 1]
			part.visible = true
			_pop(part)
		"cannon":
			if tk.got >= tk.need:
				_make_cannon(tk.pos)
	if tk.got >= tk.need:
		tk.done = true
		tk.ghost.visible = false
		if tk.has("label"):
			tk.label.visible = false
	smoke(Vector3(tk.pos.x, 0.5, tk.pos.z), Color(0.95, 0.9, 0.75), 6)
	_check_phase()
	_hud()

func _make_wall(pos: Vector3) -> void:
	var w := StaticBody3D.new()
	w.position = pos
	world.add_child(w)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2, wall_h, 2)
	cs.shape = bs
	cs.position.y = wall_h / 2.0
	w.add_child(cs)
	var vis := Node3D.new()
	w.add_child(vis)
	for r in int(cfg.rows):
		var y := ROW_H * r + ROW_H / 2.0
		for k in 2:
			var c := 0.66 + rng.randf() * 0.14
			var col := Color(c, c, c + 0.04)
			if r % 2 == 0:
				Util.part(vis, Util.box(Vector3(0.94, ROW_H - 0.04, 1.92)), col, Vector3(-0.5 + k * 1.0, y, 0))
			else:
				Util.part(vis, Util.box(Vector3(1.92, ROW_H - 0.04, 0.94)), col, Vector3(0, y, -0.5 + k * 1.0))
	_pop(vis)

func _make_cannon(pos: Vector3) -> void:
	var c := Node3D.new()
	c.position = pos
	world.add_child(c)
	Util.part(c, Util.box(Vector3(0.9, 0.35, 0.9)), WOOD, Vector3(0, 0.17, 0))
	var pivot := Node3D.new()
	pivot.position = Vector3(0, 0.6, 0)
	c.add_child(pivot)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.3
	cm.height = 1.3
	var barrel := Util.part(pivot, cm, Color(0.18, 0.18, 0.22), Vector3.ZERO)
	barrel.rotation_degrees.x = -90
	_pop(c)
	cannons.append({"node": c, "pivot": pivot, "cd": 0.0})

func _check_phase() -> void:
	for tk in tasks:
		if tk.phase == phase and not tk.done:
			return
	var finished := phase
	phase += 1
	while phase < 3 and not tasks.any(func(t): return t.phase == phase):
		phase += 1
	if finished == 0:
		_make_floor()
		hud.show_banner("Walls done! " + ("Fetch wood for the tower!" if phase == 1 else ""))
	elif finished == 1 and phase == 2:
		hud.show_banner("Tower built! Place the cannons (stone).")
	_refresh_ghosts()
	if phase == 3:
		if int(cfg.ships) > 0:
			hud.show_banner("Pirates incoming! Tap FIRE!")
			spawn_cd = 3.0
		else:
			win()

func _refresh_ghosts() -> void:
	for tk in tasks:
		var on: bool = tk.phase == phase and not tk.done
		tk.ghost.visible = on
		if tk.has("label"):
			tk.label.visible = on

func _make_floor() -> void:
	var n: int = cfg.n
	var s := maxf(2.0, (n - 2) * 2.0)
	var f := Util.part(world, Util.box(Vector3(s, 0.12, s)), Color(0.82, 0.78, 0.68), Vector3(0, 0.06, 0))
	_pop(f)

# ---------------------------------------------------------------- combat
func _spawn_ship() -> void:
	var s := Ship.new()
	s.position = Vector3(rng.randf_range(-8, 8), -0.1, -42)
	s.stop_z = rng.randf_range(-19, -15)
	s.hp = 4 + level / 2
	s.fired.connect(_on_ship_fired.bind(s))
	s.sunk.connect(_on_ship_sunk.bind(s))
	world.add_child(s)
	ships.append(s)
	ships_spawned += 1
	_hud()

func fire_cannons() -> void:
	if state != "play":
		return
	for c in cannons:
		if c.cd > 0.0:
			continue
		var tgt: Ship = null
		var bd := 45.0
		for s in ships:
			var d: float = c.node.global_position.distance_to(s.global_position)
			if d < bd:
				bd = d
				tgt = s
		if tgt == null:
			return
		c.cd = 1.6
		var from: Vector3 = c.node.global_position + Vector3(0, 0.7, 0)
		var dv: Vector3 = tgt.global_position - from
		c.pivot.rotation.y = atan2(-dv.x, -dv.z)
		var tw: Tween = c.node.create_tween()
		tw.tween_property(c.node, "scale", Vector3(1, 1, 0.85), 0.05)
		tw.tween_property(c.node, "scale", Vector3.ONE, 0.25)
		var dmg := cannon_dmg
		var tp := tgt.global_position + Vector3(0, 1.0, 0)
		_shoot(from, tp, func():
			if is_instance_valid(tgt):
				tgt.hit(dmg)
				smoke(tp, Color(1.0, 0.6, 0.2), 16))
		shake = 0.15

func _shoot(from: Vector3, to: Vector3, on_hit: Callable) -> void:
	var b := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	b.mesh = sm
	b.material_override = Util.mat(Color(0.08, 0.08, 0.1))
	world.add_child(b)
	b.global_position = from
	smoke(from, Color(0.9, 0.9, 0.9), 12)
	var tw := b.create_tween()
	tw.tween_method(func(t: float):
		var p := from.lerp(to, t)
		p.y += sin(t * PI) * 3.0
		b.global_position = p, 0.0, 1.0, 0.8)
	tw.tween_callback(func():
		b.queue_free()
		on_hit.call())

func _on_ship_fired(s: Ship) -> void:
	if state != "play" or s.dead:
		return
	var n: int = cfg.n
	var to := Vector3(rng.randf_range(-n, n), 1.0, -(n - 1.0))
	_shoot(s.global_position + Vector3(0, 1.5, 0), to, func():
		if state != "play":
			return
		smoke(to, Color(0.35, 0.35, 0.38), 16)
		shake = 0.4
		fort_hp -= 1.0
		_hud()
		if fort_hp <= 0.0:
			lose())

func _on_ship_sunk(s: Ship) -> void:
	ships.erase(s)
	sunk_count += 1
	smoke(s.global_position + Vector3(0, 1, 0), Color(0.3, 0.3, 0.3), 24)
	_hud()
	if state == "play" and ships_spawned >= int(cfg.ships) and ships.is_empty():
		win()

func smoke(pos: Vector3, color := Color(0.9, 0.9, 0.9), amt := 14) -> void:
	var p := CPUParticles3D.new()
	p.amount = amt
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.9
	var m := SphereMesh.new()
	m.radius = 0.25
	m.height = 0.5
	p.mesh = m
	p.material_override = Util.mat(color)
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -1, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	world.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free())

func win() -> void:
	state = "end"
	player.celebrating = true
	var reward := 30 + level * 20
	coins += reward
	max_level = maxi(max_level, mini(level + 1, LEVELS.size() - 1))
	save_game()
	_hud()
	hud.show_end(true, "Level complete!\n+%d coins" % reward)

func lose() -> void:
	state = "end"
	hud.show_end(false, "Fort destroyed!")

# ---------------------------------------------------------------- upgrades / save / hud
func _costs() -> Dictionary:
	return {"cap": 30 + upg.cap * 30, "dmg": 50 + upg.dmg * 50, "spd": 40 + upg.spd * 40}

func buy(kind: String) -> void:
	var costs := _costs()
	if coins < costs[kind]:
		hud.show_banner("Not enough coins (%d needed)" % costs[kind])
		return
	coins -= costs[kind]
	upg[kind] += 1
	apply_upgrades()
	save_game()
	_hud()

func apply_upgrades() -> void:
	player.capacity = 4 + upg.cap
	cannon_dmg = 1 + upg.dmg
	player.speed = 6.0 * (1.0 + 0.1 * upg.spd)

func save_game() -> void:
	var c := ConfigFile.new()
	c.set_value("s", "coins", coins)
	c.set_value("s", "max_level", max_level)
	c.set_value("s", "upg", upg)
	c.save("user://save.cfg")

func load_game() -> void:
	var c := ConfigFile.new()
	if c.load("user://save.cfg") == OK:
		coins = c.get_value("s", "coins", 0)
		max_level = c.get_value("s", "max_level", 0)
		upg = c.get_value("s", "upg", upg)

func _hud() -> void:
	var cap := player.capacity
	hud.set_info("LEVEL %d / %d" % [level + 1, LEVELS.size()],
		"Stone %d/%d   Wood %d/%d   Coins %d" % [player.carry.stone, cap, player.carry.wood, cap, coins])
	var tot := 0
	var got := 0
	for tk in tasks:
		tot += tk.need
		got += tk.got
	if phase >= 3 and int(cfg.ships) > 0:
		hud.set_progress(float(sunk_count) / int(cfg.ships), "Ships sunk %d/%d" % [sunk_count, int(cfg.ships)])
	else:
		hud.set_progress(float(got) / maxi(tot, 1), "Build %d%%" % int(100.0 * got / maxi(tot, 1)))
	hud.set_hp(fort_hp / fort_max, phase >= 3 and int(cfg.ships) > 0)
	hud.set_fire_visible(cannons.size() > 0)
	var costs := _costs()
	hud.set_upgrades({
		"cap": "Carry +1  (%d)" % costs.cap,
		"dmg": "Cannon +1  (%d)" % costs.dmg,
		"spd": "Speed +10%%  (%d)" % costs.spd})
