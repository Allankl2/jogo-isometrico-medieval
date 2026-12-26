extends RefCounted
## A vila antiga vai para o mundo grande (lote M5h1, atras da chave Jogo.mundo_grande; so o
## M5h2 liga). Um save de antes do mundo (base e rua, com a marca Jogo.mudar_para_mundo) abre
## no mundo: o Telas, com os dados do mundo prontos e antes de trocar a cena, chama levar().
## Sem cena: so le os dados do mundo (mundo/dados_mundo.gd) e a foto do Jogo.
##
## - lugar(): o centro valido pela Fundacao mais perto do centro seco do mundo
##   (origem_corrupcao, em linha reta; empate: menor y, depois menor x) sem caminho do mundo
##   no 24x24; se nao ha nenhum assim, o valido mais perto;
## - o portao e o da regra (Fundacao.portao), nao o deslocado;
## - removidas(): as arvores e pedras do mundo que saem (vao para Jogo.removidos, sem render): as
##   do 14x14, da passagem e da cruz (Fundacao.casas_da_vila), da trilha (mundo/trilha.gd) e as
##   debaixo das construcoes, dos patios dos quarteis e dos muros. O resto fica. Os removidos da
##   base nao vao: eram da natureza da base, nao do mundo;
## - muros_a_tirar(): muro que fecha a passagem do portao novo (ate a torre, o heroi e o patio de
##   cada quartel, dentro do 26x26) sai e devolve o custo (5 de pedra). Por grupo, o trajeto que
##   passa por menos muros; sai so o muro desse trajeto. Bloqueio de outra construcao nao se
##   resolve aqui (nada mais sai);
## - arrumar(): a arrumacao que a base faz ao abrir (base/reorganizar_base.gd), pela regra da
##   base (sem olhar o chao dela): construcao sobreposta, fora da area ou no caminho muda de
##   lugar ou fica guardada, antes de a vila ir para o mundo;
## - levar(): so com o save lido "ok"; chama Jogo.mudar_vila_para() com tudo isso (heroi ao
##   lado da torre, no mundo). Devolve se gravou; se nao, tudo fica como era.

const Dados := preload("res://mundo/dados_mundo.gd")
const Fundacao := preload("res://mundo/fundacao.gd")
const Trilha := preload("res://mundo/trilha.gd")
const Mapa := preload("res://base/mapa_base.gd")
const Reorganizar := preload("res://base/reorganizar_base.gd")
const CAMINHO_MAPA_VILA := "res://construcoes/mapa_vila.gd"  ## patio do quartel (carregado so na hora)
const LADOS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const NENHUM := Vector2i(-1, -1)
const TIPO_MURO := "muro"
const TIPO_QUARTEL := "quartel"


## A base so pela regra (area, caminho, patios, lugar do heroi), sem o chao da cena: nada de
## agua ou rocha da base antiga conta, porque a vila vai para o mundo.
class BaseDaRegra extends "res://base/mapa_base.gd":
	func chao_bloqueia(_c: Vector2i) -> bool:
		return false


## Plano da arrumacao da base (Reorganizar.planejar) para a vila de hoje do Jogo, nas casas
## de hoje: id_unico -> {"casa": [x, y]} ou {"guardada": true}. Vazio = nada muda.
static func arrumar() -> Dictionary:
	var base := BaseDaRegra.new()
	base.centro_vila = Jogo.centro_vila
	var plano := Reorganizar.planejar(base, Jogo.construcoes)
	base.free()
	return plano


## Leva a vila antiga para o mundo "mundo" (dados do mundo grande). true se gravou.
static func levar(mundo: RefCounted) -> bool:
	if Save.estado_carga != "ok":
		return false  # so um save lido inteiro muda de lugar
	var centro := lugar(mundo)
	if centro == NENHUM:
		return false
	var portao := Fundacao.portao(mundo, centro)
	var plano := arrumar()
	var foto: Dictionary = Jogo.exportar_estado()
	foto["vila"] = Jogo.vila if not Jogo.vila.is_empty() else Jogo.vila_em(Jogo.centro_vila, 0)
	for c in foto.construcoes:
		c.merge(plano.get(int(c.id_unico), {}), true)  # a vila ja arrumada, como a base abriria
	var cs: Array = Jogo.deslocar_vila(foto, centro - Jogo.centro_vila).construcoes
	var rem := removidas(mundo, centro, portao, cs)
	var tirar := muros_a_tirar(mundo, centro, portao, cs, rem)
	return Jogo.mudar_vila_para(centro, {"portao": portao, "removidos": rem, "tirar": tirar, "no_mundo": true}.merged({"arrumar": plano}))


