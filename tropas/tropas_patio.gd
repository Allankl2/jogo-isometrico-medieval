extends Node
## Tropas no patio (Etapa 3, lote T2): cada tropa pronta do exercito (Jogo.exercito)
## aparece parada no patio do quartel, uma por casa, virada para longe do quartel.
## A fila (ainda treinando) nao aparece.
## Ordem fixa, para o arranjo ser o mesmo toda vez que o jogo abre: soldados, depois
## arqueiros e magos (Jogo.TROPAS_TREINO), da fileira mais perto do quartel para o fundo
## e da esquerda (x menor) para a direita. Usa o patio do nivel do quartel em uso: a melhoria
## nao mexe nelas ate terminar.
## A posicao vem do quartel e do exercito: nada e gravado (o save nao muda).
## As tropas NAO entram na ocupacao do mapa: o heroi passa por elas e o toque continua
## achando o quartel, a arvore ou o chao (objeto_na_posicao so olha Sprite2D).
## Quartel sem espaco para o patio (save antigo): nenhuma tropa aparece, o exercito fica
## igual e o aviso "mova o quartel" continua.

const Tropa := preload("res://tropas/tropa.gd")
const PE := Vector2(11, 21)   ## ponto de apoio das tropas mini (assets/LISTA.md)
const META_TROPA := "tropa"   ## metadado com o tipo da tropa

var mapa: Node2D
var _assinatura := []         ## [[tipo, casa], ...] do arranjo desenhado agora


## Liga ao mapa da base e monta as tropas. Depois o mapa chama atualizar() junto com o aviso
## do patio (mapa_base.atualizar_aviso_patio: a cada estado_mudou e depois de construir,
## mover ou melhorar).
func configurar(m: Node2D) -> void:
	mapa = m
	atualizar()


## Tipos das tropas prontas, na ordem do arranjo.
static func tipos_em_ordem(exercito: Dictionary) -> Array[String]:
	var lista: Array[String] = []
	for tipo in Jogo.TROPAS_TREINO:
		for i in maxi(0, int(exercito.get(tipo, 0))):
			lista.append(tipo)
	return lista


## Casas do patio do quartel na ordem do arranjo (fileira mais perto do quartel primeiro,
## depois da esquerda para a direita). Vazio sem quartel ou com o patio sem espaco.
func casas_em_ordem() -> Array[Vector2i]:
	var casas: Array[Vector2i] = []
	var q: Node2D = mapa._no_do_quartel()
	if q == null or q in mapa.quarteis_sem_patio():
		return casas
	# patio do nivel EM USO: durante a melhoria as tropas ficam onde estavam (o 3x3 fica dentro
	# do 4x4 reservado) e so se espalham quando o nivel novo vale
	casas = mapa.casas_patio("quartel", Vector2i(q.dados.casa[0], q.dados.casa[1]), maxi(1, Jogo.nivel_quartel()))
	casas.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	return casas


## Arranjo que deveria estar na tela: [[tipo, casa], ...].
func arranjo() -> Array:
	var tipos := tipos_em_ordem(Jogo.exercito)
	var casas := casas_em_ordem()
	var lista := []
	for i in mini(tipos.size(), casas.size()):
		lista.append([tipos[i], casas[i]])
	return lista


## Tropas desenhadas agora (nos).
func tropas() -> Array:
	if mapa == null:
		return []
	return mapa.objetos.get_children().filter(func(n): return n.has_meta(META_TROPA) and not n.is_queued_for_deletion())


## Refaz as tropas se o arranjo mudou (treino terminou, quartel mudou de lugar ou de nivel).
func atualizar() -> void:
	if mapa == null or not is_instance_valid(mapa):
		return
	var novo := arranjo()
	if novo == _assinatura:
		return
	_assinatura = novo
	for n in tropas():
		mapa.objetos.remove_child(n)
		n.queue_free()
	var frente: String = Tropa.direcao_de(mapa.mundo_de(Vector2(0, 1)) - mapa.mundo_de(Vector2.ZERO))
	for i in novo.size():
		var tipo: String = novo[i][0]
		var casa: Vector2i = novo[i][1]
		var t: AnimatedSprite2D = Tropa.new()
		t.name = "Tropa%d" % i
		t.sprite_frames = Jogo.ficha_tropa(tipo).animacoes
		t.offset = -PE
		t.estado = "parado"
		t.direcao = frente
		t.position = mapa.centro_da_casa(casa)
		t.set_meta(META_TROPA, tipo)
		t.set_meta("casa_patio", casa)
		mapa.objetos.add_child(t)

