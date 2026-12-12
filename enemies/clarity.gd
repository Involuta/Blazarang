extends CharacterBody3D

@export var entity_name := "Clarity" # Used by globals to assign hit score, kill score, etc. (Health is determined by hurtbox. entity_name doesn't affect health so that hurtboxes have more control over health)

# Behav state is controlled within code bc multiple attacks can occur w/o a change in behav state (e.g. a series of blade attacks in circling state)
enum {
	STRAIGHT,
	CIRCLE_ICON,
	CIRCLE_SPAWNER,
	SPECIAL,
	STOP,
}
var behav_state := CIRCLE_ICON
var arm_attacking := false # Set to true when arm is attacking to prevent another attack from being queued

# Look state is controlled within anim keyframes bc one anim can have multiple look states (e.g. jump shot, which goes from STOP or DIR to BODY FULL ROT to TARGET HEAD ARM BODY (which may be renamed TARGET LATERAL))
enum LOOK_STATE {
	DIR,
	TARGET_HEAD, # Used when Clarity stops aiming at target while attacking but still looks at target with her head
	TARGET_HEAD_ARM, # Used when Clarity's traveling in a direction but her head and arm still look at the target. May not be used ever since arm becomes offset from body
	TARGET_HEAD_ARM_BODY, # Used when Clarity's circling around target
	TARGET_BODY_FULL_ROTATION, # Used when Clarity's body rotates toward target on all axes, not just y. Used when she becomes a gun/cannon
	STOP
}
var look_state := LOOK_STATE.DIR

enum DIST_TYPE {
	SHORT_DIST,
	LONG_DIST
}
@export var phase1_min_long_dist_wait := .5
@export var phase1_max_long_dist_wait := 2.5
@export var phase2_min_long_dist_wait := .2
@export var phase2_max_long_dist_wait := 1
var min_long_dist_wait := .5
var max_long_dist_wait := 2.5

var segments_until_next_arm_attack := randi_range(1, 3)
var arm_attack_queued := false
signal no_arm_attack_queued

enum PHASE {
	PHASE1,
	PHASE2,
}
var phase := PHASE.PHASE1

var ice_sprite_spawner_spawned := false
var spawner_max_height_reached := false
var spawner_exploded := false

var snownado_orbiting := false # Set to true after snownado forms

@export var min_y_pos := 10.0 # y pos of arena floor, ie X's minimum y position

@export var blizzard_safezone_base_radius := 15.0 # Safezone radius at start of fight
@export var blizzard_safezone_expanded_radius := 150.0 # Blizzard safezone expands on jumps
@export var blizzard_safezone_ice_sprite_spawner_radius := 21.0 # When blizzard centers on ice sprite spawner
@export var blizzard_safezone_final_radius := 18.0 # Safezone radius after ice sprite spawner explodes
var blizzard_safezone_radius := 15.0
@export var safezone_expand_frames_jump_shot := 144
@export var safezone_contract_frames_jump_shot := 360

@export var blizzard_light_base_radius := 18.0
@export var blizzard_light_expanded_radius := 180.0 # Light expands on jumps to show new safezone

# After spawner explodes (i.e. when env turns dark), min fog density increases
@export var min_fog_density_light := .01
@export var min_fog_density_dark := .06
var min_fog_density := min_fog_density_light
@export var max_fog_density := .48

func make_gradient(c0: Color, c1: Color) -> Gradient:
	var g = Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	return g

@export var sky_top_gradient_light_0 := Color("#65768f")
@export var sky_top_gradient_light_1 := Color("#3c485a")
var sky_top_gradient_light := make_gradient(sky_top_gradient_light_0, sky_top_gradient_light_1)
@export var sky_top_gradient_dark_0 := Color("#364252")
@export var sky_top_gradient_dark_1 := Color("#202834")
var sky_top_gradient_dark := make_gradient(sky_top_gradient_dark_0, sky_top_gradient_dark_1)
# Sky top gradient starts as light then becomes dark after spawner explodes
var sky_top_gradient := sky_top_gradient_light

@export var sky_horizon_gradient_light_0 := Color("#5a6c82")
@export var sky_horizon_gradient_light_1 := Color("#1d2730")
var sky_horizon_gradient_light := make_gradient(sky_horizon_gradient_light_0, sky_horizon_gradient_light_1)
@export var sky_horizon_gradient_dark_0 := Color("#384555")
@export var sky_horizon_gradient_dark_1 := Color("#19222a")
var sky_horizon_gradient_dark := make_gradient(sky_horizon_gradient_dark_0, sky_horizon_gradient_dark_1)
# Sky horizon gradient also starts as light then becomes dark after spawner explodes
var sky_horizon_gradient := sky_horizon_gradient_light

@export var blizzard_light_color_light := Color("#007ce4")
@export var blizzard_light_color_dark := Color("#0078f0")
var blizzard_light_color := blizzard_light_color_light

@export var snowflake_light_color_light := Color("#82bbff")
@export var snowflake_light_color_dark := Color("#5a77ff")

@export var snowflake_sprite_color_light := Color("#95caff")
@export var snowflake_sprite_color_dark := Color("#6f96ff")

@export var snowflake_glow_color_light := Color("9ad6ff")
@export var snowflake_glow_color_dark := Color("90b0ff")

# Fog radii are set in physics process
var min_fog_radius : float # Dist from Clarity where fog is minimized
var max_fog_radius : float # Dist from Clarity where fog is maximized
var env_autochange := true # Fog automatically changes depending on Cotu's dist to Clarity unless the blizzard is expanding/contracting

var stationary := false
@export var max_walk_speed := 1.8
var current_walk_speed := 1.8
var walk_dir := Vector3.FORWARD # Randomly set when switching to walk straight
@export var walk_curved_radius := 10.0 # Radius of circle Clarity walks on
@export var full_dash_speed := 24.0

@export var head_turn_speed := .06
@export var body_turn_speed := .06
@export var max_turn_speed := .006
var current_max_turn_speed := .006

# Distance in front of herself Clarity looks in order to match anim head looking forward
@export var look_forward_dist := 12.0

@export var base_head_brightness := 0.0
@export var full_head_brightness := 6.0

var staggerable := false # When head is exposed but not glowing, staggerable is false
@export var stagger_damage_threshold := 10.0 # Single hit damage to head necessary to stagger

@export var snowflake_hit_head_damage := 20 # When snowflake entity is hit while vulnerable, this is how the damage done to Clarity's health
@export var snowflake_hit_dress_shard_damage := 60

var arm_lowered_left := false # Set to true when arm is raised on Clarity's left side

@export var arm_attack_chances_circling_icon = {
	"RaiseRightSlice" : .5,
	"LongSlice" : .5,
}