## Centro da vila antiga no mundo (ver o topo). NENHUM se nao ha lugar valido.
static func lugar(mundo: RefCounted) -> Vector2i:
	if mundo.tabelas_fundar.is_empty():
		Fundacao.preparar_tabelas(mundo)
	var lado: int = mundo.tamanho
	var cam := _tabela_caminho(mundo)
	var origem: Vector2i = mundo.origem_corrupcao
	var melhor := NENHUM
	var melhor_d := -1
	var reserva := NENHUM
	var reserva_d := -1
	for y in lado:
		for x in lado:
			var c := Vector2i(x, y)
			var d := (c - origem).length_squared()
			if melhor_d >= 0 and d >= melhor_d:
				continue
			if Fundacao.motivo_pela_tabela(mundo, c) != "":
				continue
			if reserva_d < 0 or d < reserva_d:
				reserva = c
				reserva_d = d
			if _soma(cam, lado + 1, Fundacao.area_base(c)) == 0:
				melhor = c
				melhor_d = d
	return melhor if melhor_d >= 0 else reserva


## Soma das casas de caminho do mundo de (0, 0) ate cada casa (como as tabelas da Fundacao).
static func _tabela_caminho(mundo: RefCounted) -> PackedInt32Array:
	var lado: int = mundo.tamanho
	var l := lado + 1
	var t := PackedInt32Array()
	t.resize(l * l)
	var chao: PackedByteArray = mundo.chao
	for y in lado:
		var linha := 0
		for x in lado:
			if chao[y * lado + x] == Dados.CAMINHO:
				linha += 1
			t[(y + 1) * l + x + 1] = t[y * l + x + 1] + linha
	return t


static func _soma(t: PackedInt32Array, l: int, a: Rect2i) -> int:
	return t[a.end.y * l + a.end.x] - t[a.position.y * l + a.end.x] \
		- t[a.end.y * l + a.position.x] + t[a.position.y * l + a.position.x]


## Casas do patio do quartel "c" (dados do Jogo), como mapa_vila.casas_patio(). [] se nao e quartel.
static func casas_patio(c: Dictionary) -> Array[Vector2i]:
	var l: Array[Vector2i] = []
	if c.tipo != TIPO_QUARTEL:
		return l
	var mv: GDScript = load(CAMINHO_MAPA_VILA)
	var nivel: int = mv.nivel_do_patio(c)
	var lado: int = mv.LADO_PATIO_POR_NIVEL.get(nivel, mv.LADO_PATIO_POR_NIVEL[1])
	var tam: Vector2i = Jogo.ficha(c.tipo).tamanho
	var canto := Vector2i(int(c.casa[0]), int(c.casa[1])) + Vector2i(-(lado - tam.x) / 2, tam.y)
	for y in lado:
		for x in lado:
			l.append(canto + Vector2i(x, y))
	return l


## Casas que a construcao "c" (dados do Jogo) ocupa.
static func casas_de(c: Dictionary) -> Array[Vector2i]:
	var l: Array[Vector2i] = []
	var tam: Vector2i = Jogo.ficha(c.tipo).tamanho
	for y in tam.y:
		for x in tam.x:
			l.append(Vector2i(int(c.casa[0]) + x, int(c.casa[1]) + y))
	return l


