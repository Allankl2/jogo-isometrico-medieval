extends RefCounted
## Testes do lote M1 do mapa novo: gerador do mundo por semente (mundo/gerador_mundo.gd e
## mundo/dados_mundo.gd). So dados, sem cena. Cada regra com copia quebrada que reprova:
## - mesma semente = mesmo mundo (e o mesmo resumo do PC no celular: pedido do QA);
## - caminho ligado da ponte ate a ultima coluna de terra, subindo no maximo 1 por coluna;
## - arvores e pedras so na terra, sem encostar, longe da chegada da ponte;
## - "redondo": toda casa andavel se liga a ponte (area fechada vira agua);
## - faixa de terra seca e segura perto da ponte (corrupcao pela regra da rua);
## - borda de mar quando pedida; pedacos de 16x16 que remontam o mundo;
## - custo de gerar no PC (no Redmi o medidor grava o tempo).
## Chamado por rodar_testes.gd: rodar(r). Nao mexe na partida.

const Gerador := preload("res://mundo/gerador_mundo.gd")
const Dados := preload("res://mundo/dados_mundo.gd")
const Bioma := preload("res://rua/bioma.gd")
const ResumoMapa := preload("res://medidor/resumo_mapa.gd")
const SEMENTES := [1, 2, 3, 7, 42, 99, 123, 2027, 4096, 31337, 65535, 100000, 777777, 9999991, 123456789,
	-5, -2027, 2147483647, 5000000000, 4611686018427387904]
## Teto do tempo de gerar no PC (provisorio). No Redmi conta uns 5 vezes mais.
const TETO_MS_3X3 := 60.0
const TETO_MS_12X12 := 2500.0
## Sementes do 12x12 com mar que tem area fechada antes do conserto (achadas pelo QA).
const SEMENTES_COM_CONSERTO := [5, 42]

var r


func rodar(executor) -> void:
	r = executor
	_mesma_semente()
	_caminho()
	_objetos()
	_redondo()
	_faixa_segura()
	_borda_de_mar()
	_pedacos()
	_custo()


