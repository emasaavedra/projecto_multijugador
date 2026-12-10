extends Area3D

@export var multiplicador_velocidad: float = 1.5
@export var duracion: float = 2.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Auto) -> void:
	body.aplicar_boost(multiplicador_velocidad, duracion)
