extends Node3D

@export var tiempo_activas: float = 5.0
@export var tiempo_inactivas: float = 3.0
@export var empiezan_activas: bool = true

var _timer: Timer
var _activas: bool

func _ready() -> void:
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_on_timer_timeout)
	add_child(_timer)

	_aplicar_estado(empiezan_activas)
	# Solo el servidor lleva el reloj
	if multiplayer.is_server():
		_timer.start(tiempo_activas if empiezan_activas else tiempo_inactivas)

func _on_timer_timeout() -> void:
	_cambiar_estado.rpc(not _activas)
	_timer.start(tiempo_activas if _activas else tiempo_inactivas)

@rpc("authority", "call_local", "reliable")
func _cambiar_estado(activas: bool) -> void:
	_aplicar_estado(activas)

func _aplicar_estado(activas: bool) -> void:
	_activas = activas
	for hijo in get_children():
		if not hijo is Node3D:
			continue  # salta el Timer u otros nodos que no son rampas
		var rampa: Node3D = hijo
		rampa.visible = activas
		# Desactiva colisiones y zonas de boost de esa rampa
		for shape in rampa.find_children("*", "CollisionShape3D", true, false):
			(shape as CollisionShape3D).set_deferred("disabled", not activas)