func _copia(de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string("res://mundo/gerador_mundo.gd")
	if not de in fonte:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


# ---------------------------------------------------------------- mesma semente

func _mesma_semente() -> void:
	var a: RefCounted = Gerador.gerar(2027, 3)
	var b: RefCounted = Gerador.gerar(2027, 3)
	r.checar("mundo 3x3 pedacos (48x48 casas), semente 2027: igual nas duas vezes e igual ao resumo gravado (RESUMO_MUNDO_2027_3X3; o celular tem que dar o mesmo)",
		a.tamanho == 48 and a.resumo() == b.resumo() and a.chao == b.chao and a.objeto == b.objeto
		and a.resumo() == ResumoMapa.RESUMO_MUNDO_2027_3X3, "%s / %s" % [a.resumo(), ResumoMapa.RESUMO_MUNDO_2027_3X3])
	var diferentes := {}
	for s in SEMENTES:
		diferentes[Gerador.gerar(s, 3).resumo()] = true
	r.checar("%d sementes diferentes dao %d mundos diferentes (inclusive negativas e acima de 2^32)" % [SEMENTES.size(), SEMENTES.size()],
		diferentes.size() == SEMENTES.size(), "%d" % diferentes.size())
	var grande := 4611686018427387904 + 12345
	r.checar("semente grande (acima de 2^53) tambem repete o mesmo mundo",
		Gerador.gerar(grande, 3).resumo() == Gerador.gerar(grande, 3).resumo())
	var s := _copia("	rng.seed = hash([semente, etapa])\n", "	rng.randomize()\n")
	r.checar("copia quebrada (sorteio sem a semente): o teste do mesmo mundo REPROVA",
		s != null and s.gerar(2027, 3).resumo() != ResumoMapa.RESUMO_MUNDO_2027_3X3)


# ---------------------------------------------------------------- caminho

## Problemas do caminho: cada coluna de terra tem caminho, ele se liga de lado da chegada
## ate a ultima coluna, e nunca pula mais de 1 linha entre colunas vizinhas.
func _problemas_caminho(d: RefCounted, mar: int) -> Array:
	var p := []
	var ultima: int = d.tamanho - mar - 1
	var vistas := {d.chegada: true}
	var fila: Array[Vector2i] = [d.chegada]
	while not fila.is_empty():
		var c: Vector2i = fila.pop_back()
		for l in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var v: Vector2i = c + l
			if not vistas.has(v) and d.chao_em(v) == Dados.CAMINHO:
				vistas[v] = true
				fila.append(v)
	var chegou := false
	for c in vistas:
		if c.x == ultima:
			chegou = true
	if d.chao_em(d.chegada) != Dados.CAMINHO:
		p.append("chegada fora do caminho")
	if not chegou:
		p.append("caminho nao chega na coluna %d" % ultima)
	for y in d.tamanho:
		for x in d.tamanho:
			if d.chao_em(Vector2i(x, y)) == Dados.CAMINHO and not vistas.has(Vector2i(x, y)):
				p.append("pedaco de caminho solto em %s" % Vector2i(x, y))
				return p
	return p


func _caminho() -> void:
	var ruins := []
	for s in SEMENTES:
		var p := _problemas_caminho(Gerador.gerar(s, 3), 0)
		if not p.is_empty():
			ruins.append([s, p])
	for s in [2027, 5]:
		var p := _problemas_caminho(Gerador.gerar(s, 8, true), Gerador.BORDA_MAR)
		if not p.is_empty():
			ruins.append([s, "8x8", p])
	r.checar("caminho: sai da chegada da ponte e vai ligado (de lado, sem pulo) ate a outra borda, em %d mundos" % (SEMENTES.size() + 2),
		ruins.is_empty(), str(ruins))
	var c := _copia("		var novo := clampi(alvo, y - 1, y + 1)\n", "		var novo := alvo\n")
	var quebrou := false
	if c:
		for s in SEMENTES:
			if not _problemas_caminho(c.gerar(s, 3), 0).is_empty():
				quebrou = true
	r.checar("copia quebrada (o caminho pula linhas): o teste do caminho REPROVA", c != null and quebrou)


# ---------------------------------------------------------------- objetos

func _problemas_objetos(d: RefCounted) -> Array:
	var p := []
	var arvores := 0
	for y in d.tamanho:
		for x in d.tamanho:
			var c := Vector2i(x, y)
			var o: int = d.objeto_em(c)
			if o == Dados.NADA:
				continue
			if o == Dados.ARVORE:
				arvores += 1
			if d.chao_em(c) != Dados.TERRA:
				p.append("objeto fora da terra em %s" % c)
			if Vector2(c).distance_to(Vector2(d.chegada)) <= Gerador.LIVRE_PERTO_DA_PONTE:
				p.append("objeto perto da ponte em %s" % c)
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if (dx != 0 or dy != 0) and d.objeto_em(c + Vector2i(dx, dy)) != Dados.NADA:
						p.append("objetos encostados em %s" % c)
			if p.size() > 3:
				return p
	if arvores < 50:
		p.append("poucas arvores: %d" % arvores)
	return p


func _objetos() -> void:
	var ruins := []
	for s in SEMENTES:
		var p := _problemas_objetos(Gerador.gerar(s, 3))
		if not p.is_empty():
			ruins.append([s, p])
	r.checar("arvores e pedras so na terra (nunca no caminho, na agua ou no fosso), sem encostar e longe da chegada da ponte, em %d mundos" % SEMENTES.size(),
		ruins.is_empty(), str(ruins.slice(0, 2)))
	var c := _copia("		if d.chao_em(casa) != Dados.TERRA or d.objeto_em(casa) != Dados.NADA or _tem_vizinho(d, casa) \\\n",
		"		if d.objeto_em(casa) != Dados.NADA or _tem_vizinho(d, casa) \\\n")
	var quebrou := false
	if c:
		for s in SEMENTES.slice(0, 5):
			if not _problemas_objetos(c.gerar(s, 3)).is_empty():
				quebrou = true
	r.checar("copia quebrada (objeto em qualquer chao): o teste dos objetos REPROVA", c != null and quebrou)


# ---------------------------------------------------------------- redondo

## Quantas casas andaveis nao se ligam a chegada da ponte.
func _fechadas(d: RefCounted) -> int:
	var vistas: Dictionary = Gerador.alcancaveis(d)
	var n := 0
	for y in d.tamanho:
		for x in d.tamanho:
			if d.andavel(Vector2i(x, y)) and not vistas.has(Vector2i(x, y)):
				n += 1
	return n


## Mundo feito a mao: 16x16, fosso, caminho curto e um anel de agua fechando 3x3 casas
## de terra (com uma arvore no meio).
func _mundo_com_bolsao() -> RefCounted:
	var d: RefCounted = Dados.new(1, 16)
	d.chegada = Vector2i(2, 8)
	for y in 16:
		for x in 16:
			var c := Vector2i(x, y)
			d.chao[d.indice(c)] = Dados.FOSSO if x < 2 else Dados.TERRA
			if x >= 10 and x <= 14 and y >= 10 and y <= 14 and (x == 10 or x == 14 or y == 10 or y == 14):
				d.chao[d.indice(c)] = Dados.AGUA
	d.objeto[d.indice(Vector2i(12, 12))] = Dados.ARVORE
	return d


func _redondo() -> void:
	var ruins := []
	var total := 0
	for s in SEMENTES:
		var d: RefCounted = Gerador.gerar(s, 3)
		total += d.consertos
		if _fechadas(d) > 0:
			ruins.append(s)
	for s in [2027, 5]:
		if _fechadas(Gerador.gerar(s, 8, true)) > 0:
			ruins.append([s, "8x8"])
	r.checar("redondo: toda casa onde se anda se liga a ponte (nenhuma area fechada), em %d mundos" % (SEMENTES.size() + 2),
		ruins.is_empty(), str(ruins))
	print("    (casas de area fechada consertadas nos %d mundos 3x3: %d)" % [SEMENTES.size(), total])
	var d := _mundo_com_bolsao()
	var antes := _fechadas(d)
	var mudou: int = Gerador.fechar_areas(d)
	r.checar("redondo: area fechada por agua (3x3 casas com arvore) vira agua; o resto nao muda",
		antes == 8 and mudou == 9 and _fechadas(d) == 0 and d.objeto_em(Vector2i(12, 12)) == Dados.NADA
		and d.chao_em(Vector2i(12, 12)) == Dados.AGUA and d.chao_em(Vector2i(5, 5)) == Dados.TERRA,
		"antes %d, mudou %d" % [antes, mudou])
	var c := _copia("			d.chao[d.indice(c)] = Dados.AGUA\n			d.objeto[d.indice(c)] = Dados.NADA\n",
		"			d.objeto[d.indice(c)] = Dados.NADA\n")
	var q: RefCounted = _mundo_com_bolsao()
	if c:
		c.fechar_areas(q)
	r.checar("copia quebrada (nao fecha a area): o teste do redondo REPROVA", c != null and _fechadas(q) > 0)
	_conserto_nos_gerados()
	_base_protegida()


## Mundos gerados que precisam do conserto (pedido do QA, 22/12): 12x12 com mar, sementes
## 5 e 42, com 1 casa fechada cada antes do conserto. O conserto tem que rodar no gerar().
func _conserto_nos_gerados() -> void:
	var ruins := []
	for s in SEMENTES_COM_CONSERTO:
		var d: RefCounted = Gerador.gerar(s, 12, true)
		if d.consertos == 0 or _fechadas(d) > 0:
			ruins.append([s, d.consertos, _fechadas(d)])
	r.checar("redondo nos mundos gerados: 12x12 com mar, sementes %s, o conserto rodou e nenhuma area ficou fechada" % str(SEMENTES_COM_CONSERTO),
		ruins.is_empty(), str(ruins))
	var c := _copia("	fechar_areas(d)\n	return d\n", "	return d\n")
	var quebrou := false
	if c:
		for s in SEMENTES_COM_CONSERTO:
			if _fechadas(c.gerar(s, 12, true)) > 0:
				quebrou = true
	r.checar("copia quebrada (gerar() sem a chamada do conserto): o teste dos mundos gerados REPROVA", quebrou)


## Mundo com a area fechada e com a "base" (protegida) em volta dela: o conserto nao mexe
## em nenhuma casa da base, nem na terra, nem na arvore; fora dela conserta normal.
func _base_intacta(g) -> Array:
	var d := _mundo_com_bolsao()
	d.protegida = Rect2i(9, 9, 7, 7)  # cobre o anel de agua e a terra fechada
	var fora := Vector2i(5, 13)       # outra area fechada, fora da base
	for v in [Vector2i(4, 12), Vector2i(5, 12), Vector2i(6, 12), Vector2i(4, 14), Vector2i(5, 14),
			Vector2i(6, 14), Vector2i(4, 13), Vector2i(6, 13)]:
		d.chao[d.indice(v)] = Dados.AGUA
	var antes: PackedByteArray = d.chao.duplicate()
	var objs: PackedByteArray = d.objeto.duplicate()
	g.fechar_areas(d)
	var p := []
	for y in 16:
		for x in 16:
			var c := Vector2i(x, y)
			if d.protegida.has_point(c) and (d.chao_em(c) != antes[d.indice(c)] or d.objeto_em(c) != objs[d.indice(c)]):
				p.append("base mudou em %s" % c)
	if d.chao_em(fora) != Dados.AGUA:
		p.append("fora da base nao consertou")
	return p


func _base_protegida() -> void:
	var p := _base_intacta(Gerador)
	r.checar("redondo: o conserto nunca mexe na area da base (terra fechada e arvore dentro dela ficam); fora dela conserta",
		p.is_empty(), str(p.slice(0, 3)))
	r.checar("mundo 3x3 com area protegida vazia sai igual ao de sempre (o resumo nao muda)",
		Gerador.gerar(2027, 3, false, Rect2i()).resumo() == ResumoMapa.RESUMO_MUNDO_2027_3X3)
	var c := _copia(" or d.protegida.has_point(c):", ":")
	r.checar("copia quebrada (conserto sem olhar a base): o teste da base protegida REPROVA",
		c != null and not _base_intacta(c).is_empty())
	_base_na_geracao()


## Areas de base de prova num mundo 6x6 com mar (96x96, ponte na linha 48): uma em cima do
## caminho, uma encostada no mar de cima, uma no canto do mar e uma no meio do mundo.
const BASES_DE_PROVA := [Rect2i(10, 38, 24, 24), Rect2i(50, 0, 24, 24), Rect2i(72, 72, 24, 24), Rect2i(40, 60, 24, 24)]


## Casas da area da base que alguma etapa mexeu (caminho, lagoa, mar, arvore ou pedra),
## gerando com o gerador "g" em varias sementes.
func _mexidas_na_base(g) -> Array:
	var p := []
	for s in [2027, 5, 42, 123, 99]:
		for area in BASES_DE_PROVA:
			var d: RefCounted = g.gerar(s, 6, true, area)
			for y in range(area.position.y, area.end.y):
				for x in range(area.position.x, area.end.x):
					var c := Vector2i(x, y)
					if d.chao_em(c) != Dados.TERRA or d.objeto_em(c) != Dados.NADA:
						p.append("semente %d, base %s: casa %s com chao %d e objeto %d" % [s, area, c, d.chao_em(c), d.objeto_em(c)])
						break
	return p


func _base_na_geracao() -> void:
	var p := _mexidas_na_base(Gerador)
	r.checar("area da base reservada: caminho, lagoas, mar, arvores e pedras nao entram nela (5 sementes x 4 lugares, inclusive em cima do caminho e do mar)",
		p.is_empty(), str(p.slice(0, 3)))
	var quebras := {
		"caminho": ["	if not d.protegida.has_point(c):\n		d.chao[d.indice(c)] = Dados.CAMINHO", "	if true:\n		d.chao[d.indice(c)] = Dados.CAMINHO"],
		"mar": [" and not protegida.has_point(Vector2i(x, y)):", ":"],
		"lagoas": [" \\\n						or d.protegida.has_point(casa):", ":"],
		"arvores e pedras": ["				or d.protegida.has_point(casa) \\\n", ""],
	}
	for etapa in quebras:
		var c := _copia(quebras[etapa][0], quebras[etapa][1])
		r.checar("copia quebrada (%s entra na base): o teste da base reservada REPROVA" % etapa,
			c != null and not _mexidas_na_base(c).is_empty())


# ---------------------------------------------------------------- faixa segura

func _problemas_bioma(d: RefCounted) -> Array:
	var p := []
	var bioma := Bioma.new(d.semente)
	var longe := 0
	var roxo := 0
	for y in d.tamanho:
		for x in d.tamanho:
			var c := Vector2i(x, y)
			var dist := Vector2(c).distance_to(Vector2(d.origem_corrupcao))
			if dist <= Bioma.DISTANCIA_LIMPA and d.nivel_em(c) != 0:
				p.append("perto da ponte e corrompido em %s" % c)
			if d.nivel_em(c) != bioma.nivel(c, Vector2i(Gerador.LARGURA_FOSSO - 1, d.tamanho / 2)):
				p.append("nivel fora da regra em %s" % c)
			if dist > Bioma.DISTANCIA_LIMPA + Bioma.DISTANCIA_TRANSICAO + 8:
				longe += 1
				if d.nivel_em(c) == 2:
					roxo += 1
			if p.size() > 3:
				return p
	if longe > 0 and roxo * 2 < longe:
		p.append("longe da ponte pouco roxo: %d de %d" % [roxo, longe])
	return p


func _faixa_segura() -> void:
	var ruins := []
	for s in SEMENTES.slice(0, 8):
		var p := _problemas_bioma(Gerador.gerar(s, 3))
		if not p.is_empty():
			ruins.append([s, p])
	r.checar("corrupcao: terra seca e segura perto da ponte (ate %.0f casas), roxo mais longe, pela regra da rua" % Bioma.DISTANCIA_LIMPA,
		ruins.is_empty(), str(ruins.slice(0, 2)))
	var c := _copia("			d.nivel[y * lado + x] = bioma.nivel(Vector2i(x, y), d.origem_corrupcao)\n",
		"			d.nivel[y * lado + x] = bioma.nivel(Vector2i(x, y), Vector2i(lado - 1, lado / 2))\n")
	r.checar("copia quebrada (corrupcao medida do outro lado do mundo): o teste da faixa segura REPROVA",
		c != null and not _problemas_bioma(c.gerar(2027, 3)).is_empty())


# ---------------------------------------------------------------- borda de mar

func _problemas_mar(d: RefCounted) -> Array:
	var p := []
	var m := Gerador.BORDA_MAR
	for y in d.tamanho:
		for x in range(Gerador.LARGURA_FOSSO, d.tamanho):
			if (y < m or y >= d.tamanho - m or x >= d.tamanho - m) and d.chao_em(Vector2i(x, y)) != Dados.AGUA:
				p.append("borda sem mar em %s" % Vector2i(x, y))
				return p
	return p


func _borda_de_mar() -> void:
	var d: RefCounted = Gerador.gerar(2027, 4, true)
	var sem: RefCounted = Gerador.gerar(2027, 4)
	r.checar("borda de mar (quando pedida): %d casas de mar em volta, menos no lado do fosso; caminho e areas continuam ligados" % Gerador.BORDA_MAR,
		_problemas_mar(d).is_empty() and _problemas_caminho(d, Gerador.BORDA_MAR).is_empty() and _fechadas(d) == 0
		and d.chao_em(Vector2i(0, 0)) == Dados.FOSSO and not _problemas_mar(sem).is_empty(), str(_problemas_mar(d)))
	var c := _copia("(y < mar or y >= lado - mar or x >= lado - mar)", "(y < mar or x >= lado - mar)")
	r.checar("copia quebrada (esquece o mar de baixo): o teste da borda de mar REPROVA",
		c != null and not _problemas_mar(c.gerar(2027, 4, true)).is_empty())


# ---------------------------------------------------------------- pedacos

## Remonta o mundo a partir dos pedacos (em ordem embaralhada).
func _remontar(d: RefCounted) -> bool:
	var chao := PackedByteArray()
	chao.resize(d.tamanho * d.tamanho)
	var objeto := chao.duplicate()
	var nivel := chao.duplicate()
	var lista := []
	for py in d.pedacos_de_lado():
		for px in d.pedacos_de_lado():
			lista.append(Vector2i(px, py))
	lista.shuffle()
	for p in lista:
		var pd: Dictionary = d.pedaco(p)
		if pd.chao.size() != Dados.LADO_PEDACO * Dados.LADO_PEDACO:
			return false
		for y in Dados.LADO_PEDACO:
			for x in Dados.LADO_PEDACO:
				var i: int = d.indice(pd.canto + Vector2i(x, y))
				var j := y * Dados.LADO_PEDACO + x
				chao[i] = pd.chao[j]
				objeto[i] = pd.objeto[j]
				nivel[i] = pd.nivel[j]
	return chao == d.chao and objeto == d.objeto and nivel == d.nivel


func _pedacos() -> void:
	var d: RefCounted = Gerador.gerar(2027, 3)
	r.checar("pedacos de 16x16: os 9 pedacos, em qualquer ordem, remontam o mundo igualzinho",
		d.pedacos_de_lado() == 3 and _remontar(d))
	var fonte := FileAccess.get_file_as_string("res://mundo/dados_mundo.gd")
	var s := GDScript.new()
	s.source_code = fonte.replace("	var canto := p * LADO_PEDACO\n", "	var canto := p * (LADO_PEDACO - 1)\n")
	var q: RefCounted = null
	if s.source_code != fonte and s.reload() == OK:
		q = s.new(d.semente, d.tamanho)
		q.chao = d.chao
		q.nivel = d.nivel
		q.objeto = d.objeto
	r.checar("copia quebrada (pedaco tirado do lugar errado): o teste dos pedacos REPROVA", q != null and not _remontar(q))


# ---------------------------------------------------------------- custo

func _custo() -> void:
	var t0 := Time.get_ticks_usec()
	var d3: RefCounted = Gerador.gerar(2027, 3)
	var ms3 := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	var d12: RefCounted = Gerador.gerar(2027, 12, true)
	var ms12 := (Time.get_ticks_usec() - t0) / 1000.0
	r.checar("custo no PC: gerar a rua 3x3 leva menos de %.0f ms e o mundo 12x12 (192x192 casas, com mar) menos de %.0f ms" % [TETO_MS_3X3, TETO_MS_12X12],
		ms3 < TETO_MS_3X3 and ms12 < TETO_MS_12X12, "3x3 %.1f ms, 12x12 %.1f ms" % [ms3, ms12])
	r.checar("mundo 12x12 com mar, semente 2027: igual ao resumo gravado (RESUMO_MUNDO_2027_12X12_MAR; o celular tem que dar o mesmo)",
		d12.tamanho == 192 and d12.resumo() == ResumoMapa.RESUMO_MUNDO_2027_12X12_MAR and _fechadas(d12) == 0,
		"%s / %s" % [d12.resumo(), ResumoMapa.RESUMO_MUNDO_2027_12X12_MAR])
	print("    (gerar: 3x3 %.1f ms; 12x12 com mar %.1f ms; consertos 12x12: %d; resumos %s %s)" % [ms3, ms12, d12.consertos, d3.resumo(), d12.resumo()])
