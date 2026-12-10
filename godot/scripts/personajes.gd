class_name Personajes
extends RefCounted

## Catálogo de gatos que se pueden elegir en el lobby.
## "escena" vacía = el gato original de cata/gato.tscn (no se reemplaza el modelo).
## "animacion" = animación que se reproduce al correr ("" si el modelo no trae).
## "ocultar" = partes del modelo que sobran (se buscan por nombre de malla).
const LISTA: Array[Dictionary] = [
	{"nombre": "Michi", "escena": "", "animacion": "Correr", "ocultar": []},
	{"nombre": "Atigrado", "escena": "res://cata/gato 1.glb", "animacion": "Take 001", "ocultar": []},
	{"nombre": "Gato Negro", "escena": "res://cata/gato2.glb", "animacion": "Walk", "ocultar": []},
	{"nombre": "Gato Plano", "escena": "res://cata/gato3.glb", "animacion": "", "ocultar": []},
	{"nombre": "Gordito", "escena": "res://cata/gato4.glb", "animacion": "Take 001", "ocultar": ["pPlane"]},
]


static func cantidad() -> int:
	return LISTA.size()


static func obtener(indice: int) -> Dictionary:
	return LISTA[clampi(indice, 0, LISTA.size() - 1)]


static func nombre(indice: int) -> String:
	return obtener(indice).nombre


## Esconde las mallas sobrantes del modelo (por ejemplo, planos de ayuda que quedaron al exportar)
static func ocultar_mallas(modelo: Node, partes: Array) -> void:
	if partes.is_empty():
		return
	for nodo: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var malla: MeshInstance3D = nodo
		var nombre_malla: String = malla.mesh.resource_name if malla.mesh else ""
		for parte: String in partes:
			if parte in nombre_malla or parte in malla.name:
				malla.hide()


## Escala y centra un modelo importado para que su lado más largo mida "tamano",
## quede apoyado en el piso (y = 0) y centrado en X/Z.
## "compensar" es una rotación extra (por ejemplo, para deshacer la rotación del nodo padre).
## El modelo ya debe estar dentro del árbol.
static func normalizar(modelo: Node3D, tamano: float, compensar: Basis = Basis.IDENTITY) -> void:
	modelo.transform = Transform3D.IDENTITY
	var caja: AABB = caja_del_modelo(modelo)
	if caja.size == Vector3.ZERO:
		return
	var escala: float = tamano / maxf(caja.size.x, maxf(caja.size.y, caja.size.z))
	var centro: Vector3 = caja.get_center()
	var desplazamiento: Vector3 = Vector3(-centro.x, -caja.position.y, -centro.z) * escala
	modelo.transform = Transform3D(compensar, Vector3.ZERO) \
		* Transform3D(Basis.from_scale(Vector3.ONE * escala), desplazamiento)


## Caja que envuelve todas las mallas visibles, en el espacio propio del modelo
static func caja_del_modelo(modelo: Node3D) -> AABB:
	var inversa: Transform3D = modelo.global_transform.affine_inverse()
	var caja: AABB = AABB()
	var primera: bool = true
	for nodo: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var malla: MeshInstance3D = nodo
		if not malla.visible:
			continue
		var caja_malla: AABB = inversa * malla.global_transform * malla.get_aabb()
		if primera:
			caja = caja_malla
			primera = false
		else:
			caja = caja.merge(caja_malla)
	return caja


## Hace que una animación del modelo se repita en loop (las importadas suelen venir sin loop)
static func animacion_en_loop(animador: AnimationPlayer, nombre_animacion: String) -> void:
	if animador and animador.has_animation(nombre_animacion):
		animador.get_animation(nombre_animacion).loop_mode = Animation.LOOP_LINEAR
