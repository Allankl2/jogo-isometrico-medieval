extends RefCounted
## Busca de caminho das tropas na area da base (Etapa 3, lote T3), com o AStarGrid2D da
## Godot. Casa solida = onde nao se pode andar (mapa.pode_andar: construcao, obra, arvore,
## pedra, agua, rocha) ou fora da area liberada pelo castelo. Na diagonal so passa se as
## duas casas do lado estao livres: nao corta quina de construcao.
##
## A grade NAO e refeita a cada quadro: atualizar() compara a assinatura do que ela usa
## (area, casas ocupadas e o estado das obras) com a da ultima vez e so refaz se mudou.
## Assim construir, mover, limpar, o castelo crescer e uma obra comecar ou terminar refazem
## a grade sem que cada um desses lugares precise lembrar de avisar.

var mapa: Node2D
var grade := AStarGrid2D.new()
var refeitas := 0              ## quantas vezes a grade foi refeita (testes e tropas)
var _assinatura: Array = []


func _init(m: Node2D) -> void:
	mapa = m
	grade.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES


## Tudo de que a grade depende: area (canto, com x e y, e lado: o centro da vila e o castelo),
## casas ocupadas (construir, mover, limpar) e o estado das obras (comecar, terminar).
func assinatura() -> Array:
	var obras := []
	for c in Jogo.construcoes:
		obras.append([c.get("id_unico", 0), Jogo.obra_pronta(c)])
	return [mapa.canto_area(), mapa.lado_area(), mapa.ocupacao.keys().hash(), obras]


## Refaz a grade se o mapa mudou desde a ultima vez. Devolve true se refez.
func atualizar() -> bool:
	var a := assinatura()
	if a == _assinatura:
		return false
	_assinatura = a
	_refazer()
	return true


func _refazer() -> void:
	var a: Vector2i = mapa.canto_area()  # lote M5a: pelo centro da vila (x e y podem diferir)
	var lado: int = mapa.lado_area()
	grade.region = Rect2i(a, Vector2i(lado, lado))
	grade.update()
	for y in range(a.y, a.y + lado):
		for x in range(a.x, a.x + lado):
			var c := Vector2i(x, y)
			grade.set_point_solid(c, not mapa.pode_andar(c))
	refeitas += 1


## true se a tropa pode pisar nessa casa (dentro da area e livre), pela grade atual.
func livre(casa: Vector2i) -> bool:
	return grade.is_in_boundsv(casa) and not grade.is_point_solid(casa)


## Casas de "de" ate "para" (as duas inclusas), desviando do que bloqueia. Vazio se uma
## das pontas nao esta livre ou se nao ha caminho.
func rota(de: Vector2i, para: Vector2i) -> Array[Vector2i]:
	atualizar()
	if not livre(de) or not livre(para):
		return []
	return grade.get_id_path(de, para)
