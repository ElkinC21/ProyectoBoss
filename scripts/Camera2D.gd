extends Camera2D

# Tiempo actual de shake
var _shake_time: float = 0.0
# Duración total
var _shake_duration: float = 0.0
# Intensidad base
var _shake_intensity: float = 0.0

# Offset original de la cámara
var _base_offset: Vector2

func _ready() -> void:
	# Guardamos offset base
	_base_offset = offset

	# Forzamos a que ESTA cámara sea la actual
	make_current()

	# Opcional: asegúrate de que siempre procese
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if _shake_time > 0.0:
		_shake_time -= delta

		# porcentaje restante del shake
		var t := _shake_time / _shake_duration

		# baja la intensidad a medida que termina
		var current_intensity := _shake_intensity * t

		offset = _base_offset + Vector2(
			randf_range(-1, 1) * current_intensity,
			randf_range(-1, 1) * current_intensity
		)
	else:
		# volver al offset original
		offset = _base_offset


func start_shake(intensity: float = 12.0, duration: float = 0.20) -> void:
	_shake_intensity = intensity
	_shake_duration = duration
	_shake_time = duration
