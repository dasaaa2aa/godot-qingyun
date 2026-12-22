extends Node3D
# 青云山脚·临渊镇 — Godot 3D 第三人称背后视角
# WASD移动 鼠标直接转视角(自动锁定,Esc释放,点击重新锁定) Shift疾跑 E对话
# 美术: 程序化国风低多边形(青瓦木屋/石板路/竹林溪流/远山云海), 无外部素材依赖
var player: CharacterBody3D
var player_parts := {}
var cam_yaw := 0.0
var cam_pitch := 0.0
var npcs: Array = []
var label: Label
var walk_t := 0.0
var rng := RandomNumberGenerator.new()

const WOOD := Color(0.45, 0.30, 0.18)
const WOOD_DARK := Color(0.32, 0.20, 0.12)
const WALL := Color(0.94, 0.89, 0.80)
const TILE := Color(0.22, 0.30, 0.38)
const TILE_DARK := Color(0.23, 0.28, 0.34)
const RED := Color(0.72, 0.22, 0.16)
const GOLD := Color(0.85, 0.65, 0.30)

func mat(c: Color, rough := 0.9, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	# 脚本里的颜色按 sRGB 写, 转线性后画面才不发白
	m.albedo_color = Color(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2), c.a)
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = emit
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, c: Color, rot := Vector3.ZERO, emit := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	mi.material_override = mat(c, 0.9, emit)
	mi.position = pos; mi.rotation = rot
	parent.add_child(mi); return mi

func cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, c: Color, rot := Vector3.ZERO, sides := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top; cm.bottom_radius = r_bot; cm.height = h; cm.radial_segments = sides
	mi.mesh = cm; mi.material_override = mat(c)
	mi.position = pos; mi.rotation = rot
	parent.add_child(mi); return mi

