extends RefCounted
## Lote M5a, vila com origem: a base pode ficar em qualquer lugar do mundo. Monta a mesma base
## duas vezes, uma no centro padrao (32, 32) e outra com o centro em (90, 70), e confere que
## tudo da as mesmas respostas, so deslocadas: chao, divisa, fosso, cruz de terra, ponte,
## natureza, construir, patio (3x3 e 4x4), mover, muralha e passagem, reorganizar, tropas,
## caminho das tropas e o lugar do heroi. Repete nas areas 14, 18 e 24 (castelo nivel 1, 2 e 3).
## As copias quebradas (patio ignorando a origem, castelo fixo em (30, 30)) precisam reprovar.

const CopiaMapa := preload("res://testes/copia_mapa.gd")  ## M5f2: copias da base pela cadeia (camada da vila)
const T0 := 1_950_000_000
const MapaBase := preload("res://base/mapa_base.gd")
const CENTRO_OUTRO := Vector2i(90, 70)
## Casas da vila PADRAO onde o cenario poe as construcoes (no outro centro, deslocadas).
const CANTO_QUARTEL := Vector2i(26, 26)
const CANTO_SERRARIAS := Vector2i(34, 26)  ## duas no mesmo canto: a reorganizacao separa
const MUROS: Array[Vector2i] = [Vector2i(27, 35), Vector2i(28, 35), Vector2i(29, 35)]
const MURO_NOVO := Vector2i(26, 36)        ## construido pelo teste
const SERRARIA_MOVIDA := Vector2i(34, 35)  ## para onde o teste tenta mover uma serraria
const PASSO_AMOSTRA := 3  ## conferencias caras (busca de caminho) olham 1 casa a cada 3
## Areas do castelo nivel 1, 2 e 3 e o nivel do quartel posto (3x3 ate o 2; 4x4 no 3).
const NIVEIS := [[1, 14, 1], [2, 18, 1], [3, 24, 3]]

var r
var jogo: Node
var mapa: Node2D
var save: Node
var _guardado: Dictionary
var _originais: Array
var _relogio_antes := -1


