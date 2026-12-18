extends Node2D
## Alvo de treino para os testes do combate (no lugar dos goblins, que chegam no R4).
## Segue a regra de inimigo da espada: grupo "inimigos", pos_mapa, esta_vivo(),
## receber_golpe(dano, empurrao).

var pos_mapa := Vector2.ZERO
var golpes: Array = []    ## danos recebidos
var vivo := true


func _ready() -> void:
	add_to_group("inimigos")


func esta_vivo() -> bool:
	return vivo


func receber_golpe(dano: int, empurrao: Vector2) -> void:
	golpes.append(dano)
	pos_mapa += empurrao