@export var arm_attack_chances_circling_spawner = {
	"SpawnerBoostPlanet" : 1.0
}

@export var snowflake_short_range_attack_chances = {
	"SingleShardSequence1": .25,
	"DoubleShardSequence1": .25,
	"TripleShardSequence1": .25,
	"QuadShardSequence1": .25,
}

@export var snowflake_long_range_attack_chances = {
	"TripleShardFanSequence1": .125,
	"TripleShardFanSequence2": .125,
	"TripleShardSemicircleSequence1": .125,
	"TripleShardSemicircleSequence2": .125,
	"QuadShardFanSequence1": .125,
	"QuadShardFanSequence2": .125,
	"QuadShardSemicircleSequence1": .125,
	"QuadShardSemicircleSequence2": .125,
}

@export var snowflake_all_attack_chances = {
	"SingleShardSequence1": .15,
	"DoubleShardSequence1": .15,
	"TripleShardSequence1": .15,
	"QuadShardSequence1": .15,
	
	"TripleShardFanSequence1": .05,
	"TripleShardFanSequence2": .05,
	"TripleShardSemicircleSequence1": .05,
	"TripleShardSemicircleSequence2": .05,
	"QuadShardFanSequence1": .05,
	"QuadShardFanSequence2": .05,
	"QuadShardSemicircleSequence1": .05,
	"QuadShardSemicircleSequence2": .05,
}

@export var regen_shards_max_chance := .5 # When all 6 shards are destroyed, this is the chance that the next arm attack will be RegenShards
var regen_shards_forced := false # Used to trigger RegenShards when spawner reaches max height

var param_path_base := "parameters/conditions/"
var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
var rng := RandomNumberGenerator.new()
var transparent_mat := preload("res://textures/clear_tile.tres")
var infused_slice_hitbox := preload("res://enemies/clarity_infused_slice_hitbox.tscn")
var ice_sprite_spawner := preload("res://enemies/ice_sprite_spawner.tscn")
var ice_sprite_spawner_boost := preload("res://enemies/ice_sprite_spawner_boost.tscn")
var ice_sprite_spawner_inst_visuals : Node3D = null
var snownado := preload("res://enemies/snownado.tscn")
var snownado_inst : Node3D = null
@onready var blizzard_center : Node3D = self
@onready var arm_anim_player := $ClarityArmMeshes/AnimationPlayer # Depends on Clarity.glb. Plays stagger anim after anim tree is set inactive
@onready var arm_meshes := $ClarityArmMeshes # The ClarityMeshes associated with the arm
@onready var body_meshes := $DressShardMaster # Depends on ClarityDressMeshes.glb. Plays dress shard anims
@onready var arm_wave := $ArmWave
@onready var arm_shard_mesh := $ClarityArmMeshes/Armature/Skeleton3D/Arm_2/Arm_2 # The singular arm mesh
@onready var arm_tip_pt := $ClarityArmMeshes/Armature/Skeleton3D/Arm_2/ArmTipEmptyNode
@onready var snowflake := $ClarityArmMeshes/SnowflakeEntity
@onready var snowflake_light := $ClarityArmMeshes/SnowflakeEntity/SnowflakeEntityMeshes/HeadLight
@onready var snowflake_sprite := $ClarityArmMeshes/SnowflakeEntity/SnowflakeEntitySprite/FlatSpikes
@onready var snowflake_glow := $ClarityArmMeshes/SnowflakeEntity/SnowflakeEntitySprite/Glow
@onready var snowflake_anim_player := $ClarityArmMeshes/SnowflakeEntity/SnowflakeEntityMeshes/AnimationPlayer
@onready var snowflake_hexagon_anim_player := $ClarityArmMeshes/SnowflakeEntity/SnowflakeEntityMeshes/HexagonAnimationPlayer
@onready var snowflake_central_eye_anim_player := $ClarityArmMeshes/SnowflakeEntity/SnowflakeEntityMeshes/Armature/Skeleton3D/FacePlate/SnowflakeEntityAdvancedRig/AnimationPlayer
@onready var snowflake_face_plate_mesh := $ClarityArmMeshes/SnowflakeEntity/SnowflakeEntityMeshes/Armature/Skeleton3D/FacePlate/SnowflakeEntityAdvancedRig/Armature/Skeleton3D/FacePlate/FacePlate
@onready var head_hurtbox := $ClarityArmMeshes/Armature/Skeleton3D/Hat_2/HeadHurtbox
@onready var head_light := $ClarityArmMeshes/Armature/Skeleton3D/Hat_2/ClarityHead/BaseOffsetRotation/HeadMesh/HeadLight
@onready var head_bone := $ClarityArmMeshes/Armature/Skeleton3D/Hat_2
@onready var head_mesh := $ClarityArmMeshes/Armature/Skeleton3D/Hat_2/ClarityHead
@onready var blizzard_light := $ClarityArmMeshes/BlizzardLight
@onready var blizzard_hitbox := $BlizzardDOT
@onready var snowfall_particles := $SnowfallParticles
@onready var snownado_pivot := $SnownadoPivot
@onready var scarf1_anim_player := $ClarityArmMeshes/ClarityScarf/AnimationPlayer
@onready var scarf2_anim_player := $ClarityArmMeshes/ClarityScarf2/AnimationPlayer

var dress_shards := {}

@onready var root := get_tree().root
var level : Node3D
var icon : Node3D
var target : Node3D
var cotu : Node3D # Clarity only attacks the target; cotu is only referenced here to help Clarity calculate whether to parry when Cotu throws a roserang
var camera : Node3D
var clarity_icon : Node3D
var level_env : Environment
var sky : ProceduralSkyMaterial
var env_sun: DirectionalLight3D
var level_fog : FogMaterial

