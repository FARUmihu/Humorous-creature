extends CharacterBody3D

# 60 Hz: startup, active, recovery, occupied parts, SP, input buffer.
const PAW = 1
const MOUTH = 2
const LEGS = 4
const POSTURE = 8
const TAIL = 16
const MOVES = {
	'爪击':[5,5,12,PAW,4,7], '撕咬':[8,5,17,MOUTH,6,9],
	'冲撞':[2,27,12,PAW|MOUTH|POSTURE,0,4], '甩尾':[2,35,5,TAIL,0,0],
	'起跳':[4,2,11,LEGS|POSTURE,0,6], '整姿':[4,13,4,POSTURE,2,0],
	'落地':[0,1,5,LEGS,0,0]}
var rig := preload('res://training/rig.gd').new()
var tag: Label3D
var player := false
var enabled := false
var life := 120.0
var energy := 100.0
var regen := 0.0
var yaw := 0.0
var pitch := -.21
var gear := 4
var power := 2
var charging := false
var running := false
var run_jump := false
var jump_strength := 0.0
var actions := {}
var pending := {}
var stun := 0
var timer := 0.0
var feedback := ''
var impact_lock := 0.0
var contacts := {}

func setup(active: bool, spot: Vector3):
	position = spot
	player = active
	collision_layer = 2
	collision_mask = 3
	var c := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .416
	capsule.height = .89
	c.shape = capsule
	c.position.y = .445
	add_child(c)
	add_child(rig)
	rig.build(active)
	if not active:
		rotation.y = PI

func cap() -> float:
	return 40.0 + life*.5

func speed() -> float:
	return Vector2(velocity.x,velocity.z).length()

func say(text: String):
	feedback = text
	timer = 1.1

func control(e):
	if life <= 0: return
	if e is InputEventMouseMotion:
		yaw -= e.relative.x*.003
		pitch = clampf(pitch-e.relative.y*.003,-1.1,.7)
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: request('爪击')
			MOUSE_BUTTON_RIGHT: request('冲撞' if running else '撕咬')
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				var step := 1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1
				if charging: power = clampi(power+step,1,5)
				else: gear = clampi(gear+step,1,5)
	if e is InputEventKey and not e.echo:
		if e.keycode == KEY_SPACE:
			if e.pressed:
				charging = true
			elif charging:
				charging = false
				request('起跳')
		elif e.pressed:
			if e.keycode == KEY_Q: request('整姿')
			if e.keycode == KEY_T: request('甩尾')

func phase(id: String) -> int:
	var m: Array = MOVES[id]
	if actions[id]<m[0]: return 0
	return 1 if actions[id]<m[0]+m[1] else 2

func parts() -> String:
	var bits := 0
	for id in actions: bits |= int(MOVES[id][3])
	var names := ''
	for i in 5:
		if bits & (1<<i): names += ['前爪 ','嘴部 ','后肢 ','姿态 ','尾部 '][i]
	return '占用  '+(names if bits else '无')+('  ·  预输入' if pending.size() else '')

func status() -> String:
	if stun>0: return '受击硬直  %d F'%stun
	var line := ''
	for id in actions:
		line += '%s·%s %dF  '%[id,['发生','持续','硬直'][phase(id)],actions[id]]
	if line != '': return line
	if charging: return '准备跳跃  ·  滚轮调节'
	if not is_on_floor(): return '腾空'
	if running: return '奔跑'
	return '行走' if speed()>.1 else '待机'

func spend(amount: float):
	if amount>0:
		energy = maxf(20,energy-amount)
		regen = .75

func request(id: String, buffer := true) -> bool:
	if life<=0 or stun>0: return false
	var m: Array = MOVES[id]
	if id=='起跳' and not is_on_floor():
		say('没有着地，不能再次起跳')
		return false
	if id=='整姿' and is_on_floor():
		say('整姿需要在空中执行')
		return false
	if id=='冲撞' and not running: return false
	var cost: float = (9 if running else 4+power*2) if id=='起跳' else m[4]
	if energy-cost<20 and cost>0:
		say('体力不足，动作未执行')
		return false
	var cancel := id=='整姿' and actions.has('起跳') and phase('起跳')==2
	for other in actions:
		if cancel and other=='起跳': continue
		if int(MOVES[other][3]) & int(m[3]):
			if buffer and m[5]>0:
				pending[id] = m[5]
			return false
	if cancel:
		actions.erase('起跳')
		say('衔接成功：取消起跳硬直')
	if id=='起跳':
		run_jump = running
		jump_strength = 6.1 if running else 4.3+.98*power
	spend(cost)
	actions[id] = m[0] if cancel else 0
	contacts.erase(id)
	pending.erase(id)
	return true

