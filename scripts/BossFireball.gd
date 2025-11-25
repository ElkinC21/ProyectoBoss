extends Area2D
class_name BossFireball

@export var speed: float = 400.0
@export var direction: Vector2 = Vector2.DOWN

@export var flame_scene: PackedScene = preload("res://scenes/actors/GroundFlame.tscn")

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	if anim:
		anim.play("fireball")  
	monitoring = true
	monitorable = true

func set_direction(dir: Vector2) -> void:
	direction = dir.normalized()

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

	
	var rect := get_viewport_rect()
	if not rect.grow(64).has_point(global_position):
		queue_free()

func _on_body_entered(body: Node) -> void:
	
	if body is StaticBody2D or body is TileMap:
		_spawn_flame_on_ground()
		queue_free()
		return


	if body.is_in_group("Player"):
		if body.has_method("apply_hit"):
			body.apply_hit(1) 
		_spawn_flame_on_ground()
		queue_free()

func _spawn_flame_on_ground() -> void:
	if flame_scene == null:
		return

	var flame := flame_scene.instantiate()

	flame.global_position = global_position
	get_tree().current_scene.add_child(flame)