class DressShard extends Node3D:
	var node : Node
	var snowflake_hit_linked : bool
	var anim_player : AnimationPlayer
	var hurtbox : Area3D
	# Since this is an inner class, it doesn't have access to get_tree()
	var ds_tween : Tween
	
	func _init(n: Node):
		self.node = n
		self.snowflake_hit_linked = false
		self.anim_player = n.find_child("AnimationPlayer")
		self.hurtbox = n.find_child("ClarityShardHurtbox")
		self.hurtbox.add_to_group("lockonables")
	
	func frames(num: int) -> float:
		return num * self.node.get_physics_process_delta_time()
	
	func stop():
		self.node.top_level = true
	
	func recall():
		self.node.top_level = false
		var t = node.get_tree().create_tween()
		t.set_parallel()
		t.tween_property(self.node, "position", Vector3.ZERO, frames(45)).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(self.node, "rotation", Vector3.ZERO, frames(45)).set_ease(Tween.EASE_IN_OUT)
	
	func _get_outline_shader() -> ShaderMaterial:
		var shard_name = self.node.name.trim_prefix("DressShard")
		var mesh = self.node.find_children(shard_name, "MeshInstance3D")[0]
		var link_outline_shader = mesh.get_surface_override_material(0).next_pass as ShaderMaterial
		return link_outline_shader
	
	func link_snowflake_hit():
		self.snowflake_hit_linked = true
		# Materialize link outline
		var link_outline_shader = self._get_outline_shader()
		var t = self.node.get_tree().create_tween()
		t.set_parallel()
		t.tween_property(link_outline_shader, "shader_parameter/outline_thickness", 0.4, .3).from(3.6)
		t.tween_property(link_outline_shader, "shader_parameter/outline_alpha", 0.85, .3).from(0.0)
	
	func self_damage(damage: int):
		self.hurtbox.receive_hit_no_hitbox(damage)
	
	func unlink_snowflake_hit():
		self.snowflake_hit_linked = false
		# Shrink link outline to make it barely noticeable
		var link_outline_shader = self._get_outline_shader()
		var t = self.node.get_tree().create_tween()
		t.tween_property(link_outline_shader, "shader_parameter/outline_thickness", 0.067, .3)
		t.tween_property(link_outline_shader, "shader_parameter/outline_alpha", 1.0, .3)
	
	func is_destroyed():
		return self.hurtbox.shard_destroyed
	
	func regen():
		self.hurtbox.regen()

func _ready():
	head_hurtbox.add_to_group("lockonables")
	snowflake.add_to_group("lockonables")
	level = root.find_child("Level", true, false)
	icon = level.find_child("Icon")
	target = icon # Over the course of the fight, target switches from icon to ice sprite spawner then back to icon
	cotu = level.find_child("cotuCB")
	camera = cotu.find_child("Camera3D")
	clarity_icon = level.find_child("ClarityIcon")
	
	level_env = level.find_child("WorldEnvironment").environment
	env_sun = level.find_child("DirectionalLight3D")
	sky = level_env.sky.sky_material
	
	blizzard_safezone_radius = blizzard_safezone_base_radius
	
	current_max_turn_speed = max_turn_speed
	
	min_long_dist_wait = phase1_min_long_dist_wait
	max_long_dist_wait = phase1_max_long_dist_wait
	
	switch_to_circle_icon()
	
	dress_shards["FrontLeft"] = DressShard.new(find_child("DressShardFrontLeft"))
	dress_shards["FrontRight"] = DressShard.new(find_child("DressShardFrontRight"))
	dress_shards["MiddleLeft"] = DressShard.new(find_child("DressShardMiddleLeft"))
	dress_shards["MiddleRight"] = DressShard.new(find_child("DressShardMiddleRight"))
	dress_shards["BackLeft"] = DressShard.new(find_child("DressShardBackLeft"))
	dress_shards["BackRight"] = DressShard.new(find_child("DressShardBackRight"))
	dress_shards["Master"] = DressShard.new(find_child("DressShardMaster"))
	
	head_hurtbox.hit_received.connect(on_head_hit)
	
	# Ensure all shards are full health and hurtable when Clarity spawns
	regen_dress_shards()
	
	# Set up blizzard and snowflake colors
	# Why not just set blizzard_light.light_color directly instead of setting the var blizzard_light_color? blizzard_light_color is used for blizzard expansion and contraction
	blizzard_light_color = blizzard_light_color_light
	blizzard_light.light_color = blizzard_light_color
	snowflake_light.light_color = snowflake_light_color_light
	snowflake_sprite.get_surface_override_material(0).emission = snowflake_sprite_color_light
	snowflake_glow.modulate = snowflake_glow_color_light
	
	# Activate snowflake
	snowflake_anim_player.play("RotateSlow3Seg")
	
	# FOR TESTING: play JumpShot to reach phase 2 immediately
	snowflake_anim_player.play("JumpShot")
	
	# FOR TESTING: play RegenShards to reach phase 2 immediately
	#switch_to_stop()
	#snowflake_anim_player.play("RegenShards")
	#play_anim_all_dress_shards("RegenShards")
	#arm_anim_player.play("RegenShards")

func play_scarf_anim(anim: String):
	scarf1_anim_player.play(anim)
	if "Idle" in anim:
		scarf2_anim_player.play(anim)
	else:
		scarf2_anim_player.play(anim + "Mirrored")

func frames(num: int) -> float:
	return num * get_physics_process_delta_time()

func set_head_hurtbox_active(state: bool):
	staggerable = state
	if state:
		head_hurtbox.process_mode = PROCESS_MODE_INHERIT
	else:
		head_hurtbox.process_mode = PROCESS_MODE_DISABLED

func on_head_hit(damage: int):
	if staggerable and damage >= stagger_damage_threshold and behav_state != STOP:
		switch_to_stop()
		# Switch to Stagger anim
		arm_anim_player.play("Stagger")
		# Hide snowflake hexagons
		snowflake_hexagon_anim_player.play("RESET")
		velocity = Vector3.ZERO
		# Attack reset code (setting long dist wait, attacking state, etc.) is called in Stagger anim keyframes

func switch_to_stop():
	# Set behav_state and look_state
	behav_state = STOP
	look_state = LOOK_STATE.STOP
	velocity = Vector3.ZERO

func set_head_rotation(rot_deg: Vector3):
	# Set rotation of dynamic head (the head that looks at the player)
	head_mesh.rotation_degrees = rot_deg

func head_look_at_position(target_pos: Vector3):
	var old_head_rotation = head_mesh.rotation
	head_mesh.look_at(Vector3(target_pos.x, min_y_pos, target_pos.z), Vector3.UP, true)
	var head_target_rotation = head_mesh.rotation
	head_mesh.rotation = old_head_rotation
	#head_mesh.rotation.y = lerp_angle(head_mesh.rotation.y, head_target_rotation.y, head_turn_speed)
	# Stop head from looking too far down (i.e. stop angle from being too high) and looking too far up
	head_mesh.rotation.x = clampf(lerp_angle(head_mesh.rotation.x, head_target_rotation.x, head_turn_speed), -.3, .45)
	head_mesh.rotation.z = lerp_angle(head_mesh.rotation.z, head_target_rotation.z, head_turn_speed)

	var new_lerp_angle = lerp_angle(head_mesh.rotation.y, head_target_rotation.y, head_turn_speed)
	var lerp_angle_change = new_lerp_angle - head_mesh.rotation.y
	if abs(lerp_angle_change) > current_max_turn_speed:
		head_mesh.rotation.y += lerp_angle_change / abs(lerp_angle_change) * current_max_turn_speed
	else:
		head_mesh.rotation.y = new_lerp_angle