func rodar(executor, j: Node, m: Node2D, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	_guardado = jogo.exportar_estado()
	_originais = jogo.construcoes
	_relogio_antes = jogo.relogio_teste
	var modo_antes: String = jogo.modo_camera
	jogo.relogio_teste = T0
	_funcoes_sem_cena()
	_jogo_no_centro()
	await _padrao_igual_a_antes()
	for n in NIVEIS:
		await _mesmas_respostas(n[0], n[1], n[2])
	await _copia_patio_sem_origem()
	_copia_castelo_fixo()
	jogo.relogio_teste = _relogio_antes
	jogo.novo_jogo()  # volta o centro padrao antes de devolver a partida
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	jogo.mudar_modo_camera(modo_antes)
	mapa._aplicar_modo(jogo.modo_camera)
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

## Base nova aberta do jeito do jogo, com o centro que estiver em Jogo.centro_vila.
func _abrir_base(s: GDScript = null) -> Node:
	var b: Node = load("res://base/base.tscn").instantiate()
	if s != null:
		b.set_script(s)
	r.root.add_child(b)
	await r.process_frame
	return b


func _fechar_base(b: Node) -> void:
	r.root.remove_child(b)
	b.free()


## Partida nova com a vila em "centro", o castelo no nivel dado (pronto) e o cenario: um
## quartel, duas serrarias empilhadas (a base reorganiza ao abrir), 3 muros e 3 soldados.
func _cenario(centro: Vector2i, nivel_castelo: int, nivel_quartel: int) -> void:
	jogo.novo_jogo(centro)
	jogo.relogio_teste = T0
	var d := centro - MapaBase.CENTRO_PADRAO
	var cast: Dictionary = jogo.castelo()
	cast["nivel"] = nivel_castelo
	cast.fim_obra = T0 - 1
	var q: Dictionary = jogo.adicionar_construcao("quartel", CANTO_QUARTEL + d, true)
	q["nivel"] = nivel_quartel
	jogo.adicionar_construcao("serraria", CANTO_SERRARIAS + d, true)
	jogo.adicionar_construcao("serraria", CANTO_SERRARIAS + d, true)
	for m in MUROS:
		jogo.adicionar_construcao("muro", m + d, true)
	jogo.exercito = {"soldado": 3}
	jogo.recursos["pedra"] = 500
	# o patio (ate 4x4) sem arvore nem pedra: as tropas aparecem nas 3 areas
	for y in range(4):
		for x in range(4):
			var k := CANTO_QUARTEL + Vector2i(x, 3 + y) + d
			jogo.removidos.append([k.x, k.y])
	# e as casas das acoes do teste (o muro novo e o lugar da serraria movida)
	var livres: Array[Vector2i] = [MURO_NOVO]
	for y in range(3):
		for x in range(3):
			livres.append(SERRARIA_MOVIDA + Vector2i(x, y))
	for k in livres:
		jogo.removidos.append([k.x + d.x, k.y + d.y])


## Nome de quem ocupa a casa: construcao (tipo e id) ou natureza (nome).
static func _dono(n) -> String:
	if n == null:
		return ""
	if "dados" in n and n.dados is Dictionary:
		return "%s#%d" % [n.dados.tipo, int(n.dados.id_unico)]
	return str(n.get_meta("nome", "?"))


## Lista ordenada das casas (relativas: menos "d") de um dicionario ou lista de casas.
static func _rel_lista(casas, d: Vector2i) -> Array:
	var lista := []
	for k in casas:
		lista.append([k.x - d.x, k.y - d.y])
	lista.sort()
	return lista


## Tudo o que a base responde, com as casas na vila padrao (casa - d): chave -> valor.
## O mesmo cenario no centro padrao e no outro centro tem que dar o mesmo dicionario.
func _registro(b: Node, d: Vector2i, nivel_quartel: int) -> Dictionary:
	var reg := {}
	reg["centro"] = b.centro_vila - d
	reg["lado_area"] = b.lado_area()
	reg["canto_area"] = b.canto_area() - d
	reg["ultima_da_area"] = b.ultima_da_area() - d
	reg["castelo"] = b.canto_castelo() - d
	reg["torre"] = b.casa_torre_comando() - d
	reg["heroi_inicial"] = b.casa_inicial_heroi() - d
	reg["heroi"] = b.heroi.casa_de(b.heroi.pos_mapa) - d
	reg["perto_da_torre"] = b.perto_da_torre()
	reg["ponte"] = _rel_lista(b.casas_ponte, d)
	reg["saida_ponte"] = _rel_lista(b.casas_saida, d)
	reg["chegada_ponte"] = b.casa_chegada_ponte() - d
	reg["destino_ponte"] = b.destino_saida
	# chao e quem ocupa cada casa do mapa (base + divisa + fosso)
	var a: Vector2i = b.primeira_casa()
	var z: Vector2i = b.ultima_casa()
	reg["mapa"] = [a - d, z - d]
	for y in range(a.y - 1, z.y + 2):
		for x in range(a.x - 1, z.x + 2):
			var k := Vector2i(x, y)
			var rk := k - d
			reg["casa %s" % rk] = [b.chao.get_cell_source_id(k), b.dentro_do_mapa(k), b.dentro_da_base(k),
				b.dentro_da_area(k), b.na_divisa(k), b.no_fosso(k), b.no_caminho(k), b.pode_andar(k),
				_dono(b.ocupacao.get(k)), b.motivo_casa_nao_serve(k), b.motivo_casa_patio(k)]
	# construir: cada tipo em cada canto da area (quartel com patio 3x3 e 4x4 por amostra)
	b.tropas_patio.caminho.atualizar()
	var grade: AStarGrid2D = b.tropas_patio.caminho.grade
	reg["grade das tropas"] = Rect2i(grade.region.position - d, grade.region.size)
	var ca: Vector2i = b.canto_area()
	var ua: Vector2i = b.ultima_da_area()
	for y in range(ca.y - 1, ua.y + 2):
		for x in range(ca.x - 1, ua.x + 2):
			var k := Vector2i(x, y)
			var rk := k - d
			reg["cabe %s" % rk] = [b.motivo_nao_cabe("muro", k), b.motivo_nao_cabe("serraria", k),
				b.fecharia_passagem("muro", k), _rel_lista(b.casas_patio("quartel", k, 1), d),
				_rel_lista(b.casas_patio("quartel", k, 3), d)]
			if posmod(rk.x, PASSO_AMOSTRA) == 0 and posmod(rk.y, PASSO_AMOSTRA) == 0:
				reg["quartel %s" % rk] = [b.motivo_nao_cabe("quartel", k, null, 1),
					b.motivo_nao_cabe("quartel", k, null, 3), b.casa_com_caminho_ate_torre(k) - d]
			reg["tropa livre %s" % rk] = b.tropas_patio.caminho.livre(k)
	# passagem, patios, construcoes, tropas
	reg["alcancaveis"] = _rel_lista(b.alcancaveis().keys(), d)
	reg["alvos da passagem"] = b.alvos_da_passagem().map(func(g): return _rel_lista(g, d))
	var p: Dictionary = b.patios()
	var patios := []
	for k in p:
		patios.append([k.x - d.x, k.y - d.y, _dono(p[k])])
	patios.sort()
	reg["patios"] = patios
	reg["sem_patio"] = b.quarteis_sem_patio().map(func(n): return _dono(n))
	reg["construcoes"] = _construcoes(d)
	reg["tropas"] = _rel_lista(b.tropas_patio.tropas().map(func(t): return b.casa_da_posicao(t.global_position)), d)
	reg["nivel_quartel"] = nivel_quartel
	reg["reorganizou"] = b.reorganizou
	return reg


## Construcoes do Jogo: [tipo, id, canto relativo, guardada], ordenadas.
func _construcoes(d: Vector2i) -> Array:
	var lista := []
	for c in jogo.construcoes:
		lista.append([c.tipo, int(c.id_unico), int(c.casa[0]) - d.x, int(c.casa[1]) - d.y, jogo.esta_guardada(c)])
	lista.sort()
	return lista


## Acoes de verdade na base: construir um muro, mover uma serraria (para um lugar que serve
## e para um que nao serve), remover um muro. Devolve o que cada uma respondeu e o estado depois.
func _acoes(b: Node, d: Vector2i) -> Dictionary:
	var reg := {}
	reg["construiu muro"] = b.construir("muro", MURO_NOVO + d)
	reg["muro no caminho"] = b.construir("muro", b.casa_chegada_ponte() + Vector2i(-2, 0))
	var serraria: Node2D = null
	for n in b.objetos.get_children():
		if "dados" in n and n.dados is Dictionary and n.dados.tipo == "serraria":
			if serraria == null or int(n.dados.id_unico) < int(serraria.dados.id_unico):
				serraria = n
	reg["serraria"] = serraria != null
	if serraria != null:
		reg["moveu"] = b.mover_construcao(serraria, SERRARIA_MOVIDA + d)
		reg["moveu para o castelo"] = b.mover_construcao(serraria, b.canto_castelo())
		reg["serraria canto"] = serraria.dados_casa() - d
	var muro = b.muros.get(MURO_NOVO + d)  # o de MUROS pode ter sido movido pela reorganizacao
	reg["removeu muro"] = b.remover_construcao(muro) if muro != null else -1
	reg["construcoes"] = _construcoes(d)
	reg["alcancaveis"] = _rel_lista(b.alcancaveis().keys(), d)
	reg["sem_patio"] = b.quarteis_sem_patio().map(func(n): return _dono(n))
	return reg


## Chaves cujo valor difere entre os dois registros (no maximo "qtd", para a mensagem).
static func _diferencas(a: Dictionary, b: Dictionary, qtd := 4) -> Array:
	var lista := []
	for k in a:
		if not b.has(k) or str(a[k]) != str(b[k]):
			lista.append("%s: %s / %s" % [k, str(a[k]).left(80), str(b.get(k, "(falta)")).left(80)])
			if lista.size() >= qtd:
				return lista
	for k in b:
		if not a.has(k):
			lista.append("%s: (falta) / %s" % [k, str(b[k]).left(80)])
			if lista.size() >= qtd:
				return lista
	return lista


# ---------------------------------------------------------------- testes

## As funcoes sem cena: no centro padrao a casa nao muda; noutro centro anda o mesmo tanto.
func _funcoes_sem_cena() -> void:
	var d := CENTRO_OUTRO - MapaBase.CENTRO_PADRAO
	r.checar("vila com origem: no centro padrao as casas nao mudam",
		MapaBase.no_centro_em(MapaBase.CANTO_CASTELO, MapaBase.CENTRO_PADRAO) == MapaBase.CANTO_CASTELO
		and MapaBase.no_centro_em(MapaBase.CASA_TORRE_COMANDO, MapaBase.CENTRO_PADRAO) == MapaBase.CASA_TORRE_COMANDO
		and MapaBase.CENTRO_PADRAO == Vector2i(32, 32))
	r.checar("vila com origem: com o centro em (90, 70) o castelo vai para (88, 68)",
		MapaBase.no_centro_em(MapaBase.CANTO_CASTELO, CENTRO_OUTRO) == MapaBase.CANTO_CASTELO + d
		and MapaBase.no_centro_em(MapaBase.CANTO_CASTELO, CENTRO_OUTRO) == Vector2i(88, 68))


## O castelo, a torre e o heroi da partida nova saem do centro da vila.
static func _vila_no_centro(j: Node, centro: Vector2i) -> bool:
	var d := centro - MapaBase.CENTRO_PADRAO
	var cast: Dictionary = j.castelo()
	var torre := {}
	for c in j.construcoes:
		if c.tipo == "torre_comando":
			torre = c
	var h: Array = j.heroi.posicoes.base.casa
	return j.centro_vila == centro and not cast.is_empty() and not torre.is_empty() \
		and Vector2i(cast.casa[0], cast.casa[1]) == MapaBase.CANTO_CASTELO + d \
		and Vector2i(torre.casa[0], torre.casa[1]) == MapaBase.CASA_TORRE_COMANDO + d \
		and Vector2i(h[0], h[1]) == MapaBase.CASA_INICIAL_HEROI + d


func _jogo_no_centro() -> void:
	jogo.novo_jogo()
	r.checar("vila com origem: jogo novo com a vila padrao (castelo (30, 30), torre (35, 32))",
		_vila_no_centro(jogo, MapaBase.CENTRO_PADRAO) and jogo.castelo().casa == [30, 30])
	jogo.novo_jogo(CENTRO_OUTRO)
	r.checar("vila com origem: jogo novo com o centro em (90, 70) poe castelo, torre e heroi deslocados",
		_vila_no_centro(jogo, CENTRO_OUTRO))
	var dif := CENTRO_OUTRO - MapaBase.CENTRO_PADRAO
	jogo.voltar_desmaiado()
	var h: Array = jogo.heroi.posicoes.base.casa
	r.checar("vila com origem: desmaiar com o centro em (90, 70) volta o heroi para o lugar dele, deslocado",
		Vector2i(h[0], h[1]) == MapaBase.CASA_INICIAL_HEROI + dif, str(h))
	jogo.entrar_pela_ponte("base")
	h = jogo.heroi.posicoes.base.casa
	r.checar("vila com origem: entrar pela ponte com o centro em (90, 70) poe o heroi na chegada da ponte, deslocada",
		Vector2i(h[0], h[1]) == MapaBase.CASA_CHEGADA_PONTE + dif, str(h))
	var d: Dictionary = jogo.exportar_estado()
	jogo.aplicar_estado(d)
	r.checar("vila com origem: o centro nao vai para o save (v10 abre na vila padrao)",
		not d.has("centro_vila") and jogo.centro_vila == MapaBase.CENTRO_PADRAO and save.VERSAO == 10)
	jogo.novo_jogo()
	r.checar("vila com origem: novo_jogo() sem centro volta para o padrao",
		jogo.centro_vila == MapaBase.CENTRO_PADRAO)


## Na vila padrao as funcoes novas dao as mesmas casas das constantes de sempre.
func _padrao_igual_a_antes() -> void:
	jogo.novo_jogo()
	var b := await _abrir_base()
	r.checar("vila com origem: na vila padrao as funcoes dao as constantes de sempre",
		b.centro_vila == MapaBase.CENTRO_PADRAO and b.deslocamento() == Vector2i.ZERO
		and b.canto_castelo() == MapaBase.CANTO_CASTELO and b.casa_torre_comando() == MapaBase.CASA_TORRE_COMANDO
		and b.casa_inicial_heroi() == MapaBase.CASA_INICIAL_HEROI and b.casa_chegada_ponte() == MapaBase.CASA_CHEGADA_PONTE
		and b.casas_ponte == MapaBase.CASAS_PONTE and b.casas_saida == MapaBase.CASAS_SAIDA_PONTE
		and b.primeira_casa() == Vector2i.ONE * MapaBase.PRIMEIRA_CASA and b.ultima_casa() == Vector2i.ONE * MapaBase.ULTIMA_CASA
		and b.inicio_base() == Vector2i.ONE * MapaBase.INICIO_BASE
		and b.canto_area() == Vector2i.ONE * b.inicio_area() and b.ultima_da_area() == Vector2i.ONE * b.fim_area()
		and b.chao.get_used_rect() == Rect2i(Vector2i.ONE * MapaBase.PRIMEIRA_CASA, Vector2i.ONE * (MapaBase.ULTIMA_CASA - MapaBase.PRIMEIRA_CASA + 1)),
		"%s %s %s" % [b.canto_area(), b.inicio_area(), b.chao.get_used_rect()])
	_fechar_base(b)


## O mesmo cenario no centro padrao e em (90, 70) da as mesmas respostas, deslocadas.
func _mesmas_respostas(nivel_castelo: int, lado: int, nivel_quartel: int) -> void:
	var d := CENTRO_OUTRO - MapaBase.CENTRO_PADRAO
	_cenario(MapaBase.CENTRO_PADRAO, nivel_castelo, nivel_quartel)
	var b0 := await _abrir_base()
	await r.process_frame
	var reg0 := _registro(b0, Vector2i.ZERO, nivel_quartel)
	var acoes0 := _acoes(b0, Vector2i.ZERO)
	_fechar_base(b0)

	_cenario(CENTRO_OUTRO, nivel_castelo, nivel_quartel)
	r.checar("area %d: o jogo novo com o centro em (90, 70) poe castelo, torre e heroi deslocados" % lado,
		_vila_no_centro(jogo, CENTRO_OUTRO))
	var b1 := await _abrir_base()
	await r.process_frame
	var reg1 := _registro(b1, d, nivel_quartel)
	var acoes1 := _acoes(b1, d)
	_fechar_base(b1)

	r.checar("area %d: o cenario serve (area, patio %dx%d, reorganizou, 3 tropas, muro construido)"
		% [lado, 3 if nivel_quartel < 3 else 4, 3 if nivel_quartel < 3 else 4],
		reg0.lado_area == lado and reg0.reorganizou and reg0.tropas.size() == 3
		and acoes0["construiu muro"] and acoes0.serraria and acoes0["removeu muro"] > 0
		and not acoes0["moveu para o castelo"],
		"%s %s %s" % [reg0.lado_area, reg0.tropas, acoes0])
	r.checar("area %d: centro em (90, 70) da as mesmas respostas que o padrao, deslocadas (chao, ponte, natureza, construir, patio, muralha, reorganizar, tropas, heroi)" % lado,
		_diferencas(reg0, reg1).is_empty(), str(_diferencas(reg0, reg1)))
	r.checar("area %d: construir, mover e remover com o centro em (90, 70) dao o mesmo resultado, deslocado" % lado,
		_diferencas(acoes0, acoes1).is_empty(), str(_diferencas(acoes0, acoes1)))
	r.checar("area %d: a base deslocada fica toda em outro lugar (nenhuma casa da vila padrao)" % lado,
		reg1.mapa == reg0.mapa and not Rect2i(Vector2i.ONE * MapaBase.PRIMEIRA_CASA,
			Vector2i.ONE * (MapaBase.ULTIMA_CASA - MapaBase.PRIMEIRA_CASA + 1)).has_point(CENTRO_OUTRO))


## So o patio de cada canto (barato): para a copia quebrada.
func _registro_patio(b: Node, d: Vector2i) -> Dictionary:
	var reg := {}
	var ca: Vector2i = b.canto_area()
	var ua: Vector2i = b.ultima_da_area()
	for y in range(ca.y, ua.y + 1):
		for x in range(ca.x, ua.x + 1):
			var k := Vector2i(x, y)
			reg["patio %s" % (k - d)] = [_rel_lista(b.casas_patio("quartel", k, 1), d),
				_rel_lista(b.casas_patio("quartel", k, 3), d)]
	var p: Dictionary = b.patios()
	reg["patios"] = _rel_lista(p.keys(), d)
	reg["sem_patio"] = b.quarteis_sem_patio().map(func(n): return _dono(n))
	return reg


## Copia quebrada: casas_patio calculado como se a vila estivesse no centro padrao.
func _copia_patio_sem_origem() -> void:
	var d := CENTRO_OUTRO - MapaBase.CENTRO_PADRAO
	_cenario(MapaBase.CENTRO_PADRAO, 1, 1)
	var b0 := await _abrir_base()
	var reg0 := _registro_patio(b0, Vector2i.ZERO)
	_fechar_base(b0)
	_cenario(CENTRO_OUTRO, 1, 1)
	var b1 := await _abrir_base()
	var reg1 := _registro_patio(b1, d)
	_fechar_base(b1)
	r.checar("patio: o de verdade da o mesmo patio deslocado (o teste passa)", _diferencas(reg0, reg1).is_empty(),
		str(_diferencas(reg0, reg1)))
	var de := "return casas_da_area(canto + Vector2i(-sobra_esquerda, tam.y), Vector2i(lado, lado))"
	# M5f2: casas_patio mora na camada da vila (a copia vem pela cadeia)
	var s: GDScript = CopiaMapa.copia(CopiaMapa.BASE, de,
		"return casas_da_area(canto - (centro_da_vila() - Vector2i(32, 32)) + Vector2i(-sobra_esquerda, tam.y), Vector2i(lado, lado))")
	var reprova := false
	if s != null:
		_cenario(CENTRO_OUTRO, 1, 1)
		var bq := await _abrir_base(s)
		reprova = not _diferencas(reg0, _registro_patio(bq, d)).is_empty()
		_fechar_base(bq)
	r.checar("copia quebrada (casas_patio ignorando a origem): o teste REPROVA", reprova)


## Copia quebrada do Jogo: o castelo da partida nova fixo em (30, 30).
func _copia_castelo_fixo() -> void:
	var fonte := FileAccess.get_file_as_string("res://autoload/jogo.gd")
	var de := 'adicionar_construcao("castelo", Mapa.no_centro_em(Mapa.CANTO_CASTELO, centro_vila), true)'
	var s := GDScript.new()
	s.source_code = fonte.replace(de, 'adicionar_construcao("castelo", Mapa.CANTO_CASTELO, true)')
	var reprova := false
	if s.source_code != fonte and s.reload() == OK:
		var copia: Node = s.new()
		copia.relogio_teste = T0
		copia.novo_jogo(CENTRO_OUTRO)
		reprova = not _vila_no_centro(copia, CENTRO_OUTRO)
		copia.free()
	r.checar("copia quebrada (canto do castelo fixo em (30, 30)): o teste REPROVA", reprova)
