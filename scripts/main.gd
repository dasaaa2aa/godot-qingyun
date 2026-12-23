extends Node3D
# 青云山脚·临渊镇 — Godot 3D 第三人称背后视角
# WASD移动 鼠标直接转视角(自动锁定,Esc释放,点击重新锁定) Shift疾跑 E对话
# 美术: CC0导入模型(房屋/树/桥/岩石等,见assets/models/来源.md)+国风程序化点缀(灯笼匾额/竹林/牌坊)
# 地面: ambientCG CC0贴图(草地/石板路) + MultiMesh草叶面片+风吹shader
var player: CharacterBody3D
var player_parts := {}
var cam_dist := 7.4
var cam_yaw := 0.0
var cam_pitch := 0.0
var npcs: Array = []
var label: Label
var walk_t := 0.0
var sensitivity := 0.0022 # 鼠标灵敏度(默认调慢, 设置页可调, 存user://settings.cfg)
var settings_open := false
var settings_panel: PanelContainer
var sens_slider: HSlider
var sens_value_label: Label
var dialogue_open := false
var dialogue_panel: PanelContainer
var dialogue_name: Label
var dialogue_text: Label
var dialogue_options: VBoxContainer
var prompt_label: Label
var near_npc: Dictionary = {}
var current_npc: Dictionary = {}
var create_open := false
var create_panel: PanelContainer
var char_gender := 0 # 0男 1女
var char_hair := 0
var char_robe_idx := 0
const ROBE_COLORS := [Color(0.93, 0.95, 0.97), Color(0.35, 0.55, 0.78), Color(0.72, 0.30, 0.32), Color(0.38, 0.62, 0.48), Color(0.55, 0.42, 0.72)]
const ROBE_NAMES := ["月白", "天青", "绯红", "竹青", "紫棠"]
var rng := RandomNumberGenerator.new()
var huohuo: Node3D
var huohuo_model: Node3D
var huohuo_bubble: Label3D
var huohuo_t := 0.0
var huohuo_line_idx := 0
var huohuo_bubble_timer := 0.0
var huohuo_shot := false
var huohuo_anim: AnimationPlayer
var huohuo_state := ""
var huohuo_wave_timer := 0.0
var roof_houses: Array = []
var hp := 72.0; var hp_max := 100.0; var mp := 46.0; var mp_max := 60.0
var hp_bar: ProgressBar; var mp_bar: ProgressBar; var hp_text: Label; var mp_text: Label
var bag_open := false; var bag_panel: PanelContainer; var bag_grid: GridContainer
var bag_detail: Label; var bag_use_btn: Button; var bag_sel := 0
var minimap_dots: Array = []; var minimap_player: ColorRect; var toast_label: Label
var inventory: Array = [
 {"icon":"草","name":"凝血草","count":3,"desc":"溪边常见的灵草，止血生肌。药铺按市价收购。","use":""},
 {"icon":"丹","name":"回春丹","count":2,"desc":"恢复40点气血。炼气期修士常备。","use":"hp"},
 {"icon":"气","name":"聚气丹","count":2,"desc":"恢复30点灵力。打坐时服用效果更佳。","use":"mp"},
 {"icon":"石","name":"下品灵石","count":12,"desc":"修仙界通用货币，蕴含微弱灵气。","use":""},
 {"icon":"剑","name":"青锋剑","count":1,"desc":"铁匠铺出品，剑身泛青，削铁如泥。","use":""},
 {"icon":"符","name":"平安符","count":1,"desc":"村长所赠，贴身佩戴，邪祟退避。","use":""},
 {"icon":"酒","name":"灵酒","count":1,"desc":"临渊客栈招牌，饮后气血翻涌。恢复15点气血。","use":"hp15"},
 {"icon":"卷","name":"青云门告示","count":1,"desc":"今春招外门弟子，下月山门选拔。","use":""},
]
const HUOHUO_LINES := ["Quinn，今天也要好好修仙哦！", "临渊镇的灵草在溪边，火火带你去？", "筑基就能御剑啦，火火陪你飞！", "饿了就去客栈，火火请你吃……你请火火吃！", "有人欺负你就喊火火，烧他眉毛！"]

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

# ---------- 参数化生成树(tools/gen_trees.py配方预生成变体, 见data/策划笔记.md森林) ----------
# 松/竹/桃/红枫/灵木: 弯曲树干+逐级分叉+枝梢叶簇面片, 镇内完整树, 镇外MultiMesh森林
const TREE_VARIANTS := {"pine": 3, "peach": 3, "maple": 3, "ling": 2, "bamboo": 3}
var tree_mesh_cache := {}