func arm_look_at_position(target_pos):
	var vec3_to_target := -global_position.direction_to(target_pos)
	arm_meshes.rotation.x = lerp_angle(arm_meshes.rotation.x, 0, head_turn_speed)
	#arm_meshes.rotation.y = lerp_angle(arm_meshes.rotation.y, PI + atan2(vec3_to_target.x, vec3_to_target.z), head_turn_speed)
	arm_meshes.rotation.z = lerp_angle(arm_meshes.rotation.z, 0, head_turn_speed)
	
	var new_lerp_angle = lerp_angle(arm_meshes.rotation.y, PI + atan2(vec3_to_target.x, vec3_to_target.z), head_turn_speed)
	var lerp_angle_change = new_lerp_angle - arm_meshes.rotation.y
	if abs(lerp_angle_change) > current_max_turn_speed:
		arm_meshes.rotation.y += lerp_angle_change / abs(lerp_angle_change) * current_max_turn_speed
	else:
		arm_meshes.rotation.y = new_lerp_angle

func body_look_in_direction(dir: Vector3):
	body_meshes.rotation.x = lerp_angle(body_meshes.rotation.x, 0, body_turn_speed)
	#body_meshes.rotation.y = lerp_angle(body_meshes.rotation.y, PI + atan2(-dir.x, -dir.z), body_turn_speed)
	body_meshes.rotation.z = lerp_angle(body_meshes.rotation.z, 0, body_turn_speed)
	
	var new_lerp_angle = lerp_angle(body_meshes.rotation.y, PI + atan2(-dir.x, -dir.z), body_turn_speed)
	var lerp_angle_change = new_lerp_angle - body_meshes.rotation.y
	if abs(lerp_angle_change) > current_max_turn_speed:
		body_meshes.rotation.y += lerp_angle_change / abs(lerp_angle_change) * current_max_turn_speed
	else:
		body_meshes.rotation.y = new_lerp_angle

func snowflake_face_position(target_pos: Vector3):
	var old_rotation = snowflake.rotation
	snowflake.look_at(snowflake.global_position + snowflake.global_position.direction_to(target_pos), Vector3.UP, true)
	var target_rotation = snowflake.rotation
	snowflake.rotation = old_rotation
	snowflake.rotation.x = lerp_angle(snowflake.rotation.x, target_rotation.x, body_turn_speed / 2.1)
	snowflake.rotation.y = lerp_angle(snowflake.rotation.y, target_rotation.y, body_turn_speed / 2.1)
	snowflake.rotation.z = lerp_angle(snowflake.rotation.z, target_rotation.z, body_turn_speed / 2.1)

func body_face_position_directly(target_pos: Vector3):
	for m in [arm_meshes, body_meshes]:
		var old_rotation = m.rotation
		m.look_at(m.global_position + m.global_position.direction_to(target_pos), Vector3.UP, true)
		var target_rotation = m.rotation
		m.rotation = old_rotation
		m.rotation.x = lerp_angle(m.rotation.x, target_rotation.x, body_turn_speed / 2.1)
		m.rotation.y = lerp_angle(m.rotation.y, target_rotation.y, body_turn_speed / 2.1)
		m.rotation.z = lerp_angle(m.rotation.z, target_rotation.z, body_turn_speed / 2.1)

# Lerp val (float btwn 0 and 1) to be used for value transitions
var cotu_dist_lerp_val := .5
func _physics_process(delta):
	min_fog_radius = blizzard_safezone_radius * .8 # Dist from Clarity where fog is minimized
	max_fog_radius = blizzard_safezone_radius * 1.6 # Dist from Clarity where fog is maximized
	blizzard_light.omni_range = blizzard_safezone_radius * 1.2
	
	blizzard_light.global_position = blizzard_center.global_position
	# dist_to_cotu only used for blizzard
	var dist_to_cotu = cotu.global_position.distance_to(blizzard_center.global_position)
	if dist_to_cotu > blizzard_safezone_radius:
		blizzard_hitbox.process_mode = PROCESS_MODE_INHERIT
	else:
		blizzard_hitbox.process_mode = PROCESS_MODE_DISABLED
	snowfall_particles.global_position = cotu.global_position + 15*Vector3.UP
	
	if env_autochange:
		env_autochange_frame(dist_to_cotu, delta)
	
	if not is_on_floor():
		velocity.y -= gravity * delta
		if global_position.y < min_y_pos:
			velocity.y = 0
			global_position.y = min_y_pos
	move_and_slide()
	
	match(look_state):
		LOOK_STATE.DIR:
			var look_pos = global_position + look_forward_dist * velocity.normalized()
			head_look_at_position(look_pos)
			arm_look_at_position(look_pos)
			body_look_in_direction(velocity)
		LOOK_STATE.TARGET_HEAD:
			head_look_at_position(target.global_position)
		LOOK_STATE.TARGET_HEAD_ARM:
			head_look_at_position(target.global_position)
			arm_look_at_position(target.global_position)
			body_look_in_direction(velocity)
		LOOK_STATE.TARGET_HEAD_ARM_BODY, LOOK_STATE.STOP:
			head_look_at_position(target.global_position)
			arm_look_at_position(target.global_position)
			body_look_in_direction(global_position.direction_to(target.global_position))
			snowflake_face_position(target.global_position)
		LOOK_STATE.TARGET_BODY_FULL_ROTATION:
			body_face_position_directly(target.global_position)
	if stationary:
		velocity.x = 0
		velocity.z = 0
	else:
		match(behav_state):
			STRAIGHT:
				walk_straight(walk_dir)
			CIRCLE_ICON:
				walk_circle_icon()
				snownado_orbit(delta)
			CIRCLE_SPAWNER:
				walk_circle_spawner()
			SPECIAL, STOP:
				pass

func get_random_flat_unit_vector() -> Vector3:
	# 1. Pick a random angle in radians (0 to 2*PI)
	var angle = randf() * TAU 
	
	# 2. Calculate X and Z using trigonometry
	var x = cos(angle)
	var z = sin(angle)
	
	# 3. Return the resulting Vector3
	return Vector3(x, 0, z)

