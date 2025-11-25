extends Node

@onready var arena: Node       = preload("res://scenes/world/Arena.tscn").instantiate()
@onready var player: Node      = preload("res://scenes/actors/Player.tscn").instantiate()
@onready var boss: Node        = preload("res://scenes/actors/Boss.tscn").instantiate()
@onready var hud: CanvasLayer  = load("res://scripts/HUD.gd").new()

var PlatformScene := preload("res://scenes/actors/MovingPlatform.tscn")
var platform_timer: Timer

var _fight_time: float = 0.0
var _fight_running: bool = true
var _is_paused: bool = false


func _ready() -> void:
	randomize()

	# Este nodo SIEMPRE procesa para manejar pausa y lógica global
	process_mode = Node.PROCESS_MODE_ALWAYS

	add_child(arena)
	add_child(player)
	add_child(boss)
	add_child(hud)

	arena.process_mode  = Node.PROCESS_MODE_PAUSABLE
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	boss.process_mode   = Node.PROCESS_MODE_PAUSABLE
	hud.process_mode    = Node.PROCESS_MODE_WHEN_PAUSED

	if player.has_method("set_start_pos"):
		player.set_start_pos(Vector2(200, 400))

	boss.position = Vector2(900, 50)

	if boss.has_method("set_player"):
		boss.set_player(player)

	set_process(true)

	# Boss ↔ HUD
	if boss.has_signal("hp_changed"):
		boss.hp_changed.connect(_on_boss_hp_changed)
	if boss.has_signal("died"):
		boss.died.connect(_on_boss_died)
	if boss.has_signal("phase_changed"):
		boss.phase_changed.connect(_on_boss_phase_changed)
	if boss.has_signal("phase_transition_started"):
		boss.phase_transition_started.connect(_on_boss_phase_transition_started)
	if boss.has_signal("phase_transition_finished"):
		boss.phase_transition_finished.connect(_on_boss_phase_transition_finished)

	if hud.has_method("set_boss_hp_ratio"):
		hud.set_boss_hp_ratio(1.0)

	# Player ↔ HUD
	if player.has_signal("life_changed"):
		player.life_changed.connect(_on_player_life_changed)
	if player.has_signal("died"):
		player.died.connect(_on_player_died)

	if hud.has_method("set_player_lives"):
		hud.set_player_lives(player.lives)

	# Timer de plataformas
	platform_timer = Timer.new()
	platform_timer.wait_time = 3.0
	platform_timer.autostart = true
	platform_timer.one_shot = false
	platform_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(platform_timer)
	platform_timer.timeout.connect(_spawn_platform_left_or_right)


func _process(delta: float) -> void:
	if not _fight_running or _is_paused:
		return

	_fight_time += delta
	if hud.has_method("set_timer_seconds"):
		hud.set_timer_seconds(int(_fight_time))


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()


func _toggle_pause() -> void:
	# NO usar este pause mientras hay transición de fase
	if _fight_running and not boss.in_phase_transition:
		_is_paused = not _is_paused
		get_tree().paused = _is_paused

		if hud.has_method("set_paused"):
			hud.set_paused(_is_paused)


func _on_boss_hp_changed(current: int, max_hp: int) -> void:
	if hud.has_method("set_boss_hp_ratio"):
		hud.set_boss_hp_ratio(float(current) / float(max_hp))


func _on_player_life_changed(lives: int) -> void:
	if hud.has_method("set_player_lives"):
		hud.set_player_lives(lives)


func _on_boss_died() -> void:
	_fight_running = false
	print("Boss derrotado - ¡Victoria!")


func _on_player_died() -> void:
	_fight_running = false
	print("Jugador derrotado - Game Over")


func _on_boss_phase_changed(new_phase: int) -> void:
	# Si quisieras otros cambios de HUD por fase, aquí.
	print("Fase del boss:", new_phase)


func _on_boss_phase_transition_started(phase: int) -> void:
	# Pausamos TODO el juego excepto Boss y HUD
	boss.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	if platform_timer:
		platform_timer.stop()

	_is_paused = true
	get_tree().paused = true

	# Mostramos banner de fase
	if hud.has_method("show_phase_banner"):
		hud.show_phase_banner(phase)


func _on_boss_phase_transition_finished(phase: int) -> void:
	# Reanudar juego luego de la transición
	get_tree().paused = false
	_is_paused = false

	boss.process_mode = Node.PROCESS_MODE_PAUSABLE

	if platform_timer:
		platform_timer.start()


# ============================================================
#   PLATAFORMAS
# ============================================================

func _spawn_platform_left_or_right() -> void:
	var view := get_viewport().get_visible_rect()
	var p = PlatformScene.instantiate()

	var PLATFORM_LAYERS := [
		640.0, 640.0, 640.0,  # más bajos, más probables
		600.0, 600.0,
		560.0, 560.0,
		520.0,
		480.0
	]

	var y: float = PLATFORM_LAYERS.pick_random()

	var side := randi() % 2

	if side == 0:
		p.position = Vector2(view.size.x + 260.0, y)
		p.direction = -1
	else:
		p.position = Vector2(-260.0, y)
		p.direction = 1

	p.speed = randf_range(60.0, 100.0)

	arena.add_child(p)
