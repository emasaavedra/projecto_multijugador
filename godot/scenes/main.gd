extends Node3D

const PEPINO: PackedScene = preload("res://scenes/pepino.tscn")
const LANA: PackedScene = preload("res://scenes/lana.tscn")

@export var player_scene: PackedScene
@onready var spawn_points: Node3D = $SpawnPoints
@onready var players: Node3D = $Players
@onready var checkpoints: Node3D = $Checkpoints
@onready var meta: FinishLine = $Meta
@onready var timer: Timer = $Timer

## Segundos de la cuenta regresiva antes de partir (3, 2, 1, ¡YA!)
@export var countdown: float = 3.0
@export var laps: int = 3
## Cada cuántos segundos el servidor recalcula las posiciones de la carrera
@export var intervalo_posiciones: float = 0.5

@export_group("Obstáculos")
## Gatos que cruzan la pista y pelotas de estambre que ruedan hacia los jugadores
@export var obstaculos_activos: bool = true
@export var obstaculo_intervalo_min: float = 4.0
@export var obstaculo_intervalo_max: float = 8.0
## Probabilidad de que el obstáculo sea un gato (si no, es una pelota de estambre)
@export_range(0.0, 1.0) var probabilidad_gato: float = 0.4
## Ancho de la carretera (igual al "ancho" de pista_generador.gd)
@export var ancho_pista: float = 12.0

var _race_finished: bool = false
var _pepinos_creados: int = 0
var _proyectiles: Node3D
var _tiempo_posiciones: float = 0.0
var _lanas_creadas: int = 0
## Último número mostrado en la cuenta regresiva, para animar solo cuando cambia
var _ultimo_numero: int = 0
var _recorrido: Path3D
var _carrera_iniciada: bool = false
var _tiempo_obstaculo: float = 0.0
var _obstaculos_creados: int = 0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	add_to_group("carrera")
	_proyectiles = Node3D.new()
	_proyectiles.name = "Proyectiles"
	add_child(_proyectiles)
	_recorrido = get_tree().get_first_node_in_group("recorrido") as Path3D
	Game.laps_amount = laps
	Game.reset_race()
	# Solo el servidor decide quién gana
	if multiplayer.is_server():
		meta.area.body_entered.connect(on_game_over)
	for i: int in Game.players.size():
		var player_data: Statics.PlayerData = Game.players[i]
		var player_inst: Auto = player_scene.instantiate()
		player_inst.name = str(player_data.id)
		players.add_child(player_inst)
		player_inst.setup(player_data)
		player_inst.global_transform = spawn_points.get_child(i).global_transform
		player_data.player = player_inst
		player_inst.toggleInputSync(false)

		player_inst.last_checkpoint = checkpoints.get_child(
			checkpoints.get_child_count() - 1
		)
	# aqui va el timer
	timer.wait_time = countdown
	# Todos los peers corren su propio timer (start_timer_rpc es call_local), así que el "¡YA!" se ve en cada pantalla
	timer.timeout.connect(_mostrar_cuenta_en_huds.bind("¡YA!", true))
	if multiplayer.is_server():
		Game.vote_updated.connect(_update_vote)
		timer.timeout.connect(func() -> void: toggleInputBroadcast.rpc(true))
		timer.timeout.connect(_iniciar_obstaculos)
	Game.set_current_player_vote(true)
	
func _process(_delta: float) -> void:
	if timer.is_stopped():
		return
	var numero: int = ceili(timer.time_left)
	if numero != _ultimo_numero and numero > 0:
		_ultimo_numero = numero
		_mostrar_cuenta_en_huds(str(numero))

func _mostrar_cuenta_en_huds(texto: String, desvanecer: bool = false) -> void:
	for player: Auto in players.get_children():
		player.hud.mostrar_cuenta(texto, desvanecer)

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_actualizar_obstaculos(delta)
	_tiempo_posiciones -= delta
	if _tiempo_posiciones > 0.0:
		return
	_tiempo_posiciones = intervalo_posiciones
	var orden: Array[int] = get_race_order()
	for player: Auto in players.get_children():
		player.actualizar_posicion.rpc(orden.find(player.get_multiplayer_authority()), orden.size())

func on_game_over(body: Node3D) -> void:
	if _race_finished or body is not Auto:
		return
	var winner: Auto = body as Auto
	var player_data: Statics.PlayerData = Game.get_player(winner.get_multiplayer_authority())
	if not player_data:
		return
	if player_data.checkpoints >= Game.checkpoints_amount * Game.laps_amount:
		announce_winner.rpc(player_data.id)

@rpc("authority", "call_local", "reliable")
func announce_winner(winner_id: int) -> void:
	_race_finished = true
	var winner_data: Statics.PlayerData = Game.get_player(winner_id)
	var winner_name: String = winner_data.name if winner_data else str(winner_id)
	# Cada peer muestra la pantalla de victoria solo en su propio auto
	for player: Auto in players.get_children():
		if player.is_multiplayer_authority():
			player.write_winner(winner_name, winner_id == multiplayer.get_unique_id())

func _iniciar_obstaculos() -> void:
	_carrera_iniciada = true
	_tiempo_obstaculo = randf_range(obstaculo_intervalo_min, obstaculo_intervalo_max)

