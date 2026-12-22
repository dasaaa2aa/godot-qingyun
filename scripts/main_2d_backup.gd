extends Node2D
# 青云山脚·临渊镇 — Godot 版第一块可玩切片
# 大世界不局限于青云山：临渊镇只是出发地，后续区域按境界逐步开放。
# 操作：WASD/方向键移动，Shift 疾跑，靠近 NPC 按 E 对话。

const WORLD := Rect2(0, 0, 1920, 1080)
const VIEW := Vector2(1280, 720)

var player_pos := Vector2(960, 620)
var facing := 1
var walk_time := 0.0
var moving := false
var dialogue := ""
var dialogue_name := ""
var font: Font

# 房屋：位置/尺寸/招牌/屋顶色（碰撞用 rect）
var houses := [
	{"rect": Rect2(240, 300, 300, 190), "name": "药铺", "roof": Color(0.35, 0.45, 0.42)},
	{"rect": Rect2(1380, 300, 300, 190), "name": "铁匠铺", "roof": Color(0.45, 0.32, 0.28)},
	{"rect": Rect2(240, 640, 300, 190), "name": "客栈", "roof": Color(0.42, 0.36, 0.50)},
	{"rect": Rect2(1380, 640, 300, 190), "name": "村长家", "roof": Color(0.38, 0.42, 0.35)},
	{"rect": Rect2(810, 240, 300, 180), "name": "青云门山门驿", "roof": Color(0.30, 0.40, 0.52)},
]

# NPC：拟仙式日常——各自在固定活动点之间巡走，可对话
var npcs := [
	{"name": "村长", "pos": Vector2(1200, 760), "a": Vector2(1200, 760), "b": Vector2(960, 760), "t": 0.0, "speed": 0.05, "color": Color(0.55, 0.48, 0.38), "line": "临渊镇只是山脚一站。等你筑基御剑，这天下大得很。"},
	{"name": "药铺老板娘", "pos": Vector2(640, 520), "a": Vector2(640, 520), "b": Vector2(760, 560), "t": 0.3, "speed": 0.07, "color": Color(0.62, 0.42, 0.48), "line": "山里灵草今年收成差，收购价又涨了，你进山小心些。"},
	{"name": "铁匠", "pos": Vector2(1280, 520), "a": Vector2(1280, 520), "b": Vector2(1400, 540), "t": 0.6, "speed": 0.04, "color": Color(0.48, 0.36, 0.30), "line": "剑要趁手，先看人。你这把，还能再淬一次火。"},
	{"name": "剑修弟子", "pos": Vector2(960, 480), "a": Vector2(960, 480), "b": Vector2(960, 600), "t": 0.1, "speed": 0.09, "color": Color(0.85, 0.87, 0.90), "line": "我在镇口练剑等师门传讯。你也要上山？先过我这关。"},
	{"name": "采药姑娘", "pos": Vector2(700, 860), "a": Vector2(700, 860), "b": Vector2(880, 900), "t": 0.5, "speed": 0.08, "color": Color(0.70, 0.38, 0.36), "line": "溪边这片是镇上人种的药田，别踩坏了。野生的在竹林深处。"},
	{"name": "客栈小二", "pos": Vector2(640, 760), "a": Vector2(640, 760), "b": Vector2(800, 720), "t": 0.8, "speed": 0.10, "color": Color(0.36, 0.46, 0.62), "line": "客官里面请！最近镇上来了不少想拜入青云门的年轻人。"},
]

func _ready() -> void:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Noto Sans CJK SC", "Microsoft YaHei", "PingFang SC", "sans-serif"])
	font = sf
	print("临渊镇加载完成（Godot 切片：村庄+移动+NPC）")

