extends CharacterBody2D
class_name Boss

signal hp_changed(current_hp: int, max_hp: int)
signal died
signal phase_changed(new_phase: int)
signal phase_transition_started(new_phase: int)
signal phase_transition_finished(new_phase: int)

const TELEGRAPH_TIME: float = 0.30
const SCREEN_MARGIN: float = 24.0

@export var top_offset: float = 36.0
@export var bottom_offset: float = 220.0

@export var base_speed: float = 400.0
@export var rage_speed: float = 900.0
@export var rage_duration: float = 2.0

var rage_left: float = 0.0

const RETARGET_MIN: float = 0.7
const RETARGET_MAX: float = 1.6

const EDGE_DEADZONE: float = 64.0
const MIN_TARGET_DELTA_X: float = 80.0
const MIN_TARGET_DELTA_Y: float = 48.0
const DIR_LOCK_TIME: float = 0.25
const ARRIVE_EPS: float = 14.0
const ACCEL_X: float = 1400.0
const ACCEL_Y: float = 1400.0

const PAUSE_MIN: float = 0.30
const PAUSE_MAX: float = 0.70
const PAUSE_DECEL: float = 1800.0

const BLINK_DIST_MIN_X: float = 180.0
const BLINK_DIST_MAX_X: float = 400.0
const BLINK_DIST_MIN_Y: float = 110.0
const BLINK_DIST_MAX_Y: float = 300.0
const BLINK_COOLDOWN_MIN: float = 1.8
const BLINK_COOLDOWN_MAX: float = 3.6
const BLINK_CHANCE: float = 0.25

const BLINK_ANIM_NAME: String = "blink"

const BULLET_SCENE := preload("res://scenes/actors/EnemyBullet.tscn")
const FAN_BULLETS: int = 5
const FAN_SPREAD_DEG: float = 38.0

const FIREBALL_SCENE := preload("res://scenes/actors/BossFireball.tscn")

# PROBABILIDADES
const FIREBALL_PROB_PHASE1: float = 0.30
const FIREBALL_PROB_PHASE2: float = 0.10
const FAN_PROB_PHASE2: float      = 0.10
const HOMING_BURST_PROB_PHASE2: float = 0.15

var max_hp: int = 120
var hp: int = 120

@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var body_sprite: Node = $Body
@onready var shoot_timer: Timer = $ShootTimer
@onready var blink_timer: Timer = $BlinkTimer

# FX NODOS (los creamos por código)
var burst_particles: GPUParticles2D
var aura_particles: GPUParticles2D
var ring_sprite: Sprite2D

var dir: int = 1
var current_speed: float = 200.0
var target_x: float
var target_y: float
var _telegraph_path: String = "telegraph"

var _retarget_left: float = 0.0
var _dir_lock_left: float = 0.0
var _pause_left: float = 0.0

var _screen_left: float = 0.0
var _screen_right: float = 0.0
var _screen_top: float = 0.0
var _screen_bottom: float = 0.0
var _vert_min: float = 0.0
var _vert_max: float = 0.0

# FASES
var phase: int = 1
var in_phase_transition: bool = false
var player: Node2D = null


func set_player(p: Node2D) -> void:
	player = p


# ============================================================
#   EFECTOS DE DAÑO
# ============================================================

func _flash_damage() -> void:
	if body_sprite is AnimatedSprite2D:
		var spr := body_sprite as AnimatedSprite2D
		spr.modulate = Color(1, 0.2, 0.2)
		await get_tree().create_timer(0.15).timeout
		spr.modulate = Color(1,1,1)


func _shake_on_hit() -> void:
	for i in range(4):
		position.x += 10
		await get_tree().create_timer(0.03).timeout
		position.x -= 10
		await get_tree().create_timer(0.03).timeout


# ============================================================
#   TELEGRAPH
# ============================================================

