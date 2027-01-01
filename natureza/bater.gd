extends RefCounted
## Lote F1 (o novo comeco): o heroi bate em arvore e pedra, a pe, no mundo grande. Funcoes puras
## e a tremida; quem guarda as batidas e derruba e o mapa do mundo (mapa_mundo.bater_na_natureza),
## chamado pela espada (heroi/espada.gd) uma vez por golpe, no ultimo quadro de dano.
## - Os golpes sao os de sempre (estocada, arco e forte), com a mesma area, alcance e recarga.
## - Cada golpe conta 1 batida em 1 so alvo: o mais perto dentro da area. Golpe que acerta
##   inimigo nao conta.
## - BATIDAS_PARA_DERRUBAR batidas derrubam: o limpar de sempre (recurso, "+15", Jogo.removidos,
##   grava). As batidas ficam na memoria do mapa, por casa (nao vao para o save).
## - Leve: so as casas em volta do heroi (casas_em_volta), so durante o golpe.
## - Lote L1: so rende com a ferramenta certa na mochila (machado na arvore, picareta na pedra);
##   quem confere e o mapa do mundo. Sem ela o desenho so treme e nao conta batida.
## Numeros provisorios (o GDD nao define): as constantes daqui.

const Golpes := preload("res://combate/golpes.gd")

const BATIDAS_PARA_DERRUBAR := 3  ## batidas que derrubam a arvore ou a pedra
const TREMER_GRAUS := 3.0         ## quanto o desenho gira de um lado para o outro (em volta do pe)
const TREMER_S := 0.16            ## duracao da tremida
const TREMER_VAIVENS := 3         ## idas e vindas da tremida


## Raio (em casas) do quadrado olhado em volta do heroi: o maior alcance de golpe mais o corpo do alvo.
static func raio_busca() -> int:
	var maior := 0.0
	for g in Golpes.GOLPES.values():
		maior = maxf(maior, float(g.alcance))
	return ceili(maior + Golpes.RAIO_ALVO)


## Casas do quadrado em volta da casa de "origem" (posicao do heroi, em casas).
static func casas_em_volta(origem: Vector2) -> Array[Vector2i]:
	var c := Vector2i(roundi(origem.x), roundi(origem.y))
	var raio := raio_busca()
	var lista: Array[Vector2i] = []
	for y in range(-raio, raio + 1):
		for x in range(-raio, raio + 1):
			lista.append(c + Vector2i(x, y))
	return lista


## Indice do alvo do golpe entre "posicoes" (o mais perto dentro da area), ou -1 se nenhum.
static func escolher(golpe: String, origem: Vector2, frente: Vector2, posicoes: Array) -> int:
	var e := Golpes.escolher_alvos(golpe, origem, frente, posicoes, 1)
	return int(e[0]) if not e.is_empty() else -1


## A tremida de uma batida: o desenho gira um pouco em volta do pe e volta a 0 (sem arte nova).
static func tremer(s: Node2D) -> Tween:
	parar_tremor(s)
	var t := s.create_tween()
	var passo := TREMER_S / float(TREMER_VAIVENS + 1)
	for i in TREMER_VAIVENS:
		var lado := 1.0 if i % 2 == 0 else -1.0
		t.tween_property(s, "rotation_degrees", TREMER_GRAUS * lado, passo)
	t.tween_property(s, "rotation_degrees", 0.0, passo)
	s.set_meta("tremida", t)
	return t


## Para a tremida e poe o desenho reto (antes de derrubar: o desenho volta para a reserva).
static func parar_tremor(s: Node2D) -> void:
	if s.has_meta("tremida"):
		var t = s.get_meta("tremida")
		if t is Tween and t.is_valid():
			t.kill()
		s.remove_meta("tremida")
	s.rotation_degrees = 0.0
