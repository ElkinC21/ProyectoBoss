extends Area2D
class_name Bullet

var speed := 600.0
var direction := Vector2.RIGHT

func set_direction(dir: Vector2) -> void:
	direction = dir.normalized()

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

func _on_body_entered(body: Node) -> void:
	
	if body is Boss:
		if body.has_method("apply_damage"):
			body.apply_damage(1)  
		queue_free()
