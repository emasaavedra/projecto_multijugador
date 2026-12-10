extends Node3D

## Modelo y animación del gato. El movimiento lo maneja el jugador (car.gd).

## Multiplica la velocidad de la animación "Correr" (1.0 = velocidad original del modelo).
@export var velocidad_animacion: float = 2.2
@export var velocidad_animacion_min: float = 1.0
@export var velocidad_animacion_max: float = 3.5
## Lado más largo de los modelos de otros personajes (mismo tamaño que el gato original)
@export var tamano_personaje: float = 1.0
## Altura del saltito para los personajes que no traen animación
@export var altura_saltito: float = 0.06

@onready var animador: AnimationPlayer = _buscar_animador()

## Animación que se reproduce al correr (depende del personaje elegido)
var animacion: String = "Correr"
var _modelo: Node3D
var _modelo_base: Transform3D
var _tiempo_saltito: float = 0.0


func _ready() -> void:
	_modelo = get_node_or_null("Modelo") as Node3D
	if _modelo:
		_modelo_base = _modelo.transform


func _buscar_animador() -> AnimationPlayer:
	# Busca el AnimationPlayer que trae el modelo importado,
	# sin depender de la ruta exacta que genere el importador de Godot.
	var nodo := find_child("AnimationPlayer", true, false)
	return nodo as AnimationPlayer


## Cambia el modelo por el del personaje elegido en el lobby (ver Personajes.LISTA)
func usar_personaje(indice: int) -> void:
	var datos: Dictionary = Personajes.obtener(indice)
	animacion = datos.animacion
	if datos.escena == "":
		return
	var viejo: Node = get_node_or_null("Modelo")
	if viejo:
		remove_child(viejo)
		viejo.queue_free()
	_modelo = (load(datos.escena) as PackedScene).instantiate()
	_modelo.name = "Modelo"
	add_child(_modelo)
	Personajes.ocultar_mallas(_modelo, datos.ocultar)
	# Los modelos miran hacia +Z: se deshace la rotación de este nodo para que miren hacia adelante
	Personajes.normalizar(_modelo, tamano_personaje, transform.basis.orthonormalized().inverse())
	_modelo_base = _modelo.transform
	animador = _buscar_animador()
	Personajes.animacion_en_loop(animador, animacion)


func _actualizar_animacion(velocidad_actual: float, velocidad_maxima: float) -> void:
	var corriendo: bool = abs(velocidad_actual) > 0.3
	if animador == null or not animador.has_animation(animacion):
		_saltito(corriendo, velocidad_actual)
		return
	if corriendo:
		if not animador.is_playing() or animador.current_animation != animacion:
			animador.play(animacion)
		var proporcion: float = abs(velocidad_actual) / velocidad_maxima
		animador.speed_scale = clamp(proporcion * velocidad_animacion,
				velocidad_animacion_min, velocidad_animacion_max)
	else:
		animador.stop()


## Para modelos sin animación: da saltitos al avanzar
func _saltito(corriendo: bool, velocidad_actual: float) -> void:
	if not _modelo:
		return
	if not corriendo:
		_tiempo_saltito = 0.0
		_modelo.transform = _modelo_base
		return
	_tiempo_saltito += get_process_delta_time() * clampf(abs(velocidad_actual) * 0.6, 4.0, 14.0)
	_modelo.transform = _modelo_base.translated(Vector3.UP * absf(sin(_tiempo_saltito)) * altura_saltito)
