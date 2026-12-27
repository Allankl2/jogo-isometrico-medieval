extends Node
## Bando de goblins da rua: faz nascer, renascer e controla quem ataca.
## - nascem 3 a 5 goblins em casas de corrupcao (nivel 2), nunca a menos de 8 casas do
##   heroi; no maximo 5 vivos; cada morto renasce depois de 120 s;
## - no maximo 2 atacam o heroi ao mesmo tempo (os outros esperam em volta);
## - ao morrer, o goblin solta 3 a 5 moedas; o heroi pega passando a ate 0,6 casa
##   (vai para o saque) e elas somem depois de 60 s.
## Goblins e moedas nao sao gravados: a rua sempre comeca com um bando novo.
## No mundo grande (seguir_heroi = true, lote M5d) o bando segue o heroi: a cada 2 s tira
## quem ficou fora da parte montada e faz nascer o que falta para o tamanho sorteado ao abrir;
## depois do bando de abertura, so nasce a 14 casas ou mais do heroi. Ali o vencido nao
## renasce no lugar: so sai da lista, e a vaga e preenchida nessa conta de 2 s.
## Lote M5g: com a vila do mundo fundada, nenhum nasce no 26x26 dela (mapa.nascer_proibido) e
## a moeda pega la dentro vira ouro na hora (mapa.conferir_saque).
## Os tempos aqui sao de jogo (relogio proprio): nada disso fica salvo.
## Lote D5: os goblins da noite (noite/bando_noite.gd) nascem por aqui com nascer(casa, true) e
## tem contagem propria: ficam fora de vivos() (o maximo de 5, o tamanho_bando e a conta do
## _seguir_heroi), o morto nao entra no renascer_em; dividem a vez de atacar (2) e soltam moedas.

const CENA_GOBLIN := preload("res://inimigos/goblin.tscn")
const Moeda := preload("res://inimigos/moeda.gd")
const NumeroDano := preload("res://combate/numero_dano.gd")

# valores provisorios
const QTD_MIN := 3
const QTD_MAX := 5
const MAXIMO_VIVOS := 5
const DISTANCIA_MINIMA_HEROI := 8.0
const DISTANCIA_SEGUINDO := 14.0     ## mundo grande: depois da abertura, nasce a 14+ casas
const INTERVALO_SEGUIR := 2.0        ## mundo grande: de quanto em quanto tempo confere o bando
const DISTANCIA_ENTRE_GOBLINS := 3.0
const NIVEL_NASCER := 2
const TEMPO_RENASCER := 120.0
const MAXIMO_ATACANDO := 2
const MOEDAS_MIN := 3
const MOEDAS_MAX := 5
const OURO_POR_MOEDA := 5
const RAIO_PEGAR := 0.6
const TEMPO_MOEDA := 60.0
const ESPALHAR_MOEDAS := 0.6     ## casas em volta do goblin morto
const COR_OURO := Color("f2c14e")

var mapa: Node2D
var heroi: Node2D
var relogio := 0.0
var atacantes: Array = []       ## goblins com a vez de atacar
var moedas: Array = []
var renascer_em: Array = []     ## relogio em que cada morto renasce
var seguir_heroi := false      ## mundo grande: o bando segue o heroi (a rua fica false)
var parados := false           ## mundo grande no modo torre: ninguem anda, nasce ou fere
var tamanho_bando := 0         ## sorteado ao abrir (3 a 5)
var distancia_heroi := DISTANCIA_MINIMA_HEROI  ## nascer a pelo menos tantas casas do heroi
var _proxima_conferida := 0.0  ## relogio da proxima conferida do bando (seguir_heroi)
var _rng := RandomNumberGenerator.new()
var _contador := 0


## Liga ao mapa (rua ou mundo grande) e ao heroi e faz nascer o bando inicial (a 8 casas ou
## mais). Com seguir_heroi (ligue antes), os proximos nascem a 14 casas ou mais.
func configurar(m: Node2D, h: Node2D, semente := 0) -> void:
	mapa = m
	heroi = h
	if semente != 0:
		_rng.seed = semente
	else:
		_rng.randomize()
	tamanho_bando = _rng.randi_range(QTD_MIN, QTD_MAX)
	for i in tamanho_bando:
		nascer()
	if seguir_heroi:
		distancia_heroi = DISTANCIA_SEGUINDO
		_proxima_conferida = relogio + INTERVALO_SEGUIR


