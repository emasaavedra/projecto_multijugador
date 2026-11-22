extends Node

## Música de fondo. Cambia sola según la escena actual, con un fundido entre
## canciones. Si la escena nueva usa la misma canción, sigue sonando sin cortarse
## (así el menú, el lobby y los créditos comparten música continua).
## Para cambiar qué suena dónde, editar ESCENAS_CARRERA o las canciones.

const CANCION_MENU: AudioStream = preload("res://Musica/Redline_Symphony.mp3")
const CANCION_CARRERA: AudioStream = preload("res://Musica/Drift_Around_The_Hairpin.mp3")

## Escenas que usan la música de carrera; todas las demás usan la del menú
const ESCENAS_CARRERA: Array[String] = [
	"res://pistas/alameda/main_alameda.tscn",
	"res://scenes/main.tscn",
]

const VOLUMEN_DB: float = -8.0
const SILENCIO_DB: float = -40.0
const DURACION_FUNDIDO: float = 0.8

var _reproductor: AudioStreamPlayer
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # que siga sonando si el juego se pausa
	_reproductor = AudioStreamPlayer.new()
	_reproductor.volume_db = VOLUMEN_DB
	add_child(_reproductor)
	for cancion: AudioStream in [CANCION_MENU, CANCION_CARRERA]:
		if cancion is AudioStreamMP3:
			(cancion as AudioStreamMP3).loop = true
	get_tree().scene_changed.connect(_al_cambiar_escena)
	_al_cambiar_escena.call_deferred()


func _al_cambiar_escena() -> void:
	var escena: Node = get_tree().current_scene
	if escena == null:
		return
	var cancion: AudioStream = CANCION_CARRERA if escena.scene_file_path in ESCENAS_CARRERA else CANCION_MENU
	reproducir(cancion)


## Cambia a otra canción con fundido. No hace nada si ya está sonando esa.
func reproducir(cancion: AudioStream) -> void:
	if _reproductor.stream == cancion and _reproductor.playing:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if _reproductor.playing:
		_tween.tween_property(_reproductor, "volume_db", SILENCIO_DB, DURACION_FUNDIDO)
	_tween.tween_callback(func() -> void:
		_reproductor.stream = cancion
		_reproductor.volume_db = SILENCIO_DB
		_reproductor.play())
	_tween.tween_property(_reproductor, "volume_db", VOLUMEN_DB, DURACION_FUNDIDO)


func detener() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_reproductor, "volume_db", SILENCIO_DB, DURACION_FUNDIDO)
	_tween.tween_callback(_reproductor.stop)
