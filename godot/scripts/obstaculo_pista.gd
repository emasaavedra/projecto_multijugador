class_name ObstaculoPista
extends Area3D

## Obstáculo que aparece de repente en la pista:
## - GATO: un par de gatos que cruzan la pista de lado a lado.
## - ESTAMBRE: una pelota de estambre que rueda en contra de los jugadores.
## Se mueve sobre el recorrido (Path3D) de la pista. Cada peer calcula el movimiento
## por su cuenta con los mismos datos; solo el servidor detecta los choques.

enum Tipo { GATO, ESTAMBRE }

const MODELO_GATO: PackedScene = preload("res://cata/gato obstaculo.glb")
const MODELO_ESTAMBRE: PackedScene = preload("res://cata/bola_estambre.glb")
const ANCHO_GATOS: float = 2.6
const RADIO_ESTAMBRE: float = 0.8

var tipo: Tipo = Tipo.ESTAMBRE
var _recorrido: Path3D
var _offset_inicio: float
var _offset_fin: float
var _lateral_inicio: float
var _lateral_fin: float
var _duracion: float = 4.0
var _tiempo: float = 0.0
## Nodo que gira para que la pelota ruede
var _rodante: Node3D


## offset = distancia a lo largo de la pista; lateral = distancia hacia el costado desde el centro
func configurar(nuevo_tipo: Tipo, recorrido: Path3D, offset_inicio: float, offset_fin: float,
		lateral_inicio: float, lateral_fin: float, duracion: float) -> void:
	tipo = nuevo_tipo
	_recorrido = recorrido
	_offset_inicio = offset_inicio
	_offset_fin = offset_fin
	_lateral_inicio = lateral_inicio
	_lateral_fin = lateral_fin
	_duracion = duracion


func _ready() -> void:
	var forma: CollisionShape3D = CollisionShape3D.new()
	add_child(forma)
	if tipo == Tipo.GATO:
		var caja: BoxShape3D = BoxShape3D.new()
		caja.size = Vector3(ANCHO_GATOS, 2.0, 1.2)
		forma.shape = caja
		forma.position.y = 1.0
		var modelo: Node3D = MODELO_GATO.instantiate()
		add_child(modelo)
		Personajes.normalizar(modelo, ANCHO_GATOS)
		var animador: AnimationPlayer = modelo.find_child("AnimationPlayer", true, false)
		if animador and animador.get_animation_list().size() > 0:
			var nombre_anim: StringName = animador.get_animation_list()[0]
			Personajes.animacion_en_loop(animador, nombre_anim)
			animador.play(nombre_anim)
	else:
		var esfera: SphereShape3D = SphereShape3D.new()
		esfera.radius = RADIO_ESTAMBRE
		forma.shape = esfera
		forma.position.y = RADIO_ESTAMBRE
		_rodante = Node3D.new()
		_rodante.position.y = RADIO_ESTAMBRE
		add_child(_rodante)
		var modelo: Node3D = MODELO_ESTAMBRE.instantiate()
		_rodante.add_child(modelo)
		Personajes.normalizar(modelo, RADIO_ESTAMBRE * 2.0)
		# Centro de la pelota en el centro del nodo que gira
		modelo.position.y -= RADIO_ESTAMBRE
	if multiplayer.is_server():
		body_entered.connect(_on_body_entered)
	global_position = _posicion(0.0)


func _physics_process(delta: float) -> void:
	if not _recorrido:
		return
	_tiempo += delta
	var avance: float = _tiempo / _duracion
	if avance >= 1.0:
		queue_free()
		return
	var anterior: Vector3 = global_position
	global_position = _posicion(avance)
	var movimiento: Vector3 = global_position - anterior
	movimiento.y = 0.0
	if movimiento.length_squared() < 0.000001:
		return
	if tipo == Tipo.GATO:
		# Los gatos miran hacia donde caminan (el frente del modelo es +Z)
		global_basis = Basis.looking_at(-movimiento.normalized(), Vector3.UP)
	else:
		# Rodar: gira en torno al eje perpendicular al movimiento
		var eje: Vector3 = Vector3.UP.cross(movimiento).normalized()
		_rodante.global_basis = Basis(eje, movimiento.length() / RADIO_ESTAMBRE) * _rodante.global_basis


func _posicion(avance: float) -> Vector3:
	var curva: Curve3D = _recorrido.curve
	var largo: float = curva.get_baked_length()
	var offset: float = fposmod(lerpf(_offset_inicio, _offset_fin, avance), largo)
	var centro: Vector3 = _recorrido.to_global(curva.sample_baked(offset))
	var adelante: Vector3 = _recorrido.to_global(curva.sample_baked(fposmod(offset + 1.0, largo))) - centro
	adelante.y = 0.0
	var costado: Vector3 = adelante.cross(Vector3.UP).normalized()
	return centro + costado * lerpf(_lateral_inicio, _lateral_fin, avance)


func _on_body_entered(body: Node3D) -> void:
	var jugador: Auto = body as Auto
	if jugador:
		jugador.recibir_golpe.rpc_id(jugador.get_multiplayer_authority())