func _process(delta: float) -> void:
	if parados:
		return
	relogio += delta
	_pegar_moedas()
	_sumir_moedas()
	_renascer()
	if seguir_heroi:
		_seguir_heroi()


## Goblins vivos agora, sem os da noite (lote D5: contagem propria).
func vivos() -> Array:
	return get_tree().get_nodes_in_group("inimigos").filter(
		func(g): return g.get("bando") == self and g.esta_vivo() and not g.da_noite)


## Goblins da noite vivos agora (lote D5).
func vivos_da_noite() -> Array:
	return get_tree().get_nodes_in_group("inimigos").filter(
		func(g): return g.get("bando") == self and g.esta_vivo() and g.da_noite)


## Todos os vivos: os do bando e os da noite.
func todos_vivos() -> Array:
	return vivos() + vivos_da_noite()


## Tira o goblin vivo do mapa (sem moedas nem renascer) e devolve a vez de atacar.
func tirar(g: Node2D) -> void:
	soltar_vez(g)
	g.remove_from_group("inimigos")
	g.queue_free()


## Faz nascer um goblin numa casa boa (ou na casa dada). null se nao achou lugar ou
## se ja ha o maximo vivo. da_noite (lote D5): goblin da noite, na casa dada, fora do maximo.
func nascer(casa := Vector2i(-1, -1), da_noite := false) -> Node2D:
	if not da_noite:  # o da noite: o bando_noite ja espera na torre e tem contagem propria
		if parados or vivos().size() >= MAXIMO_VIVOS:
			return null
	if casa.x < 0:
		casa = _casa_para_nascer()
		if casa.x < 0:
			return null
	var g: Node2D = CENA_GOBLIN.instantiate()
	_contador += 1
	g.name = ("GoblinNoite%d" if da_noite else "Goblin%d") % _contador
	g.da_noite = da_noite
	mapa.objetos.add_child(g)
	g.configurar(mapa, heroi, self, casa, fmod(_contador * 0.07, g.INTERVALO_BUSCA))
	g.morreu.connect(_ao_morrer)
	return g


## Casa de nivel 2, livre, longe do heroi e dos outros goblins. (-1, -1) se nao achar.
## So na parte montada do mapa (na rua 3x3, a rua toda).
func _casa_para_nascer() -> Vector2i:
	var outros := vivos()
	var area: Rect2i = mapa.area_montada() if mapa.has_method("area_montada") else Rect2i(0, 0, mapa.TAMANHO, mapa.TAMANHO)
	for i in 300:
		var c := Vector2i(_rng.randi_range(area.position.x, area.end.x - 1), _rng.randi_range(area.position.y, area.end.y - 1))
		if mapa.nivel_em(c) != NIVEL_NASCER or not mapa.cabe(Vector2(c), 0.25, true):
			continue
		if heroi != null and Vector2(c).distance_to(heroi.pos_mapa) < distancia_heroi:
			continue
		if mapa.has_method("a_vista") and mapa.a_vista(c):
			continue  # mundo grande: nunca nasce na tela
		if mapa.has_method("nascer_proibido") and mapa.nascer_proibido(c):
			continue  # mundo grande: nunca dentro da vila
		if outros.any(func(g): return Vector2(c).distance_to(g.pos_mapa) < DISTANCIA_ENTRE_GOBLINS):
			continue
		return c
	return Vector2i(-1, -1)


## Para (true) ou solta (false) o bando inteiro (modo torre do mundo grande): parado, ninguem
## anda, ataca (a animacao para junto, entao o quadro do dano nao chega), nasce nem renasce.
func definir_parados(valor: bool) -> void:
	parados = valor
	for g in todos_vivos():
		g.process_mode = Node.PROCESS_MODE_DISABLED if valor else Node.PROCESS_MODE_INHERIT
		if valor:
			soltar_vez(g)
			if g.estado == g.Estado.ATACAR:
				g.estado = g.Estado.PERSEGUIR