func _ensure_telegraph_anim() -> void:
	var lib_key := "default"
	var lib: AnimationLibrary = null

	if anim_player.get_animation_library_list().is_empty():
		lib = AnimationLibrary.new()
		anim_player.add_animation_library(lib_key, lib)
	else:
		lib_key = anim_player.get_animation_library_list()[0]
		lib = anim_player.get_animation_library(lib_key)
		if lib == null:
			lib = AnimationLibrary.new()
			anim_player.add_animation_library(lib_key, lib)

	_telegraph_path = lib_key + "/telegraph"

	if lib.has_animation("telegraph"):
		return

	if body_sprite == null:
		push_error("Boss: Body no encontrado para crear 'telegraph'.")
		return

	var anim := Animation.new()
	anim.length = TELEGRAPH_TIME

	var t := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t, NodePath("Body:modulate"))
	anim.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE)

	anim.track_insert_key(t, 0.0, Color(1,1,1))
	anim.track_insert_key(t, TELEGRAPH_TIME * 0.5, Color(0,1,1))
	anim.track_insert_key(t, TELEGRAPH_TIME, Color(1,1,1))

	lib.add_animation("telegraph", anim)


# ============================================================
#   FX DE FASE (USANDO TUS PNG)
# ============================================================

func _create_phase_fx_nodes() -> void:
	if burst_particles == null:
		burst_particles = GPUParticles2D.new()
		burst_particles.name = "PhaseBurst"
		burst_particles.one_shot = true
		burst_particles.emitting = false
		add_child(burst_particles)

	if aura_particles == null:
		aura_particles = GPUParticles2D.new()
		aura_particles.name = "PhaseAura"
		aura_particles.one_shot = true
		aura_particles.emitting = false
		add_child(aura_particles)

	if ring_sprite == null:
		ring_sprite = Sprite2D.new()
		ring_sprite.name = "PhaseRing"
		ring_sprite.centered = true
		ring_sprite.position = Vector2.ZERO
		ring_sprite.visible = false
		add_child(ring_sprite)


func _configure_phase_fx() -> void:
	var burst_tex: Texture2D = load("res://assets/art/EnergyBust.png")
	var ring_tex: Texture2D  = load("res://assets/art/EnergyRing.png")
	var spark_tex: Texture2D = load("res://assets/art/Spark (2).png")

	if burst_particles:
		burst_particles.texture = burst_tex
		burst_particles.lifetime = 0.6
		burst_particles.amount = 80
		burst_particles.explosiveness = 1.0
		var mat_b := burst_particles.process_material
		if mat_b == null or not (mat_b is ParticleProcessMaterial):
			mat_b = ParticleProcessMaterial.new()
			burst_particles.process_material = mat_b
		var pm_b := mat_b as ParticleProcessMaterial
		pm_b.gravity = Vector3.ZERO
		pm_b.initial_velocity_min = 220.0
		pm_b.initial_velocity_max = 360.0
		pm_b.spread = 180.0
		pm_b.scale_min = 0.9
		pm_b.scale_max = 1.4
		pm_b.direction = Vector3(0, -1, 0)

	if aura_particles:
		aura_particles.texture = spark_tex
		aura_particles.lifetime = 0.8
		aura_particles.amount = 60
		aura_particles.explosiveness = 1.0
		var mat_a := aura_particles.process_material
		if mat_a == null or not (mat_a is ParticleProcessMaterial):
			mat_a = ParticleProcessMaterial.new()
			aura_particles.process_material = mat_a
		var pm_a := mat_a as ParticleProcessMaterial
		pm_a.gravity = Vector3.ZERO
		pm_a.initial_velocity_min = 80.0
		pm_a.initial_velocity_max = 160.0
		pm_a.spread = 360.0
		pm_a.scale_min = 0.6
		pm_a.scale_max = 1.1
		pm_a.direction = Vector3(0, -1, 0)

	if ring_sprite:
		ring_sprite.texture = ring_tex
		ring_sprite.modulate = Color(1.0, 0.5, 0.15, 1.0)
		ring_sprite.scale = Vector2.ONE
		ring_sprite.visible = false


# ============================================================

