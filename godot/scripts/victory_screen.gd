class_name VictoryScreen
extends CanvasLayer

## Gatito que celebra al ganador
const FOTO_GANADOR: String = "res://resources/fotos inicio/d1WawNY.jpg"
const COLORES_CONFETI: Array[Color] = [
	Color(1.0, 0.35, 0.45), Color(1.0, 0.8, 0.2), Color(0.35, 0.85, 1.0),
	Color(0.5, 1.0, 0.45), Color(0.85, 0.5, 1.0), Color(1.0, 0.6, 0.25),
]

@onready var winner_label: Label = $ColorRect/PanelContainer/MarginContainer/VBoxContainer/HBoxContainer/WinnerLabel
@onready var _titulo: Label = $ColorRect/PanelContainer/MarginContainer/VBoxContainer/GameOver
@onready var _texto: Label = $ColorRect/PanelContainer/MarginContainer/VBoxContainer/HBoxContainer/Text
@onready var _caja: VBoxContainer = $ColorRect/PanelContainer/MarginContainer/VBoxContainer
@onready var _panel: PanelContainer = $ColorRect/PanelContainer

var _foto: TextureRect
var _confeti: CPUParticles2D


func _ready() -> void:
	_foto = TextureRect.new()
	_foto.custom_minimum_size = Vector2(220, 220)
	_foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_foto.texture = load(FOTO_GANADOR)
	_caja.add_child(_foto)
	_caja.move_child(_foto, 0)
	_confeti = _crear_confeti()
	add_child(_confeti)


## Muestra la pantalla de victoria con confeti y un gatito bailando
func celebrar(nombre_ganador: String, gane_yo: bool) -> void:
	winner_label.text = nombre_ganador
	_titulo.text = "¡GANASTE!" if gane_yo else "¡TENEMOS GANADOR!"
	_texto.text = "Ganador:"
	for label: Label in [_texto, winner_label]:
		label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.2))
	show()

	# Confeti cayendo desde arriba a lo ancho de la pantalla
	var ancho: float = get_viewport().get_visible_rect().size.x
	_confeti.position = Vector2(ancho / 2.0, -20.0)
	_confeti.emission_rect_extents = Vector2(ancho / 2.0, 1.0)
	_confeti.emitting = true

	# El panel entra con un saltito
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.2, 0.2)
	create_tween().tween_property(_panel, "scale", Vector2.ONE, 0.6) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	# El gatito se balancea de lado a lado
	_foto.pivot_offset = _foto.size / 2.0
	var baile: Tween = create_tween().set_loops()
	baile.tween_property(_foto, "rotation", deg_to_rad(10.0), 0.3).set_trans(Tween.TRANS_SINE)
	baile.tween_property(_foto, "rotation", deg_to_rad(-10.0), 0.3).set_trans(Tween.TRANS_SINE)


func _crear_confeti() -> CPUParticles2D:
	var confeti: CPUParticles2D = CPUParticles2D.new()
	confeti.emitting = false
	confeti.amount = 250
	confeti.lifetime = 4.0
	confeti.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	confeti.direction = Vector2.DOWN
	confeti.spread = 25.0
	confeti.gravity = Vector2(0, 250)
	confeti.initial_velocity_min = 80.0
	confeti.initial_velocity_max = 250.0
	confeti.angular_velocity_min = -360.0
	confeti.angular_velocity_max = 360.0
	# Sin textura cada partícula es un cuadradito; la escala define su tamaño
	confeti.scale_amount_min = 6.0
	confeti.scale_amount_max = 12.0
	var colores: Gradient = Gradient.new()
	colores.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets: PackedFloat32Array = PackedFloat32Array()
	for i: int in COLORES_CONFETI.size():
		offsets.append(float(i) / COLORES_CONFETI.size())
	colores.offsets = offsets
	colores.colors = PackedColorArray(COLORES_CONFETI)
	confeti.color_initial_ramp = colores
	return confeti