## Tira todos os goblins e moedas (sem moedas nem renascer). Usado pelos testes.
func limpar() -> void:
	for g in get_tree().get_nodes_in_group("inimigos"):
		if g.get("bando") == self:
			g.remove_from_group("inimigos")
			g.queue_free()
	for m in moedas:
		m.queue_free()
	moedas.clear()
	atacantes.clear()
	renascer_em.clear()


# ---------------------------------------------------------------- vez de atacar

## O goblin pede para atacar: sim se ja tem a vez ou se ha vaga (no maximo 2).
func pedir_vez(g: Node2D) -> bool:
	if g in atacantes:
		return true
	if atacantes.size() >= MAXIMO_ATACANDO:
		return false
	atacantes.append(g)
	return true


func tem_vez(g: Node2D) -> bool:
	return g in atacantes


func vagas() -> int:
	return MAXIMO_ATACANDO - atacantes.size()


func soltar_vez(g: Node2D) -> void:
	atacantes.erase(g)


# ---------------------------------------------------------------- morte e moedas

func _ao_morrer(g: Node2D) -> void:
	soltar_vez(g)
	if not g.da_noite:  # lote D5: o da noite nao renasce
		renascer_em.append(relogio + TEMPO_RENASCER)
	soltar_moedas(g.pos_mapa, _rng.randi_range(MOEDAS_MIN, MOEDAS_MAX))


## Espalha qtd moedas em volta de p (casas), em lugares onde o heroi alcanca.
func soltar_moedas(p: Vector2, qtd: int) -> void:
	for i in qtd:
		var pos := p
		for t in 6:
			var tentativa := p + Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * ESPALHAR_MOEDAS
			if mapa.cabe(tentativa, 0.1):
				pos = tentativa
				break
		var m: Node2D = Moeda.new()
		m.pos_mapa = pos
		m.nasceu = relogio
		mapa.objetos.add_child(m)
		m.position = mapa.mundo_de(pos)
		moedas.append(m)


func _pegar_moedas() -> void:
	if heroi == null or heroi.desmaiado or moedas.is_empty():
		return
	var pegou := 0
	for m in moedas.duplicate():
		if m.pos_mapa.distance_to(heroi.pos_mapa) <= RAIO_PEGAR:
			moedas.erase(m)
			m.queue_free()
			pegou += OURO_POR_MOEDA
	if pegou > 0:
		Jogo.somar_saque(pegou)
		Save.salvar_agora()  # o saque e mudanca importante: grava na hora
		if mapa.has_method("conferir_saque") and mapa.conferir_saque() > 0:
			return  # mundo grande: pegou dentro da vila, ja virou ouro (o mapa mostra o "+N ouro")
		var n := NumeroDano.mostrar(mapa, heroi.position + Vector2(0, -26), pegou, COR_OURO)
		n.text = "+%d ouro" % pegou


func _sumir_moedas() -> void:
	for m in moedas.duplicate():
		if relogio - m.nasceu >= TEMPO_MOEDA:
			moedas.erase(m)
			m.queue_free()


## Na rua, o morto renasce quando passa o tempo. Seguindo o heroi, so sai da lista (a vaga
## e preenchida pelo _seguir_heroi, a 14 casas ou mais).
func _renascer() -> void:
	for i in range(renascer_em.size() - 1, -1, -1):
		if relogio < renascer_em[i]:
			continue
		if seguir_heroi:
			renascer_em.remove_at(i)
		elif nascer() != null:
			renascer_em.remove_at(i)


## Mundo grande, a cada 2 s: tira quem ficou fora da parte montada e faz nascer o que falta
## (tamanho do bando - vivos - mortos esperando). Se nao achar lugar, para ate a proxima.
func _seguir_heroi() -> void:
	if relogio < _proxima_conferida:
		return
	_proxima_conferida = relogio + INTERVALO_SEGUIR
	var area: Rect2i = mapa.area_montada()
	for g in vivos():
		if not area.has_point(Vector2i(roundi(g.pos_mapa.x), roundi(g.pos_mapa.y))):
			soltar_vez(g)
			g.remove_from_group("inimigos")
			g.queue_free()
	var falta := tamanho_bando - vivos().size() - renascer_em.size()
	for i in falta:
		if nascer() == null:
			break