func snowflake_entity_segment_reached():
	segments_until_next_arm_attack -= 1
	if segments_until_next_arm_attack <= 0:
		# Arm is lowered at Clarity's right
		if not arm_attacking:
			# In lowered left state, don't wait as long as you would in lowered right state
			segments_until_next_arm_attack = randi_range(2, 3)
			queue_arm_attack()
		# Arm is lowered at Clarity's left
		elif arm_attacking and arm_lowered_left:
			# In raised left state, wait as long as you would in lowered left state
			segments_until_next_arm_attack = randi_range(2, 3)
			# Play TriggerArmSlice anim
			snowflake_hexagon_anim_player.play("TriggerArmRaise")
			await snowflake_hexagon_anim_player.animation_finished
			# Choose RaiseLeftSliceFast, RaiseLeftFast, or RaiseLeftSlow
			var choice := randf()
			var cumulative_weight := 0.0
			var next_moves := ["RaiseLeftSlow"]
			for move in next_moves:
				# All next moves have equal weight
				cumulative_weight += 1.0 / next_moves.size()
				if choice <= cumulative_weight:
					arm_anim_player.play(move)
					return
			arm_anim_player.play(next_moves[0])
		# Arm is raised at Clarity's left
		elif arm_attacking and not arm_lowered_left:
			# In lowered right state, wait longer than you would in lowered left state
			segments_until_next_arm_attack = randi_range(2, 4)
			# Choose between LeftSliceFromWait and TriggerArmSlice --> InfuseLeft --> LeftSliceFromInfuse
			if randf() < 0.0:
				snowflake_hexagon_anim_player.play("TriggerFastArmSlice")
				await snowflake_hexagon_anim_player.animation_finished
				arm_anim_player.play("LeftSliceFromWait")
			else:
				snowflake_hexagon_anim_player.play("TriggerArmRaise")
				await snowflake_hexagon_anim_player.animation_finished
				arm_anim_player.play("InfuseLeft")
				await arm_anim_player.animation_finished
				arm_anim_player.play("LeftSliceFromInfuse")

func switch_to_straight():
	behav_state = STRAIGHT
	look_state = LOOK_STATE.DIR
	walk_dir = get_random_flat_unit_vector()

func walk_straight(dir: Vector3):
	velocity = current_walk_speed * dir

var curve_center_pos := Vector3.FORWARD
func walk_circle_icon():
	# Calculate the vector from center to current position (the Radius)
	var radius_vec = (global_position - target.global_position).normalized()
	
	# Calculate the Tangent (the direction of travel)
	# Rotating the radius vector 90 degrees on the Y axis
	var tangent_dir = Vector3(-radius_vec.z, 0, radius_vec.x)
	
	# Set velocity directly
	# This ensures the movement is always perfectly perpendicular to the center
	velocity.x = tangent_dir.x * current_walk_speed
	velocity.z = tangent_dir.z * current_walk_speed

func walk_circle_spawner():
	# 1. Calculate vector from the center to our current position
	var offset = global_position - target.global_position

	# We assume standard 3D ground movement (flat on the XZ plane). 
	# If your circle is vertical, adjust this to ignore x or z instead.
	offset.y = 0 

	# Prevent divide-by-zero if the character spawns at the exact center
	if offset.is_zero_approx():
		offset = Vector3.RIGHT

	var current_radius = offset.length()
	var dir_from_center = offset / current_radius

	# 2. Find the exact closest point on the circle's edge
	var closest_point = target.global_position + (dir_from_center * blizzard_safezone_radius)
	closest_point.y = global_position.y # Maintain our current Y height

	var vector_to_path = closest_point - global_position
	var distance_to_path = vector_to_path.length()

	var move_dir: Vector3

	# 3. If we are not on the path (using a small margin), move towards it
	if distance_to_path > 0.1:
		move_dir = vector_to_path.normalized()
	else:
		# 4. If on the path, move tangentially to form a circle
		# Cross product with UP gives a vector perfectly perpendicular to the center
		var tangent = Vector3.UP.cross(dir_from_center).normalized()
		
		# We blend the tangent with the slight distance gap.
		# This acts as a micro-correction to prevent the character from slowly 
		# drifting outward over time due to linear frame-by-frame movement.
		move_dir = -(tangent + vector_to_path).normalized()

	# 5. Apply linear speed and let CharacterBody3D handle movement
	velocity = move_dir * current_walk_speed

func switch_to_circle_icon():
	behav_state = CIRCLE_ICON
	look_state = LOOK_STATE.TARGET_HEAD_ARM_BODY

func switch_to_circle_spawner():
	#behav_state = CIRCLE_SPAWNER
	behav_state = CIRCLE_ICON
	look_state = LOOK_STATE.TARGET_HEAD_ARM_BODY

func switch_to_special():
	behav_state = SPECIAL
	look_state = LOOK_STATE.STOP
	velocity = Vector3.ZERO
	# Look state isn't set bc look state often changes in special attacks (e.g. jump shot goes from STOP to BODY FULL ROTATION to TARGET HEAD ARM BODY ROTATION)

func queue_arm_attack():
	arm_attack_queued = true
	match(phase):
		PHASE.PHASE1:
			match(behav_state):
				CIRCLE_ICON:
					trigger_arm_attack_or_regen_shards(arm_attack_chances_circling_icon)
				CIRCLE_SPAWNER:
					trigger_arm_attack_or_regen_shards(arm_attack_chances_circling_spawner)
		PHASE.PHASE2:
			pass # pass until phase2 is confirmed to exist

func trigger_regen_shards_or_return_attack_string(ac: Dictionary):
	if regen_shards_forced:
		# RegenShards shouldn't be forced twice in a row
		regen_shards_forced = false
		trigger_regen_shards_anims()
		return
	
	# Trigger RegenShards and return null or return an attack string
	# Include RegenShards in attack choices
	var num_shards_destroyed := 0
	for shard in dress_shards.values():
		if shard.is_destroyed():
			num_shards_destroyed += 1
	var regen_shards_chance := num_shards_destroyed * regen_shards_max_chance / 6.0
	# all_chances = attack chances + regen shards chance
	var all_chances = {}
	for attack in ac:
		all_chances[attack] = ac[attack] - regen_shards_chance / float(ac.size())
	all_chances["RegenShards"] = regen_shards_chance
	var chosen_attack = choose_attack(all_chances)
	if chosen_attack == "RegenShards":
		trigger_regen_shards_anims()
		return
	else:
		return chosen_attack

func trigger_arm_attack_or_regen_shards(ac: Dictionary):
	# If a dress shard anim is playing or the snowflake isn't neutral, don't include RegenShards as a choice
	if dress_shards["Master"].anim_player.is_playing() or "RotateSlow" not in snowflake_anim_player.current_animation:
		# Play snowflake arm raise anim
		snowflake_hexagon_anim_player.play("TriggerArmRaise")
		await snowflake_hexagon_anim_player.animation_finished
		# Play arm anim
		# Choose snownado if you're in phase 2.2 and there's no snownado yet
		if ice_sprite_spawner_spawned and snownado_inst == null:
			arm_anim_player.play("SpawnSnownado")
		else:
			var chosen_attack = choose_attack(ac)
			arm_anim_player.play(chosen_attack)
		return
	
	var chosen_attack = trigger_regen_shards_or_return_attack_string(ac)
	if chosen_attack != null:
		# Play snowflake arm raise anim
		snowflake_hexagon_anim_player.play("TriggerArmRaise")
		await snowflake_hexagon_anim_player.animation_finished
		# Play arm anim
		arm_anim_player.play(chosen_attack)

