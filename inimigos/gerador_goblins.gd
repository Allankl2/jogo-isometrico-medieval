extends Node
## Bando de goblins da rua: faz nascer, renascer e controla quem ataca.
## - nascem 3 a 5 goblins em casas de corrupcao (nivel 2), nunca a menos de 8 casas do
##   heroi; no maximo 5 vivos; cada morto renasce depois de 120 s;
## - no maximo 2 atacam o heroi ao mesmo tempo (os outros esperam em volta);
## - ao morrer, o goblin solta 3 a 5 moedas; o heroi pega passando a ate 0,6 casa
##   (vai para o saque) e elas somem depois de 60 s.
## Goblins e moedas nao sao gravados: a rua sempre comeca com um bando novo.
## Os tempos aqui sao de jogo (relogio proprio): nada disso fica salvo.

const CENA_GOBLIN := preload("res://inimigos/goblin.tscn")
const Moeda := preload("res://inimigos/moeda.gd")
const NumeroDano := preload("res://combate/numero_dano.gd")

# valores provisorios
const QTD_MIN := 3
const QTD_MAX := 5
const MAXIMO_VIVOS := 5
const DISTANCIA_MINIMA_HEROI := 8.0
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
var _rng := RandomNumberGenerator.new()
var _contador := 0


## Liga ao mapa (rua) e ao heroi e faz nascer o bando inicial.
func configurar(m: Node2D, h: Node2D, semente := 0) -> void:
	mapa = m
	heroi = h
	if semente != 0:
		_rng.seed = semente
	else:
		_rng.randomize()
	for i in _rng.randi_range(QTD_MIN, QTD_MAX):
		nascer()


func _process(delta: float) -> void:
	relogio += delta
	_pegar_moedas()
	_sumir_moedas()
	_renascer()


## Goblins vivos agora.
func vivos() -> Array:
	return get_tree().get_nodes_in_group("inimigos").filter(
		func(g): return g.get("bando") == self and g.esta_vivo())


## Faz nascer um goblin numa casa boa (ou na casa dada). null se nao achou lugar ou
## se ja ha o maximo vivo.
func nascer(casa := Vector2i(-1, -1)) -> Node2D:
	if vivos().size() >= MAXIMO_VIVOS:
		return null
	if casa.x < 0:
		casa = _casa_para_nascer()
		if casa.x < 0:
			return null
	var g: Node2D = CENA_GOBLIN.instantiate()
	_contador += 1
	g.name = "Goblin%d" % _contador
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
		if heroi != null and Vector2(c).distance_to(heroi.pos_mapa) < DISTANCIA_MINIMA_HEROI:
			continue
		if outros.any(func(g): return Vector2(c).distance_to(g.pos_mapa) < DISTANCIA_ENTRE_GOBLINS):
			continue
		return c
	return Vector2i(-1, -1)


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
		var n := NumeroDano.mostrar(mapa, heroi.position + Vector2(0, -26), pegou, COR_OURO)
		n.text = "+%d ouro" % pegou


func _sumir_moedas() -> void:
	for m in moedas.duplicate():
		if relogio - m.nasceu >= TEMPO_MOEDA:
			moedas.erase(m)
			m.queue_free()


func _renascer() -> void:
	for i in range(renascer_em.size() - 1, -1, -1):
		if relogio >= renascer_em[i] and nascer() != null:
			renascer_em.remove_at(i)
