extends Area2D
class_name EnemyBullet

@export var speed: float = 420.0
var dir: Vector2 = Vector2.DOWN

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	if anim:
		anim.play("flame")  

func set_direction(d: Vector2) -> void:
	dir = d.normalized()
	rotation = dir.angle() + deg_to_rad(90)  

func _physics_process(delta: float) -> void:
	position += dir * speed * delta

	var rect := get_viewport_rect()
	if not rect.has_point(global_position):
		queue_free()

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("Player"):
		if body.has_method("apply_hit"):
			body.apply_hit(1)
		queue_free()
