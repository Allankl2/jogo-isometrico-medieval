extends Node2D
## Alvo de treino da arena (lote T4, so teste): um inimigo parado que segue o contrato do
## grupo "inimigos" (pos_mapa, esta_vivo(), receber_golpe()) e anota cada golpe que chega,
## inclusive os que chegam depois de morto (dano duplo).

var mapa: Node2D
var pos_mapa := Vector2.ZERO
var vida := 0
var golpes: Array[int] = []     ## dano de cada golpe que tirou vida
var depois_de_morto := 0        ## golpes que chegaram com ele ja morto
var mortes := 0


func configurar(m: Node2D, casa: Vector2, v: int) -> void:
	mapa = m
	pos_mapa = casa
	vida = v
	position = m.mundo_de(casa)
	add_to_group("inimigos")


func esta_vivo() -> bool:
	return vida > 0


func receber_golpe(dano: int, _empurrao: Vector2) -> void:
	if vida <= 0:
		depois_de_morto += 1
		return
	golpes.append(dano)
	vida = maxi(vida - dano, 0)
	if vida <= 0:
		mortes += 1
		remove_from_group("inimigos")