func _ready() -> void:
	_ensure_telegraph_anim()
	_create_phase_fx_nodes()
	_configure_phase_fx()

	var r := get_viewport().get_visible_rect()

	_screen_left   = r.position.x + SCREEN_MARGIN
	_screen_right  = r.position.x + r.size.x - SCREEN_MARGIN
	_screen_top    = r.position.y + SCREEN_MARGIN
	_screen_bottom = r.position.y + r.size.y - SCREEN_MARGIN

	_vert_min = max(top_offset + _screen_top, _screen_top + 8)
	_vert_max = min(_screen_top + bottom_offset, _screen_bottom - 8)

	if _vert_max < _vert_min + 16.0:
		_vert_max = _vert_min + 16.0

	if global_position.y < _vert_min:
		global_position.y = _vert_min
	if global_position.y > _vert_max:
		global_position.y = _vert_max

	if body_sprite is AnimatedSprite2D:
		(body_sprite as AnimatedSprite2D).play("fly")

	shoot_timer.timeout.connect(_on_shoot_timer)
	blink_timer.timeout.connect(_on_blink_timer)
	_reset_blink_timer()

	current_speed = base_speed
	_plan_new_move()
	_update_flip()


func _physics_process(delta: float) -> void:
	if in_phase_transition:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if rage_left > 0.0:
		rage_left -= delta
		current_speed = rage_speed
	else:
		current_speed = base_speed

	if _retarget_left > 0.0:
		_retarget_left -= delta
	if _dir_lock_left > 0.0:
		_dir_lock_left -= delta

	var to_target := Vector2(target_x - global_position.x, target_y - global_position.y)

	if to_target.length() <= ARRIVE_EPS and _pause_left <= 0.0 and _retarget_left <= 0.0:
		_pause_left = randf_range(PAUSE_MIN, PAUSE_MAX)

	if _pause_left > 0.0:
		_pause_left -= delta
		velocity.x = move_toward(velocity.x, 0.0, PAUSE_DECEL * delta)
		velocity.y = move_toward(velocity.y, 0.0, PAUSE_DECEL * delta)
		move_and_slide()
		if _pause_left <= 0.0:
			_plan_new_move()
		return

	var want_dir_x := 1 if target_x > global_position.x else -1
	if _dir_lock_left <= 0.0:
		dir = want_dir_x
		_update_flip()

	var desired_dir := to_target.normalized()
	var v_goal := desired_dir * current_speed

	velocity.x = move_toward(velocity.x, v_goal.x, ACCEL_X * delta)
	velocity.y = move_toward(velocity.y, v_goal.y, ACCEL_Y * delta)

	move_and_slide()

	if global_position.x < _screen_left:
		global_position.x = _screen_left
		_bounce_recover_x(true)
	elif global_position.x > _screen_right:
		global_position.x = _screen_right
		_bounce_recover_x(false)

	if global_position.y < _vert_min:
		global_position.y = _vert_min
		_bounce_recover_y(false)
	elif global_position.y > _vert_max:
		global_position.y = _vert_max
		_bounce_recover_y(true)


# ============================================================

func _plan_new_move() -> void:
	var safe_left := _screen_left + EDGE_DEADZONE
	var safe_right := _screen_right - EDGE_DEADZONE

	for i in range(8):
		var nx := randf_range(safe_left, safe_right)
		var ny := randf_range(_vert_min, _vert_max)
		if abs(nx - global_position.x) >= MIN_TARGET_DELTA_X and abs(ny - global_position.y) >= MIN_TARGET_DELTA_Y:
			target_x = nx
			target_y = ny
			break

	_retarget_left = randf_range(RETARGET_MIN, RETARGET_MAX)
	_dir_lock_left = DIR_LOCK_TIME


func _bounce_recover_x(inside_right: bool) -> void:
	var safe_left := _screen_left + EDGE_DEADZONE
	var safe_right := _screen_right - EDGE_DEADZONE
	target_x = safe_right if inside_right else safe_left

	dir = 1 if inside_right else -1
	_update_flip()

	_retarget_left = randf_range(RETARGET_MIN * 0.6, RETARGET_MAX * 0.9)