func choose_attack(attack_chances) -> String:
	var choice := randf()
	var cumulative_weight := 0.0
	for attack in attack_chances:
		cumulative_weight += attack_chances[attack]
		if choice <= cumulative_weight:
			return attack
	return attack_chances.keys()[0]

func start_arm_attack():
	# Without this await, the animation player would call end_arm_attack at the end of the previous animation on the exact same frame as when the AnimationPlayer.play func is called below. Since an animation was currently in progress, the func call would do nothing, leaving the enemy in ATTACK mode but with no animation playing to free it from ATTACK mode, causing it to stand still indefinitely
	await get_tree().physics_frame
	arm_attacking = true # Prevent another arm attack from being queued

func end_arm_attack():
	no_arm_attack_queued.emit()
	arm_attacking = false
	arm_lowered_left = true # Set to true so that it's correct next time Clarity's arm is lowered at her left
	arm_attack_queued = false
	"""
	FOR TESTING: behav_state is chosen here manually instead of randomly
	"""
	if target == icon:
		switch_to_circle_icon()
	else:
		switch_to_circle_spawner()
	"""
	match(behav_state):
		STRAIGHT:
			switch_to_curved()
		CURVED:
			switch_to_circling()
		CIRCLE_ICON:
			switch_to_straight()
	"""

func set_stationary(state: bool):
	stationary = state

func set_look_state(new_state: LOOK_STATE):
	look_state = new_state
	if new_state == LOOK_STATE.TARGET_HEAD_ARM_BODY:
		if target != icon:
			target = icon
		var t = get_tree().create_tween().set_parallel()
		t.tween_property(self, "current_walk_speed", max_walk_speed, 0.12).from(0.0).set_ease(Tween.EASE_IN)
		t.tween_property(self, "current_max_turn_speed", max_turn_speed, 0.12).from(0.0).set_ease(Tween.EASE_IN)
	elif new_state == LOOK_STATE.TARGET_BODY_FULL_ROTATION:
		# If spawner has spawned but not exploded yet, shoot at the spawner visuals
		if ice_sprite_spawner_spawned and !spawner_exploded:
			target = ice_sprite_spawner_inst_visuals
	elif new_state == LOOK_STATE.STOP:
		var t = get_tree().create_tween().set_parallel()
		t.tween_property(self, "current_walk_speed", 0.0, 1.0).set_ease(Tween.EASE_IN)
		t.tween_property(self, "current_max_turn_speed", 0.0, 1.0).set_ease(Tween.EASE_OUT)

func wait_lowered_left():
	# Now, when snowflake segments are reached, a lowered-left attack will be chosen
	arm_lowered_left = true

func wait_raised_left():
	# Now, when snowflake segments are reached, a raised-left attack will be chosen
	arm_lowered_left = false

func trigger_regen_shards_anims():
	# Prevent arm and snowflake attacks from being chosen during the attack
	switch_to_stop()
	snowflake_anim_player.play("RegenShards")
	play_anim_all_dress_shards("RegenShards")
	arm_anim_player.play("RegenShards")

# Called by snowflake anim player at the end of its RegenShards anim
# JumpShot only occurs after RegenShards if Clarity is circling the icon
# OR if the ice sprite spawner has just reached its destination
func trigger_jump_shot_anim():
	if behav_state == CIRCLE_ICON or (behav_state == CIRCLE_SPAWNER and spawner_max_height_reached):
		snowflake_anim_player.play("JumpShot")

# Called by snowflake anim player in its JumpShot anim
func start_arm_and_dress_jump_shot_anims():
	play_anim_all_dress_shards("JumpShotToWalkLeft")
	arm_anim_player.play("JumpShotToWalkLeft")

func jump_shot_mvmt():
	switch_to_special()
	var t = get_tree().create_tween()
	var full_dash_vec = full_dash_speed * body_meshes.transform.basis.x
	t.tween_property(self, "velocity", full_dash_vec, frames(97))
	t.tween_property(self, "velocity", full_dash_vec + 9 * Vector3.UP, frames(30)).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "velocity", Vector3.ZERO, frames(120))
	t.tween_property(self, "gravity", 0, 0)
	t.tween_interval(frames(49))
	t.tween_property(self, "gravity", .5 * ProjectSettings.get_setting("physics/3d/default_gravity"), 0)

func expand_blizzard_safezone_jump_shot():
	expand_blizzard_safezone(safezone_expand_frames_jump_shot)

func contract_blizzard_safezone_jump_shot():
	contract_blizzard_safezone(safezone_contract_frames_jump_shot)

func env_autochange_frame(dist_to_cotu: float, delta: float):
	# Keep dist to Cotu value within fog bounds
	var clamped_cotu_dist = clampf(dist_to_cotu, min_fog_radius, max_fog_radius)
	# Convert dist to Cotu to a float btwn 0 and 1 (lerp val)
	var target_cotu_dist_lerp_val = remap(clamped_cotu_dist,
	min_fog_radius, max_fog_radius,
	0.0, 1.0)
	# Move sample val toward the target so transitions happen smoothly
	cotu_dist_lerp_val = move_toward(cotu_dist_lerp_val, target_cotu_dist_lerp_val, delta / 3)
	
	# Set fog density based on dist from Cotu
	level_env.fog_density = lerpf(min_fog_density, max_fog_density, cotu_dist_lerp_val)
	
	# Repeat the above for sky and fog colors (0 is near, 1 is far)
	sky.sky_top_color = sky_top_gradient.sample(cotu_dist_lerp_val)
	sky.sky_horizon_color = sky_horizon_gradient.sample(cotu_dist_lerp_val)
	sky.ground_horizon_color = sky.sky_horizon_color
	# Fog color is the same as horizon color
	level_env.fog_light_color = sky.sky_horizon_color
	level_env.volumetric_fog_emission = sky.sky_horizon_color
	
	# Snowfall particle intensity. Amount isn't changed bc that causes glitchy behavior
	snowfall_particles.lifetime = lerpf(12, 6, cotu_dist_lerp_val)
	snowfall_particles.process_material.initial_velocity_min = lerpf(1.2, 6, cotu_dist_lerp_val)
	snowfall_particles.process_material.initial_velocity_max = lerpf(2.4, 9, cotu_dist_lerp_val)
	snowfall_particles.process_material.emission_ring_radius = lerpf(18, 9, cotu_dist_lerp_val)