func leaf_wind_material(tex: Texture2D, desat := 0.0, tint := Color.WHITE) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float desat = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = clamp(VERTEX.y / 7.0, 0.0, 1.0);
	float sway = sin(TIME * 1.6 + root.x * 0.35 + root.z * 0.27) * 0.06
		+ sin(TIME * 3.7 + root.x * 1.3 + VERTEX.y * 1.8) * 0.025;
	VERTEX.x += sway * h * h;
	VERTEX.z += sway * 0.6 * h * h;
}
void fragment() {
	vec4 c = texture(leaf_tex, UV);
	vec3 rgb = mix(c.rgb, vec3(dot(c.rgb, vec3(0.333))), desat) * tint;
	ALBEDO = rgb * 0.80;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.95;
}
"""
	var m := ShaderMaterial.new(); m.shader = sh
	m.set_shader_parameter("leaf_tex", tex)
	m.set_shader_parameter("desat", desat)
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	return m

func find_mesh_instance(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D: return n
	for c in n.get_children():
		var f := find_mesh_instance(c)
		if f: return f
	return null

func tree_mesh(species: String, variant: int) -> Mesh:
	var key := species + "_" + str(variant)
	if tree_mesh_cache.has(key): return tree_mesh_cache[key]
	var ps: PackedScene = load("res://assets/models/trees/" + key + ".glb")
	var inst: Node3D = ps.instantiate()
	var mi := find_mesh_instance(inst)
	var mesh: Mesh = mi.mesh.duplicate()
	for s in range(mesh.get_surface_count()):
		var sm: Material = mesh.surface_get_material(s)
		if sm and sm.resource_name.begins_with("leaf"):
			var tex: Texture2D = (sm as StandardMaterial3D).albedo_texture
			# 红枫降饱和压暗, 避免荧光橙红抢画面
			if species == "maple":
				mesh.surface_set_material(s, leaf_wind_material(tex, 0.24, Color(0.86, 0.80, 0.82)))
			else:
				mesh.surface_set_material(s, leaf_wind_material(tex))
	tree_mesh_cache[key] = mesh
	inst.free()
	return mesh

func spawn_tree(species: String, x: float, z: float, s := 1.0, collide := true) -> void:
	var variant := rng.randi() % int(TREE_VARIANTS[species])
	var mi := MeshInstance3D.new()
	mi.mesh = tree_mesh(species, variant)
	mi.position = Vector3(x, 0, z)
	mi.rotation.y = rng.randf() * TAU
	mi.scale = Vector3(s * rng.randf_range(0.9, 1.1), s * rng.randf_range(0.85, 1.2), s * rng.randf_range(0.9, 1.1))
	add_child(mi)
	if collide: # 近树圆柱碰撞(远树无)
		var body := StaticBody3D.new(); var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.42 * s if species != "bamboo" else 0.85 * s
		shape.height = 3.2 * s
		col.shape = shape; col.position = Vector3(x, 1.6 * s, z)
		body.add_child(col); add_child(body)
	if species == "peach": # 落花瓣(扁圆片)
		for i in range(14):
			var a := rng.randf() * TAU; var r := rng.randf_range(0.4, 2.4) * s
			cyl(self, Vector3(x + cos(a) * r, 0.05, z + sin(a) * r), rng.randf_range(0.10, 0.2),
				rng.randf_range(0.10, 0.2), 0.03, Color(0.97, 0.72, 0.80), Vector3.ZERO, 8)

# 镇外森林: 噪声密度+网格抖动(近似Poisson间距)避道路/建筑/溪流, MultiMesh批量+远景billboard
func make_forest() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 20261223; noise.frequency = 0.032; noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	var noise2 := FastNoiseLite.new()
	noise2.seed = 777; noise2.frequency = 0.05
	var placements := {} # key -> Array[Transform3D]
	var total := 0
	var gx := -72.0
	while gx < 72.0:
		var gz := -72.0
		while gz < 62.0:
			gz += 3.6
			var px: float = gx + rng.randf_range(-1.3, 1.3)
			var pz: float = gz + rng.randf_range(-1.3, 1.3)
			if abs(px) < 16.5 and pz > -44 and pz < 38: continue # 镇区建筑带
			if abs(px - 19) < 4.4: continue # 溪流
			if abs(px) < 5.6 and pz > -48 and pz < 46: continue # 主路
			if abs(pz) < 5.2 and px > -36 and px < 16: continue # 横路
			var density := noise.get_noise_2d(px, pz)
			var edge := clampf((Vector2(px, pz).length() - 30.0) / 45.0, 0.0, 1.0)
			if density < -0.28 + edge * 0.35: continue # 林间空地, 越远越疏
			var species := "pine"
			var pick := noise2.get_noise_2d(px, pz)
			if px < -16 and pz > -46 and pz < 42:
				species = "bamboo" if rng.randf() < 0.72 else "pine" # 西竹林
			elif px > 26:
				species = "maple" if pick > 0.32 else ("peach" if rng.randf() < 0.3 else "pine") # 溪东枫桃(枫占比下调)
			elif pz < -44:
				species = "pine" if rng.randf() < 0.8 else "ling" # 北山松林
			else:
				species = "pine" if pick > -0.1 else ("maple" if rng.randf() < 0.35 else "ling")
			if rng.randf() < 0.03: species = "ling" # 灵木稀有
			var variant := rng.randi() % int(TREE_VARIANTS[species])
			var key := species + "_" + str(variant)
			if not placements.has(key): placements[key] = []
			var sc := rng.randf_range(0.72, 1.32)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(
				Vector3(sc, sc * rng.randf_range(0.85, 1.25), sc))
			placements[key].append(Transform3D(basis, Vector3(px, -0.1, pz)))
			total += 1
		gx += 3.6
	for key in placements:
		var parts: PackedStringArray = key.rsplit("_", true, 1)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = tree_mesh(parts[0], int(parts[1]))
		mm.instance_count = placements[key].size()
		for i in range(placements[key].size()):
			mm.set_instance_transform(i, placements[key][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.custom_aabb = AABB(Vector3(-80, -1, -80), Vector3(160, 16, 160))
		add_child(mmi)
	print("森林MultiMesh树: ", total)
	# 远景billboard环(2三角形面片x2交叉, LOD)
	var bb_mesh := ArrayMesh.new()
	var verts := PackedVector3Array(); var uvs := PackedVector2Array(); var norms := PackedVector3Array()
	for rot in [0.0, PI / 2]:
		var right := Vector3(cos(rot), 0, sin(rot)) * 3.6
		var quad := [-right, right, right + Vector3(0, 10.5, 0), -right, right + Vector3(0, 10.5, 0), -right + Vector3(0, 10.5, 0)]
		var quv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in range(6):
			verts.append(quad[i]); uvs.append(quv[i]); norms.append(Vector3(0, 0, 1))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts; arrays[Mesh.ARRAY_TEX_UV] = uvs; arrays[Mesh.ARRAY_NORMAL] = norms
	bb_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	for bb_name in ["billboard_pine", "billboard_green", "billboard_maple"]:
		var mat_bb := StandardMaterial3D.new()
		mat_bb.albedo_texture = load("res://assets/models/trees/tex/" + bb_name + ".png")
		mat_bb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if bb_name == "billboard_maple": # 远景红枫同步降饱和
			mat_bb.albedo_color = Color(0.80, 0.78, 0.80)
		mat_bb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat_bb.alpha_scissor_threshold = 0.42
		mat_bb.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat_bb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var mesh2: ArrayMesh = bb_mesh.duplicate()
		mesh2.surface_set_material(0, mat_bb)
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.mesh = mesh2
		mm2.instance_count = 90
		for i in range(90):
			var a := rng.randf() * TAU
			var r := rng.randf_range(76, 90)
			var sc2 := rng.randf_range(0.9, 1.6)
			var basis2 := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc2, sc2, sc2))
			mm2.set_instance_transform(i, Transform3D(basis2,
				Vector3(cos(a) * r, -0.6, sin(a) * r * 0.92 - 6)))
		var mmi2 := MultiMeshInstance3D.new()
		mmi2.multimesh = mm2
		mmi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi2.custom_aabb = AABB(Vector3(-100, -1, -100), Vector3(200, 20, 200))
		add_child(mmi2)


func stone_wall(x: float, z: float, length: float, rot_y: float) -> void:
	var wnode := Node3D.new(); wnode.position = Vector3(x, 0, z); wnode.rotation.y = rot_y; add_child(wnode)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(length, 0.85, 0.42); mi.mesh = bm
	var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/textures/stone.jpg")
	m.uv1_triplanar = true; m.uv1_scale = Vector3(0.5, 0.5, 0.5); m.roughness = 1.0
	mi.material_override = m; mi.position.y = 0.42; wnode.add_child(mi)
	box(wnode, Vector3(0, 0.92, 0), Vector3(length + 0.15, 0.14, 0.58), Color(0.30, 0.38, 0.44))
	for sx in [-length / 2, length / 2]:
		box(wnode, Vector3(sx, 0.55, 0), Vector3(0.5, 1.1, 0.55), Color(0.58, 0.57, 0.54))
		ball(wnode, Vector3(sx, 1.22, 0), 0.30, Color(0.36, 0.60, 0.34), Vector3(1, 0.75, 1))
	var body := StaticBody3D.new(); var col := CollisionShape3D.new()
	var shape := BoxShape3D.new(); shape.size = Vector3(length, 0.95, 0.45); col.shape = shape
	col.position.y = 0.47; body.add_child(col); wnode.add_child(body)

func lantern_string(x1: float, x2: float, z: float, y := 5.6) -> void:
	for i in range(9):
		var t := i / 8.0
		var px := lerpf(x1, x2, t); var py := y - sin(t * PI) * 0.85
		ball(self, Vector3(px, py, z), 0.21, Color(0.90, 0.28, 0.17), Vector3(1, 0.85, 1), 0.85)
		cyl(self, Vector3(px, py - 0.30, z), 0.012, 0.04, 0.22, GOLD, Vector3.ZERO, 6)

# ---------- 可进入房屋: 正确比例(门2.1/层高3.3/开间3.5/出檐0.8/台基0.45) ----------
func solid(parent: Node3D, pos: Vector3, size: Vector3, c: Color, rot := Vector3.ZERO, emit := 0.0) -> MeshInstance3D:
	var mi := box(parent, pos, size, c, rot, emit)
	var body := StaticBody3D.new(); var col := CollisionShape3D.new()
	var shape := BoxShape3D.new(); shape.size = size; col.shape = shape
	body.add_child(col); mi.add_child(body)
	return mi

func furniture_table(h: Node3D, x: float, z: float, rot_y := 0.0) -> void:
	var t := Node3D.new(); t.position = Vector3(x, 0.45, z); t.rotation.y = rot_y; h.add_child(t)
	solid(t, Vector3(0, 0.74, 0), Vector3(1.25, 0.08, 0.8), WOOD)
	for sx in [-0.52, 0.52]:
		for sz in [-0.3, 0.3]:
			box(t, Vector3(sx, 0.37, sz), Vector3(0.09, 0.74, 0.09), WOOD_DARK)
	for sx in [-0.85, 0.85]:
		solid(t, Vector3(sx, 0.45, 0), Vector3(0.42, 0.07, 0.42), WOOD)
		box(t, Vector3(sx, 0.22, 0), Vector3(0.36, 0.44, 0.36), WOOD_DARK)
	cyl(t, Vector3(0.25, 0.88, 0.1), 0.07, 0.09, 0.2, Color(0.88, 0.90, 0.92), Vector3.ZERO, 10)
	ball(t, Vector3(-0.3, 0.86, -0.12), 0.11, Color(0.95, 0.75, 0.45))

func furniture_bed(h: Node3D, x: float, z: float, rot_y := 0.0) -> void:
	var b := Node3D.new(); b.position = Vector3(x, 0.45, z); b.rotation.y = rot_y; h.add_child(b)
	solid(b, Vector3(0, 0.32, 0), Vector3(1.15, 0.5, 2.15), WOOD_DARK)
	box(b, Vector3(0, 0.62, 0.05), Vector3(1.02, 0.16, 1.95), Color(0.92, 0.90, 0.84))
	box(b, Vector3(0, 0.66, 0.45), Vector3(1.04, 0.14, 1.15), Color(0.42, 0.58, 0.72))
	box(b, Vector3(0, 0.72, -0.78), Vector3(0.62, 0.16, 0.38), Color(0.97, 0.95, 0.90))
	box(b, Vector3(0, 0.85, -1.08), Vector3(1.15, 1.1, 0.09), WOOD)

func furniture_shelf(h: Node3D, x: float, z: float, rot_y: float, kind: String) -> void:
	var sh := Node3D.new(); sh.position = Vector3(x, 0.45, z); sh.rotation.y = rot_y; h.add_child(sh)
	solid(sh, Vector3(0, 1.05, 0), Vector3(2.6, 2.1, 0.42), WOOD_DARK)
	for lvl in range(4):
		var y := 0.35 + lvl * 0.52
		box(sh, Vector3(0, y, 0.24), Vector3(2.5, 0.06, 0.08), WOOD)
		for i in range(6):
			var ix := -1.05 + i * 0.42
			if kind == "herb":
				cyl(sh, Vector3(ix, y + 0.17, 0.22), 0.11, 0.13, 0.3, [Color(0.62,0.45,0.30),Color(0.45,0.60,0.48),Color(0.75,0.62,0.42)][(i+lvl)%3], Vector3.ZERO, 8)
			elif kind == "weapon":
				box(sh, Vector3(ix, y + 0.2, 0.22), Vector3(0.07, 0.42, 0.05), Color(0.75, 0.80, 0.85), Vector3(0, 0, 0.25))
			else:
				box(sh, Vector3(ix, y + 0.16, 0.22), Vector3(0.16, 0.34, 0.12), [Color(0.55,0.35,0.30),Color(0.35,0.45,0.60),Color(0.60,0.55,0.35)][(i+lvl)%3])

func wall_col(parent: Node3D, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var body := StaticBody3D.new(); var col := CollisionShape3D.new()
	var shape := BoxShape3D.new(); shape.size = size; col.shape = shape
	body.position = pos; body.rotation = rot; body.add_child(col); parent.add_child(body)

func collect_roof(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c.name.begins_with("Roof"): out.append(c)
		collect_roof(c, out)

# Blender详细建模房屋(设计稿: 深木构架白墙青瓦飞檐阳台花窗红灯笼), 可进入
func enterable_house(x: float, z: float, rot_y: float, name_text: String, kind: String, w := 7.0, d := 5.6) -> void:
	var h := Node3D.new(); h.position = Vector3(x, 0, z); h.rotation.y = rot_y; add_child(h)
	var base := 0.45
	var model := "house_shop"; var mw := 7.0; var md := 5.6
	if kind == "inn": model = "house_inn"; mw = 8.4; md = 6.0
	elif name_text in ["山门驿", "杂货铺"]: model = "house_thatch"; mw = 6.5; md = 5.2
	var ps: PackedScene = load("res://assets/models/houses/" + model + ".glb")
	var inst: Node3D = ps.instantiate()
	inst.scale = Vector3(w / mw, 1.0, d / md); h.add_child(inst)
	# 屋顶组(进屋隐藏)
	var roof := Node3D.new(); h.add_child(roof)
	var roof_nodes: Array = []; collect_roof(inst, roof_nodes)
	for rn in roof_nodes: rn.reparent(roof, true)
	roof_houses.append({"roof": roof, "pos": Vector3(x, 0, z), "rot": rot_y, "w": w, "d": d})
	# 隐形碰撞墙(留门洞)+台阶坡道+二层地板边
	var wall_h := 3.1; var wy := base + wall_h / 2; var door_w := 1.5; var door_h := 2.15
	wall_col(h, Vector3(0, wy, -d/2), Vector3(w, wall_h, 0.25))
	wall_col(h, Vector3(-w/2, wy, 0), Vector3(0.25, wall_h, d))
	wall_col(h, Vector3(w/2, wy, 0), Vector3(0.25, wall_h, d))
	var seg_w := (w - door_w) / 2
	wall_col(h, Vector3(-(door_w/2 + seg_w/2), wy, d/2), Vector3(seg_w, wall_h, 0.25))
	wall_col(h, Vector3(door_w/2 + seg_w/2, wy, d/2), Vector3(seg_w, wall_h, 0.25))
	wall_col(h, Vector3(0, base + door_h + (wall_h - door_h)/2, d/2), Vector3(door_w, wall_h - door_h, 0.25))
	wall_col(h, Vector3(0, 0.22, d/2 + 0.75), Vector3(2.2, 0.12, 1.9), Vector3(-0.24, 0, 0))
	wall_col(h, Vector3(0, base - 0.06, 0), Vector3(w, 0.12, d))
	# 匾额字(阳台栏杆招牌位)+竖招牌
	var sign := Label3D.new(); sign.text = name_text
	sign.position = Vector3(0, 4.02, d/2 + 0.92); sign.font_size = 128
	sign.modulate = Color(0.25, 0.16, 0.10); sign.pixel_size = 0.0042; roof.add_child(sign)
	var vsign := Label3D.new(); vsign.text = name_text.replace(" ", "\n")
	vsign.position = Vector3(-w/2 + 0.55, 2.6, d/2 + 1.05); vsign.font_size = 110
	vsign.modulate = Color(0.30, 0.18, 0.10); vsign.pixel_size = 0.0038; roof.add_child(vsign)
	box(roof, Vector3(-w/2 + 0.55, 2.6, d/2 + 0.98), Vector3(0.62, 2.0, 0.07), Color(0.94, 0.89, 0.78))
	# 室内暖光
	var lamp := OmniLight3D.new(); lamp.position = Vector3(0, base + 2.5, 0)
	lamp.light_color = Color(1.0, 0.78, 0.52); lamp.light_energy = 0.9; lamp.omni_range = 7.0
	h.add_child(lamp)
	ball(h, Vector3(0, base + 2.62, 0), 0.24, Color(0.95, 0.55, 0.30), Vector3(1, 0.85, 1), 0.9)
	# 室内家具(靠墙, 中央通道>=1.2m)
	if kind == "herb":
		furniture_shelf(h, -1.7, -d/2 + 0.45, 0, "herb"); furniture_shelf(h, 1.7, -d/2 + 0.45, 0, "herb")
		solid(h, Vector3(0, base + 0.55, -0.9), Vector3(3.4, 1.1, 0.75), WOOD) # 柜台
		box(h, Vector3(0, base + 1.14, -0.9), Vector3(3.55, 0.09, 0.9), WOOD_DARK)
		cyl(h, Vector3(-1.0, base + 1.32, -0.9), 0.14, 0.17, 0.28, Color(0.50, 0.62, 0.55), Vector3.ZERO, 10)
		ball(h, Vector3(0.9, base + 1.28, -0.9), 0.16, Color(0.45, 0.70, 0.40), Vector3(1, 0.7, 1))
		furniture_table(h, -w/2 + 1.3, 1.2); furniture_bed(h, w/2 - 0.85, -0.6)
	elif kind == "inn":
		solid(h, Vector3(-w/2 + 1.5, base + 0.55, -1.2), Vector3(2.4, 1.1, 0.75), WOOD)
		box(h, Vector3(-w/2 + 1.5, base + 1.14, -1.2), Vector3(2.55, 0.09, 0.9), WOOD_DARK)
		for i in range(3):
			cyl(h, Vector3(-w/2 + 0.8 + i * 0.7, base + 1.35, -1.2), 0.13, 0.16, 0.34, Color(0.62, 0.42, 0.28), Vector3.ZERO, 10)
		furniture_table(h, 1.6, -1.5); furniture_table(h, 2.2, 1.1); furniture_table(h, -1.8, 1.3)
		furniture_bed(h, w/2 - 0.85, -1.4); furniture_shelf(h, -1.2, -d/2 + 0.45, 0, "book")
	elif kind == "forge":
		furniture_shelf(h, -1.7, -d/2 + 0.45, 0, "weapon"); furniture_shelf(h, 1.7, -d/2 + 0.45, 0, "weapon")
		solid(h, Vector3(-1.9, base + 0.45, 0.6), Vector3(1.15, 0.9, 1.15), Color(0.38, 0.36, 0.38)) # 炉台
		ball(h, Vector3(-1.9, base + 1.0, 0.6), 0.42, Color(1.0, 0.48, 0.16), Vector3(1, 0.55, 1), 1.6)
		var fire := OmniLight3D.new(); fire.position = Vector3(-1.9, base + 1.5, 0.6)
		fire.light_color = Color(1.0, 0.52, 0.22); fire.light_energy = 1.6; fire.omni_range = 6.0; h.add_child(fire)
		solid(h, Vector3(0.4, base + 0.42, 0.2), Vector3(0.55, 0.84, 0.55), WOOD_DARK) # 铁砧座
		box(h, Vector3(0.4, base + 0.95, 0.2), Vector3(0.95, 0.24, 0.4), Color(0.42, 0.45, 0.52))
		furniture_table(h, 2.3, 1.2); furniture_bed(h, w/2 - 0.85, -0.8)
	else:
		furniture_table(h, -1.6, 0.6); furniture_bed(h, w/2 - 0.85, -0.7)
		furniture_shelf(h, -1.4, -d/2 + 0.45, 0, "book")
		solid(h, Vector3(1.8, base + 0.55, -1.0), Vector3(2.2, 1.1, 0.7), WOOD)

# ---------- 导入骨骼人物 (Quaternius RPG Characters CC0, 见assets/models/来源.md) ----------
const CHAR_DIR := "res://assets/models/characters/"
func find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for c in n.get_children():
		var r := find_skeleton(c)
		if r: return r
	return null

func bone_attach(skel: Skeleton3D, bone: String, wrap_scale := 0.01) -> Node3D:
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	skel.add_child(att)
	# Quaternius骨骼100倍缩放用0.01抵消; 国风少女骨骼1倍用1.0
	var wrap := Node3D.new()
	wrap.scale = Vector3.ONE * wrap_scale
	att.add_child(wrap)
	return wrap

# model: wizard/warrior/monk/cleric/ranger/rogue; tex: 换色贴图文件名
# 国风少女衣色(浅色版, shader把原紫袍换成此色, 金边保留)
const GIRL_ROBES := [Color(0.97, 0.90, 0.92), Color(0.72, 0.84, 0.95), Color(0.96, 0.70, 0.70), Color(0.76, 0.91, 0.80), Color(0.87, 0.79, 0.95)]
const GIRL_ACCENTS := [Color(0.96, 0.55, 0.66), Color(0.30, 0.50, 0.78), Color(0.72, 0.22, 0.26), Color(0.30, 0.60, 0.42), Color(0.52, 0.38, 0.72)]

func girl_robe_material(robe_idx: int) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform vec3 robe_color : source_color;
uniform vec3 accent_color : source_color;
void fragment() {
	vec3 c = COLOR.rgb;
	float purple = step(c.b, c.r * 2.2) * step(c.r, c.b) * step(0.03, c.b);
	float lum = clamp(max(c.r, max(c.g, c.b)) / 0.25, 0.55, 1.2);
	vec3 recolored = robe_color * lum;
	ALBEDO = mix(c, recolored, purple);
	ROUGHNESS = 0.9;
}
"""
	var m := ShaderMaterial.new(); m.shader = sh
	m.set_shader_parameter("robe_color", GIRL_ROBES[clamp(robe_idx, 0, 4)])
	m.set_shader_parameter("accent_color", GIRL_ACCENTS[clamp(robe_idx, 0, 4)])
	return m

