extends Node
## Passeio automatico do medidor de lag (so no APK de teste): o heroi anda sozinho um
## percurso fixo na rua, para comparar uma versao com outra no Redmi.
## Percurso: da chegada da ponte segue o caminho ate a outra borda, faz zigue-zague em
## cima das emendas dos pedacos de 16 casas (x = 16 e x = 32) e volta pelo caminho ate
## perto da ponte, sem pisar na saida. Goblin perto: para e da estocada nele.
## Mexe so no vetor do joystick (como um dedo) e pede golpes ao heroi.
## Lote D2: no mundo grande o percurso e uma volta quadrada em volta de onde o heroi esta e um
## zigue-zague na emenda de pedaco mais perto (o medidor liga a noite forcada durante ele).

signal terminou(motivo: String)  ## "ok", "desmaiou", "tempo", "parado" (cancelado)

const LADO_PEDACO := 16          ## casas: pedacos do mapa novo (plano do mapa, 22/12)
const PASSO_ROTA := 2            ## casas entre um ponto e outro do percurso
const TRAVESSIAS := 10           ## vezes que atravessa cada emenda no zigue-zague
const CHEGOU := 0.35             ## casas: perto assim do ponto, vai para o proximo
const PERTO_GOBLIN := 1.3        ## casas: goblin a essa distancia = para e luta
const TEMPO_PRESO := 1.5         ## s sem sair do lugar = pula o ponto
const ANDOU_MINIMO := 0.05       ## casas
const TEMPO_MAXIMO := 300.0      ## s: o passeio desiste depois disso
const LADO_VOLTA := 24           ## casas do lado do quadrado do passeio no mundo grande

var mapa: Node2D
var heroi: Node2D
var joystick: Control
var rota: Array = []             ## pontos (Vector2, em casas)
var indice := 0
var presos := 0                  ## pontos pulados por ficar preso
var golpes := 0
var tempo := 0.0
var rodando := false
var _parado_ha := 0.0
var _ultima_pos := Vector2.ZERO


## Comeca o passeio na rua "m" (precisa do heroi e do joystick dela).
func comecar(m: Node2D) -> void:
	mapa = m
	heroi = m.heroi
	joystick = m.joystick
	rota = rota_do_mundo(m) if m.nome_cena() == "mundo" else rota_da_rua(m)
	indice = 0
	presos = 0
	golpes = 0
	tempo = 0.0
	_parado_ha = 0.0
	_ultima_pos = heroi.pos_mapa
	rodando = true


## Para o passeio (o heroi para de andar).
func parar(motivo := "parado") -> void:
	if not rodando:
		return
	rodando = false
	if is_instance_valid(joystick):
		joystick.vetor = Vector2.ZERO
	terminou.emit(motivo)


## Percurso fixo na rua "m" (funcao pura sobre o mapa).
static func rota_da_rua(m: Node) -> Array:
	var ida := []
	var y: int = m.CASA_CHEGADA_PONTE.y
	for x in range(m.CASA_CHEGADA_PONTE.x + 1, m.tamanho - 1, PASSO_ROTA):
		y = _y_do_caminho(m, x, y)
		ida.append(Vector2(x, y))
	var r := ida.duplicate()
	var volta := ida.duplicate()
	volta.reverse()
	# zigue-zague nas emendas, na volta (passa pelas emendas x = 32 e depois x = 16)
	for emenda in [2 * LADO_PEDACO, LADO_PEDACO]:
		var antes := Vector2i(emenda - 2, 0)
		var depois := Vector2i(emenda + 1, 0)
		antes.y = _y_do_caminho(m, antes.x, m.CASA_CHEGADA_PONTE.y)
		depois.y = _y_do_caminho(m, depois.x, antes.y)
		for k in TRAVESSIAS:
			r.append(Vector2(depois) if k % 2 == 0 else Vector2(antes))
	r.append_array(volta)
	return r


## Percurso no mundo grande "m" (lote D2): da casa do heroi, uma volta no quadrado de LADO_VOLTA
## casas em volta dela, TRAVESSIAS vezes pela emenda de pedaco (x multiplo de LADO_PEDACO) mais
## perto e de volta a casa do comeco. So pontos dentro do mundo; agua ou arvore no meio: o
## heroi fica preso e pula o ponto (como na rua).
static func rota_do_mundo(m: Node) -> Array:
	var c := Vector2i(m.heroi.pos_mapa.round())
	var meio := LADO_VOLTA / 2
	var cantos := [c + Vector2i(-meio, -meio), c + Vector2i(meio, -meio), c + Vector2i(meio, meio),
		c + Vector2i(-meio, meio), c + Vector2i(-meio, -meio)]
	var r := []
	for i in 4:
		var a: Vector2i = cantos[i]
		var b: Vector2i = cantos[i + 1]
		var passos: int = maxi(absi(b.x - a.x), absi(b.y - a.y)) / PASSO_ROTA
		for k in passos:
			r.append(Vector2(a) + Vector2(b - a) * k / passos)
	var emenda := roundi(c.x / float(LADO_PEDACO)) * LADO_PEDACO
	for k in TRAVESSIAS:
		r.append(Vector2(emenda + 1 if k % 2 == 0 else emenda - 2, c.y))
	r.append(Vector2(c))
	return r.filter(func(p): return m.dentro_do_mapa(Vector2i(p)))


## Linha do caminho na coluna x mais perto de y (o caminho tem degraus).
static func _y_do_caminho(m: Node, x: int, y: int) -> int:
	for d in range(0, 8):
		for yy in [y + d, y - d]:
			if m.no_caminho(Vector2i(x, yy)):
				return yy
	return y


func _process(delta: float) -> void:
	if not rodando:
		return
	if not is_instance_valid(heroi) or not is_instance_valid(joystick):
		parar("parado")
		return
	if heroi.desmaiado:
		parar("desmaiou")
		return
	tempo += delta
	if tempo > TEMPO_MAXIMO:
		parar("tempo")
		return
	var g := _goblin_perto()
	if g != null:
		joystick.vetor = (heroi.mundo_de(g.pos_mapa) - heroi.position).normalized() * 0.3
		if heroi.atacar("estocada"):
			golpes += 1
		return
	var alvo: Vector2 = rota[indice]
	if heroi.pos_mapa.distance_to(alvo) < CHEGOU:
		indice += 1
		_parado_ha = 0.0
		if indice >= rota.size():
			parar("ok")
			return
		alvo = rota[indice]
	joystick.vetor = (heroi.mundo_de(alvo) - heroi.position).normalized()
	if heroi.pos_mapa.distance_to(_ultima_pos) < ANDOU_MINIMO:
		_parado_ha += delta
		if _parado_ha > TEMPO_PRESO:
			presos += 1
			indice = mini(indice + 1, rota.size() - 1)
			_parado_ha = 0.0
	else:
		_parado_ha = 0.0
		_ultima_pos = heroi.pos_mapa


func _goblin_perto() -> Node2D:
	for g in get_tree().get_nodes_in_group("inimigos"):
		if g.esta_vivo() and heroi.pos_mapa.distance_to(g.pos_mapa) < PERTO_GOBLIN:
			return g
	return null
