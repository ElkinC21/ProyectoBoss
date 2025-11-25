extends Area2D
class_name GroundFlame

@export var duration: float = 6.0
@export var damage_on_enter: int = 1

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var life_timer: Timer = $LifeTimer

func _ready() -> void:
	if anim:
		anim.play("flame")  

	monitoring = true
	monitorable = true

	if life_timer:
		life_timer.wait_time = duration
		life_timer.one_shot = true
		life_timer.timeout.connect(_on_life_timeout)
		life_timer.start()
	else:
	
		await get_tree().create_timer(duration).timeout
		queue_free()

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("Player"):
		if body.has_method("apply_hit"):
			body.apply_hit(damage_on_enter)

func _on_life_timeout() -> void:
	queue_free()