var _shot_frames := 0
func _process(delta: float) -> void:
	# 开发验证：--screenshot=/path.png 时渲染几帧后存图退出
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			_shot_frames += 1
			if _shot_frames == 30:
				get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--screenshot="))
				print("screenshot saved")
				get_tree().quit()
			break
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	moving = dir != Vector2.ZERO
	if moving:
		dir = dir.normalized()
		if dir.x != 0: facing = int(sign(dir.x))
		var speed := 340.0 if Input.is_key_pressed(KEY_SHIFT) else 210.0
		var next := player_pos + dir * speed * delta
		next.x = clamp(next.x, 60, WORLD.size.x - 60)
		next.y = clamp(next.y, 200, WORLD.size.y - 50)
		if not _blocked(next):
			player_pos = next
		elif not _blocked(Vector2(next.x, player_pos.y)):
			player_pos.x = next.x
		elif not _blocked(Vector2(player_pos.x, next.y)):
			player_pos.y = next.y
		walk_time += delta * (11.0 if speed > 300.0 else 8.0)
		dialogue = ""
	# NPC 巡走
	for n in npcs:
		n.t += delta * n.speed
		var k: float = 0.5 - 0.5 * cos(n.t * TAU)
		n.pos = n.a.lerp(n.b, k)
	if Input.is_key_pressed(KEY_E):
		var near = _nearest_npc()
		if near != null:
			dialogue_name = near.name
			dialogue = near.line
	queue_redraw()

func _blocked(p: Vector2) -> bool:
	for h in houses:
		if h.rect.grow(-6).has_point(p + Vector2(0, 6)):
			return true
	if p.distance_to(Vector2(960, 700)) < 46: # 古井
		return true
	return false

func _nearest_npc():
	var best = null
	var best_d := 90.0
	for n in npcs:
		var d: float = player_pos.distance_to(n.pos)
		if d < best_d:
			best_d = d
			best = n
	return best

func _cam() -> Vector2:
	return Vector2(
		clamp(player_pos.x - VIEW.x / 2, 0, WORLD.size.x - VIEW.x),
		clamp(player_pos.y - VIEW.y / 2, 0, WORLD.size.y - VIEW.y))