## Arvores e pedras do mundo que saem com a vila antiga em "centro" (ver o topo), em ordem e
## sem repetir. cs: as construcoes ja no lugar novo.
static func removidas(mundo: RefCounted, centro: Vector2i, portao: Vector2i, cs: Array) -> Array[Vector2i]:
	var casas: Array[Vector2i] = []
	casas.append_array(Fundacao.casas_da_vila(mundo, centro, portao))
	casas.append_array(Trilha.calcular(mundo, centro, portao))
	for c in cs:
		if c.get("guardada", false):
			continue  # guardada nao tem lugar
		casas.append_array(casas_de(c))
		casas.append_array(casas_patio(c))
	var ja := {}
	var lista: Array[Vector2i] = []
	for k in casas:
		if not ja.has(k) and mundo.dentro(k) and mundo.objeto_em(k) != Dados.NADA:
			ja[k] = true
			lista.append(k)
	return lista


## id_unico dos muros que fecham a passagem do portao novo (ver o topo), em ordem.
## cs: as construcoes ja no lugar novo; rem: as casas que ficam sem arvore nem pedra.
static func muros_a_tirar(mundo: RefCounted, centro: Vector2i, portao: Vector2i, cs: Array, rem: Array) -> Array:
	var area := Fundacao.area(centro)
	var muro_em := {}  # casa -> id do muro
	var fixa := {}     # casa de outra construcao (nao sai)
	var quarteis := []
	for c in cs:
		if c.get("guardada", false):
			continue
		for k in casas_de(c):
			if c.tipo == TIPO_MURO:
				muro_em[k] = int(c.id_unico)
			else:
				fixa[k] = true
		if c.tipo == TIPO_QUARTEL:
			quarteis.append(c)
	var sem := {}
	for k in rem:
		sem[k] = true
	var livre := {}  # casas por onde se passa (muro tambem, custando 1)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var k := Vector2i(x, y)
			if mundo.em_terra(k) and not fixa.has(k) \
					and (muro_em.has(k) or sem.has(k) or mundo.objeto_em(k) == Dados.NADA):
				livre[k] = true
	var grupos := []
	var torre: Vector2i = Mapa.no_centro_em(Mapa.CASA_TORRE_COMANDO, centro)
	grupos.append(LADOS.map(func(v): return torre + v))
	grupos.append([Mapa.no_centro_em(Mapa.CASA_INICIAL_HEROI, centro)])
	quarteis.sort_custom(func(a, b): return int(a.id_unico) < int(b.id_unico))
	for q in quarteis:
		grupos.append(casas_patio(q))
	var tirados := {}
	for g in grupos:
		for k in _muros_do_trajeto(portao, g, livre, muro_em, tirados):
			tirados[k] = true
	var ids := []
	for k in tirados:
		if not ids.has(muro_em[k]):
			ids.append(muro_em[k])
	ids.sort()
	return ids


## Trajeto do portao ate alguma casa do grupo que passa por menos muros (busca 0-1: muro ainda
## de pe custa 1, o resto 0). Devolve as casas de muro desse trajeto ([] se ja passa ou se nao
## chega nem tirando muros).
static func _muros_do_trajeto(portao: Vector2i, grupo: Array, livre: Dictionary, muro_em: Dictionary,
		tirados: Dictionary) -> Array:
	if not livre.has(portao):
		return []
	var alvo := {}
	for k in grupo:
		alvo[k] = true
	var custo := {portao: 1 if muro_em.has(portao) and not tirados.has(portao) else 0}
	var veio := {}
	var fila: Array[Vector2i] = [portao]  # busca 0-1: custo 0 entra na frente, 1 atras
	var feito := {}
	while not fila.is_empty():
		var c: Vector2i = fila.pop_front()
		if feito.has(c):
			continue
		feito[c] = true
		if alvo.has(c):
			var muros := []
			var k := c
			while true:
				if muro_em.has(k) and not tirados.has(k):
					muros.append(k)
				if k == portao:
					break
				k = veio[k]
			return muros
		for l in LADOS:
			var v: Vector2i = c + l
			if not livre.has(v) or feito.has(v):
				continue
			var passo := 1 if muro_em.has(v) and not tirados.has(v) else 0
			var novo: int = custo[c] + passo
			if custo.has(v) and custo[v] <= novo:
				continue
			custo[v] = novo
			veio[v] = c
			if passo == 0:
				fila.push_front(v)
			else:
				fila.push_back(v)
	return []