## El servidor decide cada cierto tiempo un obstáculo delante de un jugador al azar
func _actualizar_obstaculos(delta: float) -> void:
	if not obstaculos_activos or not _carrera_iniciada or _race_finished or not _recorrido:
		return
	_tiempo_obstaculo -= delta
	if _tiempo_obstaculo > 0.0:
		return
	_tiempo_obstaculo = randf_range(obstaculo_intervalo_min, obstaculo_intervalo_max)
	if players.get_child_count() == 0:
		return
	var objetivo: Auto = players.get_children().pick_random()
	var offset_jugador: float = _recorrido.curve.get_closest_offset(
		_recorrido.to_local(objetivo.global_position)
	)
	var mitad: float = ancho_pista / 2.0
	_obstaculos_creados += 1
	var nombre: String = "Obstaculo%d" % _obstaculos_creados
	if randf() < probabilidad_gato:
		# Los gatos cruzan la pista de un lado al otro, un poco más adelante del jugador
		var offset: float = offset_jugador + randf_range(35.0, 55.0)
		var lado: float = 1.0 if randf() < 0.5 else -1.0
		spawn_obstaculo.rpc(nombre, ObstaculoPista.Tipo.GATO, offset, offset,
			lado * (mitad + 2.0), -lado * (mitad + 2.0), 4.0)
	else:
		# La pelota rueda en contra, desde adelante del jugador hasta pasarlo
		spawn_obstaculo.rpc(nombre, ObstaculoPista.Tipo.ESTAMBRE,
			offset_jugador + randf_range(45.0, 60.0), offset_jugador - 15.0,
			randf_range(-mitad, mitad) * 0.7, randf_range(-mitad, mitad) * 0.7, 5.0)

@rpc("authority", "call_local", "reliable")
func spawn_obstaculo(nombre: String, tipo: ObstaculoPista.Tipo, offset_inicio: float, offset_fin: float,
		lateral_inicio: float, lateral_fin: float, duracion: float) -> void:
	if not _recorrido:
		return
	var obstaculo: ObstaculoPista = ObstaculoPista.new()
	obstaculo.name = nombre
	obstaculo.configurar(tipo, _recorrido, offset_inicio, offset_fin, lateral_inicio, lateral_fin, duracion)
	_proyectiles.add_child(obstaculo)

## IDs de los jugadores ordenados del primero al último lugar
func get_race_order() -> Array[int]:
	var puntajes: Array[Dictionary] = []
	var cantidad: int = checkpoints.get_child_count()
	for player: Auto in players.get_children():
		var id: int = player.get_multiplayer_authority()
		var data: Statics.PlayerData = Game.get_player(id)
		var pasados: int = data.checkpoints if data else 0
		var puntaje: float = pasados * 100000.0
		if cantidad > 0:
			# Entre dos jugadores con los mismos checkpoints, va adelante el más cerca del siguiente
			var siguiente: Node3D = checkpoints.get_child(pasados % cantidad)
			puntaje -= player.global_position.distance_to(siguiente.global_position)
		puntajes.append({"id": id, "puntaje": puntaje})
	puntajes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.puntaje > b.puntaje)
	var orden: Array[int] = []
	for p: Dictionary in puntajes:
		orden.append(p.id)
	return orden

## Posición del jugador en la carrera (0 = primer lugar)
func get_race_position(player_id: int) -> int:
	return maxi(get_race_order().find(player_id), 0)

@rpc("any_peer", "call_local", "reliable")
func request_pepino(posicion: Vector3) -> void:
	if not multiplayer.is_server():
		return
	_pepinos_creados += 1
	spawn_pepino.rpc("Pepino%d" % _pepinos_creados, posicion, multiplayer.get_remote_sender_id())

@rpc("authority", "call_local", "reliable")
func spawn_pepino(nombre: String, posicion: Vector3, dueno: int) -> void:
	var pepino: Pepino = PEPINO.instantiate()
	pepino.name = nombre
	pepino.dueno_id = dueno
	_proyectiles.add_child(pepino)
	pepino.global_position = posicion
	
@rpc("any_peer", "call_local", "reliable")
func request_lana(posicion: Vector3, direccion: Vector3) -> void:
	if not multiplayer.is_server():
		return
	_lanas_creadas += 1
	spawn_lana.rpc("Lana%d" % _lanas_creadas, posicion, direccion, multiplayer.get_remote_sender_id())

@rpc("authority", "call_local", "reliable")
func spawn_lana(nombre: String, posicion: Vector3, direccion: Vector3, dueno: int) -> void:
	var lana: Lana = LANA.instantiate()
	lana.name = nombre
	lana.dueno_id = dueno
	lana.direccion = direccion
	_proyectiles.add_child(lana)
	lana.global_position = posicion
	
	# PULPITO (MILK-CAT)

@rpc("any_peer", "call_local", "reliable")
func request_mancha() -> void:
	if not multiplayer.is_server():
		return
	var lanzador_id: int = multiplayer.get_remote_sender_id()
	
	# Envía el debuff a la pantalla de todos los jugadores EXCEPTO el lanzador
	for player: Auto in players.get_children():
		var target_id: int = player.get_multiplayer_authority()
		if target_id != lanzador_id:
			player.recibir_debuff_mancha.rpc_id(target_id, 5.0)

@rpc("any_peer", "call_local", "reliable")
func toggleInputBroadcast(value: bool) -> void:
	for player: Auto in players.get_children():
		player.toggleInputSync(value)

@rpc("any_peer", "call_local", "reliable")
func _update_vote(_id: int) -> void:
	var consenso: bool = true
	for player: Statics.PlayerData in Game.players:
		if player.vote == false:
			consenso = false
			break
	if consenso:
		start_timer_rpc.rpc()
		Game.reset_votes()

@rpc("authority","call_local", "reliable")
func start_timer_rpc() -> void:
	_ultimo_numero = 0
	timer.start(countdown)
