extends Skeleton3D

var coat: Color
var stripe: Color
var cream := Color('fff1d5')
var ink := Color('292132')
var joints := {}
var stride := 0.0

func joint(id: String, parent: String, offset: Vector3) -> BoneAttachment3D:
	var index := add_bone(id)
	if parent != '':
		set_bone_parent(index, find_bone(parent))
	set_bone_rest(index, Transform3D(Basis.IDENTITY, offset))
	set_bone_pose_position(index, offset)
	var socket := BoneAttachment3D.new()
	add_child(socket)
	socket.bone_idx = index
	joints[id] = socket
	return socket

func piece(socket: Node3D, pos: Vector3, size: Vector3, color: Color, shape := 0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	if shape == 1:
		var ball := SphereMesh.new()
		ball.radial_segments = 12
		ball.rings = 6
		m.mesh = ball
	elif shape == 2:
		var ear := CylinderMesh.new()
		ear.height = 1
		ear.radial_segments = 4
		ear.top_radius = 0.025
		m.mesh = ear
	else:
		m.mesh = BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.92
	m.material_override = mat
	m.position = pos
	m.scale = size
	socket.add_child(m)
	return m

func build(player: bool):
	coat = Color('ff9c43') if player else Color('8494ae')
	stripe = Color('bb5024') if player else Color('404d68')
	var body := joint('Spine','',Vector3(0,.46,0))
	piece(body,Vector3.ZERO,Vector3(.64,.59,1.06),coat,1)
	piece(body,Vector3(0,-.09,-.15),Vector3(.55,.46,.8),cream,1)
	for z in [-.12,.06,.24]:
		piece(body,Vector3(0,.233,z),Vector3(.37,.125,.105),stripe,1)
	var head := joint('Head','Spine',Vector3(0,.22,-.435))
	piece(head,Vector3.ZERO,Vector3(.78,.65,.63),coat,1)
	piece(head,Vector3(0,-.101,-.238),Vector3(.46,.27,.185),cream,1)
	piece(head,Vector3(0,-.045,-.339),Vector3(.087,.052,.047),Color('a64d54'),1)
	piece(head,Vector3(0,-.248,0),Vector3(.53,.10,.49),Color('098984') if player else Color('eb5d53'),1)
	var jaw := joint('Jaw','Head',Vector3(0,-.16,-.12))
	piece(jaw,Vector3(0,-.03,-.085),Vector3(.24,.11,.205),cream,1)
	for i in [-1,1]:
		piece(head,Vector3(.237*i,.273,0),Vector3(.34,.405,.27),coat,2).rotation.z = -.24*i
		piece(head,Vector3(.24*i,.291,-.048),Vector3(.204,.26,.235),Color('ed8380'),2).rotation.z = -.24*i
		piece(head,Vector3(.163*i,.03,-.282),Vector3(.104,.139,.065),ink,1)
		piece(head,Vector3(.167*i,.059,-.31),Vector3.ONE*.037,Color.WHITE,1)
		for k in [-1,1]:
			piece(head,Vector3(.296*i,-.103+.038*k,-.26),Vector3(.31,.009,.012),cream).rotation.z = .15*i*k
		var leg := joint('Front'+str(i),'Spine',Vector3(.182*i,-.03,-.294))
		var rear := joint('Rear'+str(i),'Spine',Vector3(.182*i,-.03,.29))
		for l in [leg,rear]:
			piece(l,Vector3(0,-.16,0),Vector3(.202,.45,.225),coat,1)
			piece(l,Vector3(0,-.347,-.025),Vector3(.204,.166,.259),cream,1)
	for i in 5:
		var tail := joint('Tail'+str(i),'Spine' if i == 0 else 'Tail'+str(i-1),Vector3(0,.08,.408) if i == 0 else Vector3(0,0,.172))
		piece(tail,Vector3(0,0,.084),Vector3(.135,.135,.258),cream if i == 4 else (stripe if i%2 else coat),1)

func turn(id: String, angles: Vector3):
	set_bone_pose_rotation(find_bone(id),Quaternion.from_euler(angles))

func animate(dt: float, speed: float, yaw: float, pitch: float, air: bool, claw: float, bite: float, roll: float, crouch: float, hurt: float, wag: bool):
	var t := Time.get_ticks_msec()*.001
	stride += dt*speed*3.4
	var gait := sin(stride)*minf(speed*.27,.78)
	set_bone_pose_position(0,Vector3(0,.46+absf(gait)*.065-crouch*.105+sin(t*3)*.009,0))
	turn('Spine',Vector3(-hurt*.4,0,roll))
	turn('Head',Vector3(pitch-.46*bite,yaw,0))
	turn('Jaw',Vector3(-bite*.95,0,0))
	for i in [-1,1]:
		turn('Front'+str(i),Vector3((1.0 if air else gait*i)+(claw*1.65 if i==1 else 0.0),0,0))
		turn('Rear'+str(i),Vector3(-.92 if air else -gait*i,0,0))
	for i in 5:
		turn('Tail'+str(i),Vector3(-.43 if i<3 else .24,sin(t*(12 if wag else 2.5)+i*.42)*(.55 if wag else .17),0))