func expand_blizzard_safezone(frame_duration: int):
	snowfall_particles.emitting = false
	env_autochange = false
	
	var t = get_tree().create_tween().set_parallel()
	t.tween_property(self, "blizzard_safezone_radius", blizzard_safezone_expanded_radius, frames(frame_duration))
	#t.tween_property(blizzard_light, "light_color", Color.SNOW, frames(frame_duration))
	#t.tween_property(blizzard_light, "light_volumetric_fog_energy", 12.0, frames(frame_duration))
	#t.tween_property(sky, "sky_top_color", Color.LIGHT_SKY_BLUE, frames(frame_duration))
	#t.tween_property(sky, "sky_horizon_color", Color.SKY_BLUE, frames(frame_duration))
	#t.tween_property(sky, "ground_horizon_color", Color.SKY_BLUE, frames(frame_duration))
	#t.tween_property(level_env, "fog_light_color", Color.NAVY_BLUE, frames(frame_duration))
	#t.tween_property(level_env, "fog_density", 0.0015, frames(frame_duration))
	#t.tween_property(level_env, "volumetric_fog_density", .0009, frames(frame_duration))
	#t.tween_property(level_env, "volumetric_fog_emission", Color("#95a5bd"), frames(frame_duration))
	#t.tween_property(particle_attractor, "strength", 300, frames(frame_duration))

func contract_blizzard_safezone(frame_duration: int):
	var t = get_tree().create_tween().set_parallel()
	# When blizzard safezone contracts, it never returns to base radius; it either becomes the ice sprite spawner radius or the final radius
	if blizzard_center == self:
		t.tween_property(self, "blizzard_safezone_radius", blizzard_safezone_final_radius, frames(frame_duration))
	else:
		t.tween_property(self, "blizzard_safezone_radius", blizzard_safezone_ice_sprite_spawner_radius, frames(frame_duration))
	t.tween_property(blizzard_light, "light_color", blizzard_light_color, frames(frame_duration))
	t.tween_property(blizzard_light, "light_volumetric_fog_energy", 6.0, frames(frame_duration))
	t.tween_property(sky, "sky_top_color", Color("#65768f"), frames(frame_duration))
	t.tween_property(sky, "sky_horizon_color", Color("#5a6c82"), frames(frame_duration))
	t.tween_property(sky, "ground_horizon_color", Color("#5a6c82"), frames(frame_duration))
	t.tween_property(level_env, "fog_light_color", Color("#5a6c82"), frames(frame_duration))
	t.tween_property(level_env, "fog_density", 0.01, frames(frame_duration))
	t.tween_property(level_env, "volumetric_fog_density", 0.036, frames(frame_duration))
	t.tween_property(level_env, "volumetric_fog_emission", Color("#65768f"), frames(frame_duration))
	#t.tween_property(particle_attractor, "strength", 0, frames(frame_duration/2))

	await get_tree().create_timer(frames(frame_duration)).timeout
	# contract_blizzard_safezone transitions to the env the autochanging env would be if Cotu were within min_fog_dist, aka when cotu_dist_lerp_val is 0
	cotu_dist_lerp_val = 0.0
	snowfall_particles.emitting = true
	env_autochange = true

func regen_shards_mvmt():
	var t = get_tree().create_tween()
	var move_dir := 3 * current_walk_speed * target.global_position.direction_to(global_position)
	t.tween_property(self, "velocity", Vector3.ZERO, frames(84)).from(Vector3(move_dir.x, 0, move_dir.z))

func snowflake_descend():
	var t = get_tree().create_tween().set_parallel()
	t.tween_property(snowflake, "position", Vector3(0, -9.7, 5.4), 2.5).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(snowflake, "rotation_degrees", Vector3(-90, 0, 0), 2.5).set_ease(Tween.EASE_IN_OUT)

func snowflake_return():
	var t = get_tree().create_tween().set_parallel()
	t.tween_property(snowflake, "position", Vector3(-19, 17, -5.4), 2.5).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(snowflake, "rotation_degrees", Vector3(26, -2.7, -1.8), 2).set_ease(Tween.EASE_IN_OUT)

func regen_dress_shards():
	for shard in dress_shards.values():
		shard.regen()

func stop_dress_shard(s: String):
	dress_shards[s].stop()

func recall_dress_shard(s: String):
	dress_shards[s].recall()

func trigger_snowflake_rotate_slow():
	# Number of segments to rotate
	var seg_num : int
	# Use state vars to check phase
	if not ice_sprite_spawner_spawned:
		seg_num = 3
	elif not spawner_exploded:
		seg_num = 1
	else:
		seg_num = 3
	var anim_str = "RotateSlow%dSeg" % seg_num
	snowflake_anim_player.play(anim_str)

func trigger_snowflake_attack_or_regen_shards():
	var ac : Dictionary
	# Use blizzard safezone radius to check phase
	if not ice_sprite_spawner_spawned:
		ac = snowflake_short_range_attack_chances
	elif not spawner_exploded:
		ac = snowflake_long_range_attack_chances
	else:
		ac = snowflake_all_attack_chances
	
	# If the arm is attacking, don't include RegenShards as a choice
	if arm_attacking:
		# Play snowflake anim
		var chosen_attack = choose_attack(ac)
		snowflake_anim_player.play(chosen_attack)
		return
	
	var chosen_attack = trigger_regen_shards_or_return_attack_string(ac)
	if chosen_attack != null:
		snowflake_anim_player.play(chosen_attack)

func play_anim_all_dress_shards(s: String = ""):
	if s != "":
		for ds in dress_shards.values():
			ds.anim_player.play(s)
	else:
		for ds in dress_shards.values():
			ds.anim_player.play(snowflake_anim_player.current_animation)

func snowflake_brighten(brightness: float, duration: float):
	var t = get_tree().create_tween()
	t.tween_property(snowflake_light, "light_energy", brightness, duration)

func snowflake_glow_flash():
	var t = get_tree().create_tween()
	t.tween_property(snowflake_light, "light_energy", 0, .6).from(12.0)

func link_face_plate_to_snowflake_hit():
	# Get snowflake shard outline shader
	var link_outline_shader = snowflake_face_plate_mesh.get_surface_override_material(0).next_pass as ShaderMaterial
	# Materialize link outline
	var t = get_tree().create_tween().set_parallel()
	t.tween_property(link_outline_shader, "shader_parameter/outline_thickness", 0.1, .3).from(3.6)
	t.tween_property(link_outline_shader, "shader_parameter/outline_alpha", 0.85, .3).from(0.0)

