extends SceneTree
# godot --headless --fixed-fps 60 --script res://training/check.gd
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		push_error(label)
	else: print('OK ',label)

func frames(n: int):
	for i in n: await physics_frame

func _initialize():
	run.call_deferred()

func run():
	var lab = load('res://training/lab.tscn').instantiate()
	root.add_child(lab)
	current_scene = lab
	await frames(15)
	var h = lab.hero
	check(h.is_on_floor() and h.rig.get_bone_count()==12 and h.rig.joints.Head.position.y>.5,'ground / skeleton')
	lab.first = true
	await frames(2)
	check(not h.rig.visible and lab.camera.position.distance_to(h.position)<1,'first person')
	lab.first = false
	check(h.request('起跳') and h.request('甩尾'),'jump + tail')
	await frames(8)
	check(not h.is_on_floor() and not h.request('起跳'),'no second jump')
	check(h.request('整姿') and not h.actions.has('起跳') and h.phase('整姿')==1,'recovery cancel')
	await frames(60)
	check(h.is_on_floor() and not h.request('整姿') and h.rig.visible,'landing + third person')
	h.energy = 20
	check(not h.request('爪击') and not h.request('起跳'),'stamina floor')
	h.energy = 100
	var d = lab.targets[1]
	h.position = d.position+Vector3.BACK
	for i in 4:
		if i!=1: h.request('爪击')
		await frames(19)
		if i==0: check(not h.request('爪击') and h.pending.has('爪击'),'buffer')
		await frames(4)
		check(d.life==120-30*(i+1),'claw '+str(i))
	d = lab.targets[2]
	h.position = d.position+Vector3.BACK
	for i in 3:
		h.request('撕咬')
		await frames(32)
		check(d.life==120-40*(i+1),'bite '+str(i))
	h.set_physics_process(false)
	h.gear = 5
	for i in 2:
		d = lab.targets[i*3]
		h.position = d.position+Vector3.BACK*5
		h.velocity = Vector3.ZERO
		h.impact_lock = 0
		h.stun = 0
		for f in 55:
			if f==24 and i==1: h.request('冲撞')
			h.tick_actions()
			h.motion(1.0/60,Vector3.FORWARD,true)
			await physics_frame
			if d.life<120: break
		check(d.life==70 and is_equal_approx(d.energy,52.0) and h.life==95,'impact '+str(i)+' '+str([d.life,d.energy,h.life]))
	reload_current_scene()
	await frames(15)
	check(current_scene.hero.life==120 and current_scene.targets.size()==5,'reset')
	print('FAILURES ',failures)
	quit(failures)