func _draw() -> void:
	var cam := _cam()
	# 地面：草地棋盘微差
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.42, 0.58, 0.38))
	for gx in range(int(cam.x / 64), int((cam.x + VIEW.x) / 64) + 1):
		for gy in range(int(cam.y / 64), int((cam.y + VIEW.y) / 64) + 1):
			if (gx + gy) % 2 == 0:
				draw_rect(Rect2(gx * 64 - cam.x, gy * 64 - cam.y, 64, 64), Color(0.45, 0.61, 0.40))
	for i in range(260):
		var px := (i * 389) % 1920 - cam.x
		var py := 200 + (i * 271) % 840 - cam.y
		if px < -20 or px > VIEW.x + 20 or py < -20 or py > VIEW.y + 20: continue
		if i % 7 == 0:
			draw_circle(Vector2(px, py), 3, Color(0.96, 0.80, 0.55))
			draw_circle(Vector2(px + 7, py + 4), 2.5, Color(0.94, 0.62, 0.66))
		elif i % 3 == 0:
			draw_line(Vector2(px, py), Vector2(px - 3, py - 9), Color(0.30, 0.52, 0.30), 2)
			draw_line(Vector2(px + 4, py), Vector2(px + 6, py - 10), Color(0.34, 0.56, 0.32), 2)
		else:
			draw_circle(Vector2(px, py), 2, Color(0.38, 0.54, 0.35))
	# 远山（顶部）
	for i in range(6):
		var mx := i * 360 - int(cam.x * 0.3) % 360 - 120
		draw_colored_polygon(PackedVector2Array([
			Vector2(mx, 210 - cam.y * 0.2), Vector2(mx + 180, 40 - cam.y * 0.2), Vector2(mx + 360, 210 - cam.y * 0.2)]),
			Color(0.36, 0.48, 0.46, 0.85))
	# 石板路：十字主街
	draw_rect(Rect2(880 - cam.x, 180 - cam.y, 160, 900), Color(0.72, 0.68, 0.60))
	draw_rect(Rect2(120 - cam.x, 540 - cam.y, 1680, 110), Color(0.72, 0.68, 0.60))
	for i in range(24):
		draw_line(Vector2(880 - cam.x, 180 + i * 38 - cam.y), Vector2(1040 - cam.x, 180 + i * 38 - cam.y), Color(0.62, 0.58, 0.50), 2)
	# 溪流 + 木桥（底部）
	draw_rect(Rect2(0 - cam.x, 960 - cam.y, 1920, 90), Color(0.35, 0.58, 0.66))
	for i in range(30):
		var sx := (i * 137 + int(Time.get_ticks_msec() / 30) % 60) % 1920
		draw_line(Vector2(sx - cam.x, 985 + (i % 3) * 22 - cam.y), Vector2(sx + 34 - cam.x, 985 + (i % 3) * 22 - cam.y), Color(0.75, 0.88, 0.90, 0.7), 3)
	draw_rect(Rect2(900 - cam.x, 945 - cam.y, 120, 130), Color(0.55, 0.42, 0.30))
	for i in range(6):
		draw_line(Vector2(900 - cam.x, 960 + i * 20 - cam.y), Vector2(1020 - cam.x, 960 + i * 20 - cam.y), Color(0.42, 0.31, 0.21), 3)
	# 竹林点缀
	for i in range(40):
		var bx := 90 + (i * 173) % 1740
		var by := 230 + (i * 211) % 700
		if abs(bx - 960) < 150 or abs(by - 595) < 90: continue
		var p := Vector2(bx, by) - cam
		draw_line(p, p + Vector2(0, -56), Color(0.25, 0.48, 0.30), 5)
		draw_circle(p + Vector2(-10, -58), 13, Color(0.32, 0.58, 0.34, 0.9))
		draw_circle(p + Vector2(10, -70), 11, Color(0.38, 0.64, 0.36, 0.9))
	# 房屋
	for h in houses:
		_draw_house(h.rect.position - cam, h.rect.size, h.name, h.roof)
	# 古井
	var well := Vector2(960, 700) - cam
	draw_circle(well, 40, Color(0.58, 0.56, 0.52))
	draw_circle(well, 28, Color(0.20, 0.30, 0.36))
	draw_line(well + Vector2(-38, -6), well + Vector2(-38, -62), Color(0.45, 0.34, 0.24), 6)
	draw_line(well + Vector2(38, -6), well + Vector2(38, -62), Color(0.45, 0.34, 0.24), 6)
	draw_colored_polygon(PackedVector2Array([well + Vector2(-52, -60), well + Vector2(0, -88), well + Vector2(52, -60)]), Color(0.36, 0.42, 0.40))
	# 镇口牌坊
	var gate := Vector2(960, 210) - cam
	draw_rect(Rect2(gate + Vector2(-110, -70), Vector2(14, 110)), Color(0.50, 0.36, 0.26))
	draw_rect(Rect2(gate + Vector2(96, -70), Vector2(14, 110)), Color(0.50, 0.36, 0.26))
	draw_rect(Rect2(gate + Vector2(-140, -92), Vector2(280, 16)), Color(0.42, 0.32, 0.24))
	_text("临 渊 镇", gate + Vector2(0, -100), 30, Color(0.98, 0.94, 0.82), true)
	# NPC 与玩家（按 y 排序的简单遮挡：先画 y 小的）
	var actors: Array = []
	for n in npcs:
		actors.append({"pos": n.pos, "npc": n})
	actors.append({"pos": player_pos, "npc": null})
	actors.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for a in actors:
		if a.npc == null:
			_draw_person(player_pos - cam, Color(0.92, 0.93, 0.95), true)
			_text("你 · 炼气一层", player_pos - cam + Vector2(0, -72), 16, Color.WHITE, true)
		else:
			_draw_person(a.npc.pos - cam, a.npc.color, false)
			_text(a.npc.name, a.npc.pos - cam + Vector2(0, -72), 16, Color(1, 1, 1, 0.92), true)
	# HUD
	draw_rect(Rect2(16, 14, 430, 64), Color(0.08, 0.10, 0.12, 0.62))
	_text("青云山脚 · 临渊镇（出发地）", Vector2(32, 42), 22, Color(0.98, 0.94, 0.82), false)
	_text("WASD/方向键移动 · Shift疾跑 · 靠近NPC按E对话", Vector2(32, 68), 15, Color(0.88, 0.90, 0.92), false)
	var near = _nearest_npc()
	if near != null and dialogue == "":
		_text("按 E 与" + near.name + "交谈", Vector2(VIEW.x / 2, VIEW.y - 36), 18, Color.WHITE, true)
	if dialogue != "":
		draw_rect(Rect2(140, VIEW.y - 128, VIEW.x - 280, 96), Color(0.07, 0.09, 0.11, 0.85))
		draw_rect(Rect2(140, VIEW.y - 128, VIEW.x - 280, 96), Color(0.85, 0.72, 0.42), false, 2)
		_text(dialogue_name, Vector2(168, VIEW.y - 96), 19, Color(0.96, 0.85, 0.55), false)
		_text(dialogue, Vector2(168, VIEW.y - 62), 18, Color(0.96, 0.96, 0.94), false)