func link_dress_shard_to_snowflake_hit(s: String):
	dress_shards[s].link_snowflake_hit()
	# Get snowflake shard outline shader
	var shard_mesh = snowflake.find_children(s, "MeshInstance3D")[0]
	var link_outline_shader = shard_mesh.get_surface_override_material(0).next_pass as ShaderMaterial
	# Materialize link outline
	var t = get_tree().create_tween().set_parallel()
	t.tween_property(link_outline_shader, "shader_parameter/outline_thickness", 0.1, .3).from(2.4)
	t.tween_property(link_outline_shader, "shader_parameter/outline_alpha", 0.85, .3).from(0.0)

# Called by SnowflakeHurtbox when snowflake entity is hit
func on_snowflake_hit(a: Area3D):
	if a.name != "PlayerHitbox" or a.damage < stagger_damage_threshold:
		return
	
	# Damage dress shards (if at least 1 shard is linked, which means snowflake entity is vulnerable)
	var snowflake_vulnerable = false
	for ds in dress_shards.values():
		if ds.snowflake_hit_linked:
			snowflake_vulnerable = true
			ds.self_damage(snowflake_hit_dress_shard_damage)
	
	# Stagger snowflake (if snowflake entity is vulnerable)
	if snowflake_vulnerable:
		snowflake_stagger()
		unlink_all_dress_shards_from_snowflake()
	# If snowflake isn't vulnerable, play deflect anim
	else:
		snowflake_central_eye_anim_player.play("Deflect")

func unlink_all_dress_shards_from_snowflake():
	for ds_name in dress_shards:
		# Master is never linked in the first place and has no link outline, so skip it
		if ds_name == "Master":
			continue
		dress_shards[ds_name].unlink_snowflake_hit()
		# Get snowflake shard outline shader
		var shard_mesh = snowflake.find_children(ds_name, "MeshInstance3D")[0]
		var link_outline_shader = shard_mesh.get_surface_override_material(0).next_pass as ShaderMaterial
		# Shrink/dematerialize link outline
		var t = get_tree().create_tween()
		t.tween_property(link_outline_shader, "shader_parameter/outline_thickness", 0.04, .6)
		t.tween_property(link_outline_shader, "shader_parameter/outline_alpha", 0.85, .6)

func snowflake_stagger():
	snowflake_anim_player.play("Stagger")
	snowflake_brighten(0, .6)

func infuse_arm():
	var arm_shader = arm_shard_mesh.get_surface_override_material(0) as ShaderMaterial
	var t = get_tree().create_tween().set_parallel()
	t.tween_property(arm_shader, "shader_parameter/glow_progress", 1.0, 1.2).from(0.0)
	t.tween_property(arm_shader, "shader_parameter/max_brightness", 6.0, 1.2).from(0.0)

func defuse_arm():
	var arm_shader = arm_shard_mesh.get_surface_override_material(0) as ShaderMaterial
	var t = get_tree().create_tween().set_parallel()
	t.tween_property(arm_shader, "shader_parameter/glow_progress", 0.0, 2.4)
	t.tween_property(arm_shader, "shader_parameter/max_brightness", 0.0, 2.4)

func set_arm_wave_rotation():
	arm_wave.rotation = arm_meshes.rotation

func spawn_infuse_slice_hitbox():
	var inst = infused_slice_hitbox.instantiate()
	level.add_child.call_deferred(inst)
	await inst.tree_entered
	inst.global_position = global_position + 9*body_meshes.transform.basis.z + 1.0*Vector3.UP
	inst.look_at(target.global_position)
	inst.rotation.x = 0
	inst.rotation.z = 0

func spawn_ice_sprite_spawner():
	if ice_sprite_spawner_spawned:
		return
	var inst = ice_sprite_spawner.instantiate()
	level.add_child.call_deferred(inst)
	await inst.tree_entered
	inst.global_position = arm_shard_mesh.global_position
	inst.global_position.y = min_y_pos
	#blizzard_center = inst
	# Wait for ice sprite spawner visuals to get referenceable
	await get_tree().create_timer(.1).timeout
	# Clarity now faces the ice sprite spawner visuals
	# so she fires the arm shard at the visuals on her next jump shot
	ice_sprite_spawner_inst_visuals = inst.rising_visuals
	# Prevent another ice sprite spawner from being spawned in future jump shots
	ice_sprite_spawner_spawned = true
	# Receive signal for when ice sprite spawner reaches max height
	inst.spawner_max_height_reached.connect(on_spawner_max_height_reached)

func spawn_ice_sprite_spawner_boost():
	var inst = ice_sprite_spawner_boost.instantiate()
	level.add_child.call_deferred(inst)
	await inst.tree_entered
	inst.global_position = arm_tip_pt.global_position

func spawn_snownado():
	if snownado_inst != null:
		return
	snownado_inst = snownado.instantiate()
	snownado_pivot.add_child.call_deferred(snownado_inst)
	await snownado_inst.tree_entered
	snownado_inst.global_position = arm_tip_pt.global_position
	# Wait until the tornado forms, then allow it to orbit
	await get_tree().create_timer(1.0).timeout
	snownado_orbiting = true
	#var snownado_anim_player = snownado_inst.find_child("AnimationPlayer")
	#snownado_anim_player.play("RotateStationary")

func snownado_orbit(delta):
	if not snownado_orbiting:
		return
	snownado_pivot.rotate_y(-delta / 5.0)

func on_spawner_max_height_reached():
	# Set flag so that RegenShards triggers JumpShot
	spawner_max_height_reached = true
	# Force RegenShards to be chosen on next arm attack
	regen_shards_forced = true

func spawner_explode():
	if not (spawner_max_height_reached and not spawner_exploded):
		return
	ice_sprite_spawner_inst_visuals.get_parent().explode()
	# If the arm touches the spawner again, on_spawner_explode isn't called again
	spawner_exploded = true
	blizzard_center = self
	target = icon
	# Switch to dark gradients
	sky_top_gradient = sky_top_gradient_dark
	sky_horizon_gradient = sky_horizon_gradient_dark
	# Darken the environment light source (the sun)
	env_sun.light_energy = 0.1
	# Increase min fog thickness
	min_fog_density = min_fog_density_dark
	# Switch to dark blizzard light color
	blizzard_light_color = blizzard_light_color_dark
	# Switch to dark snowflake light color
	snowflake_light.light_color = snowflake_light_color_dark
	snowflake_sprite.get_surface_override_material(0).emission = snowflake_sprite_color_dark
	snowflake_glow.modulate = snowflake_glow_color_dark