func _bounce_recover_y(down: bool) -> void:
	target_y = (_vert_max - 24.0) if down else (_vert_min + 24.0)
	_retarget_left = randf_range(RETARGET_MIN * 0.6, RETARGET_MAX * 0.9)


func _update_flip() -> void:
	if body_sprite is AnimatedSprite2D:
		(body_sprite as AnimatedSprite2D).flip_h = (dir == -1)
	elif body_sprite is Sprite2D:
		(body_sprite as Sprite2D).flip_h = (dir == -1)


# ============================================================
#   BLINK
# ============================================================

func _on_blink_timer() -> void:
	if in_phase_transition:
		return

	if randf() >= BLINK_CHANCE:
		_reset_blink_timer()
		return

	if body_sprite is AnimatedSprite2D:
		var spr := body_sprite as AnimatedSprite2D
		if spr.sprite_frames and spr.sprite_frames.has_animation(BLINK_ANIM_NAME):
			spr.sprite_frames.set_animation_loop(BLINK_ANIM_NAME, false)
			spr.play(BLINK_ANIM_NAME)

	await get_tree().create_timer(TELEGRAPH_TIME).timeout

	var dx := randf_range(BLINK_DIST_MIN_X, BLINK_DIST_MAX_X) * float(dir)
	var dy := randf_range(BLINK_DIST_MIN_Y, BLINK_DIST_MAX_Y) * (1 if randf() < 0.5 else -1)

	global_position = Vector2(
		clampf(global_position.x + dx, _screen_left, _screen_right),
		clampf(global_position.y + dy, _vert_min, _vert_max)
	)

	if body_sprite is AnimatedSprite2D:
		(body_sprite as AnimatedSprite2D).play("fly")

	_reset_blink_timer()
	_plan_new_move()


func _reset_blink_timer() -> void:
	blink_timer.wait_time = randf_range(BLINK_COOLDOWN_MIN, BLINK_COOLDOWN_MAX)
	blink_timer.start()


# ============================================================
#   ATAQUES
# ============================================================

func _on_shoot_timer() -> void:
	if in_phase_transition:
		return

	anim_player.play(_telegraph_path)
	await anim_player.animation_finished

	if phase == 1:
		if randf() < FIREBALL_PROB_PHASE1:
			_shoot_fireball()
		else:
			_shoot_fan_down()
		return

	if phase == 2:
		var r := randf()

		if r < HOMING_BURST_PROB_PHASE2:
			_shoot_homing_burst()
		elif r < HOMING_BURST_PROB_PHASE2 + FIREBALL_PROB_PHASE2:
			_shoot_fireball()
		elif r < HOMING_BURST_PROB_PHASE2 + FIREBALL_PROB_PHASE2 + FAN_PROB_PHASE2:
			_shoot_fan_down()
		else:
			# solo telegraph
			pass
		return


func _shoot_fan_down() -> void:
	var base := Vector2(0, 1)
	var half := FAN_SPREAD_DEG * 0.5

	for i in range(FAN_BULLETS):
		var t := float(i) / float(FAN_BULLETS - 1)
		var ang := lerpf(-half, half, t)
		var d := base.rotated(deg_to_rad(ang))

		var b = BULLET_SCENE.instantiate()
		b.global_position = global_position + Vector2(0, 10)

		if b.has_method("set_direction"):
			b.set_direction(d)
		elif "dir" in b:
			b.dir = d

		get_tree().current_scene.add_child(b)


func _shoot_fireball() -> void:
	if FIREBALL_SCENE == null:
		return

	var fb = FIREBALL_SCENE.instantiate()

	if fb is Node2D:
		fb.global_position = global_position + Vector2(0, 20)

		if fb.has_method("set_direction"):
			fb.set_direction(Vector2.DOWN)
		elif "direction" in fb:
			fb.direction = Vector2.DOWN

	get_tree().current_scene.add_child(fb)