func _draw_house(p: Vector2, s: Vector2, title: String, roof: Color) -> void:
	draw_rect(Rect2(p + Vector2(6, s.y - 8), Vector2(s.x - 12, 14)), Color(0, 0, 0, 0.18)) # 影
	draw_rect(Rect2(p + Vector2(18, 58), Vector2(s.x - 36, s.y - 58)), Color(0.88, 0.82, 0.70)) # 墙
	draw_rect(Rect2(p + Vector2(18, 58), Vector2(s.x - 36, s.y - 58)), Color(0.55, 0.46, 0.36), false, 3)
	# 屋顶（歇山式简化）
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-8, 66), p + Vector2(46, 8), p + Vector2(s.x - 46, 8), p + Vector2(s.x + 8, 66)]), roof)
	draw_line(p + Vector2(46, 8), p + Vector2(s.x - 46, 8), roof.darkened(0.25), 7)
	for i in range(7):
		var x := 30 + i * (s.x - 60) / 6
		draw_line(p + Vector2(x, 18), p + Vector2(x - 14, 62), roof.darkened(0.15), 2)
	# 门窗
	draw_rect(Rect2(p + Vector2(s.x / 2 - 26, s.y - 92), Vector2(52, 92)), Color(0.42, 0.30, 0.21))
	draw_rect(Rect2(p + Vector2(44, 96), Vector2(56, 52)), Color(0.98, 0.86, 0.58))
	draw_rect(Rect2(p + Vector2(s.x - 100, 96), Vector2(56, 52)), Color(0.98, 0.86, 0.58))
	draw_rect(Rect2(p + Vector2(44, 96), Vector2(56, 52)), Color(0.55, 0.42, 0.30), false, 3)
	draw_rect(Rect2(p + Vector2(s.x - 100, 96), Vector2(56, 52)), Color(0.55, 0.42, 0.30), false, 3)
	for wx in [44.0, s.x - 100.0]:
		draw_line(p + Vector2(wx + 28, 96), p + Vector2(wx + 28, 148), Color(0.55, 0.42, 0.30), 2)
		draw_line(p + Vector2(wx, 122), p + Vector2(wx + 56, 122), Color(0.55, 0.42, 0.30), 2)
	# 门前对联与石阶
	draw_rect(Rect2(p + Vector2(s.x / 2 - 44, s.y - 92), Vector2(13, 84)), Color(0.72, 0.24, 0.20))
	draw_rect(Rect2(p + Vector2(s.x / 2 + 31, s.y - 92), Vector2(13, 84)), Color(0.72, 0.24, 0.20))
	draw_rect(Rect2(p + Vector2(s.x / 2 - 40, s.y - 4), Vector2(80, 10)), Color(0.62, 0.60, 0.55))
	draw_rect(Rect2(p + Vector2(18, s.y - 14), Vector2(s.x - 36, 14)), Color(0.60, 0.57, 0.50))
	# 招牌 + 灯笼
	draw_rect(Rect2(p + Vector2(s.x / 2 - 62, 66), Vector2(124, 34)), Color(0.30, 0.22, 0.16))
	_text(title, p + Vector2(s.x / 2, 90), 20, Color(0.98, 0.90, 0.68), true)
	for sx in [-1, 1]:
		var lp := p + Vector2(s.x / 2 + sx * 62, 122)
		draw_line(lp + Vector2(0, -22), lp + Vector2(0, -10), Color(0.36, 0.28, 0.20), 2)
		draw_circle(lp, 16, Color(0.95, 0.55, 0.30, 0.22))
		draw_circle(lp, 11, Color(0.86, 0.30, 0.24))
		draw_line(lp + Vector2(0, 11), lp + Vector2(0, 20), Color(0.92, 0.74, 0.36), 3)