func make_character(parent: Node3D, model: String, tex: String, robe_idx := 0) -> Dictionary:
	var is_girl := model in ["guofeng_girl", "ai_girl_rigged"]
	var root := Node3D.new(); root.scale = Vector3.ONE * (0.98 if is_girl else 0.88); parent.add_child(root)
	var ps: PackedScene = load(CHAR_DIR + model + ".glb")
	var inst: Node3D = ps.instantiate()
	inst.rotation.y = PI # 模型面朝+Z, 转成与移动方向一致的-Z
	root.add_child(inst)
	var material := StandardMaterial3D.new()
	if not is_girl:
		material.albedo_texture = load(CHAR_DIR + tex)
		material.roughness = 0.9
	var robe_mat := girl_robe_material(robe_idx) if model == "guofeng_girl" else null
	var stack: Array = [inst]
	while stack.size() > 0:
		var n = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if model == "guofeng_girl":
				if mi.name in ["garment-robe", "garment-sash", "garment-shoes"]:
					mi.material_override = robe_mat
				elif mi.name in ["wand-body", "crystal", "garment-book"]:
					mi.visible = false
			# 藏起原配武器与腰包(法杖/剑/弓/匕首), 国风道具另挂
			elif is_girl:
				pass # AI少女用自带贴图材质
			elif mi.name.contains("Staff") or mi.name.contains("Sword") or mi.name.contains("Bow") or mi.name.contains("Dagger") or mi.name.contains("Pouch"):
				mi.visible = false
			elif mi.mesh:
				for surf in range(mi.mesh.get_surface_count()):
					mi.set_surface_override_material(surf, material)
		for c in n.get_children(): stack.append(c)
	var anim: AnimationPlayer = inst.get_node_or_null("AnimationPlayer")
	if anim:
		for a in anim.get_animation_list():
			if a.ends_with("Idle") or a.ends_with("Walk") or a.ends_with("Run"):
				anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		anim.play("Idle" if is_girl else "CharacterArmature|Idle")
	return {"root": root, "model": inst, "anim": anim, "skel": find_skeleton(inst), "state": "Idle", "girl": is_girl}

func play_anim(parts: Dictionary, state: String, speed_scale := 1.0) -> void:
	var anim: AnimationPlayer = parts.get("anim")
	if not anim: return
	anim.speed_scale = speed_scale
	if parts.state != state:
		parts.state = state
		anim.play(state if parts.get("girl", false) else "CharacterArmature|" + state, 0.25)

# 发型配件(发髻/披肩长发/马尾), 挂Head骨骼
func add_hair(parts: Dictionary, hair: int) -> void:
	var skel: Skeleton3D = parts.get("skel")
	if not skel: return
	var head := bone_attach(skel, "Head")
	var hair_c := Color(0.10, 0.09, 0.09)
	if hair == 0: # 发髻+金簪
		ball(head, Vector3(0, 0.40, -0.03), 0.12, hair_c)
		cyl(head, Vector3(0, 0.42, -0.03), 0.016, 0.016, 0.44, GOLD, Vector3(0, 0, PI / 2), 6)
	elif hair == 1: # 披肩长发(背后)
		box(head, Vector3(0, -0.28, -0.17), Vector3(0.36, 0.85, 0.09), hair_c)
		ball(head, Vector3(0.20, 0.22, 0.02), 0.06, RED) # 发饰
	else: # 高马尾
		ball(head, Vector3(0, 0.28, -0.08), 0.10, hair_c)
		cyl(head, Vector3(0, -0.12, -0.26), 0.045, 0.09, 0.80, hair_c, Vector3(0.30, 0, 0), 8)
		cyl(head, Vector3(0, 0.24, -0.10), 0.07, 0.07, 0.09, RED, Vector3(PI / 2, 0, 0), 8)

# ---------- CC0导入模型 ----------
func spawn_model(model_name: String, pos: Vector3, rot_y := 0.0, scale_v := 1.0) -> Node3D:
	var ps: PackedScene = load("res://assets/models/" + model_name + ".glb")
	var inst: Node3D = ps.instantiate()
	inst.position = pos; inst.rotation.y = rot_y; inst.scale = Vector3.ONE * scale_v
	add_child(inst); return inst

