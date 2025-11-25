extends Node2D
class_name MovingPlatform

@export var speed: float = 100.0
var direction: int = -1

@onready var body: StaticBody2D = $StaticBody2D

func _ready() -> void:
	# Aseguramos colisión con el player (que tiene mask 1)
	body.collision_layer = 1
	body.collision_mask = 0

func _process(delta: float) -> void:
	position.x += speed * direction * delta

	var screen_w := get_viewport().get_visible_rect().size.x
	if position.x < -300.0 or position.x > screen_w + 300.0:
		queue_free()
