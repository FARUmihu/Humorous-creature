extends Node3D

const Cat = preload('res://training/body.gd')
var hero
var camera := Camera3D.new()
var hud := CanvasLayer.new()
var info := Label.new()
var hint := Label.new()
var notice := Label.new()
var hp := ProgressBar.new()
var sp := ProgressBar.new()
var targets := []
var first := false
var captured := false

func block(p: Vector3, size: Vector3, color: String, solid := true):
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mesh.material_override = mat
	mesh.position = p
	add_child(mesh)
	if solid:
		var wall := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		wall.position = p
		wall.add_child(collider)
		add_child(wall)

func sign3(text: String, p: Vector3, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = p
	l.font_size = size
	l.pixel_size = .009
	l.outline_size = 6
	l.outline_modulate = Color('1e3947')
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(l)
	return l

func arena():
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color('c7e5ef')
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color('fff4ec')
	env.ambient_light_energy = .65
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,-32,0)
	sun.shadow_enabled = true
	sun.light_energy = 1.05
	add_child(sun)
	block(Vector3(0,-.2,0),Vector3(24,.4,30),'efcf9f')
	for i in range(-14,15):
		block(Vector3(0,.002,i),Vector3(24,.002,.015),'ceaa81',false)
	for i in [-1,1]:
		block(Vector3(12*i,1.6,0),Vector3(.3,3.2,30),'91c5bd')
		block(Vector3(0,1.6,15*i),Vector3(24,3.2,.3),'4b898b')
		for z in range(-12,14,4):
			block(Vector3(11.78*i,2.05,z),Vector3(.15,2.1,3.5),'fff3d0',false)
			block(Vector3(11.66*i,2.05,z),Vector3(.12,1.82,3.2),'b6dfec',false)
		block(Vector3(1.68*i,.012,0),Vector3(.06,.005,25),'fff9da',false)
		for z in range(-12,13,2):
			block(Vector3(1.44*i,.014,z),Vector3(.42,.005,.07),'fff9da',false)
	block(Vector3(0,.006,0),Vector3(3.65,.006,25),'469b96',false)
	for i in 4:
		var h := .45+i*.55
		block(Vector3(-5.8,h*.5,5-i*3),Vector3(3.8,h,2.8),'db805a' if i%2 else 'eda756')
		block(Vector3(-5.8,h,5-i*3),Vector3(3.85,.055,2.85),'fff0cd')
		sign3('%.2f m'%h,Vector3(-5.8,h+.34,5.85-i*3),29)
	for z in [-6,0,6]:
		block(Vector3(6,.01,z),Vector3(4,.02,4),'dc856d',false)
	for x in range(-10,11,2):
		block(Vector3(x,3,-14.7),Vector3(1.96,.42,.5),'fff1ce' if x%4 else 'ee9265',false)
	sign3('01   /   BODY LAB     •     冲撞跑道',Vector3(0,2.05,-14.6),78)
	sign3('跳跃练习',Vector3(-5.8,3,-5),48)
	sign3('近战练习',Vector3(6,2.7,-6),48)

func panel(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(7)
	s.set_content_margin_all(9)
	return s

func caption(l: Label, offset: Vector2, anchor: Vector2, font: int):
	hud.add_child(l)
	l.anchor_left = anchor.x
	l.anchor_top = anchor.y
	l.position = offset
	l.add_theme_font_size_override('font_size',font)
	l.add_theme_stylebox_override('normal',panel(Color('142f3fe0')))

func setup_hud():
	add_child(hud)
	caption(info,Vector2(22,20),Vector2.ZERO,17)
	caption(hint,Vector2(22,-99),Vector2(0,1),17)
	caption(notice,Vector2(-150,25),Vector2(.5,0),19)
	notice.custom_minimum_size.x = 300
	hint.text = 'WASD 移动   Shift 奔跑   滚轮调速   按住空格滚轮调高度，松开空格起跳   Q 空中整姿   T 甩尾\n左键 爪击   右键 咬 / 奔跑冲撞   V 视角   R 重置   H 隐藏提示   Esc 释放鼠标'
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for bar in [hp,sp]:
		hud.add_child(bar)
		bar.position = Vector2(23,151 if bar == hp else 168)
		bar.size = Vector2(260,12)
		bar.show_percentage = false
		bar.max_value = 120 if bar == hp else 100
		bar.add_theme_stylebox_override('background',panel(Color('1d3747')))
		bar.add_theme_stylebox_override('fill',panel(Color('ff795c') if bar == hp else Color('45e6bd')))
	var cross := Label.new()
	hud.add_child(cross)
	cross.text = '+'
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.add_theme_constant_override('outline_size',4)
	for widget in hud.get_children():
		widget.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready():
	add_child(camera)
	camera.near = .035
	camera.fov = 67
	arena()
	hero = Cat.new()
	add_child(hero)
	hero.setup(true,Vector3(0,.03,8))
	for spot in [Vector3(0,0,-6),Vector3(6,0,6),Vector3(6,0,0),Vector3(6,0,-6),Vector3(2.7,0,6)]:
		var dummy := Cat.new()
		add_child(dummy)
		dummy.setup(false,spot)
		dummy.tag = sign3('',spot+Vector3.UP*1.42,24)
		targets.append(dummy)
	setup_hud()
	capture(true)
	update_camera()

func capture(on: bool):
	captured = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
	hero.enabled = on
	if not on:
		hero.charging = false

func _notification(what):
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and hero:
		capture(false)

func _unhandled_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE: capture(false)
			KEY_R: get_tree().reload_current_scene(); return
			KEY_H: hint.visible = not hint.visible
			KEY_V: first = not first
	if not captured:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			capture(true)
		return
	hero.control(e)

func update_camera():
	var origin: Vector3 = hero.position+Vector3.UP*.78
	camera.rotation = Vector3(hero.pitch,hero.yaw,0)
	var dest: Vector3 = origin + (hero.basis.z*(-.36) if first else camera.basis.z*4.35+Vector3.UP*.43)
	var ray := PhysicsRayQueryParameters3D.create(origin,dest,1,[hero.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		dest = hit.position + hit.normal*.12
	camera.position = dest
	hero.rig.visible = not first and origin.distance_to(dest)>.83

func _physics_process(_dt):
	update_camera()
	hp.value = hero.life
	sp.value = hero.energy
	info.text = 'CAT   /   01     身体训练   ·   %s人称\n生命 %d / 120      体力 %d / %d\n速度 %.1f m/s    档位 %d/5    跳力 %d/5\n%s\n%s' % ['第一' if first else '第三',hero.life,hero.energy,hero.cap(),hero.speed(),hero.gear,hero.power,hero.status(),hero.parts()]
	notice.text = hero.feedback if captured else '点击窗口继续控制'
	notice.visible = not captured or hero.timer>0
	if hero.life<=0:
		notice.visible = true
		notice.text = '已昏迷   /   R 重新开始'