func textured_box(pos: Vector3, size: Vector3, tex_path: String, uv_scale: float, tint := Color.WHITE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(tex_path)
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.roughness = 0.92
	var base := tex_path.get_file().get_basename()
	var npath := "res://assets/textures/" + base + "_normal.png"
	if ResourceLoader.exists(npath):
		m.normal_enabled = true; m.normal_texture = load(npath); m.normal_scale = 0.85
	var rpath := "res://assets/textures/" + base + "_rough.png"
	if ResourceLoader.exists(rpath):
		m.roughness_texture = load(rpath)
	m.metallic = 0.0; m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mi.material_override = m; mi.position = pos; add_child(mi); return mi

# 模型房屋 + 国风匾额/灯笼/碰撞
func model_house(model_name: String, x: float, z: float, rot_y: float, name_text: String,
		y_off: float, sign_y: float, front_z: float, col_w: float, col_d: float) -> void:
	var h := Node3D.new(); h.position = Vector3(x, 0, z); h.rotation.y = rot_y; add_child(h)
	var ps: PackedScene = load("res://assets/models/" + model_name + ".glb")
	var inst: Node3D = ps.instantiate(); inst.position.y = y_off; h.add_child(inst)
	box(h, Vector3(0, sign_y, front_z), Vector3(2.3, 0.62, 0.10), WOOD_DARK)
	var sign := Label3D.new(); sign.text = name_text
	sign.position = Vector3(0, sign_y, front_z + 0.08); sign.font_size = 128
	sign.modulate = Color(0.98, 0.86, 0.55); sign.pixel_size = 0.0042
	h.add_child(sign)
	for sx in [-1.0, 1.0]:
		var lx: float = sx * (col_w / 2 - 0.45)
		cyl(h, Vector3(lx, sign_y - 0.5, front_z + 0.3), 0.02, 0.02, 0.4, WOOD_DARK)
		ball(h, Vector3(lx, sign_y - 0.86, front_z + 0.3), 0.30, Color(0.88, 0.25, 0.16), Vector3(1, 0.82, 1), 0.7)
		cyl(h, Vector3(lx, sign_y - 1.2, front_z + 0.3), 0.015, 0.05, 0.28, GOLD)
	var body := StaticBody3D.new(); var col := CollisionShape3D.new()
	var shape := BoxShape3D.new(); shape.size = Vector3(col_w, 3.4, col_d); col.shape = shape
	col.position = Vector3(0, 1.7, 0); body.add_child(col); h.add_child(body)

# ---------- MultiMesh草叶 + 风吹shader ----------
# 主流做法(查Godot 4草地教程): MultiMeshInstance3D一次draw call撒数千草叶面片,
# vertex shader按高度权重弯曲(根不动尖动最多), 滚动噪声阵风+flutter, alpha scissor切草叶形
func make_grass_field() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform vec3 root_color : source_color = vec3(0.10, 0.23, 0.11);
uniform vec3 tip_color : source_color = vec3(0.29, 0.46, 0.22);
uniform vec2 wind_dir = vec2(0.85, 0.35);
uniform float wind_strength = 0.22;
varying float v_h;
varying float v_gust;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	v_h = 1.0 - UV.y;
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 wd = normalize(wind_dir);
	float gust = vnoise(root.xz * 0.08 - wd * TIME * 1.4);
	gust += 0.5 * vnoise(root.xz * 0.2 - wd * TIME * 2.2 + 7.0);
	v_gust = gust;
	float flutter = sin(TIME * 5.0 + root.x * 2.3 + root.z * 1.7) * 0.03;
	float bend = (0.25 + gust) * wind_strength + flutter;
	vec3 off = vec3(wd.x, 0.0, wd.y) * bend * v_h * v_h;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
}
void fragment() {
	float half_w = mix(0.5, 0.02, pow(v_h, 1.4));
	if (abs(UV.x - 0.5) > half_w) discard;
	ALBEDO = mix(root_color, tip_color, v_h) * (0.85 + v_gust * 0.35);
	ROUGHNESS = 1.0;
}
"""
	var smat := ShaderMaterial.new(); smat.shader = shader
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.55); quad.subdivide_depth = 4
	quad.center_offset = Vector3(0, 0.275, 0)
	quad.material = smat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	var positions: Array = []
	var tries := 0
	while positions.size() < 9000 and tries < 60000:
		tries += 1
		var gx := rng.randf_range(-46, 46); var gz := rng.randf_range(-46, 42)
		if abs(gx) < 3.8 or abs(gz) < 3.6 or abs(gx - 19) < 3.6: continue
		if abs(abs(gx) - 10.8) < 4.5 and gz > -34 and gz < 30: continue # 房屋带
		positions.append(Vector2(gx, gz))
	mm.instance_count = positions.size()
	for i in range(positions.size()):
		var sc := rng.randf_range(0.7, 1.25)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.3), sc))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(positions[i].x, 0, positions[i].y)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-55, -1, -55), Vector3(110, 4, 110))
	add_child(mmi)
	print("草地MultiMesh实例: ", positions.size())

# ---------- 设置: 灵敏度保存/读取 ----------
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		sensitivity = clamp(float(cfg.get_value("input", "sensitivity", sensitivity)), 0.0005, 0.006)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("input", "sensitivity", sensitivity)
	cfg.save("user://settings.cfg")

func set_settings_open(open_it: bool) -> void:
	settings_open = open_it
	if settings_panel: settings_panel.visible = open_it
	if open_it:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not OS.has_environment("SHOT"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------- 原神风对话UI: 底部名字(金)+台词(白), 右侧圆角半透明选项 ----------
func open_dialogue(npc: Dictionary) -> void:
	current_npc = npc
	dialogue_open = true
	dialogue_panel.visible = true
	dialogue_options.visible = true
	dialogue_name.text = npc.name
	dialogue_text.text = npc.line
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_dialogue() -> void:
	dialogue_open = false
	dialogue_panel.visible = false
	if not OS.has_environment("SHOT"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func choose_option(idx: int) -> void:
	if not dialogue_open: return
	if idx == 0:
		dialogue_text.text = current_npc.hear
	elif idx == 1:
		dialogue_text.text = current_npc.quest
	else:
		dialogue_text.text = "好，少侠慢走，有空再来坐坐。"
		dialogue_options.visible = false
		await get_tree().create_timer(1.1).timeout
		close_dialogue()

# ---------- 捏人 ----------
func add_sword(parts: Dictionary) -> void:
	var skel: Skeleton3D = parts.get("skel")
	if not skel: return
	var torso := bone_attach(skel, "Torso")
	var sword := Node3D.new(); sword.position = Vector3(0.04, 0.10, -0.30); sword.rotation.z = 0.55
	torso.add_child(sword)
	box(sword, Vector3(0, -0.28, 0), Vector3(0.11, 1.25, 0.07), Color(0.20, 0.26, 0.34))
	box(sword, Vector3(0, 0.40, 0), Vector3(0.30, 0.07, 0.10), GOLD)
	cyl(sword, Vector3(0, 0.60, 0), 0.045, 0.045, 0.34, Color(0.16, 0.48, 0.52), Vector3.ZERO, 8)
	ball(sword, Vector3(0, 0.80, 0), 0.07, GOLD)
	cyl(sword, Vector3(0.10, 0.36, 0), 0.015, 0.055, 0.34, RED, Vector3.ZERO, 6)

# 国风少女: 簪花步摇(提灯已去掉, 人物本体优先) ; 发型选择影响发饰
func add_girl_accessories(parts: Dictionary, hair: int) -> void:
	var skel: Skeleton3D = parts.get("skel")
	if not skel: return
	var head := bone_attach(skel, "Head", 1.0)
	var pink := Color(0.98, 0.72, 0.80)
	if hair == 0: # 半扎发髻+簪花
		ball(head, Vector3(0.10, 0.30, -0.05), 0.075, Color(0.72, 0.48, 0.42), Vector3(1, 0.85, 1))
		for i in range(5):
			var a := i * TAU / 5.0
			ball(head, Vector3(0.16 + cos(a) * 0.055, 0.34 + sin(a) * 0.055, 0.03), 0.038, pink, Vector3(1, 1, 0.55))
		ball(head, Vector3(0.16, 0.34, 0.05), 0.028, GOLD)
		cyl(head, Vector3(0.16, 0.16, 0.03), 0.008, 0.03, 0.22, pink, Vector3.ZERO, 6) # 步摇流苏
	elif hair == 1: # 披肩+侧花
		for i in range(5):
			var a := i * TAU / 5.0
			ball(head, Vector3(-0.17 + cos(a) * 0.05, 0.20 + sin(a) * 0.05, 0.05), 0.035, pink, Vector3(1, 1, 0.55))
		ball(head, Vector3(-0.17, 0.20, 0.07), 0.025, GOLD)
	else: # 高马尾发带
		ball(head, Vector3(0, 0.32, -0.10), 0.06, Color(0.85, 0.30, 0.38))
		box(head, Vector3(0.10, 0.10, -0.16), Vector3(0.05, 0.42, 0.02), Color(0.96, 0.62, 0.72), Vector3(0.25, 0, 0.15))
	# 背剑(挂根节点背后, 模型面朝-Z故背为+Z)
	var sword := Node3D.new(); sword.position = Vector3(0.10, 1.28, 0.30); sword.rotation.z = 0.60
	parts.root.add_child(sword)
	box(sword, Vector3(0, -0.30, 0), Vector3(0.09, 1.15, 0.06), Color(0.94, 0.88, 0.90))
	box(sword, Vector3(0, 0.32, 0), Vector3(0.26, 0.06, 0.09), GOLD)
	cyl(sword, Vector3(0, 0.50, 0), 0.04, 0.04, 0.30, Color(0.85, 0.55, 0.62), Vector3.ZERO, 8)
	cyl(sword, Vector3(0.09, 0.28, 0), 0.012, 0.045, 0.30, pink, Vector3.ZERO, 6)

# 火火小伙伴: 3D Q版模型(混元生成+Blender减面3万面+绑骨17骨)漂浮跟随, G键对话挥手
func huohuo_play(state: String) -> void:
	if huohuo_anim and huohuo_state != state and huohuo_anim.has_animation(state):
		huohuo_state = state
		huohuo_anim.play(state, 0.25)
func make_huohuo() -> void:
	huohuo = Node3D.new(); huohuo.position = Vector3(1.6, 1.7, 15.8); add_child(huohuo)
	huohuo_model = Node3D.new()
	var inst: Node3D = load("res://assets/companion/huohuo3d.glb").instantiate()
	inst.rotation.y = PI # 模型面朝+Z, 转成-Z与玩家朝向一致
	huohuo_model.add_child(inst)
	huohuo.add_child(huohuo_model)
	huohuo_anim = inst.get_node_or_null("AnimationPlayer")
	if huohuo_anim:
		for loop_name in ["FloatIdle", "Fly"]:
			if huohuo_anim.has_animation(loop_name):
				huohuo_anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		huohuo_play("FloatIdle")
	var glow := OmniLight3D.new(); glow.light_color = Color(1.0, 0.55, 0.30)
	glow.light_energy = 0.8; glow.omni_range = 2.6; glow.position = Vector3(-0.3, 0, 0.3)
	huohuo.add_child(glow)
	var name_l := Label3D.new(); name_l.text = "火火"; name_l.position.y = 0.62
	name_l.font_size = 64; name_l.pixel_size = 0.0035
	name_l.modulate = Color(1.0, 0.72, 0.45); name_l.outline_size = 10
	name_l.outline_modulate = Color(0.25, 0.10, 0.05, 0.9)
	name_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	huohuo.add_child(name_l)
	huohuo_bubble = Label3D.new(); huohuo_bubble.position.y = 1.0
	huohuo_bubble.font_size = 56; huohuo_bubble.pixel_size = 0.0032
	huohuo_bubble.modulate = Color(1, 0.98, 0.94); huohuo_bubble.outline_size = 12
	huohuo_bubble.outline_modulate = Color(0.16, 0.10, 0.08, 0.92)
	huohuo_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	huohuo_bubble.visible = false
	huohuo.add_child(huohuo_bubble)

func huohuo_talk() -> void:
	if not huohuo_bubble: return
	huohuo_bubble.text = HUOHUO_LINES[huohuo_line_idx % HUOHUO_LINES.size()]
	huohuo_line_idx += 1
	huohuo_bubble.visible = true
	huohuo_bubble_timer = 3.2
	huohuo_wave_timer = 1.7
	huohuo_play("Wave")

func rebuild_player() -> void:
	if player_parts.has("root") and is_instance_valid(player_parts.root):
		player_parts.root.queue_free()
	# 男=法师长袍改修士袍, 女=AI生成国风少女(混元3D设定图生成, 骨骼动画转移自旧少女模型)
	if char_gender == 1:
		player_parts = make_character(player, "ai_girl_rigged", "", char_robe_idx)
	else:
		player_parts = make_character(player, "wizard", "wizard_robe" + str(char_robe_idx) + ".jpg")
		add_hair(player_parts, char_hair)
		add_sword(player_parts)

func load_character() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load("user://character.cfg") != OK: return false
	char_gender = int(cfg.get_value("char", "gender", 0))
	char_hair = int(cfg.get_value("char", "hair", 0))
	char_robe_idx = clamp(int(cfg.get_value("char", "robe", 0)), 0, ROBE_COLORS.size() - 1)
	return true

func save_character() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("char", "gender", char_gender)
	cfg.set_value("char", "hair", char_hair)
	cfg.set_value("char", "robe", char_robe_idx)
	cfg.save("user://character.cfg")

func set_create_open(open_it: bool) -> void:
	create_open = open_it
	if create_panel: create_panel.visible = open_it
	if open_it:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		player.position = Vector3(0, 0.2, 15)
		player.rotation.y = PI # 面向镜头预览
		cam_yaw = 0.0; cam_pitch = 0.05
	else:
		player.rotation.y = 0.0
		if not OS.has_environment("SHOT"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------- 背包/HUD ----------
func show_toast(t: String) -> void:
	if toast_label:
		toast_label.text = t; toast_label.visible = true
		await get_tree().create_timer(2.2).timeout
		if is_instance_valid(toast_label): toast_label.visible = false

func refresh_hud() -> void:
	if hp_bar: hp_bar.value = hp; hp_text.text = "气血 %d/%d" % [int(hp), int(hp_max)]
	if mp_bar: mp_bar.value = mp; mp_text.text = "灵力 %d/%d" % [int(mp), int(mp_max)]

func refresh_bag() -> void:
	if not bag_grid: return
	for c in bag_grid.get_children(): c.queue_free()
	for i in range(20):
		var btn := Button.new(); btn.custom_minimum_size = Vector2(70, 70)
		btn.clip_text = true
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var st := StyleBoxTexture.new(); st.texture = load("res://assets/ui/bag_slot.png")
		st.texture_margin_left = 30; st.texture_margin_right = 30; st.texture_margin_top = 30; st.texture_margin_bottom = 30
		st.modulate_color = Color(1.25, 1.12, 0.75) if i == bag_sel else Color(1, 1, 1)
		btn.add_theme_stylebox_override("normal", st); btn.add_theme_stylebox_override("hover", st); btn.add_theme_stylebox_override("pressed", st)
		if i < inventory.size() and int(inventory[i].count) > 0:
			btn.text = "%s\n%s ×%d" % [inventory[i].icon, inventory[i].name, int(inventory[i].count)]
			btn.add_theme_font_size_override("font_size", 14)
			btn.add_theme_color_override("font_color", Color(0.32, 0.20, 0.12))
		else:
			btn.text = "·"; btn.add_theme_color_override("font_color", Color(0.62, 0.55, 0.45))
		var idx := i
		btn.pressed.connect(func() -> void: bag_sel = idx; refresh_bag())
		bag_grid.add_child(btn)
	if bag_sel < inventory.size() and int(inventory[bag_sel].count) > 0:
		var it: Dictionary = inventory[bag_sel]
		bag_detail.text = "%s %s ×%d\n%s" % [it.icon, it.name, int(it.count), it.desc]
		bag_use_btn.visible = str(it.use) != ""
	else:
		bag_detail.text = "空格子"; bag_use_btn.visible = false

func use_selected() -> void:
	if bag_sel >= inventory.size(): return
	var it: Dictionary = inventory[bag_sel]
	if int(it.count) <= 0: return
	if it.use == "hp": hp = min(hp_max, hp + 40)
	elif it.use == "hp15": hp = min(hp_max, hp + 15)
	elif it.use == "mp": mp = min(mp_max, mp + 30)
	else: return
	it.count = int(it.count) - 1
	inventory[bag_sel] = it
	refresh_hud(); refresh_bag()
	show_toast("使用了" + str(it.name))

func set_bag_open(open_it: bool) -> void:
	bag_open = open_it
	if bag_panel: bag_panel.visible = open_it
	if open_it:
		refresh_bag(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not OS.has_environment("SHOT"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func bar_style(c: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new(); st.bg_color = c
	st.corner_radius_top_left = 7; st.corner_radius_top_right = 7; st.corner_radius_bottom_left = 7; st.corner_radius_bottom_right = 7
	return st

# ---------- 修仙UI素材(设计稿第三张: 卷轴宣纸/云纹金边/玉条/书法体) ----------
var calli_font: FontFile
func scroll_style(dark := false, margin := 64.0, cm_h := 72.0, cm_v := 76.0) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = load("res://assets/ui/scroll_dark.png" if dark else "res://assets/ui/scroll_panel.png")
	st.texture_margin_left = margin; st.texture_margin_right = margin
	st.texture_margin_top = margin; st.texture_margin_bottom = margin
	st.content_margin_left = cm_h; st.content_margin_right = cm_h
	st.content_margin_top = cm_v; st.content_margin_bottom = cm_v
	return st

func calli(l: Control, size: int, c := Color(0.30, 0.20, 0.12)) -> Control:
	if not calli_font:
		calli_font = FontFile.new()
		calli_font.load_dynamic_font("res://assets/ui/calligraphy.ttf")
	l.add_theme_font_override("font", calli_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_hover_color", c)
	return l

func jade_style(tex: String) -> StyleBoxTexture:
	var st := StyleBoxTexture.new(); st.texture = load(tex)
	st.texture_margin_left = 40; st.texture_margin_right = 40
	st.texture_margin_top = 10; st.texture_margin_bottom = 10
	return st

# ---------- 远山: 噪声山脊网格(替代锥体堆山) ----------
# 高度场山脊: t=0前坡脚 t=1后坡脚 山脊在t≈0.58; 大峰群+锐脊噪声+坡面细节
func ridge_height(noise: FastNoiseLite, x: float, t: float, max_h: float, seed_v: int) -> float:
	var profile := exp(-pow((t - 0.58) / 0.30, 2.0))
	var peaks := 0.62 + 0.38 * noise.get_noise_2d(x * 0.011, seed_v * 0.37)
	var ridge := 1.0 - absf(noise.get_noise_2d(x * 0.045, t * 3.0 + seed_v))
	var detail := noise.get_noise_2d(x * 0.09, t * 6.0 - seed_v) * 0.10
	return max_h * profile * (peaks * (0.72 + 0.28 * ridge) + detail * profile)

# 一条山脊网格(本地坐标: x沿山脊, 前坡朝+z), 顶点色青黛渐变+可选雪顶
func ridge_mesh(length: float, depth: float, max_h: float, seed_v: int,
		c_low: Color, c_mid: Color, c_high: Color, snow: float) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_v; noise.noise_type = FastNoiseLite.TYPE_SIMPLEX; noise.frequency = 1.0
	var nx := 120; var nz := 24
	var heights := []
	for iz in range(nz + 1):
		var t := float(iz) / nz
		var row := []
		for ix in range(nx + 1):
			var x := -length / 2 + length * float(ix) / nx
			var h := ridge_height(noise, x, t, max_h, seed_v)
			var end_fade := smoothstep(0.0, 0.10, float(ix) / nx) * smoothstep(1.0, 0.90, float(ix) / nx)
			row.append(maxf(h * (0.25 + 0.75 * end_fade), -1.5))
		heights.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(nz):
		for ix in range(nx):
			var quad := [[ix, iz], [ix + 1, iz], [ix + 1, iz + 1], [ix, iz + 1]]
			var idx := [0, 1, 2, 0, 2, 3] if (ix + iz) % 2 == 0 else [0, 1, 3, 1, 2, 3]
			for k in idx:
				var q: Array = quad[k]
				var vx := -length / 2 + length * float(q[0]) / nx
				var vz := depth / 2 - depth * float(q[1]) / nz
				if q[0] > 0 and q[0] < nx and q[1] > 0 and q[1] < nz: # 顶点抖动破除网格感
					vx += noise.get_noise_2d(q[0] * 3.1, q[1] * 7.7 + seed_v) * 1.2
					vz += noise.get_noise_2d(q[0] * 5.3 - seed_v, q[1] * 2.9) * 1.0
				var h: float = heights[q[1]][q[0]]
				var hn := clampf(h / max_h, 0.0, 1.0)
				var col := c_low.lerp(c_mid, smoothstep(0.05, 0.45, hn))
				col = col.lerp(c_high, smoothstep(0.45, 0.85, hn))
				if snow > 0.0:
					col = col.lerp(Color(0.96, 0.97, 1.0), smoothstep(0.76, 0.95, hn) * snow)
				var shade := 0.88 + 0.20 * noise.get_noise_2d(vx * 0.06, vz * 0.06 + seed_v * 2.0)
				col = Color(col.r * shade, col.g * shade, col.b * shade)
				# 顶点色按线性空间写入(与mat()的sRGB约定一致)
				st.set_color(Color(pow(col.r, 2.2), pow(col.g, 2.2), pow(col.b, 2.2)))
				st.add_vertex(Vector3(vx, h - 1.2, vz))
	st.generate_normals()
	return st.commit()

func spawn_ridge(pos: Vector3, rot_y: float, length: float, depth: float, max_h: float,
		seed_v: int, c_low: Color, c_mid: Color, c_high: Color, snow: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = ridge_mesh(length, depth, max_h, seed_v, c_low, c_mid, c_high, snow)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mi.material_override = m
	mi.position = pos; mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# 山腰云雾带: 半透明扁云片横贯山腰(云海层次)
func cloud_band(pos: Vector3, r: float, alpha: float, rot_y := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2.0
	sm.radial_segments = 20; sm.rings = 8
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.97, 0.92, alpha)
	m.no_depth_test = false
	mi.material_override = m
	mi.position = pos; mi.rotation.y = rot_y
	mi.scale = Vector3(1.9, 0.14, 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# PBR材质升级: 按材质名挂法线/粗糙度贴图(房屋木瓦石墙茅草, 树干)
func apply_pbr(node: Node) -> void:
	var maps := {"Wood": "wood", "WoodDark": "wood", "WoodLight": "wood",
		"Tile": "tile", "TileDark": "tile", "Stone": "stone",
		"Plaster": "plaster", "PlasterWarm": "plaster",
		"Thatch": "thatch", "ThatchDark": "thatch", "Terracotta": "tile"}
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for i in range(mi.mesh.get_surface_count()):
				var mat := mi.get_surface_override_material(i)
				if mat == null: mat = mi.mesh.surface_get_material(i)
				if mat is StandardMaterial3D:
					var m := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					var key: String = maps.get(m.resource_name, "")
					if key != "" and m.albedo_texture:
						m.normal_enabled = true
						m.normal_texture = load("res://assets/textures/" + key + "_normal.png")
						m.normal_scale = 0.8
						m.roughness_texture = load("res://assets/textures/" + key + "_rough.png")
						m.roughness = 0.9; m.metallic = 0.0
					elif m.resource_name in ["Gold", "LanternRed"]:
						m.roughness = 0.45; m.metallic = 0.25
					mi.set_surface_override_material(i, m)
	for c in node.get_children(): apply_pbr(c)

func _ready() -> void:
	rng.seed = 20261222
	# 场景建完后统一PBR升级(下一帧执行)
	get_tree().process_frame.connect(func() -> void: apply_pbr(self), CONNECT_ONE_SHOT)
	load_settings()
	# 光照与天空: 设计稿阳光氛围(暖阳+蓝天白云+远山薄雾+ACES)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -42, 0)
	sun.light_color = Color(1.0, 0.83, 0.60); sun.light_energy = 1.08
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.shadow_opacity = 0.78
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	add_child(sun)
	# 冷色补光(天空反弹, 不投影)让暗部透气不死黑
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-35, 130, 0)
	fill.light_color = Color(0.62, 0.74, 0.92); fill.light_energy = 0.16
	fill.shadow_enabled = false
	add_child(fill)
	var env := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var sm := PanoramaSkyMaterial.new()
	sm.panorama = load("res://assets/textures/sky_hdri.png")
	sm.energy_multiplier = 1.15
	sky.sky_material = sm; sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	e.sky = sky; e.sky_rotation = Vector3(0, deg_to_rad(35), 0)
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.55
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# 深度雾: 镇内通透, 远山云雾层次
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color(0.74, 0.81, 0.88)
	e.fog_light_energy = 0.9
	e.fog_sun_scatter = 0.35
	e.fog_depth_begin = 75.0
	e.fog_depth_end = 230.0
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_strength = 0.85
	e.glow_bloom = 0.06
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.0
	e.adjustment_saturation = 1.12
	e.adjustment_contrast = 1.08
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.94
	e.tonemap_white = 1.05
	# AAA后处理: 接触阴影SSAO+间接光SSIL+体积雾+远景景深(Forward+)
	e.ssao_enabled = true; e.ssao_radius = 1.4; e.ssao_intensity = 1.6
	e.ssao_power = 1.35; e.ssao_detail = 0.6; e.ssao_horizon = 0.08
	e.ssao_sharpness = 0.9; e.ssao_light_affect = 0.35; e.ssao_ao_channel_affect = 0.6
	e.ssil_enabled = true; e.ssil_radius = 4.0; e.ssil_intensity = 0.85
	e.ssil_normal_rejection = 1.0
	e.volumetric_fog_enabled = true; e.volumetric_fog_density = 0.006
	e.volumetric_fog_albedo = Color(0.82, 0.87, 0.92)
	e.volumetric_fog_emission = Color(0.10, 0.11, 0.12)
	e.volumetric_fog_anisotropy = 0.55; e.volumetric_fog_length = 160.0
	e.volumetric_fog_sky_affect = 0.35
	# 远景景深在相机CameraAttributesPractical上设置(见相机创建处)
	e.set("glow_levels/1", 0.7); e.set("glow_levels/2", 0.5); e.set("glow_levels/3", 0.35)
	env.environment = e; add_child(env)
	# 环境反射探针: 镇中心捕获天空/建筑供水面与PBR反射
	var probe := ReflectionProbe.new()
	probe.size = Vector3(90, 30, 90); probe.position = Vector3(0, 8, 0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.intensity = 0.85; probe.max_distance = 160.0
	add_child(probe)

	# 地面: 草地底 + 色块草坪
	# 草地tint压暗降饱和(偏橄榄暖绿配暖阳), uv加密让贴图纹理变化更细
	textured_box(Vector3(0, -0.5, 0), Vector3(160, 1, 160), "res://assets/textures/grass.jpg", 0.34, Color(0.39, 0.45, 0.33))
	var ground := StaticBody3D.new(); var gcol := CollisionShape3D.new()
	var gshape := BoxShape3D.new(); gshape.size = Vector3(160, 1, 160)
	gcol.shape = gshape; gcol.position = Vector3(0, -0.5, 0); ground.add_child(gcol); add_child(ground)
	# 石板路贴图(主路+横路)
	var road := textured_box(Vector3(0, 0.035, -2), Vector3(6.6, 0.07, 88), "res://assets/textures/stone.jpg", 0.42, Color(0.78, 0.77, 0.74))
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var road2 := textured_box(Vector3(-6, 0.03, 0), Vector3(58, 0.06, 6.2), "res://assets/textures/stone.jpg", 0.42, Color(0.78, 0.77, 0.74))
	road2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 溪流 + 拱桥 + 岸石
	var water := box(self, Vector3(19, 0.04, 0), Vector3(5.6, 0.08, 110), Color(0.50, 0.72, 0.76))
	var wsh := Shader.new()
	wsh.code = "shader_type spatial; render_mode blend_mix, depth_prepass_alpha, specular_schlick_ggx; void fragment(){ float w1 = sin(UV.y * 220.0 - TIME * 1.6 + sin(UV.x * 40.0) * 2.0); float w2 = sin(UV.y * 90.0 + TIME * 0.9 + UV.x * 25.0); float foam = smoothstep(0.86, 0.99, w1 * 0.5 + w2 * 0.5); ALBEDO = mix(vec3(0.05, 0.22, 0.28), vec3(0.16, 0.42, 0.46), w2 * 0.5 + 0.5); ALBEDO = mix(ALBEDO, vec3(0.75), foam * 0.5); ALPHA = 0.92; ROUGHNESS = 0.06; SPECULAR = 0.85; METALLIC = 0.0; NORMAL = normalize(vec3(sin(UV.y*180.0-TIME*1.4)*0.14, 1.0, cos(UV.x*60.0+TIME)*0.14)); }"
	var wmat := ShaderMaterial.new(); wmat.shader = wsh; water.material_override = wmat
	for i in range(26):
		var sz := -48.0 + i * 3.8
		for sx in [15.9, 22.1]:
			ball(self, Vector3(sx + rng.randf_range(-0.3, 0.3), 0.22, sz + rng.randf_range(-0.6, 0.6)),
				rng.randf_range(0.35, 0.7), Color(0.58, 0.59, 0.58), Vector3(1, 0.65, 1))
	# 石拱桥(CC0导入模型) + 红栏杆点缀
	spawn_model("stone_arch_bridge", Vector3(19, 0.75, 0), 0.0, 0.85)
	for sz in [-1.45, 1.45]:
		box(self, Vector3(19, 3.35, sz), Vector3(9.5, 0.10, 0.12), RED)
		for i in range(6):
			cyl(self, Vector3(14.8 + i * 1.7, 2.95, sz), 0.055, 0.055, 0.85, RED)

	# 房屋沿街(门朝主路)
	enterable_house(-10.5, -11, PI / 2, "药 铺", "herb", 7.0, 5.6)
	enterable_house(10.5, -13, -PI / 2, "铁匠铺", "forge", 7.0, 5.6)
	enterable_house(-11, 7, PI / 2, "临渊客栈", "inn", 8.4, 6.0)
	enterable_house(10.5, 11, -PI / 2, "村长家", "home", 7.0, 5.6)
	enterable_house(-10.5, -27, PI / 2, "山门驿", "home", 7.0, 5.6)
	enterable_house(10.5, -29, -PI / 2, "杂货铺", "herb", 7.0, 5.6)
	enterable_house(-11, 24, PI / 2, "茶 馆", "inn", 7.0, 5.6)

	# 设计稿街道: 桃花/红枫/石墙庭院/灯笼串
	# 镇内行道树: 参数化生成完整树(桃/红枫/松/灵木)
	spawn_tree("peach", -6.8, -19, 1.15); spawn_tree("peach", 6.8, -4, 1.0)
	spawn_tree("peach", -6.8, 16, 1.05); spawn_tree("peach", 13.5, 20, 1.2)
	spawn_tree("maple", 6.8, -21, 1.05); spawn_tree("maple", -6.8, -34, 1.1)
	spawn_tree("maple", 13.8, -18, 1.15); spawn_tree("maple", -13.5, 32, 1.0)
	spawn_tree("pine", -13.8, -38, 1.1); spawn_tree("pine", 14.2, 30, 1.0)
	spawn_tree("ling", 15.0, 6, 0.95) # 溪边灵木
	for wz in [-16.5, -6.0, 12.5, 19.0]:
		stone_wall(-6.1, wz, 5.2, PI / 2); stone_wall(6.1, wz + 5.0, 5.2, PI / 2)
	for lz in [-24.0, -10.0, 4.0, 18.0]:
		lantern_string(-6.4, 6.4, lz)
	# 溪边石灯笼/酒旗
	for lz2 in [-14.0, 2.0, 16.0]:
		box(self, Vector3(15.2, 0.45, lz2), Vector3(0.42, 0.9, 0.42), Color(0.62, 0.62, 0.60))
		ball(self, Vector3(15.2, 1.08, lz2), 0.24, Color(1.0, 0.82, 0.52), Vector3(1, 0.9, 1), 0.8)
		cone(self, Vector3(15.2, 1.45, lz2), 0.48, 0.4, Color(0.29, 0.42, 0.49), 4)
	# 镇口牌坊(北端, 朝向玩家)
	var gate := Node3D.new(); gate.position = Vector3(0, 0, -38); add_child(gate)
	for sx in [-3.6, 3.6]:
		cyl(gate, Vector3(sx, 3.2, 0), 0.34, 0.40, 6.4, RED, Vector3.ZERO, 14)
		cyl(gate, Vector3(sx, 0.35, 0), 0.62, 0.72, 0.7, Color(0.60, 0.60, 0.58), Vector3.ZERO, 14)
	box(gate, Vector3(0, 5.6, 0), Vector3(10.6, 0.55, 0.7), WOOD_DARK)
	box(gate, Vector3(0, 6.55, 0), Vector3(8.6, 0.45, 0.6), WOOD_DARK)
	box(gate, Vector3(0, 7.25, 0), Vector3(11.4, 0.18, 1.7), TILE, Vector3(0.10, 0, 0))
	box(gate, Vector3(0, 6.08, 0.42), Vector3(4.6, 0.95, 0.12), Color(0.16, 0.24, 0.30))
	box(gate, Vector3(0, 7.85, 0), Vector3(8.2, 0.16, 1.5), TILE, Vector3(0.10, 0, 0))
	cyl(gate, Vector3(0, 8.05, 0), 0.16, 0.16, 8.4, TILE_DARK, Vector3(0, 0, PI / 2), 10)
	for sx2 in [-3.6, 3.6]:
		box(gate, Vector3(sx2, 0.55, 0.85), Vector3(0.85, 1.1, 0.85), Color(0.60, 0.60, 0.58))
		ball(gate, Vector3(sx2, 1.35, 0.85), 0.34, Color(0.55, 0.58, 0.56), Vector3(1, 1.1, 1))
	var gsign := Label3D.new(); gsign.text = "临 渊 镇"
	gsign.position = Vector3(0, 6.08, 0.52); gsign.font_size = 160
	gsign.modulate = Color(0.98, 0.88, 0.58); gsign.pixel_size = 0.0048
	gate.add_child(gsign)
	for sx in [-3.6, 3.6]:
		ball(gate, Vector3(sx, 4.75, 0.55), 0.34, Color(0.90, 0.28, 0.17), Vector3(1, 0.82, 1), 0.8)

	# 街道细节: 路缘石/排水沟/招牌旗/晾晒
	for i in range(30):
		var rz := -40.0 + i * 2.8
		for sx in [-3.55, 3.55]:
			box(self, Vector3(sx, 0.10, rz), Vector3(0.32, 0.2, 2.6), Color(0.58, 0.57, 0.54))
	for fz in [-16.0, -4.0, 10.0, 20.0]:
		for sx in [-4.6, 4.6]:
			cyl(self, Vector3(sx, 2.1, fz), 0.05, 0.06, 4.2, WOOD_DARK)
			box(self, Vector3(sx, 3.55, fz), Vector3(0.08, 1.5, 0.62), Color(0.78, 0.30, 0.24) if sx < 0 else Color(0.25, 0.45, 0.62), Vector3(0.08, 0, 0.05))
	# 路灯/古井/摊位/木桶货箱
	for z in [-32.0, -20.0, -6.0, 6.0, 18.0, 30.0]:
		lantern_pole(-4.3, z); lantern_pole(4.3, z + 3.0)
		var pl := OmniLight3D.new(); pl.position = Vector3(-4.3, 2.95, z)
		pl.light_color = Color(1.0, 0.62, 0.38); pl.light_energy = 0.55; pl.omni_range = 6.5; add_child(pl)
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

	# 镇外森林: 参数化树MultiMesh成片(西竹林/北松林/溪东枫桃)+远景billboard
	make_forest()
	# 灌木/岩石/芦苇/草丛模型散布
	for i in range(46):
		var bx2 := rng.randf_range(-40, 40); var bz2 := rng.randf_range(-42, 38)
		if abs(bx2) < 4.4 or abs(bz2) < 4.0: continue
		var veg: String = ["bush_green", "bush_dark", "grass_tuft_green", "rock"][i % 4]
		spawn_model(veg, Vector3(bx2, 0.05, bz2), rng.randf() * TAU, rng.randf_range(0.7, 1.4))
	for i in range(22):
		spawn_model("reeds", Vector3(16.1 + (i % 2) * 5.8 + rng.randf_range(-0.3, 0.3), 0, -42 + i * 3.9), rng.randf() * TAU, rng.randf_range(0.9, 1.5))
	spawn_model("rock_large", Vector3(-15, 0.4, -34), 0.7, 1.0)
	spawn_model("rock_large", Vector3(26, 0.4, 18), 2.1, 0.8)
	make_grass_field()
	for i in range(130):
		var fx := rng.randf_range(-30, 30); var fz := rng.randf_range(-42, 38)
		if abs(fx) < 3.6 or abs(fz) < 3.4: continue
		var cols := [Color(0.95, 0.55, 0.60), Color(0.98, 0.85, 0.45), Color(0.95, 0.95, 0.92), Color(0.75, 0.60, 0.92)]
		ball(self, Vector3(fx, 0.22, fz), 0.11, cols[i % 4])
		cyl(self, Vector3(fx, 0.10, fz), 0.02, 0.02, 0.22, Color(0.32, 0.58, 0.34), Vector3.ZERO, 6)

	# 远山: 三层噪声山脊(近深远淡)+东西南环山+山腰云海带+山顶塔
	spawn_ridge(Vector3(0, 0, -82), 0.0, 340, 48, 33, 101,
		Color(0.12, 0.30, 0.27), Color(0.17, 0.38, 0.39), Color(0.33, 0.51, 0.54), 0.0)
	spawn_ridge(Vector3(-14, 0, -108), 0.0, 420, 58, 49, 202,
		Color(0.23, 0.41, 0.45), Color(0.31, 0.51, 0.59), Color(0.49, 0.64, 0.73), 0.25)
	spawn_ridge(Vector3(10, 0, -138), 0.0, 500, 72, 66, 303,
		Color(0.35, 0.51, 0.61), Color(0.45, 0.61, 0.73), Color(0.65, 0.77, 0.87), 0.9)
	spawn_ridge(Vector3(-102, 0, -10), PI / 2, 340, 52, 30, 404,
		Color(0.17, 0.35, 0.32), Color(0.25, 0.44, 0.45), Color(0.42, 0.57, 0.60), 0.1)
	spawn_ridge(Vector3(104, 0, -6), -PI / 2, 340, 52, 28, 505,
		Color(0.17, 0.35, 0.32), Color(0.25, 0.44, 0.45), Color(0.42, 0.57, 0.60), 0.1)
	spawn_ridge(Vector3(0, 0, 112), PI, 380, 54, 24, 606,
		Color(0.18, 0.36, 0.31), Color(0.27, 0.45, 0.44), Color(0.44, 0.58, 0.59), 0.0)
	# 云海带: 横贯近/中山腰, 错落两层
	for i in range(9):
		cloud_band(Vector3(-120.0 + i * 30.0 + rng.randf_range(-6, 6), rng.randf_range(11.0, 15.5),
			-84.0 + rng.randf_range(-4, 4)), rng.randf_range(10, 16), rng.randf_range(0.45, 0.6))
	for i in range(7):
		cloud_band(Vector3(-110.0 + i * 36.0 + rng.randf_range(-8, 8), rng.randf_range(16, 21),
			-112.0 + rng.randf_range(-5, 5)), rng.randf_range(13, 19), rng.randf_range(0.4, 0.55))
	for i in range(4):
		cloud_band(Vector3(-96.0 + rng.randf_range(-4, 4), rng.randf_range(10, 15), -70.0 + i * 42.0),
			rng.randf_range(10, 14), 0.4, PI / 2)
		cloud_band(Vector3(98.0 + rng.randf_range(-4, 4), rng.randf_range(10, 15), -66.0 + i * 42.0),
			rng.randf_range(10, 14), 0.4, PI / 2)
	# 宝塔剪影: 塔基高度按近山山脊高度函数落在山坡上(不悬空不埋没)
	var pag_noise := FastNoiseLite.new()
	pag_noise.seed = 101; pag_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX; pag_noise.frequency = 1.0
	var pag_t := 0.5 - (-76.0 - (-82.0)) / 48.0 # 塔位z=-76在近山本地深度参数
	var pag_y := ridge_height(pag_noise, 34.0, pag_t, 33.0, 101) - 1.6
	var pag := Node3D.new(); pag.position = Vector3(34, pag_y, -76); add_child(pag)
	box(pag, Vector3(0, -0.8, 0), Vector3(8.5, 2.2, 8.5), Color(0.42, 0.44, 0.42)) # 石台基座
	for i in range(5):
		var pw := 5.2 - i * 0.8
		box(pag, Vector3(0, i * 2.6, 0), Vector3(pw, 2.2, pw), Color(0.55, 0.42, 0.36))
		box(pag, Vector3(0, i * 2.6 + 1.35, 0), Vector3(pw + 1.7, 0.35, pw + 1.7), TILE_DARK)
	cyl(pag, Vector3(0, 14.2, 0), 0.05, 0.3, 2.6, GOLD, Vector3.ZERO, 8)
	# 云
	for i in range(22):
		var ca := rng.randf() * TAU; var cr := rng.randf_range(70, 125)
		var cloud := Node3D.new()
		cloud.position = Vector3(cos(ca) * cr, rng.randf_range(30, 48), sin(ca) * cr - 18)
		cloud.rotation.y = rng.randf() * TAU; add_child(cloud)
		for j in range(6):
			var puff := ball(cloud, Vector3(j * 3.4 - 8.5 + rng.randf_range(-1, 1), rng.randf_range(-0.7, 1.1), rng.randf_range(-1.6, 1.6)),
				rng.randf_range(2.6, 4.6), Color(1.0, 0.98, 0.94), Vector3(1.6, 0.42, 1), 0.85)
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 玩家: 白衣背剑修士
	player = CharacterBody3D.new(); player.position = Vector3(0, 0.2, 15); add_child(player)
	var pcol := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.4; cap.height = 1.75; pcol.shape = cap; pcol.position.y = 0.9; player.add_child(pcol)
	var has_char := load_character()
	rebuild_player()
	make_huohuo()
	var cam_pivot := Node3D.new(); cam_pivot.name = "CamPivot"; cam_pivot.position.y = 1.65; player.add_child(cam_pivot)
	var cam := Camera3D.new(); cam.position = Vector3(0, 2.1, 7.4); cam.rotation_degrees.x = -14
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = true; ca.dof_blur_far_distance = 85.0
	ca.dof_blur_far_transition = 45.0; ca.dof_blur_amount = 0.04
	ca.auto_exposure_enabled = true; ca.auto_exposure_scale = 0.42
	cam.attributes = ca
	cam_pivot.add_child(cam)

	# NPC: 各有衣色与道具
	var npc_defs := [
		{"name": "村长", "model": "wizard", "tex": "npc_chief.jpg", "pos": Vector3(-3.2, 0, -4), "line": "少侠，青云门今春招外门弟子，山门驿有告示。", "hear": "青云门外门选拔就在下月，山门驿的告示写得清楚。", "quest": "镇口溪边最近有野猪拱田，你去赶走它，回来我给你谢礼。"},
		{"name": "药铺老板", "model": "ranger", "tex": "npc_herbshop.jpg", "pos": Vector3(-5.6, 0, -11), "line": "新到的凝血草，炼气期修士用得上。", "hear": "后山灵草今年长势好，采药姑娘常去溪边。", "quest": "帮我采三株凝血草来，我按市价收。"},
		{"name": "铁匠", "model": "monk", "tex": "npc_blacksmith.jpg", "pos": Vector3(5.6, 0, -13), "line": "剑钝了就来磨，镇上就我这一家。", "hear": "山里矿石品质不错，就是运下来费劲。", "quest": "我缺一块精铁，你若在山里见到，带回来我给你打把好剑。"},
		{"name": "剑修弟子", "model": "warrior", "tex": "npc_sword.jpg", "pos": Vector3(2.6, 0, -22), "line": "筑基之后便可御剑，山外还有坊市与秘境。", "hear": "筑基之后御剑而行，坊市秘境都去得。", "quest": "师兄让我巡镇，你陪我去镇口牌坊看看可好？"},
		{"name": "采药姑娘", "model": "guofeng_girl", "tex": "", "robe": 3, "pos": Vector3(-4.8, 0, 3), "line": "溪边灵草长得好，就是蚊子多。", "hear": "溪边灵草长得好，就是蚊子多。", "quest": "我的药篓落在竹林边了，你能帮我找回来吗？"},
		{"name": "客栈小二", "model": "rogue", "tex": "npc_waiter.jpg", "pos": Vector3(-5.4, 0, 8), "line": "客官住店吗？上房临溪，夜里能听见水声。", "hear": "最近住店的多是去青云门拜师的年轻人。", "quest": "厨房缺新鲜河鱼，你钓到的话送来，我出高价。"},
	]
	for i in range(npc_defs.size()):
		var def: Dictionary = npc_defs[i]
		var n := Node3D.new(); n.position = def.pos; add_child(n)
		var parts := make_character(n, def.model, def.tex, int(def.get("robe", 0)))
		var skel: Skeleton3D = parts.skel
		if def.name == "村长": # 拐杖(右手骨骼)+发髻
			add_hair(parts, 0)
			var hand := bone_attach(skel, "Fist.R")
			cyl(hand, Vector3(0, -0.35, 0.05), 0.028, 0.028, 1.25, WOOD_DARK, Vector3(0.1, 0, 0), 6)
			ball(hand, Vector3(0, 0.30, 0.0), 0.055, WOOD_DARK)
		elif def.name == "铁匠": # 铁锤(右手)
			var hand2 := bone_attach(skel, "Fist.R")
			cyl(hand2, Vector3(0, -0.10, 0.05), 0.035, 0.035, 0.55, WOOD, Vector3.ZERO, 6)
			box(hand2, Vector3(0, 0.22, 0.05), Vector3(0.34, 0.18, 0.18), Color(0.35, 0.37, 0.42))
		elif def.name == "采药姑娘": # 国风少女竹青裙+簪花+背篓
			add_girl_accessories(parts, 1)
			var torso := bone_attach(skel, "Spine2", 1.0)
			cyl(torso, Vector3(0, -0.05, -0.42), 0.30, 0.24, 0.55, Color(0.66, 0.52, 0.32), Vector3.ZERO, 10)
			ball(torso, Vector3(0, 0.28, -0.42), 0.24, Color(0.40, 0.68, 0.38), Vector3(1, 0.6, 1))
		elif def.name == "客栈小二": # 托盘(左手)
			var hand3 := bone_attach(skel, "Fist.L")
			cyl(hand3, Vector3(0, 0.10, 0.05), 0.30, 0.30, 0.05, WOOD, Vector3.ZERO, 14)
			cyl(hand3, Vector3(0, 0.24, 0.05), 0.09, 0.11, 0.22, Color(0.88, 0.90, 0.92), Vector3.ZERO, 10)
		elif def.name == "剑修弟子": # 背剑+马尾
			add_hair(parts, 2)
			add_sword(parts)
		elif def.name == "药铺老板":
			add_hair(parts, 0)
		var l := Label3D.new(); l.text = def.name; l.position.y = 2.42; l.font_size = 72
		l.modulate = Color(1, 0.98, 0.92); l.outline_size = 10; l.outline_modulate = Color(0.15, 0.18, 0.22, 0.85)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; n.add_child(l)
		npcs.append({"node": n, "parts": parts, "name": def.name, "line": def.line,
			"hear": def.hear, "quest": def.quest, "t": rng.randf() * 10.0, "home": def.pos, "prev": def.pos})

	# UI(设计稿第三张: 左上圆头像金框+玉条 / 右上圆小地图 / 右侧卷轴任务 / 乾坤袋 / 底部技能栏)
	var layer := CanvasLayer.new(); add_child(layer)
	# 左上: 头像+名牌+气血灵力玉条
	var portrait := TextureRect.new()
	portrait.texture = load("res://assets/ui/portrait.png")
	portrait.position = Vector2(14, 10); portrait.custom_minimum_size = Vector2(112, 112); portrait.size = Vector2(112, 112)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	layer.add_child(portrait)
	var nameplate := PanelContainer.new(); nameplate.position = Vector2(8, 122); nameplate.size = Vector2(150, 54)
	var np_style := StyleBoxFlat.new(); np_style.bg_color = Color(0.13, 0.11, 0.09, 0.88)
	np_style.corner_radius_top_left = 10; np_style.corner_radius_top_right = 10; np_style.corner_radius_bottom_left = 10; np_style.corner_radius_bottom_right = 10
	np_style.border_color = Color(0.85, 0.68, 0.38, 0.9); np_style.border_width_top = 2; np_style.border_width_bottom = 2; np_style.border_width_left = 2; np_style.border_width_right = 2
	nameplate.add_theme_stylebox_override("panel", np_style); layer.add_child(nameplate)
	var realm := Label.new(); realm.text = "少侠\n炼气三层"; realm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	calli(realm, 21, Color(0.96, 0.86, 0.58)); nameplate.add_child(realm)
	hp_bar = ProgressBar.new(); hp_bar.min_value = 0; hp_bar.max_value = hp_max; hp_bar.value = hp
	hp_bar.position = Vector2(138, 26); hp_bar.size = Vector2(330, 30); hp_bar.show_percentage = false
	hp_bar.add_theme_stylebox_override("background", bar_style(Color(0.20, 0.10, 0.10, 0.85)))
	hp_bar.add_theme_stylebox_override("fill", jade_style("res://assets/ui/jade_bar_red.png"))
	layer.add_child(hp_bar)
	hp_text = Label.new(); hp_text.position = Vector2(158, 29); hp_text.size = Vector2(300, 26)
	hp_text.add_theme_font_size_override("font_size", 17); hp_text.add_theme_color_override("font_color", Color(1, 0.96, 0.90))
	hp_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); hp_text.add_theme_constant_override("shadow_offset_x", 1); hp_text.add_theme_constant_override("shadow_offset_y", 1)
	layer.add_child(hp_text)
	mp_bar = ProgressBar.new(); mp_bar.min_value = 0; mp_bar.max_value = mp_max; mp_bar.value = mp
	mp_bar.position = Vector2(138, 64); mp_bar.size = Vector2(300, 26); mp_bar.show_percentage = false
	mp_bar.add_theme_stylebox_override("background", bar_style(Color(0.08, 0.13, 0.24, 0.85)))
	mp_bar.add_theme_stylebox_override("fill", jade_style("res://assets/ui/jade_bar_blue.png"))
	layer.add_child(mp_bar)
	mp_text = Label.new(); mp_text.position = Vector2(158, 66); mp_text.size = Vector2(270, 24)
	mp_text.add_theme_font_size_override("font_size", 16); mp_text.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	mp_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); mp_text.add_theme_constant_override("shadow_offset_x", 1); mp_text.add_theme_constant_override("shadow_offset_y", 1)
	layer.add_child(mp_text)
	refresh_hud()
	# 操作提示三行短句, 宽度收在技能栏(居中640宽)左侧之外, 不被压住
	label = Label.new(); label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	label.position = Vector2(14, -94); label.size = Vector2(300, 80)
	label.text = "青云山脚 临渊镇\nWASD移动 鼠标视角 Shift疾跑\nF对话 B背包 G逗火火 Esc设置"
	calli(label, 15, Color(0.98, 0.94, 0.84))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 2); label.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(label)
	# 右上圆形小地图(水墨金环)
	var mmap := PanelContainer.new(); mmap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mmap.position = Vector2(-196, 12); mmap.size = Vector2(184, 184); layer.add_child(mmap)
	var mstyle := StyleBoxFlat.new(); mstyle.bg_color = Color(0.85, 0.88, 0.78, 0.92)
	mstyle.corner_radius_top_left = 92; mstyle.corner_radius_top_right = 92; mstyle.corner_radius_bottom_left = 92; mstyle.corner_radius_bottom_right = 92
	mmap.add_theme_stylebox_override("panel", mstyle)
	var mroot := Control.new(); mroot.size = Vector2(184, 184); mmap.add_child(mroot)
	var mriver := ColorRect.new(); mriver.color = Color(0.42, 0.68, 0.78, 0.95)
	mriver.position = Vector2(128, 16); mriver.size = Vector2(10, 152); mroot.add_child(mriver)
	var mroad := ColorRect.new(); mroad.color = Color(0.80, 0.74, 0.62, 0.95)
	mroad.position = Vector2(86, 12); mroad.size = Vector2(13, 160); mroot.add_child(mroad)
	for hp2 in [Vector2(-10.5,-11),Vector2(10.5,-13),Vector2(-11,7),Vector2(10.5,11),Vector2(-10.5,-27),Vector2(10.5,-29),Vector2(-11,24)]:
		var dot := ColorRect.new(); dot.color = Color(0.55, 0.38, 0.24)
		dot.size = Vector2(11, 11); dot.position = Vector2(92 + hp2.x * 1.55 - 5, 92 + hp2.y * 1.55 - 5); mroot.add_child(dot)
	for n in npcs:
		var nd := ColorRect.new(); nd.color = Color(0.25, 0.62, 0.35); nd.size = Vector2(6, 6); mroot.add_child(nd)
		minimap_dots.append(nd)
	minimap_player = ColorRect.new(); minimap_player.color = Color(0.85, 0.25, 0.18)
	minimap_player.size = Vector2(9, 9); mroot.add_child(minimap_player)
	var ring := TextureRect.new(); ring.texture = load("res://assets/ui/minimap_ring.png")
	ring.position = Vector2(-8, -8); ring.custom_minimum_size = Vector2(200, 200); ring.size = Vector2(200, 200)
	ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ring.stretch_mode = TextureRect.STRETCH_SCALE
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; mroot.add_child(ring)
	var north := Label.new(); north.text = "北"; north.position = Vector2(84, 2)
	calli(north, 18, Color(0.45, 0.22, 0.14)); mroot.add_child(north)
	# 右侧卷轴任务
	var quest := PanelContainer.new(); quest.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quest.position = Vector2(-322, 208); quest.size = Vector2(310, 238); layer.add_child(quest)
	quest.add_theme_stylebox_override("panel", scroll_style(false, 56, 40, 52))
	var qv := VBoxContainer.new(); qv.add_theme_constant_override("separation", 4); quest.add_child(qv)
	var qtitle := Label.new(); qtitle.text = "任 务"; qtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	calli(qtitle, 27); qv.add_child(qtitle)
	var qlabel := Label.new()
	qlabel.text = "【主线】初入临渊\n去山门驿看青云门告示\n【支线】采三株凝血草给药铺"
	qlabel.add_theme_font_size_override("font_size", 17); qlabel.add_theme_color_override("font_color", Color(0.34, 0.24, 0.16))
	qv.add_child(qlabel)
	toast_label = Label.new(); toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.position = Vector2(-200, 90); toast_label.size = Vector2(400, 40)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	calli(toast_label, 26, Color(1, 0.92, 0.70))
	toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	toast_label.visible = false; layer.add_child(toast_label)
	# 底部技能栏(深底金边格子+中央道珠)
	var skillbar := HBoxContainer.new(); skillbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	skillbar.position = Vector2(-320, -86); skillbar.size = Vector2(640, 72)
	skillbar.add_theme_constant_override("separation", 8); layer.add_child(skillbar)
	var skill_defs := [["剑", Color(0.30, 0.45, 0.75)], ["雷", Color(0.45, 0.30, 0.70)], ["莲", Color(0.25, 0.55, 0.70)], ["扇", Color(0.75, 0.55, 0.30)], ["道", Color(0.20, 0.55, 0.62)], ["火", Color(0.80, 0.32, 0.20)], ["木", Color(0.30, 0.62, 0.35)], ["符", Color(0.65, 0.40, 0.55)], ["丹", Color(0.72, 0.45, 0.25)]]
	for i in range(skill_defs.size()):
		var sb := Button.new(); sb.text = str(skill_defs[i][0]) + "\n" + str(i + 1)
		sb.custom_minimum_size = Vector2(62, 68) if i != 4 else Vector2(74, 74)
		var ss := StyleBoxFlat.new(); ss.bg_color = skill_defs[i][1]
		ss.corner_radius_top_left = 12; ss.corner_radius_top_right = 12; ss.corner_radius_bottom_left = 12; ss.corner_radius_bottom_right = 12
		if i == 4:
			ss.corner_radius_top_left = 37; ss.corner_radius_top_right = 37; ss.corner_radius_bottom_left = 37; ss.corner_radius_bottom_right = 37
		ss.border_color = Color(0.85, 0.68, 0.38, 0.95)
		ss.border_width_top = 2; ss.border_width_bottom = 2; ss.border_width_left = 2; ss.border_width_right = 2
		sb.add_theme_stylebox_override("normal", ss); sb.add_theme_stylebox_override("hover", ss); sb.add_theme_stylebox_override("pressed", ss)
		calli(sb, 24, Color(1, 0.97, 0.90))
		skillbar.add_child(sb)
	# 乾坤袋(B键): 右侧卷轴面板+分类页签+格子
	bag_panel = PanelContainer.new(); bag_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	bag_panel.position = Vector2(-668, -310); bag_panel.size = Vector2(640, 620); bag_panel.visible = false
	bag_panel.add_theme_stylebox_override("panel", scroll_style(false, 60, 56, 54)); layer.add_child(bag_panel)
	var bv := VBoxContainer.new(); bv.add_theme_constant_override("separation", 10); bag_panel.add_child(bv)
	var btitle := Label.new(); btitle.text = "乾 坤 袋"
	btitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	calli(btitle, 34); bv.add_child(btitle)
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 6); bv.add_child(tabs)
	for tn in ["全部", "丹药", "材料", "法宝", "装备", "杂物"]:
		var tb := Button.new(); tb.text = tn; tb.custom_minimum_size = Vector2(80, 38)
		var ts := StyleBoxFlat.new(); ts.bg_color = Color(0.92, 0.86, 0.72, 0.95)
		ts.corner_radius_top_left = 8; ts.corner_radius_top_right = 8; ts.corner_radius_bottom_left = 8; ts.corner_radius_bottom_right = 8
		ts.border_color = Color(0.72, 0.58, 0.36, 0.8); ts.border_width_bottom = 2
		tb.add_theme_stylebox_override("normal", ts); tb.add_theme_stylebox_override("hover", ts); tb.add_theme_stylebox_override("pressed", ts)
		calli(tb, 19); tabs.add_child(tb)
	bag_grid = GridContainer.new(); bag_grid.columns = 5
	bag_grid.add_theme_constant_override("h_separation", 8); bag_grid.add_theme_constant_override("v_separation", 8)
	bv.add_child(bag_grid)
	bag_detail = Label.new(); bag_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bag_detail.add_theme_font_size_override("font_size", 18); bag_detail.add_theme_color_override("font_color", Color(0.34, 0.24, 0.16))
	bag_detail.custom_minimum_size = Vector2(520, 44); bv.add_child(bag_detail)
	bag_use_btn = Button.new(); bag_use_btn.text = "使 用"
	bag_use_btn.custom_minimum_size = Vector2(200, 46); calli(bag_use_btn, 22)
	bag_use_btn.pressed.connect(func() -> void: use_selected()); bv.add_child(bag_use_btn)

	# 设置页面(Esc打开): 鼠标灵敏度滑杆, 保存到user://settings.cfg
	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.position = Vector2(-210, -195); settings_panel.size = Vector2(420, 390)
	settings_panel.visible = false
	settings_panel.add_theme_stylebox_override("panel", scroll_style(false, 56, 64, 68))
	layer.add_child(settings_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	settings_panel.add_child(vbox)
	var title := Label.new(); title.text = "设 置"
	calli(title, 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var sens_row := HBoxContainer.new(); vbox.add_child(sens_row)
	var sens_name := Label.new(); sens_name.text = "鼠标灵敏度"
	sens_name.add_theme_font_size_override("font_size", 20)
	sens_name.add_theme_color_override("font_color", Color(0.34, 0.24, 0.16))
	sens_row.add_child(sens_name)
	sens_value_label = Label.new()
	sens_value_label.add_theme_font_size_override("font_size", 20)
	sens_value_label.add_theme_color_override("font_color", Color(0.85, 0.90, 0.70))
	sens_row.add_child(sens_value_label)
	sens_slider = HSlider.new()
	sens_slider.min_value = 0.0005; sens_slider.max_value = 0.006; sens_slider.step = 0.0001
	sens_slider.value = sensitivity
	sens_slider.custom_minimum_size = Vector2(360, 36)
	vbox.add_child(sens_slider)
	var hint := Label.new(); hint.text = "拖动滑杆即时生效并保存，下次打开游戏自动读取"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.50, 0.42, 0.34))
	vbox.add_child(hint)
	var close_btn := Button.new(); close_btn.text = "关闭设置 (Esc)"
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.custom_minimum_size = Vector2(360, 48)
	vbox.add_child(close_btn)
	var update_sens_label := func() -> void:
		sens_value_label.text = "  " + str(int(round((sensitivity - 0.0005) / 0.0055 * 100))) + "%"
	update_sens_label.call()
	sens_slider.value_changed.connect(func(v: float) -> void:
		sensitivity = v; save_settings(); update_sens_label.call())
	close_btn.pressed.connect(func() -> void: set_settings_open(false))
	var reset_btn := Button.new(); reset_btn.text = "重新捏人"
	reset_btn.add_theme_font_size_override("font_size", 20)
	reset_btn.custom_minimum_size = Vector2(360, 48)
	vbox.add_child(reset_btn)
	reset_btn.pressed.connect(func() -> void:
		DirAccess.remove_absolute("user://character.cfg")
		set_settings_open(false); set_create_open(true))
	# 右上角设置按钮
	var gear := Button.new(); gear.text = "⚙ 设置"
	gear.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gear.position = Vector2(-310, 16); gear.size = Vector2(98, 42)
	gear.add_theme_font_size_override("font_size", 18)
	layer.add_child(gear)
	gear.pressed.connect(func() -> void: set_settings_open(true))

	# 靠近NPC提示(底部居中)
	prompt_label = Label.new()
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.position = Vector2(-140, -120); prompt_label.size = Vector2(280, 44)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 22)
	prompt_label.add_theme_color_override("font_color", Color(1, 0.96, 0.85))
	prompt_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	prompt_label.add_theme_constant_override("shadow_offset_x", 2)
	prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	prompt_label.visible = false
	layer.add_child(prompt_label)
	# 对话面板: 底部居中半透明
	dialogue_panel = PanelContainer.new()
	dialogue_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue_panel.position = Vector2(-430, -210); dialogue_panel.size = Vector2(860, 180)
	dialogue_panel.visible = false
	dialogue_panel.add_theme_stylebox_override("panel", scroll_style(true, 52, 64, 52))
	layer.add_child(dialogue_panel)
	var dvbox := VBoxContainer.new()
	dvbox.add_theme_constant_override("separation", 10)
	dialogue_panel.add_child(dvbox)
	dialogue_name = Label.new()
	calli(dialogue_name, 30, Color(0.96, 0.82, 0.50))
	dialogue_name.add_theme_color_override("font_color", Color(0.96, 0.80, 0.45))
	dialogue_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dvbox.add_child(dialogue_name)
	dialogue_text = Label.new()
	dialogue_text.add_theme_font_size_override("font_size", 23)
	dialogue_text.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	dialogue_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dvbox.add_child(dialogue_text)
	# 右侧选项按钮(圆角半透明, 点击或按1/2/3)
	dialogue_options = VBoxContainer.new()
	dialogue_options.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	dialogue_options.position = Vector2(-360, -40); dialogue_options.size = Vector2(320, 190)
	dialogue_options.add_theme_constant_override("separation", 12)
	dialogue_options.visible = false
	layer.add_child(dialogue_options)
	var opt_texts := ["◆ 打听消息", "◆ 接任务", "◆ 再见"]
	for i in range(3):
		var btn := Button.new(); btn.text = opt_texts[i]
		btn.custom_minimum_size = Vector2(320, 54)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 21)
		btn.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.88, 0.55))
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.10, 0.12, 0.16, 0.72)
		bs.corner_radius_top_left = 27; bs.corner_radius_top_right = 27
		bs.corner_radius_bottom_left = 27; bs.corner_radius_bottom_right = 27
		bs.border_color = Color(0.90, 0.78, 0.50, 0.45)
		bs.border_width_top = 1; bs.border_width_bottom = 1
		bs.border_width_left = 1; bs.border_width_right = 1
		bs.content_margin_left = 26
		btn.add_theme_stylebox_override("normal", bs)
		var bh := bs.duplicate() as StyleBoxFlat
		bh.bg_color = Color(0.35, 0.30, 0.18, 0.88)
		btn.add_theme_stylebox_override("hover", bh)
		btn.add_theme_stylebox_override("pressed", bh)
		btn.add_theme_stylebox_override("focus", bh)
		var idx := i
		btn.pressed.connect(func() -> void: choose_option(idx))
		dialogue_options.add_child(btn)

	# 捏人界面(开局, 无存档或SHOT_CREATE时打开)
	create_panel = PanelContainer.new()
	create_panel.position = Vector2(36, 110); create_panel.size = Vector2(340, 500)
	create_panel.visible = false
	create_panel.add_theme_stylebox_override("panel", scroll_style(false, 52, 52, 60))
	layer.add_child(create_panel)
	var cvbox := VBoxContainer.new()
	cvbox.add_theme_constant_override("separation", 14)
	create_panel.add_child(cvbox)
	var ctitle := Label.new(); ctitle.text = "捏 人 初入江湖"
	calli(ctitle, 30)
	ctitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cvbox.add_child(ctitle)
	var mk_label := func(t: String) -> Label:
		var l := Label.new(); l.text = t
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", Color(0.34, 0.24, 0.16))
		return l
	var mk_btn := func(t: String) -> Button:
		var b := Button.new(); b.text = t
		b.custom_minimum_size = Vector2(86, 44)
		b.add_theme_font_size_override("font_size", 19)
		return b
	cvbox.add_child(mk_label.call("性别"))
	var gender_row := HBoxContainer.new(); gender_row.add_theme_constant_override("separation", 10)
	cvbox.add_child(gender_row)
	for i in range(2):
		var gb: Button = mk_btn.call("男" if i == 0 else "女")
		var gi := i
		gb.pressed.connect(func() -> void: char_gender = gi; rebuild_player())
		gender_row.add_child(gb)
	cvbox.add_child(mk_label.call("发型"))
	var hair_row := HBoxContainer.new(); hair_row.add_theme_constant_override("separation", 10)
	cvbox.add_child(hair_row)
	var hair_names := ["发髻", "披肩", "马尾"]
	for i in range(3):
		var hb: Button = mk_btn.call(hair_names[i])
		var hi := i
		hb.pressed.connect(func() -> void: char_hair = hi; rebuild_player())
		hair_row.add_child(hb)
	cvbox.add_child(mk_label.call("衣色"))
	var robe_row := HBoxContainer.new(); robe_row.add_theme_constant_override("separation", 8)
	cvbox.add_child(robe_row)
	for i in range(ROBE_COLORS.size()):
		var rb := Button.new(); rb.text = ROBE_NAMES[i]
		rb.custom_minimum_size = Vector2(52, 52)
		rb.add_theme_font_size_override("font_size", 14)
		var rs := StyleBoxFlat.new()
		rs.bg_color = ROBE_COLORS[i]
		rs.corner_radius_top_left = 26; rs.corner_radius_top_right = 26
		rs.corner_radius_bottom_left = 26; rs.corner_radius_bottom_right = 26
		rs.border_color = Color(0.85, 0.72, 0.45, 0.8)
		rs.border_width_top = 2; rs.border_width_bottom = 2
		rs.border_width_left = 2; rs.border_width_right = 2
		rb.add_theme_stylebox_override("normal", rs)
		rb.add_theme_stylebox_override("hover", rs)
		rb.add_theme_stylebox_override("pressed", rs)
		rb.add_theme_color_override("font_color", Color(0.15, 0.15, 0.18))
		var ri := i
		rb.pressed.connect(func() -> void: char_robe_idx = ri; rebuild_player())
		robe_row.add_child(rb)
	var confirm_btn := Button.new(); confirm_btn.text = "确认进入临渊镇"
	confirm_btn.custom_minimum_size = Vector2(292, 54)
	confirm_btn.add_theme_font_size_override("font_size", 21)
	cvbox.add_child(confirm_btn)
	confirm_btn.pressed.connect(func() -> void: save_character(); set_create_open(false))
	if not has_char or OS.has_environment("SHOT_CREATE"):
		if OS.has_environment("SHOT_CREATE"):
			char_gender = 1; char_hair = 1; char_robe_idx = 2; rebuild_player()
		set_create_open(true)
	if OS.has_environment("SHOT_DIALOGUE") and npcs.size() > 0:
		# 截图演示: 传送到村长面前打开对话
		player.position = Vector3(-1.2, 0.2, -1.5)
		cam_yaw = 0.7
		open_dialogue(npcs[0])
	if OS.has_environment("SHOT_SETTINGS"):
		set_settings_open(true)
	if OS.has_environment("SHOT_TOWN"):
		set_create_open(false)
		player.position = Vector3(0, 0.2, 11)
		cam_yaw = 0.12
		play_anim(player_parts, "Walk")
	if OS.has_environment("SHOT_GIRL"):
		char_gender = 1; char_hair = 0; char_robe_idx = 0; rebuild_player()
		set_create_open(false)
		player.position = Vector3(0, 0.2, 14)
		player.rotation.y = PI
		cam_yaw = 0.0
		play_anim(player_parts, "Idle")
		var cam_g: Camera3D = player.get_node("CamPivot").get_child(0)
		cam_g.position = Vector3(0, 0.7, 3.4)
		if huohuo:
			huohuo.global_position = Vector3(1.5, 1.9, 14.6)
		huohuo_talk()
	if OS.has_environment("SHOT_HUOHUO"):
		char_gender = 1; char_hair = 0; char_robe_idx = 0; rebuild_player()
		set_create_open(false)
		player.position = Vector3(-0.6, 0.2, 14)
		player.rotation.y = PI
		cam_yaw = 0.0
		play_anim(player_parts, "Idle")
		cam_dist = 3.2; cam_pitch = -0.08
		huohuo_shot = true
		if huohuo:
			huohuo.global_position = Vector3(1.05, 1.55, 14.6)
			huohuo.rotation.y = PI - 0.55 # 面向镜头展示(侧一点露出挥手臂)
		huohuo_talk()
		if huohuo_anim:
			if OS.has_environment("SHOT_HUOHUO_FLY"):
				huohuo_state = "Fly"; huohuo_anim.play("Fly"); huohuo_anim.seek(0.3, true)
			else:
				huohuo_anim.play("Wave"); huohuo_anim.seek(0.7, true)
			huohuo_anim.speed_scale = 0.0
	if OS.has_environment("SHOT_CLOSEUP"):
		set_create_open(false)
		player.position = Vector3(0, 0.2, 17)
		player.rotation.y = 0.0
		cam_yaw = 0.0
		play_anim(player_parts, "Walk")
		var cam_node: Camera3D = player.get_node("CamPivot").get_child(0)
		cam_node.position = Vector3(0, 1.5, 4.6)
		for i in range(npcs.size()):
			npcs[i].home = Vector3(-6.25 + i * 2.5, 0, 11.5)
			npcs[i].node.position = npcs[i].home
			npcs[i].node.rotation.y = PI
	if OS.has_environment("SHOT_INN"):
		set_create_open(false)
		player.position = Vector3(-10.2, 0.7, 7)
		player.rotation.y = PI / 2
		cam_yaw = PI / 2; cam_pitch = -0.38; cam_dist = 5.2
	if OS.has_environment("SHOT_HERB"):
		set_create_open(false)
		player.position = Vector3(-10.6, 0.7, -11)
		player.rotation.y = PI / 2
		cam_yaw = PI / 2; cam_pitch = -0.42; cam_dist = 4.6
	if OS.has_environment("SHOT_STREET"):
		set_create_open(false)
		player.position = Vector3(0, 0.2, 20); cam_yaw = 0.06; cam_pitch = -0.05; cam_dist = 9.5
		play_anim(player_parts, "Walk")
	if OS.has_environment("SHOT_PANO"):
		set_create_open(false)
		player.position = Vector3(2, 0.2, 33); cam_yaw = 0.18; cam_pitch = -0.52; cam_dist = 14.0
	if OS.has_environment("SHOT_FOREST"):
		set_create_open(false)
		player.position = Vector3(-9, 0.2, 38); cam_yaw = -0.38; cam_pitch = -0.36; cam_dist = 14.0
		play_anim(player_parts, "Walk")
	if OS.has_environment("SHOT_BAG"):
		set_create_open(false)
		player.position = Vector3(0, 0.2, 11); cam_yaw = 0.12
		bag_sel = 1; set_bag_open(true)
	print("3D临渊镇(导入模型+贴图草地)加载完成, 灵敏度=", sensitivity)
	if not OS.has_environment("SHOT"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if OS.has_environment("SHOT"):
		await get_tree().create_timer(1.6).timeout
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT"))
		get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = clamp(cam_dist - 0.8, 2.5, 14.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = clamp(cam_dist + 0.8, 2.5, 14.0)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not settings_open and not dialogue_open and not create_open and not bag_open:
		cam_yaw -= event.relative.x * sensitivity
		cam_pitch = clamp(cam_pitch - event.relative.y * sensitivity * 0.7, -1.0, 0.5)
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not settings_open and not dialogue_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if dialogue_open: close_dialogue()
		else: set_settings_open(not settings_open)
	if event is InputEventKey and event.pressed and event.keycode == KEY_B:
		set_bag_open(not bag_open)
	if event is InputEventKey and event.pressed and event.keycode == KEY_G:
		huohuo_talk()
	if event is InputEventKey and event.pressed and (event.keycode == KEY_F or event.keycode == KEY_E):
		if not dialogue_open and not near_npc.is_empty():
			open_dialogue(near_npc)
	if dialogue_open and event is InputEventKey and event.pressed:
		if event.keycode == KEY_1: choose_option(0)
		elif event.keycode == KEY_2: choose_option(1)
		elif event.keycode == KEY_3: choose_option(2)

func _physics_process(delta: float) -> void:
	var input_dir := Vector2.ZERO
	var running := false
	if settings_open or dialogue_open or create_open or bag_open: input_dir = Vector2.ZERO
	else:
		if Input.is_key_pressed(KEY_W): input_dir.y -= 1
		if Input.is_key_pressed(KEY_S): input_dir.y += 1
		if Input.is_key_pressed(KEY_A): input_dir.x -= 1
		if Input.is_key_pressed(KEY_D): input_dir.x += 1
		running = Input.is_key_pressed(KEY_SHIFT)
	var speed := 9.0 if running else 5.0
	var dir := Basis(Vector3.UP, cam_yaw) * Vector3(input_dir.x, 0, input_dir.y)
	if dir.length() > 0:
		dir = dir.normalized()
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-dir.x, -dir.z), 0.18)
		play_anim(player_parts, "Run" if running else "Walk", 1.15 if running else 1.0)
	else:
		play_anim(player_parts, "Idle")
	if create_open:
		player.rotation.y += delta * 0.35 # 捏人预览缓转
	player.velocity = Vector3(dir.x * speed, -9.8, dir.z * speed)
	player.move_and_slide()
	var pivot: Node3D = player.get_node("CamPivot")
	pivot.rotation.y = cam_yaw - player.rotation.y
	pivot.rotation.x = cam_pitch
	var cam_node: Camera3D = pivot.get_child(0)
	cam_node.position = Vector3(0, 2.1 * cam_dist / 7.4, cam_dist)
	# 进屋隐藏屋顶
	for rh in roof_houses:
		var local: Vector3 = Basis(Vector3.UP, -rh.rot) * (player.global_position - rh.pos)
		rh.roof.visible = not (abs(local.x) < rh.w / 2 + 0.4 and abs(local.z) < rh.d / 2 + 0.4)
	if minimap_player:
		minimap_player.position = Vector2(92 + clamp(player.global_position.x, -52, 52) * 1.55 - 4, 92 + clamp(player.global_position.z, -52, 52) * 1.55 - 4)
		for i in range(minimap_dots.size()):
			var np: Vector3 = npcs[i].node.global_position
			minimap_dots[i].position = Vector2(92 + clamp(np.x, -52, 52) * 1.55 - 3, 92 + clamp(np.z, -52, 52) * 1.55 - 3)
	near_npc = {}
	for n in npcs:
		if player.global_position.distance_to(n.node.global_position) < 3.4:
			near_npc = n; break
	if prompt_label:
		prompt_label.visible = not near_npc.is_empty() and not dialogue_open and not settings_open
		if prompt_label.visible:
			prompt_label.text = "[ F ] 与" + near_npc.name + "对话"
	for n in npcs:
		n.t += delta
		if OS.has_environment("SHOT_CLOSEUP"):
			play_anim(n.parts, "Walk", 0.55)
			continue
		var target: Vector3 = n.home + Vector3(sin(n.t * 0.35) * 2.4, 0, cos(n.t * 0.27) * 1.7)
		var vel: Vector3 = target - n.node.position
		n.node.position = target
		if vel.length() > 0.001:
			n.node.rotation.y = lerp_angle(n.node.rotation.y, atan2(-vel.x, -vel.z), 0.08)
		play_anim(n.parts, "Walk", 0.55)

	# 火火漂浮跟随: 玩家右后侧, 上下浮动, 移动时追赶, 停下待机
	if huohuo and player and not huohuo_shot:
		huohuo_t += delta
		var side := Basis(Vector3.UP, cam_yaw) * Vector3(1.45, 0, 0.9)
		var target: Vector3 = player.global_position + side + Vector3(0, 1.70 + sin(huohuo_t * 2.2) * 0.14, 0)
		var dist := huohuo.global_position.distance_to(target)
		var lerp_w := clampf(delta * (6.0 if dist > 3.0 else 2.6), 0.0, 1.0)
		var prev_pos := huohuo.global_position
		huohuo.global_position = huohuo.global_position.lerp(target, lerp_w)
		var fly_speed := prev_pos.distance_to(huohuo.global_position) / maxf(delta, 0.001)
		if huohuo_wave_timer > 0.0:
			huohuo_wave_timer -= delta
		else:
			huohuo_play("Fly" if fly_speed > 1.4 or dist > 2.4 else "FloatIdle")
		huohuo.rotation.y = lerp_angle(huohuo.rotation.y, cam_yaw, clampf(delta * 3.0, 0.0, 1.0))
		if huohuo_model:
			huohuo_model.rotation.z = sin(huohuo_t * 1.8) * 0.03
			huohuo_model.rotation.x = sin(huohuo_t * 1.3) * 0.02
		if huohuo_bubble_timer > 0.0:
			huohuo_bubble_timer -= delta
			if huohuo_bubble_timer <= 0.0 and huohuo_bubble:
				huohuo_bubble.visible = false