func damage(amount: float, heavy := false):
	life = maxf(0,life-amount)
	if heavy: energy -= maxf(0,energy-20)*.6
	energy = minf(energy,cap())
	stun = 15
	regen = 1.0
	actions.clear()
	pending.clear()
	charging = false
	if life<=0:
		collision_layer = 0
		rig.rotation.z = PI*.5
		rig.position.y = .31

func melee(id: String):
	if contacts.has(id): return
	var claw := id=='爪击'
	var reach := 1.48 if claw else 1.22
	var chosen = null
	for d in get_parent().targets:
		var delta: Vector3 = d.position-position
		if d.life<=0 or delta.length()>reach or absf(delta.y)>.64: continue
		if delta.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP,yaw))<(.33 if claw else .57): continue
		var query := PhysicsRayQueryParameters3D.create(position+Vector3.UP*.5,d.position+Vector3.UP*.5,1)
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty(): continue
		chosen = d
		reach = delta.length()
	if chosen:
		contacts[id] = true
		var amount := 30 if claw else 40
		chosen.damage(amount)
		say('%s命中   −%d HP'%[id,amount])

func tick_actions():
	for id in pending.keys():
		pending[id] -= 1
		if not request(id,false) and pending[id]<=0: pending.erase(id)
	for id in actions.keys():
		var m: Array = MOVES[id]
		if actions[id] == m[0] and id=='起跳': velocity.y = jump_strength
		if phase(id)==1 and id in ['爪击','撕咬']: melee(id)
		actions[id] += 1
		if actions[id]>=m[0]+m[1]+m[2]: actions.erase(id)

func impact(d, force: float):
	if force<4.5 or impact_lock>0 or d.life<=0: return
	var safe := actions.has('冲撞') and phase('冲撞')==1
	var amount := roundf(force*5)
	var heavy := force >= 9.95
	d.damage(amount,heavy)
	if not safe: damage(amount*.5)
	impact_lock = .55
	say(('%s冲撞  −%d'%['无责' if safe else '有责',amount])+('  重创' if heavy else '')+('' if safe else '  反伤 %.1f'%(amount*.5)))

func motion(dt: float, axis: Vector3, sprint: bool):
	var grounded := is_on_floor()
	if stun>0:
		axis = Vector3.ZERO
		sprint = false
	var planar := Vector3(velocity.x,0,velocity.z)
	running = grounded and sprint and axis.length_squared()>0 and energy>20
	var rate := 5.0+gear if running else 1.4+.37*gear
	if running: spend((6+gear*2)*dt)
	if grounded or not run_jump:
		planar = planar.move_toward(axis*rate,(24 if grounded else 12)*dt)
	velocity.x = planar.x
	velocity.z = planar.z
	velocity.y -= 18*dt
	var incoming := velocity
	move_and_slide()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var d = c.get_collider()
		if d in get_parent().targets:
			impact(d,-incoming.dot(c.get_normal()))
	if not grounded and is_on_floor():
		run_jump = false
		actions.erase('整姿')
		request('落地')

func _physics_process(dt):
	if tag:
		tag.text = 'HP %d   SP %d'%[life,energy] if life>0 else '昏迷'
		tag.modulate = Color('ff9872') if stun else Color.WHITE
	if life<=0: return
	timer -= dt
	regen -= dt
	impact_lock -= dt
	stun = maxi(0,stun-1)
	if regen<=0: energy = minf(cap(),energy+dt*18)
	var neck := 0.0
	if player:
		var axis := Vector3.ZERO
		if enabled:
			axis.x = int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A))
			axis.z = int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))
		axis = axis.normalized().rotated(Vector3.UP,yaw)
		if axis!=Vector3.ZERO or not is_on_floor(): rotation.y = lerp_angle(rotation.y,yaw,dt*13)
		neck = clampf(angle_difference(rotation.y,yaw),-1.15,1.15)
		rotation.y = yaw-neck
		tick_actions()
		motion(dt,axis,enabled and Input.is_key_pressed(KEY_SHIFT))
	var swing := 0.0
	if actions.has('整姿'): swing = sin(actions['整姿']*PI/21.0)*.65
	var claw := sin(actions.get('爪击',0)*PI/22.0)
	var bite := sin(actions.get('撕咬',0)*PI/30.0)
	var crouch := 1.0 if charging or actions.has('冲撞') else 0.0
	rig.animate(dt,speed(),neck,pitch if player else 0.0,player and not is_on_floor(),claw,bite,swing,crouch,stun/15.0,actions.has('甩尾'))