func _draw_person(p: Vector2, robe: Color, is_player: bool) -> void:
	var bob := sin(walk_time) * 3.0 if (is_player and moving) else sin(Time.get_ticks_msec() / 480.0 + p.x) * 1.2
	var base := p + Vector2(0, bob)
	draw_ellipse_shadow(p)
	# 长袍（下摆）
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(-17, 0), base + Vector2(-11, -44), base + Vector2(11, -44), base + Vector2(17, 0)]), robe)
	draw_line(base + Vector2(-11, -44), base + Vector2(4, -22), robe.darkened(0.3), 3) # 交领
	draw_rect(Rect2(base + Vector2(-12, -26), Vector2(24, 6)), Color(0.36, 0.30, 0.24)) # 腰封
	# 袖与手
	var swing := sin(walk_time) * 6.0 if (is_player and moving) else 0.0
	draw_line(base + Vector2(-11, -42), base + Vector2(-19, -18 + swing), robe.darkened(0.08), 9)
	draw_line(base + Vector2(11, -42), base + Vector2(19, -18 - swing), robe.darkened(0.08), 9)
	# 头与发
	draw_circle(base + Vector2(0, -56), 13, Color(0.96, 0.82, 0.68))
	draw_arc(base + Vector2(0, -58), 13.5, PI, TAU, 16, Color(0.16, 0.13, 0.11), 8)
	draw_circle(base + Vector2(0, -72), 6, Color(0.16, 0.13, 0.11)) # 发髻
	draw_circle(base + Vector2(-4.5, -55), 1.6, Color(0.15, 0.12, 0.10))
	draw_circle(base + Vector2(4.5, -55), 1.6, Color(0.15, 0.12, 0.10))
	if is_player:
		# 背剑
		draw_line(base + Vector2(-facing * 8, -62), base + Vector2(-facing * 24, -16), Color(0.75, 0.80, 0.86), 4)
		draw_line(base + Vector2(-facing * 8, -62), base + Vector2(-facing * 3, -70), Color(0.36, 0.28, 0.20), 4)

func draw_ellipse_shadow(p: Vector2) -> void:
	draw_set_transform(p + Vector2(0, 4), 0, Vector2(1, 0.32))
	draw_circle(Vector2.ZERO, 20, Color(0, 0, 0, 0.22))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _text(s: String, p: Vector2, size: int, color: Color, centered: bool) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := p - Vector2(w / 2, 0) if centered else p
	draw_string(font, pos + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.55))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