func ball(parent: Node3D, pos: Vector3, r: float, c: Color, scale_v := Vector3.ONE, emit := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2.0
	sm.radial_segments = 16; sm.rings = 10
	mi.mesh = sm; mi.material_override = mat(c, 0.85, emit)
	mi.position = pos; mi.scale = scale_v
	parent.add_child(mi); return mi

func cone(parent: Node3D, pos: Vector3, r: float, h: float, c: Color, sides := 10) -> MeshInstance3D:
	return cyl(parent, pos, 0.0, r, h, c, Vector3.ZERO, sides)

# ---------- 房屋: 白墙木柱 + 青瓦坡顶 + 暖窗 + 灯笼 + 匾额 ----------
func house(x: float, z: float, rot_y: float, name_text: String, w := 6.5, d := 5.0, wall_c := WALL) -> void:
	var h := Node3D.new(); h.position = Vector3(x, 0, z); h.rotation.y = rot_y; add_child(h)
	# 石基 + 墙体
	box(h, Vector3(0, 0.25, 0), Vector3(w + 0.6, 0.5, d + 0.6), Color(0.62, 0.60, 0.56))
	box(h, Vector3(0, 1.95, 0), Vector3(w, 3.0, d), wall_c)
	# 木柱
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(h, Vector3(sx * (w / 2 - 0.12), 1.95, sz * (d / 2 - 0.12)), Vector3(0.28, 3.1, 0.28), WOOD_DARK)
	box(h, Vector3(0, 3.35, d / 2 + 0.02), Vector3(w, 0.28, 0.14), WOOD_DARK) # 额枋
	# 青瓦坡顶: 两片斜板 + 屋脊 + 翘角
	var roof_len := sqrt(pow(d / 2 + 0.9, 2) + pow(1.7, 2))
	var ang := atan2(1.7, d / 2 + 0.9)
	for s in [-1.0, 1.0]:
		var panel := box(h, Vector3(0, 4.28, s * (d / 4 + 0.42)), Vector3(w + 1.6, 0.16, roof_len), TILE, Vector3(s * ang, 0, 0))
		# 瓦垄
		for i in range(9):
			box(panel, Vector3(-w / 2 - 0.4 + i * (w + 0.8) / 8.0, 0.10, 0), Vector3(0.09, 0.07, roof_len * 0.96), TILE_DARK)
	cyl(h, Vector3(0, 5.12, 0), 0.20, 0.20, w + 1.7, TILE_DARK, Vector3(0, 0, PI / 2), 10)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(h, Vector3(sx * (w / 2 + 0.85), 3.75, sz * (d / 2 + 0.85)), Vector3(0.9, 0.13, 0.9), TILE, Vector3(sz * -0.42, 0, sx * 0.42))
	# 门 + 暖窗格
	box(h, Vector3(0, 1.45, d / 2 + 0.06), Vector3(1.35, 2.3, 0.12), WOOD)
	box(h, Vector3(0, 1.45, d / 2 + 0.13), Vector3(0.07, 2.3, 0.05), WOOD_DARK)
	ball(h, Vector3(-0.22, 1.45, d / 2 + 0.18), 0.07, GOLD)
	ball(h, Vector3(0.22, 1.45, d / 2 + 0.18), 0.07, GOLD)
	for sx in [-1.0, 1.0]:
		var wx: float = sx * (w / 2 - 1.25)
		box(h, Vector3(wx, 2.15, d / 2 + 0.05), Vector3(1.25, 1.25, 0.10), Color(1.0, 0.80, 0.48), Vector3.ZERO, 0.55)
		for i in range(3):
			box(h, Vector3(wx - 0.42 + i * 0.42, 2.15, d / 2 + 0.11), Vector3(0.06, 1.25, 0.04), WOOD_DARK)
			box(h, Vector3(wx, 1.73 + i * 0.42, d / 2 + 0.11), Vector3(1.25, 0.06, 0.04), WOOD_DARK)
	# 匾额 + 红灯笼
	box(h, Vector3(0, 3.78, d / 2 + 0.28), Vector3(2.3, 0.62, 0.10), WOOD_DARK)
	var sign := Label3D.new(); sign.text = name_text
	sign.position = Vector3(0, 3.78, d / 2 + 0.36); sign.font_size = 128
	sign.modulate = Color(0.98, 0.86, 0.55); sign.pixel_size = 0.0042
	h.add_child(sign)
	for sx in [-1.0, 1.0]:
		var lx: float = sx * (w / 2 - 0.45)
		cyl(h, Vector3(lx, 3.28, d / 2 + 0.55), 0.02, 0.02, 0.4, WOOD_DARK)
		ball(h, Vector3(lx, 2.92, d / 2 + 0.55), 0.30, Color(0.88, 0.25, 0.16), Vector3(1, 0.82, 1), 0.7)
		cyl(h, Vector3(lx, 2.58, d / 2 + 0.55), 0.015, 0.05, 0.28, GOLD)
	# 碰撞
	var body := StaticBody3D.new(); var col := CollisionShape3D.new()
	var shape := BoxShape3D.new(); shape.size = Vector3(w, 3.4, d); col.shape = shape
	col.position = Vector3(0, 1.7, 0); body.add_child(col); h.add_child(body)

func lantern_pole(x: float, z: float) -> void:
	var p := Node3D.new(); p.position = Vector3(x, 0, z); add_child(p)
	cyl(p, Vector3(0, 1.7, 0), 0.07, 0.09, 3.4, WOOD_DARK)
	box(p, Vector3(0, 3.35, 0), Vector3(1.1, 0.10, 0.10), WOOD_DARK)
	for sx in [-0.45, 0.45]:
		ball(p, Vector3(sx, 2.95, 0), 0.27, Color(0.90, 0.28, 0.17), Vector3(1, 0.82, 1), 0.8)
		cyl(p, Vector3(sx, 2.62, 0), 0.015, 0.05, 0.26, GOLD)

func pine(x: float, z: float, s := 1.0) -> void:
	var t := Node3D.new(); t.position = Vector3(x, 0, z); t.scale = Vector3.ONE * s; add_child(t)
	cyl(t, Vector3(0, 1.3, 0), 0.16, 0.26, 2.6, Color(0.36, 0.25, 0.17), Vector3(0.06, 0, 0.10))
	var greens := [Color(0.20, 0.42, 0.28), Color(0.25, 0.50, 0.32), Color(0.30, 0.56, 0.36)]
	for i in range(3):
		ball(t, Vector3(sin(i * 2.1) * 0.55, 2.9 + i * 0.85, cos(i * 2.1) * 0.55), 1.55 - i * 0.32, greens[i], Vector3(1.25, 0.42, 1.25))

func bamboo(x: float, z: float, hgt: float) -> void:
	var b := Node3D.new(); b.position = Vector3(x, 0, z); add_child(b)
	cyl(b, Vector3(0, hgt / 2, 0), 0.055, 0.075, hgt, Color(0.35, 0.62, 0.38), Vector3.ZERO, 8)
	for i in range(1, 5):
		cyl(b, Vector3(0, hgt * i / 5.0, 0), 0.085, 0.085, 0.07, Color(0.55, 0.78, 0.50), Vector3.ZERO, 8)
	for i in range(5):
		var a := rng.randf() * TAU
		var leaf := box(b, Vector3(cos(a) * 0.55, hgt - rng.randf_range(0.0, 1.6), sin(a) * 0.55),
			Vector3(1.15, 0.03, 0.20), Color(0.32, 0.66, 0.36), Vector3(0, -a, rng.randf_range(-0.5, -0.15)))
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ---------- 人物: 头/发髻/衣袍/袖臂/腰带/道具, 带走路摆动 ----------
func make_person(parent: Node3D, robe: Color, trim: Color, skin := Color(0.96, 0.80, 0.66)) -> Dictionary:
	var root := Node3D.new(); parent.add_child(root)
	# 下摆长袍(锥) + 上身
	cyl(root, Vector3(0, 0.52, 0), 0.30, 0.52, 1.05, robe, Vector3.ZERO, 14)
	cyl(root, Vector3(0, 1.22, 0), 0.34, 0.30, 0.55, robe, Vector3.ZERO, 14)
	cyl(root, Vector3(0, 0.98, 0), 0.335, 0.345, 0.14, trim, Vector3.ZERO, 14) # 腰带
	box(root, Vector3(0, 1.28, -0.30), Vector3(0.34, 0.42, 0.06), trim, Vector3(0.18, 0, 0)) # 交领
	# 头 + 发髻 + 长发(背后视角重点)
	ball(root, Vector3(0, 1.72, 0), 0.235, skin)
	ball(root, Vector3(0, 1.82, 0.045), 0.245, Color(0.13, 0.11, 0.10), Vector3(1, 0.88, 1))
	ball(root, Vector3(0, 2.02, 0.02), 0.125, Color(0.13, 0.11, 0.10))
	cyl(root, Vector3(0, 2.04, 0.02), 0.018, 0.018, 0.42, GOLD, Vector3(0, 0, PI / 2), 6) # 发簪
	box(root, Vector3(0, 1.32, 0.27), Vector3(0.30, 0.78, 0.09), Color(0.13, 0.11, 0.10)) # 背后长发
	# 双臂(肩部枢轴, 宽袖)
	var arms := []
	for sx in [-1.0, 1.0]:
		var pivot := Node3D.new(); pivot.position = Vector3(sx * 0.36, 1.42, 0); root.add_child(pivot)
		cyl(pivot, Vector3(sx * 0.10, -0.30, 0), 0.10, 0.19, 0.62, robe, Vector3(0, 0, sx * 0.28), 10)
		ball(pivot, Vector3(sx * 0.20, -0.62, 0), 0.085, skin)
		arms.append(pivot)
	# 鞋
	for sx in [-1.0, 1.0]:
		box(root, Vector3(sx * 0.17, 0.05, -0.10), Vector3(0.17, 0.10, 0.34), Color(0.20, 0.18, 0.20))
	return {"root": root, "arm_l": arms[0], "arm_r": arms[1]}

func _ready() -> void:
	rng.seed = 20261222
	# 光照与天空: 傍晚暖阳 + 薄雾
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -38, 0)
	sun.light_color = Color(1.0, 0.90, 0.76); sun.light_energy = 0.95
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.58, 0.85); sm.sky_horizon_color = Color(0.92, 0.88, 0.78)
	sm.ground_bottom_color = Color(0.42, 0.52, 0.42); sm.ground_horizon_color = Color(0.85, 0.84, 0.74)
	sm.sun_angle_max = 18.0
	sm.sky_energy_multiplier = 0.95
	sm.ground_energy_multiplier = 0.4
	sky.sky_material = sm; e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.32
	e.fog_enabled = true; e.fog_light_color = Color(0.86, 0.88, 0.84)
	e.fog_density = 0.0016
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e; add_child(env)

	# 地面: 草地底 + 色块草坪
	box(self, Vector3(0, -0.5, 0), Vector3(160, 1, 160), Color(0.34, 0.55, 0.32))
	var ground := StaticBody3D.new(); var gcol := CollisionShape3D.new()
	var gshape := BoxShape3D.new(); gshape.size = Vector3(160, 1, 160)
	gcol.shape = gshape; gcol.position = Vector3(0, -0.5, 0); ground.add_child(gcol); add_child(ground)
	for i in range(46):
		var gx := rng.randf_range(-48, 48); var gz := rng.randf_range(-48, 48)
		if abs(gx) < 4.2 or abs(gz) < 4.2 or abs(gx - 19) < 4.0: continue
		var patch := cyl(self, Vector3(gx, 0.015, gz), rng.randf_range(1.2, 3.2), rng.randf_range(1.2, 3.2), 0.03,
			Color(0.36 + rng.randf() * 0.14, 0.58 + rng.randf() * 0.16, 0.34), Vector3.ZERO, 18)
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 石板主路(逐块, 深浅交错) + 横路
	for i in range(68):
		var z := -40.0 + i * 1.22
		for j in range(5):
			var c := Color(0.66, 0.63, 0.57) if (i + j) % 2 == 0 else Color(0.60, 0.57, 0.52)
			var slab := box(self, Vector3(-2.52 + j * 1.26, 0.035, z), Vector3(1.16, 0.07, 1.12), c)
			slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(30):
		var x := -36.0 + i * 2.45
		if abs(x) < 3.4 or abs(x - 19) < 3.2: continue
		var slab2 := box(self, Vector3(x, 0.03, 0), Vector3(2.28, 0.06, 5.6), Color(0.68, 0.66, 0.62))
		slab2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 溪流 + 拱桥 + 岸石
	box(self, Vector3(19, 0.04, 0), Vector3(5.6, 0.08, 110), Color(0.35, 0.62, 0.82), Vector3.ZERO, 0.12)
	for i in range(26):
		var sz := -48.0 + i * 3.8
		for sx in [15.9, 22.1]:
			ball(self, Vector3(sx + rng.randf_range(-0.3, 0.3), 0.22, sz + rng.randf_range(-0.6, 0.6)),
				rng.randf_range(0.35, 0.7), Color(0.58, 0.59, 0.58), Vector3(1, 0.65, 1))
	var bridge := Node3D.new(); bridge.position = Vector3(19, 0, 0); add_child(bridge)
	for i in range(7):
		var t := -1.0 + i / 3.0
		box(bridge, Vector3(t * 3.6, 0.55 + (1.0 - t * t) * 0.85, 0), Vector3(1.25, 0.18, 3.4), WOOD, Vector3(0, 0, -t * 0.42))
	for sz in [-1.55, 1.55]:
		for i in range(5):
			var t2 := -1.0 + i / 2.0
			cyl(bridge, Vector3(t2 * 3.6, 1.15 + (1.0 - t2 * t2) * 0.85, sz), 0.06, 0.06, 0.95, RED)
		box(bridge, Vector3(0, 2.05, sz), Vector3(7.6, 0.10, 0.12), RED)

	# 房屋沿街(门朝主路)
	house(-10.5, -11, PI / 2, "药 铺")
	house(10.5, -13, -PI / 2, "铁匠铺", 6.5, 5.0, Color(0.90, 0.83, 0.74))
	house(-11, 7, PI / 2, "临渊客栈", 8.0, 5.6)
	house(10.5, 11, -PI / 2, "村长家")
	house(-10.5, -27, PI / 2, "山门驿")
	house(10.5, -29, -PI / 2, "杂货铺", 6.0, 4.8, Color(0.92, 0.86, 0.76))
	house(-11, 24, PI / 2, "茶 馆", 7.0, 5.2)

	# 镇口牌坊(北端, 朝向玩家)
	var gate := Node3D.new(); gate.position = Vector3(0, 0, -38); add_child(gate)
	for sx in [-3.6, 3.6]:
		cyl(gate, Vector3(sx, 3.2, 0), 0.34, 0.40, 6.4, RED, Vector3.ZERO, 14)
		cyl(gate, Vector3(sx, 0.35, 0), 0.62, 0.72, 0.7, Color(0.60, 0.60, 0.58), Vector3.ZERO, 14)
	box(gate, Vector3(0, 5.6, 0), Vector3(10.6, 0.55, 0.7), WOOD_DARK)
	box(gate, Vector3(0, 6.55, 0), Vector3(8.6, 0.45, 0.6), WOOD_DARK)
	box(gate, Vector3(0, 7.25, 0), Vector3(11.4, 0.18, 1.7), TILE, Vector3(0.10, 0, 0))
	box(gate, Vector3(0, 6.08, 0.42), Vector3(4.6, 0.95, 0.12), Color(0.16, 0.24, 0.30))
	var gsign := Label3D.new(); gsign.text = "临 渊 镇"
	gsign.position = Vector3(0, 6.08, 0.52); gsign.font_size = 160
	gsign.modulate = Color(0.98, 0.88, 0.58); gsign.pixel_size = 0.0048
	gate.add_child(gsign)
	for sx in [-3.6, 3.6]:
		ball(gate, Vector3(sx, 4.75, 0.55), 0.34, Color(0.90, 0.28, 0.17), Vector3(1, 0.82, 1), 0.8)

	# 路灯/古井/摊位/木桶货箱
	for z in [-32.0, -20.0, -6.0, 6.0, 18.0, 30.0]:
		lantern_pole(-4.3, z); lantern_pole(4.3, z + 3.0)
	var well := Node3D.new(); well.position = Vector3(-6.5, 0, -2); add_child(well)
	cyl(well, Vector3(0, 0.5, 0), 0.95, 1.05, 1.0, Color(0.60, 0.60, 0.58), Vector3.ZERO, 16)
	cyl(well, Vector3(0, 0.92, 0), 0.82, 0.82, 0.08, Color(0.25, 0.45, 0.62), Vector3.ZERO, 16)
	for sx in [-0.95, 0.95]:
		cyl(well, Vector3(sx, 1.5, 0), 0.07, 0.07, 2.2, WOOD_DARK)
	box(well, Vector3(0, 2.72, 0), Vector3(2.7, 0.14, 1.7), TILE, Vector3(0.16, 0, 0))
	for i in range(10):
		var bx := rng.randf_range(-14, 14); var bz := rng.randf_range(-34, 30)
		if abs(bx) < 4.6: continue
		if i % 2 == 0:
			cyl(self, Vector3(bx, 0.45, bz), 0.42, 0.48, 0.9, WOOD, Vector3.ZERO, 12)
			cyl(self, Vector3(bx, 0.72, bz), 0.50, 0.50, 0.07, WOOD_DARK, Vector3.ZERO, 12)
		else:
			box(self, Vector3(bx, 0.42, bz), Vector3(0.85, 0.85, 0.85), Color(0.62, 0.47, 0.30), Vector3(0, rng.randf(), 0))

	# 竹林(西) + 松树 + 花草
	for i in range(90):
		bamboo(rng.randf_range(-44, -17), rng.randf_range(-44, 40), rng.randf_range(5.5, 9.0))
	for i in range(26):
		var px := rng.randf_range(-46, 46); var pz := rng.randf_range(-46, 42)
		if abs(px) < 8 or abs(pz) < 5 or abs(px - 19) < 5: continue
		pine(px, pz, rng.randf_range(0.85, 1.5))
	for i in range(130):
		var fx := rng.randf_range(-30, 30); var fz := rng.randf_range(-42, 38)
		if abs(fx) < 3.6 or abs(fz) < 3.4: continue
		var cols := [Color(0.95, 0.55, 0.60), Color(0.98, 0.85, 0.45), Color(0.95, 0.95, 0.92), Color(0.75, 0.60, 0.92)]
		ball(self, Vector3(fx, 0.22, fz), 0.11, cols[i % 4])
		cyl(self, Vector3(fx, 0.10, fz), 0.02, 0.02, 0.22, Color(0.32, 0.58, 0.34), Vector3.ZERO, 6)

	# 远山三层 + 云海 + 山顶塔
	var layers := [
		{"z": -78.0, "c": Color(0.30, 0.48, 0.48), "h": 30.0},
		{"z": -96.0, "c": Color(0.40, 0.56, 0.64), "h": 42.0},
		{"z": -118.0, "c": Color(0.52, 0.66, 0.76), "h": 56.0},
	]
	for li in range(layers.size()):
		var L: Dictionary = layers[li]
		for i in range(8):
			var mx := -84.0 + i * 24.0 + li * 7.0
			var mh: float = L.h * rng.randf_range(0.75, 1.2)
			cone(self, Vector3(mx, mh / 2 - 1, L.z), rng.randf_range(17, 25), mh, L.c, 7)
			if li == 2:
				cone(self, Vector3(mx, mh - mh * 0.11 - 1, L.z), 4.6, mh * 0.22, Color(0.97, 0.98, 1.0), 7)
	for sx in [-72.0, 74.0]:
		cone(self, Vector3(sx, 16, -30), 26, 36, Color(0.46, 0.62, 0.60), 7)
		cone(self, Vector3(sx, 10, 26), 22, 24, Color(0.40, 0.58, 0.46), 7)
	# 宝塔剪影
	var pag := Node3D.new(); pag.position = Vector3(34, 13.5, -76); add_child(pag)
	for i in range(5):
		var pw := 5.2 - i * 0.8
		box(pag, Vector3(0, i * 2.6, 0), Vector3(pw, 2.2, pw), Color(0.55, 0.42, 0.36))
		box(pag, Vector3(0, i * 2.6 + 1.35, 0), Vector3(pw + 1.7, 0.35, pw + 1.7), TILE_DARK)
	cyl(pag, Vector3(0, 14.2, 0), 0.05, 0.3, 2.6, GOLD, Vector3.ZERO, 8)
	# 云
	for i in range(16):
		var cx := rng.randf_range(-85, 85); var cy := rng.randf_range(24, 40); var cz := rng.randf_range(-105, -55)
		var cloud := Node3D.new(); cloud.position = Vector3(cx, cy, cz); add_child(cloud)
		for j in range(4):
			var puff := ball(cloud, Vector3(j * 2.6 - 4.0, rng.randf_range(-0.4, 0.5), rng.randf_range(-0.8, 0.8)),
				rng.randf_range(1.8, 3.0), Color(1, 1, 1), Vector3(1.5, 0.45, 1), 0.65)
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 玩家: 白衣背剑修士
	player = CharacterBody3D.new(); player.position = Vector3(0, 0.2, 15); add_child(player)
	var pcol := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.4; cap.height = 1.75; pcol.shape = cap; pcol.position.y = 0.9; player.add_child(pcol)
	player_parts = make_person(player, Color(0.93, 0.95, 0.97), Color(0.16, 0.48, 0.52))
	# 背后斜背长剑: 剑鞘+剑柄+流苏
	var sword := Node3D.new(); sword.position = Vector3(0.05, 1.30, 0.34); sword.rotation.z = 0.62
	player_parts.root.add_child(sword)
	box(sword, Vector3(0, -0.25, 0), Vector3(0.11, 1.25, 0.07), Color(0.20, 0.26, 0.34))
	box(sword, Vector3(0, 0.42, 0), Vector3(0.30, 0.07, 0.10), GOLD)
	cyl(sword, Vector3(0, 0.62, 0), 0.045, 0.045, 0.34, Color(0.16, 0.48, 0.52), Vector3.ZERO, 8)
	ball(sword, Vector3(0, 0.82, 0), 0.07, GOLD)
	cyl(sword, Vector3(0.10, 0.38, 0), 0.015, 0.055, 0.34, RED, Vector3.ZERO, 6)
	var cam_pivot := Node3D.new(); cam_pivot.name = "CamPivot"; cam_pivot.position.y = 1.65; player.add_child(cam_pivot)
	var cam := Camera3D.new(); cam.position = Vector3(0, 2.1, 7.4); cam.rotation_degrees.x = -14
	cam_pivot.add_child(cam)

	# NPC: 各有衣色与道具
	var npc_defs := [
		{"name": "村长", "robe": Color(0.42, 0.34, 0.52), "trim": GOLD, "pos": Vector3(-3.2, 0, -4), "line": "少侠，青云门今春招外门弟子，山门驿有告示。"},
		{"name": "药铺老板", "robe": Color(0.30, 0.55, 0.45), "trim": Color(0.85, 0.75, 0.50), "pos": Vector3(-5.6, 0, -11), "line": "新到的凝血草，炼气期修士用得上。"},
		{"name": "铁匠", "robe": Color(0.55, 0.36, 0.26), "trim": Color(0.25, 0.22, 0.22), "pos": Vector3(5.6, 0, -13), "line": "剑钝了就来磨，镇上就我这一家。"},
		{"name": "剑修弟子", "robe": Color(0.85, 0.90, 0.95), "trim": Color(0.30, 0.45, 0.75), "pos": Vector3(2.6, 0, -22), "line": "筑基之后便可御剑，山外还有坊市与秘境。"},
		{"name": "采药姑娘", "robe": Color(0.92, 0.62, 0.66), "trim": RED, "pos": Vector3(-4.8, 0, 3), "line": "溪边灵草长得好，就是蚊子多。"},
		{"name": "客栈小二", "robe": Color(0.35, 0.50, 0.72), "trim": Color(0.92, 0.90, 0.85), "pos": Vector3(-5.4, 0, 8), "line": "客官住店吗？上房临溪，夜里能听见水声。"},
	]
	for i in range(npc_defs.size()):
		var def: Dictionary = npc_defs[i]
		var n := Node3D.new(); n.position = def.pos; add_child(n)
		var parts := make_person(n, def.robe, def.trim)
		if def.name == "村长": # 拐杖+白须
			cyl(parts.root, Vector3(0.52, 0.62, -0.1), 0.03, 0.03, 1.25, WOOD_DARK, Vector3(0.12, 0, 0.1), 6)
			cone(parts.root, Vector3(0, 1.42, -0.20), 0.13, 0.42, Color(0.95, 0.95, 0.95), 8)
		elif def.name == "铁匠": # 铁锤
			box(parts.root, Vector3(0.58, 0.78, -0.12), Vector3(0.34, 0.18, 0.18), Color(0.35, 0.37, 0.42))
			cyl(parts.root, Vector3(0.48, 0.55, -0.12), 0.035, 0.035, 0.55, WOOD, Vector3.ZERO, 6)
		elif def.name == "采药姑娘": # 背篓
			cyl(parts.root, Vector3(0, 1.15, 0.42), 0.30, 0.24, 0.55, Color(0.66, 0.52, 0.32), Vector3.ZERO, 10)
			ball(parts.root, Vector3(0, 1.48, 0.42), 0.24, Color(0.40, 0.68, 0.38), Vector3(1, 0.6, 1))
		elif def.name == "客栈小二": # 托盘
			cyl(parts.root, Vector3(-0.58, 1.02, -0.15), 0.30, 0.30, 0.05, WOOD, Vector3.ZERO, 14)
			cyl(parts.root, Vector3(-0.58, 1.16, -0.15), 0.09, 0.11, 0.22, Color(0.88, 0.90, 0.92), Vector3.ZERO, 10)
		elif def.name == "剑修弟子": # 背剑
			box(parts.root, Vector3(0.05, 1.28, 0.36), Vector3(0.10, 1.2, 0.07), Color(0.30, 0.45, 0.75), Vector3(0, 0, 0.55))
		var l := Label3D.new(); l.text = def.name; l.position.y = 2.42; l.font_size = 72
		l.modulate = Color(1, 0.98, 0.92); l.outline_size = 10; l.outline_modulate = Color(0.15, 0.18, 0.22, 0.85)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; n.add_child(l)
		npcs.append({"node": n, "parts": parts, "name": def.name, "line": def.line,
			"t": rng.randf() * 10.0, "home": def.pos, "prev": def.pos})

	# UI
	var layer := CanvasLayer.new(); add_child(layer)
	var panel := PanelContainer.new(); panel.position = Vector2(20, 16); layer.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.14, 0.18, 0.72); style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10; style.corner_radius_bottom_left = 10; style.corner_radius_bottom_right = 10
	style.content_margin_left = 16; style.content_margin_right = 16
	style.content_margin_top = 10; style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	label = Label.new()
	label.text = "青云山脚 · 临渊镇    WASD移动 · 鼠标转视角 · Shift疾跑 · E对话 · Esc释放鼠标"
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86))
	panel.add_child(label)
	print("3D临渊镇(国风低多边形)加载完成")
	if not OS.has_environment("SHOT"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if OS.has_environment("SHOT"):
		await get_tree().create_timer(1.6).timeout
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT"))
		get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * 0.005
		cam_pitch = clamp(cam_pitch - event.relative.y * 0.003, -1.0, 0.2)
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventKey and event.pressed and event.keycode == KEY_E:
		for n in npcs:
			if player.global_position.distance_to(n.node.global_position) < 3.2:
				label.text = n.name + "：" + n.line
				return

func animate_person(parts: Dictionary, phase: float, amount: float) -> void:
	var swing := sin(phase) * 0.55 * amount
	parts.arm_l.rotation.x = swing
	parts.arm_r.rotation.x = -swing
	parts.root.position.y = abs(sin(phase)) * 0.07 * amount

func _physics_process(delta: float) -> void:
	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_dir.y -= 1
	if Input.is_key_pressed(KEY_S): input_dir.y += 1
	if Input.is_key_pressed(KEY_A): input_dir.x -= 1
	if Input.is_key_pressed(KEY_D): input_dir.x += 1
	var running := Input.is_key_pressed(KEY_SHIFT)
	var speed := 9.0 if running else 5.0
	var dir := Basis(Vector3.UP, cam_yaw) * Vector3(input_dir.x, 0, input_dir.y)
	if dir.length() > 0:
		dir = dir.normalized()
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-dir.x, -dir.z), 0.18)
		walk_t += delta * (11.0 if running else 8.0)
		animate_person(player_parts, walk_t, 1.0)
	else:
		animate_person(player_parts, walk_t, 0.0)
	player.velocity = Vector3(dir.x * speed, -9.8, dir.z * speed)
	player.move_and_slide()
	var pivot: Node3D = player.get_node("CamPivot")
	pivot.rotation.y = cam_yaw - player.rotation.y
	pivot.rotation.x = cam_pitch
	for n in npcs:
		n.t += delta
		var target: Vector3 = n.home + Vector3(sin(n.t * 0.35) * 2.4, 0, cos(n.t * 0.27) * 1.7)
		var vel: Vector3 = target - n.node.position
		n.node.position = target
		if vel.length() > 0.001:
			n.node.rotation.y = lerp_angle(n.node.rotation.y, atan2(-vel.x, -vel.z), 0.08)
		animate_person(n.parts, n.t * 6.0, 0.75)
