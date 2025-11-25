extends CharacterBody2D
class_name Player

signal life_changed(lives: int)
signal died

const SPEED := 220.0
const GRAV := 1400.0
const JUMP_VELOCITY := -500.0
const COYOTE_TIME := 0.10    
const JUMP_BUFFER := 0.10
var coyote_left := 0.0
var buffer_left := 0.0
var jumped_from_rest := false

const DASH_SPEED := 520.0
const DASH_TIME := 0.22
const DASH_COOLDOWN := 0.40
const IFRAME_TIME := 0.22

var dash_left := 0.0
var dash_cd_left := 0.0
var i_frame_left := 0.0

const BULLET_SCENE := preload("res://scenes/actors/Bullet.tscn")
const SHOOT_KNOCKBACK_X := 0.0

const DEFAULT_SHOOT_VERTICAL := true 

@onready var anim    : AnimatedSprite2D = $Anim
@onready var muzzle  : Marker2D         = $Muzzle
@onready var shoot_cd: Timer            = $ShootCD

var facing := 1

const MOVE_EPS := 10.0
const RUN_EPS  := 20.0
const JUMP_TAKEOFF_LOCK := 0.08
var jump_takeoff_left := 0.0

var max_lives := 3
var lives := 3

func set_start_pos(p: Vector2) -> void:
	global_position = p

func _physics_process(delta: float) -> void:
	if coyote_left       > 0.0: coyote_left       = max(coyote_left - delta, 0.0)
	if buffer_left       > 0.0: buffer_left       = max(buffer_left - delta, 0.0)
	if dash_left         > 0.0: dash_left         = max(dash_left   - delta, 0.0)
	if dash_cd_left      > 0.0: dash_cd_left      = max(dash_cd_left- delta, 0.0)
	if i_frame_left      > 0.0: i_frame_left      = max(i_frame_left- delta, 0.0)
	if jump_takeoff_left > 0.0: jump_takeoff_left = max(jump_takeoff_left - delta, 0.0)

	var dir := Input.get_axis("move_left", "move_right")

	if dir != 0.0 and dash_left <= 0.0:
		facing = sign(dir)
		anim.flip_h = (facing == -1)

	if dash_left <= 0.0:
		velocity.x = dir * SPEED
	else:
		velocity.x = facing * DASH_SPEED
		velocity.y = lerp(velocity.y, 0.0, 0.25)

	if Input.is_action_just_pressed("jump"):
		buffer_left = JUMP_BUFFER

	if is_on_floor():
		coyote_left = COYOTE_TIME

	if buffer_left > 0.0 and (is_on_floor() or coyote_left > 0.0) and dash_left <= 0.0:
		_do_jump()
		buffer_left = 0.0
		coyote_left = 0.0

	if Input.is_action_just_pressed("dash"):
		_try_dash()

	if dash_left <= 0.0 and not is_on_floor():
		velocity.y += GRAV * delta

	move_and_slide()
	_update_anim()

	if Input.is_action_just_pressed("shoot"):
		_try_shoot()

func _do_jump() -> void:
	jumped_from_rest = abs(velocity.x) < MOVE_EPS
	velocity.y = JUMP_VELOCITY

	if jumped_from_rest:
		anim.play("jump")
	else:
		anim.play("jumprun")
	jump_takeoff_left = JUMP_TAKEOFF_LOCK

func _try_dash() -> void:
	if dash_left > 0.0 or dash_cd_left > 0.0:
		return

	var move_sign := Input.get_axis("move_left", "move_right")
	if move_sign != 0.0:
		facing = sign(move_sign)
		anim.flip_h = (facing == -1)

	dash_left = DASH_TIME
	dash_cd_left = DASH_COOLDOWN
	i_frame_left = IFRAME_TIME

func _update_anim() -> void:
	if jump_takeoff_left > 0.0:
		return

	if dash_left > 0.0:
		if anim.animation != "run":
			anim.play("run")
		return

	if not is_on_floor():
		if jumped_from_rest and abs(velocity.x) < RUN_EPS:
			if anim.animation != "jump":
				anim.play("jump")
		else:
			if anim.animation != "jumprun":
				anim.play("jumprun")
		return

	jumped_from_rest = false
	if abs(velocity.x) > MOVE_EPS:
		if anim.animation != "run":
			anim.play("run")
	else:
		if anim.animation != "idle":
			anim.play("idle")

func _try_shoot() -> void:
	if not shoot_cd.is_stopped():
		return
	shoot_cd.start()

	var b: Node2D = BULLET_SCENE.instantiate()
	b.global_position = muzzle.global_position

	var bullet_dir: Vector2
	if DEFAULT_SHOOT_VERTICAL:
		bullet_dir = Vector2.UP
	else:
		bullet_dir = Vector2(facing, 0)

	if b.has_method("set_direction"):
		b.set_direction(bullet_dir)
	elif "direction" in b:
		b.direction = bullet_dir

	get_tree().current_scene.add_child(b)

	velocity.x -= bullet_dir.x * SHOOT_KNOCKBACK_X

func is_invulnerable() -> bool:
	return i_frame_left > 0.0

func apply_hit(amount: int = 1) -> void:
	if amount <= 0:
		return
	if is_invulnerable():
		return

	lives -= amount
	if lives < 0:
		lives = 0

	i_frame_left = IFRAME_TIME

	# 🔥 Shake de cámara al recibir daño
	var cam := get_tree().get_first_node_in_group("camera_shake")
	if cam and cam.has_method("start_shake"):
		# Puedes tunear estos valores
		cam.start_shake(14.0, 0.20)

	emit_signal("life_changed", lives)

	if lives <= 0:
		emit_signal("died")

func get_lives() -> int:
	return lives