func _shoot_homing_burst() -> void:
	if player == null:
		_shoot_fan_down()
		return

	var shots := randi_range(1, 3)

	for i in range(shots):
		var dir_vec := (player.global_position - global_position).normalized()
		var b = BULLET_SCENE.instantiate()
		b.global_position = global_position + dir_vec * float(10 + i * 6)

		if b.has_method("set_direction"):
			b.set_direction(dir_vec)
		elif "dir" in b:
			b.dir = dir_vec

		get_tree().current_scene.add_child(b)


# ============================================================
#   FASE 2: TRANSICIÓN (INMUNE + FX + PAUSA MUNDO)
# ============================================================

func _enter_phase_2() -> void:
	if phase >= 2:
		return

	phase = 2
	in_phase_transition = true
	print(">>> BOSS ENTRA A FASE 2 <<<")
	emit_signal("phase_changed", phase)
	emit_signal("phase_transition_started", phase)

	shoot_timer.stop()
	blink_timer.stop()

	await _play_phase_2_transition()

	in_phase_transition = false
	emit_signal("phase_transition_finished", phase)

	_reset_blink_timer()
	shoot_timer.start()


func _play_phase_2_transition() -> void:
	if not (body_sprite is AnimatedSprite2D):
		await get_tree().create_timer(0.7).timeout
		return

	var spr := body_sprite as AnimatedSprite2D
	spr.stop()

	var original_scale := spr.scale
	var original_modulate := spr.modulate

	# FX agresivos
	if burst_particles:
		burst_particles.emitting = false
		burst_particles.restart()
		burst_particles.emitting = true

	if aura_particles:
		aura_particles.emitting = false
		aura_particles.restart()
		aura_particles.emitting = true

	if ring_sprite:
		ring_sprite.visible = true
		ring_sprite.scale = Vector2(0.4, 0.4)
		ring_sprite.modulate = Color(1.0, 0.5, 0.15, 1.0)
		var tw_ring := create_tween()
		tw_ring.tween_property(ring_sprite, "scale", Vector2(2.2, 2.2), 0.35)
		tw_ring.tween_property(ring_sprite, "modulate:a", 0.0, 0.25)
		await tw_ring.finished
		ring_sprite.visible = false

	var tween := create_tween()

	tween.tween_property(spr, "modulate", Color(1, 0.3, 0.3), 0.16)
	tween.tween_property(spr, "modulate", Color(0.6, 0.2, 1.0), 0.22)
	tween.tween_property(spr, "scale", original_scale * 1.25, 0.18)
	tween.tween_property(spr, "scale", original_scale * 1.10, 0.12)
	tween.tween_property(spr, "modulate", Color(1, 1, 1), 0.20)
	tween.tween_property(spr, "scale", original_scale, 0.10)

	# Temblor lento pero agresivo
	for i in range(10):
		position.x += 7
		position.y -= 3
		await get_tree().create_timer(0.03).timeout
		position.x -= 7
		position.y += 3
		await get_tree().create_timer(0.03).timeout

	await tween.finished

	# Apagamos las sparks al final (no se quedan pegadas)
	if aura_particles:
		aura_particles.emitting = false

	spr.modulate = original_modulate
	spr.scale = original_scale
	spr.play("fly")


# ============================================================
#   DAÑO (INMUNE EN TRANSICIÓN + FASE 2 AL 65%)
# ============================================================

func apply_damage(amount: int) -> void:
	if amount <= 0:
		return
	if hp <= 0:
		return
	if in_phase_transition:
		return  # inmune durante la transición

	hp -= amount
	if hp < 0:
		hp = 0

	_flash_damage()
	_shake_on_hit()

	rage_left = rage_duration

	emit_signal("hp_changed", hp, max_hp)

	var threshold := int(max_hp * 0.65) # 65%
	if phase == 1 and hp <= threshold and hp > 0:
		await _enter_phase_2()

	if hp <= 0:
		_die()


func _die() -> void:
	emit_signal("died")
	queue_free()
