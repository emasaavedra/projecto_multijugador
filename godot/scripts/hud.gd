class_name UIHud
extends CanvasLayer

const PLAYER_LAPS: PackedScene = preload("uid://blfte43wsa14n")
const TAMANO_CASILLA: float = 96.0
@onready var player_laps_container: VBoxContainer = %PlayerLapsContainer
@onready var mancha_screen: TextureRect = $ManchaScreen 

## Foto de gatito que acompaña cada número de la cuenta regresiva (3, 2, 1, ¡YA!)
const FOTOS_CUENTA: Dictionary = {
	"3": "res://resources/fotos inicio/images (2).jpg",
	"2": "res://resources/fotos inicio/images (3).jpg",
	"1": "res://resources/fotos inicio/images (5).jpg",
	"¡YA!": "res://resources/fotos inicio/images (4).jpg",
}
const TAMANO_FOTO_CUENTA: float = 260.0
const FUENTE_CUENTA: FontFile = preload("res://resources/font/Daydream DEMO.otf")

var _icono_item: TextureRect
var _usos_item: Label
var _cuenta: Control
var _foto_cuenta: TextureRect
var _texto_cuenta: Label
var _tween_cuenta: Tween

func _ready() -> void:
	for player_data: Statics.PlayerData in Game.instance.players:
		var player_laps: UIPlayerLaps = PLAYER_LAPS.instantiate()
		player_laps_container.add_child(player_laps)
		player_laps.setup(player_data)
	_crear_casilla_item()
	_crear_cuenta_regresiva()

## Casilla arriba a la izquierda con el ítem que tiene el jugador
func _crear_casilla_item() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(16, 16)
	add_child(panel)
	_icono_item = TextureRect.new()
	_icono_item.custom_minimum_size = Vector2(TAMANO_CASILLA, TAMANO_CASILLA)
	_icono_item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icono_item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	panel.add_child(_icono_item)
	_usos_item = Label.new()
	_usos_item.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_usos_item.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_usos_item.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_usos_item.add_theme_font_size_override("font_size", 24)
	_usos_item.add_theme_color_override("font_outline_color", Color.BLACK)
	_usos_item.add_theme_constant_override("outline_size", 6)
	_icono_item.add_child(_usos_item)
	mostrar_item(Items.Tipo.NINGUNO, 0)

func mostrar_item(tipo: Items.Tipo, usos: int) -> void:
	_icono_item.texture = Items.ICONOS.get(tipo)
	
	_usos_item.text = "x%d" % usos if usos > 1 else ""

## Cuenta regresiva grande al centro de la pantalla, con un gatito por número
func _crear_cuenta_regresiva() -> void:
	_cuenta = CenterContainer.new()
	_cuenta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cuenta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cuenta)
	var caja: VBoxContainer = VBoxContainer.new()
	caja.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cuenta.add_child(caja)
	_foto_cuenta = TextureRect.new()
	_foto_cuenta.custom_minimum_size = Vector2(TAMANO_FOTO_CUENTA, TAMANO_FOTO_CUENTA)
	_foto_cuenta.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foto_cuenta.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	caja.add_child(_foto_cuenta)
	_texto_cuenta = Label.new()
	_texto_cuenta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto_cuenta.add_theme_font_override("font", FUENTE_CUENTA)
	_texto_cuenta.add_theme_font_size_override("font_size", 90)
	_texto_cuenta.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	_texto_cuenta.add_theme_color_override("font_outline_color", Color.BLACK)
	_texto_cuenta.add_theme_constant_override("outline_size", 18)
	caja.add_child(_texto_cuenta)
	_cuenta.hide()

## Muestra un paso de la cuenta regresiva ("3", "2", "1" o "¡YA!") con un saltito.
## Con desvanecer = true, se esfuma sola al terminar el saltito.
func mostrar_cuenta(texto: String, desvanecer: bool = false) -> void:
	_texto_cuenta.text = texto
	var ruta: String = FOTOS_CUENTA.get(texto, "")
	_foto_cuenta.texture = load(ruta) if ruta else null
	_cuenta.show()
	_cuenta.pivot_offset = _cuenta.size / 2.0
	_cuenta.modulate.a = 1.0
	if _tween_cuenta:
		_tween_cuenta.kill()
	_tween_cuenta = create_tween()
	_cuenta.scale = Vector2(1.6, 1.6)
	_tween_cuenta.tween_property(_cuenta, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if desvanecer:
		_tween_cuenta.tween_interval(0.6)
		_tween_cuenta.tween_property(_cuenta, "modulate:a", 0.0, 0.4)
		_tween_cuenta.tween_callback(_cuenta.hide)

func init_countdown(count: float) -> void:
	mostrar_cuenta(str(ceili(count)))

func mostrar_mancha(duracion: float = 4.0) -> void:
	if not mancha_screen:
		return
		
	mancha_screen.show()
	mancha_screen.modulate.a = 1.0 # Opacidad completa inicial
	
	# Transición suave desvaneciendo el canal Alfa hasta 0 en el tiempo fijado
	var tween := create_tween()
	tween.tween_property(mancha_screen, "modulate:a", 0.0, duracion).set_trans(Tween.TRANS_LINEAR)
	
	await tween.finished
	mancha_screen.hide()
	mancha_screen.modulate.a = 1.0 # Resetear la opacidad para proximo debuff...
