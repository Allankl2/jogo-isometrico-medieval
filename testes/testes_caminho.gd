extends RefCounted
## Testes do lote T3: busca de caminho das tropas na base (caminho/caminho_base.gd) e as
## tropas andando ate o patio (tropas/tropas_patio.gd). A grade desvia de construcao, arvore
## e agua, nao corta quina, e so e refeita quando o mapa muda (construir, mover, limpar,
## castelo crescer, obra comecar e terminar), cada gatilho com uma copia quebrada que reprova.
## Nao da para construir na cruz de terra. Tropa nova sai da porta e anda; construir no meio
## refaz a rota; sem saida ela aparece na casa; 10 tropas andando sem pesar.
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save). Deixa a partida como achou.

const T0 := 1_980_000_000
const CaminhoBase := preload("res://caminho/caminho_base.gd")
const DT := 1.0 / 30.0                ## um quadro a 30 fps
const QUADROS_MAXIMOS := 3000         ## 100 s de jogo: sobra para atravessar a base
## Teto do tempo de passar() com 10 tropas andando, por quadro, no PC (provisorio: o celular
## confere-se a parte, no Redmi).
const RegraTempo := preload("res://testes/testes_tempo_regra.gd")

var r
var jogo: Node
var mapa: Node
var save: Node
var cam: CaminhoBase
var q: Dictionary
var nq: Node2D
var _ids_antes := []


func rodar(executor, j: Node, m: Node, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	var guardado: Dictionary = jogo.exportar_estado()
	var relogio: int = jogo.relogio_teste
	_ids_antes = jogo.construcoes.map(func(c): return c.id_unico)
	_hora(T0)
	jogo.recursos = {"ouro": 99999, "madeira": 99999, "pedra": 99999, "comida": 99999}
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	cam = mapa.tropas_patio.caminho

	_nivel_castelo(1)
	_grade_e_rotas()
	_copias_da_grade()
	_gatilhos()
	await _cruz_de_terra()
	_nivel_castelo(1)
	if _quartel_no_canto():
		_tropa_nova_anda()
		_construir_no_caminho()
		_sem_saida()
		_alt_tab_e_construir_em_cima()
		_dez_tropas()

	_restaurar(guardado, relogio)
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

func _hora(t: int) -> void:
	jogo.relogio_teste = t
	jogo.hora_maxima = maxi(jogo.hora_maxima, t)


func _nivel_castelo(n: int) -> void:
	var c: Dictionary = jogo.castelo()
	c["nivel"] = n
	c.fim_obra = jogo.agora() - 1
	jogo.estado_mudou.emit()


func _area() -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			lista.append(Vector2i(x, y))
	return lista


## Rota boa: passos de uma casa (reto ou diagonal), so por casas onde se anda, e na diagonal
## as duas casas do lado livres (nao corta quina). Confere pelo MAPA, nao pela grade.
func _rota_valida(rota: Array) -> bool:
	for i in rota.size():
		var c: Vector2i = rota[i]
		if not (mapa.pode_andar(c) and mapa.dentro_da_area(c)):
			return false
		if i == 0:
			continue
		var a: Vector2i = rota[i - 1]
		var d := c - a
		if maxi(absi(d.x), absi(d.y)) != 1:
			return false
		if d.x != 0 and d.y != 0 and not (mapa.pode_andar(Vector2i(c.x, a.y)) and mapa.pode_andar(Vector2i(a.x, c.y))):
			return false
	return true


func _no_de(c: Dictionary) -> Node2D:
	for n in mapa.objetos.get_children():
		if n.has_meta("id_unico") and n.get_meta("id_unico") == c.id_unico:
			return n
	return null


func _tirar_construcao(n: Node2D) -> void:
	for k in mapa.ocupacao.keys():
		if mapa.ocupacao[k] == n:
			mapa.ocupacao.erase(k)
	jogo.construcoes.erase(n.dados)
	mapa.objetos.remove_child(n)
	n.free()


## Canto livre para uma fazenda (2x2, vale no castelo 1) na area, o primeiro de uma lista.
## Canto de uma fazenda que cabe e cobre alguma casa da lista (a 3x3 pode cobrir a casa
## por qualquer um dos 9 lugares dela).
func _canto_para_fazenda(lista: Array) -> Vector2i:
	var tam: Vector2i = jogo.ficha("fazenda").tamanho
	for k in lista:
		for dy in tam.y:
			for dx in tam.x:
				var c: Vector2i = Vector2i(k) - Vector2i(dx, dy)
				if mapa.motivo_nao_cabe("fazenda", c) == "":
					return c
	return Vector2i(-1, -1)


func _copia(de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string("res://caminho/caminho_base.gd")
	if not de in fonte:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


func _restaurar(guardado: Dictionary, relogio: int) -> void:
	for n in mapa.objetos.get_children():
		if n.has_meta("id_unico") and not n.get_meta("id_unico") in _ids_antes:
			for casa in mapa.ocupacao.keys():
				if mapa.ocupacao[casa] == n:
					mapa.ocupacao.erase(casa)
			mapa.objetos.remove_child(n)
			n.queue_free()
	jogo.aplicar_estado(guardado)
	jogo.relogio_teste = relogio
	for n in mapa.objetos.get_children():
		if n.has_meta("id_unico"):
			for k in jogo.construcoes:
				if k.id_unico == n.get_meta("id_unico"):
					n.dados = k
					n.barra.dados = k
	mapa._aplicar_modo(jogo.modo_camera)
	mapa.atualizar_aviso_patio()
	_chegar_todas()


# ---------------------------------------------------------------- grade e rotas

func _grade_e_rotas() -> void:
	cam.atualizar()
	var a: int = mapa.inicio_area()
	r.checar("grade: cobre a area do castelo 1 (14x14)", cam.grade.region == Rect2i(a, a, 14, 14), str(cam.grade.region))
	r.checar("grade: cada casa da area livre na grade so se o mapa deixa andar", _area().all(
		func(k): return cam.livre(k) == mapa.pode_andar(k)))
	# o castelo barra o passo so nas 2 fileiras da frente: "castelo" e o canto de cima delas
	var castelo: Vector2i = Vector2i(jogo.castelo().casa[0], jogo.castelo().casa[1]) + Vector2i(0, 2)
	r.checar("grade: castelo (fileiras da frente) e torre de comando bloqueiam", not cam.livre(castelo)
		and not cam.livre(mapa.CASA_TORRE_COMANDO))
	var fosso := Vector2i(mapa.PRIMEIRA_CASA, mapa.CENTRO_BASE)
	r.checar("grade: agua (fosso) fora da grade, nao se anda", mapa.no_fosso(fosso) and not cam.livre(fosso))
	# atravessar a base pela coluna da cruz: o castelo esta no meio, a rota desvia
	var de := Vector2i(mapa.CENTRO_BASE - 1, mapa.inicio_area())
	var para := Vector2i(mapa.CENTRO_BASE - 1, mapa.fim_area())
	var rota := cam.rota(de, para)
	r.checar("rota: atravessa a base desviando do castelo (passos de 1 casa, so onde se anda, sem cortar quina)",
		rota.any(func(k): return k.x != de.x) and _rota_valida(rota) and rota[0] == de and rota[-1] == para, str(rota))
	# arvore: rota de um lado ao outro dela desvia
	var arvore := Vector2i(-1, -1)
	for k in mapa.ocupacao:
		var o: Node = mapa.ocupacao[k]
		if arvore.x < 0 and o.get_meta("nome", "") in mapa.NATUREZA and mapa.dentro_da_area(k) \
				and cam.livre(k + Vector2i(-1, 0)) and cam.livre(k + Vector2i(1, 0)):
			arvore = k
	r.checar("achei arvore ou pedra com casa livre dos dois lados (teste valido)", arvore.x >= 0)
	if arvore.x >= 0:
		rota = cam.rota(arvore + Vector2i(-1, 0), arvore + Vector2i(1, 0))
		r.checar("rota: desvia da arvore/pedra (nao passa por ela)", rota.size() >= 3 and not arvore in rota
			and _rota_valida(rota), str(rota))
	# quina do castelo: de um lado ao outro da quina, sem cortar na diagonal
	var quina := castelo  # canto de cima da parte que barra
	var lado_a := quina + Vector2i(-1, 0)
	var lado_b := quina + Vector2i(0, -1)
	rota = cam.rota(lado_a, lado_b)
	r.checar("rota: nao corta a quina do castelo na diagonal", cam.livre(lado_a) and cam.livre(lado_b)
		and rota.size() >= 3 and _rota_valida(rota), str(rota))
	r.checar("rota: ponta bloqueada ou fora da area = sem rota", cam.rota(de, castelo).is_empty()
		and cam.rota(de, fosso).is_empty())


## Copias quebradas da grade: atravessa construcao, corta quina.
func _copias_da_grade() -> void:
	var castelo: Vector2i = Vector2i(jogo.castelo().casa[0], jogo.castelo().casa[1])
	var de := Vector2i(mapa.CENTRO_BASE - 1, mapa.inicio_area())
	var para := Vector2i(mapa.CENTRO_BASE - 1, mapa.fim_area())
	var s := _copia("grade.set_point_solid(c, not mapa.pode_andar(c))", "grade.set_point_solid(c, false)")
	var ok := false
	if s:
		var c = s.new(mapa)
		ok = _rota_valida(c.rota(de, para))
	r.checar("copia quebrada (a tropa atravessa construcao): o teste da rota REPROVA", s != null and not ok)
	s = _copia("AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES", "AStarGrid2D.DIAGONAL_MODE_ALWAYS")
	ok = false
	if s:
		var c = s.new(mapa)
		var q := castelo + Vector2i(0, 2)  # canto de cima das fileiras que barram
		ok = _rota_valida(c.rota(q + Vector2i(-1, 0), q + Vector2i(0, -1)))
	r.checar("copia quebrada (corta quina na diagonal): o teste da quina REPROVA", s != null and not ok)


# ---------------------------------------------------------------- gatilhos

## Cada acao no mapa refaz a grade: o de verdade e 4 copias que deixam de olhar uma parte
## (nada, area, casas ocupadas, obras) rodam juntos; cada copia reprova no gatilho dela.
func _gatilhos() -> void:
	var jeitos := {
		"de verdade": "",
		"nunca refaz": "return [0]",
		"sem a area": "return [mapa.ocupacao.keys().hash(), obras]",
		"sem as casas ocupadas": "return [mapa.inicio_area(), mapa.lado_area(), obras]",
		"sem as obras": "return [mapa.inicio_area(), mapa.lado_area(), mapa.ocupacao.keys().hash()]",
	}
	var original := "return [mapa.inicio_area(), mapa.lado_area(), mapa.ocupacao.keys().hash(), obras]"
	var grades := {}
	for nome in jeitos:
		if nome == "de verdade":
			grades[nome] = CaminhoBase.new(mapa)
		else:
			var s := _copia(original, jeitos[nome])
			r.checar("copia \"%s\" montada" % nome, s != null)
			if s:
				grades[nome] = s.new(mapa)
	var res := {}  # nome -> gatilho -> passou
	for nome in grades:
		grades[nome].atualizar()
		res[nome] = {}
	var anotar := func(gatilho: String, conferir: Callable) -> void:
		for nome in grades:
			var refez: bool = grades[nome].atualizar()
			res[nome][gatilho] = refez and conferir.call(grades[nome])

	# construir: a casa da fazenda nova bloqueia
	var k := _canto_para_fazenda(_area())
	mapa.construir("fazenda", k)
	var torre: Node2D = mapa.ocupacao.get(k)
	anotar.call("construir", func(g): return not g.livre(k))
	# a obra da fazenda termina (nada muda nas casas): a grade e refeita igual
	_hora(int(torre.dados.fim_obra))
	anotar.call("obra termina", func(g): return not g.livre(k))
	# mover: a casa antiga libera e a nova bloqueia
	var k2 := _canto_para_fazenda(_area().filter(func(x): return x.distance_to(k) > 3))
	var moveu: bool = mapa.mover_construcao(torre, k2)
	anotar.call("mover", func(g): return moveu and g.livre(k) and not g.livre(k2))
	# limpar: a arvore some e a casa dela libera
	var arvore: Node2D = null
	for c in mapa.ocupacao:
		var o: Node = mapa.ocupacao[c]
		if arvore == null and o.get_meta("nome", "") in mapa.NATUREZA and mapa.dentro_da_area(c) \
				and mapa.chao.get_cell_source_id(c) == mapa.GRAMA:
			arvore = o
	var casa_arvore: Vector2i = arvore.get_meta("casa") if arvore else Vector2i(-1, -1)
	var copia_arvore := {"tex": arvore.texture, "offset": arvore.offset, "nome": arvore.get_meta("nome"),
		"no": arvore.name} if arvore else {}
	var rendeu: int = mapa.limpar(arvore) if arvore else 0
	anotar.call("limpar", func(g): return rendeu > 0 and g.livre(casa_arvore))
	# obra comeca: melhorar o castelo (nada muda nas casas nem na area ainda)
	var comecou: bool = mapa.melhorar_castelo()
	anotar.call("obra comeca", func(g): return comecou and g.grade.region.size.x == 14)
	# a obra do castelo termina: area 18x18
	_hora(int(jogo.castelo().fim_obra))
	anotar.call("castelo cresce (obra termina)", func(g): return g.grade.region.size.x == 18)
	# castelo muda de nivel sem obra (save, por ex.): so a area muda
	_nivel_castelo(3)
	anotar.call("castelo cresce (so a area)", func(g): return g.grade.region.size.x == 24)

	for gatilho in res["de verdade"]:
		r.checar("grade refeita: %s (de verdade)" % gatilho, res["de verdade"][gatilho])
	var reprova := {
		"nunca refaz": ["construir", "mover", "limpar", "obra comeca", "obra termina", "castelo cresce (obra termina)"],
		"sem a area": ["castelo cresce (so a area)"],
		"sem as casas ocupadas": ["mover", "limpar"],
		"sem as obras": ["obra comeca", "obra termina"],
	}
	for nome in reprova:
		if not res.has(nome):
			continue
		for gatilho in reprova[nome]:
			r.checar("copia quebrada (%s): o teste \"%s\" REPROVA" % [nome, gatilho], not res[nome][gatilho])
	# volta a torre e a arvore
	if is_instance_valid(torre):
		_tirar_construcao(torre)
	if not copia_arvore.is_empty():
		jogo.removidos.erase([casa_arvore.x, casa_arvore.y])
		mapa._criar_objeto(copia_arvore.tex, copia_arvore.offset, copia_arvore.nome, casa_arvore, copia_arvore.no)
	_nivel_castelo(1)


# ---------------------------------------------------------------- cruz de terra

func _casas_da_cruz() -> Array[Vector2i]:
	return _area().filter(func(k): return mapa.no_caminho(k))


## Torre (1x1, castelo 2 ou mais) e fazenda 2x2 nao cabem com nenhuma casa em cima dessa casa da cruz.
func _nada_cabe_na_cruz(k: Vector2i) -> bool:
	var torre: bool = mapa.motivo_nao_cabe("torre_arqueiros", k) != "" and (Jogo.nivel_castelo() < 2 or not mapa.construir("torre_arqueiros", k))
	return torre and not mapa.construir("fazenda", k) and not mapa.construir("fazenda", k - Vector2i.ONE)


func _cruz_de_terra() -> void:
	for nivel in [1, 2, 3, 4]:
		_nivel_castelo(nivel)
		var cruz := _casas_da_cruz()
		var madeira: int = jogo.recursos.madeira
		var livres := cruz.filter(func(k): return mapa.esta_livre(k))
		r.checar("castelo %d: nenhuma casa livre da cruz de terra serve para construir (\"caminho\")" % nivel,
			not livres.is_empty() and livres.all(func(k): return mapa.motivo_casa_nao_serve(k) == mapa.MOTIVO_CAMINHO))
		r.checar("castelo %d: torre (castelo 2 ou mais) e fazenda 2x2 nao cabem em cima da cruz (nada cobrado)" % nivel,
			cruz.all(_nada_cabe_na_cruz) and jogo.recursos.madeira == madeira)
	_nivel_castelo(1)
	# copia quebrada do mapa da base sem a regra da cruz: uma base nova com o script trocado
	var fonte := FileAccess.get_file_as_string("res://base/mapa_base.gd")
	var de := "	if no_caminho(casa):\n		return MOTIVO_CAMINHO\n"
	var s: GDScript = null
	if de in fonte:
		s = GDScript.new()
		s.source_code = fonte.replace(de, "")
		if s.reload() != OK:
			s = null
	r.checar("copia quebrada do mapa (sem a regra da cruz) montada", s != null)
	if s == null:
		return
	var outra: Node = load("res://base/base.tscn").instantiate()
	outra.set_script(s)
	r.root.add_child(outra)
	await r.process_frame
	var livres_outra: Array = _casas_da_cruz().filter(func(k): return outra.esta_livre(k))
	r.checar("copia quebrada (sem a regra da cruz): o teste da cruz REPROVA", not livres_outra.all(
		func(k): return outra.motivo_casa_nao_serve(k) == outra.MOTIVO_CAMINHO))
	r.root.remove_child(outra)
	outra.free()
	mapa._aplicar_modo(jogo.modo_camera)
	mapa.atualizar_aviso_patio()
	await r.process_frame


# ---------------------------------------------------------------- tropas andando

## Base nivel 1: quartel no canto de cima (x e y menores) da area, pronto, sem exercito.
func _quartel_no_canto() -> bool:
	for n in mapa.objetos.get_children():
		if "ficha" in n and n.ficha != null and n.ficha.id == "quartel":
			_tirar_construcao(n)
	jogo.exercito = {}
	jogo.fila = []
	var canto := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			if canto.x < 0 and mapa.motivo_nao_cabe("quartel", Vector2i(x, y)) == "":
				canto = Vector2i(x, y)
	r.checar("castelo 1: achei lugar para o quartel no canto de cima (teste valido)", canto.x >= 0)
	if canto.x < 0 or not mapa.construir("quartel", canto):
		return false
	q = jogo.quartel()
	nq = _no_de(q)
	q.fim_obra = jogo.agora() - 1
	jogo.estado_mudou.emit()
	return true


## Anda quadro a quadro ate todas pararem (ou QUADROS_MAXIMOS). Devolve false se alguma
## pisou numa casa onde nao se anda (conferido pelo mapa a cada quadro).
func _andar_ate_parar(antes_de_cada: Callable = Callable()) -> bool:
	var ok := true
	for i in QUADROS_MAXIMOS:
		if mapa.tropas_patio.andando() == 0:
			break
		if antes_de_cada.is_valid():
			antes_de_cada.call(i)
		mapa.tropas_patio.passar(DT)
		for t in mapa.tropas_patio.tropas():
			var c := Vector2i(mapa.tropas_patio.pos_de(t).round())
			if t.has_meta("rota") and not mapa.pode_andar(c):
				ok = false
	return ok


## Anda quadro a quadro ate todas pararem (100 s de jogo no maximo).
func _chegar_todas() -> void:
	for i in QUADROS_MAXIMOS:
		if mapa.tropas_patio.andando() == 0:
			return
		mapa.tropas_patio.passar(DT)


func _chegaram() -> bool:
	return mapa.tropas_patio.tropas().all(_chegou)


func _chegou(t: Node2D) -> bool:
	return not t.has_meta("rota") and mapa.tropas_patio.pos_de(t) == Vector2(t.get_meta("casa_patio")) \
		and t.estado == "parado"


func _tropa_nova_anda() -> void:
	var tp: Node = mapa.tropas_patio
	var teleportes: int = tp.teleportes
	jogo.exercito = {"soldado": 1}
	jogo.estado_mudou.emit()
	var t: Node2D = tp.tropas()[0] if tp.tropas().size() == 1 else null
	var porta := Vector2i(q.casa[0], q.casa[1]) + Vector2i(1, 2)
	r.checar("treino terminou: a tropa nova sai da porta do quartel andando", t != null and t.has_meta("rota")
		and t.estado == "andar" and tp.pos_de(t).distance_to(Vector2(porta)) <= 0.5)
	var ok := _andar_ate_parar()
	r.checar("a tropa anda ate a casa dela no patio e para (sem pisar onde nao pode, sem aparecer direto)",
		ok and _chegaram() and tp.teleportes == teleportes)


## Mover o quartel para o outro lado da base: a tropa atravessa; uma torre construida no
## meio da rota faz a tropa refazer o trajeto e chegar mesmo assim.
func _construir_no_caminho() -> void:
	var tp: Node = mapa.tropas_patio
	jogo.exercito = {"soldado": 1}
	jogo.estado_mudou.emit()
	_chegar_todas()
	var longe := Vector2i(-1, -1)
	for y in range(mapa.fim_area(), mapa.inicio_area() - 1, -1):
		for x in range(mapa.fim_area(), mapa.inicio_area() - 1, -1):
			if longe.x < 0 and mapa.motivo_nao_cabe("quartel", Vector2i(x, y), nq) == "":
				longe = Vector2i(x, y)
	var de := Vector2i(q.casa[0], q.casa[1])
	r.checar("castelo 1: achei lugar para o quartel do outro lado da base (teste valido)", longe.x >= 0
		and longe.distance_to(de) >= 6, "%s -> %s" % [de, longe])
	var teleportes: int = tp.teleportes
	if longe.x < 0 or not mapa.mover_construcao(nq, longe):
		return
	q = nq.dados
	var t: Node2D = tp.tropas()[0]
	var rota_antes: Array = t.get_meta("rota", [])
	r.checar("mover o quartel: a tropa anda ate o patio novo (rota longa)", rota_antes.size() >= 6, str(rota_antes.size()))
	var bloqueio := {"casa": Vector2i(-1, -1), "torre": null}
	var no_meio := func(i: int) -> void:
		if i != 5 or not t.has_meta("rota"):
			return
		var rota: Array = t.get_meta("rota")
		var resto: Array = rota.slice(int(t.get_meta("passo")) + 2)
		var k := _canto_para_fazenda(resto)
		if k.x >= 0 and mapa.construir("fazenda", k):
			bloqueio.casa = k
			bloqueio.torre = mapa.ocupacao.get(k)
	var versao: int = mapa.tropas_patio.caminho.refeitas
	var ok := _andar_ate_parar(no_meio)
	r.checar("achei casa da rota onde construir no meio do caminho (teste valido)", bloqueio.torre != null)
	r.checar("construir no meio do caminho: a grade foi refeita e a tropa refez o trajeto, sem passar pela fazenda",
		ok and mapa.tropas_patio.caminho.refeitas > versao)
	r.checar("e a tropa chegou ao patio do outro lado da base andando (nao apareceu direto)",
		_chegaram() and tp.teleportes == teleportes)
	if bloqueio.torre:
		_tirar_construcao(bloqueio.torre)
	jogo.estado_mudou.emit()


## Sem saida: a tropa no meio do caminho fica cercada; ela aparece direto na casa dela.
func _sem_saida() -> void:
	var tp: Node = mapa.tropas_patio
	var volta := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			if volta.x < 0 and mapa.motivo_nao_cabe("quartel", Vector2i(x, y), nq) == "":
				volta = Vector2i(x, y)
	if volta.x < 0 or not mapa.mover_construcao(nq, volta):
		r.checar("sem saida: quartel voltou para o canto (teste valido)", false)
		return
	q = nq.dados
	for i in 20:
		tp.passar(DT)
	var t: Node2D = tp.tropas()[0]
	var aqui := Vector2i(tp.pos_de(t).round())
	var patio: Array = mapa.casas_patio("quartel", volta, 1)
	var cerca := []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var k := aqui + Vector2i(dx, dy)
			if k != aqui and not mapa.ocupacao.has(k) and not k in patio:
				var p := Sprite2D.new()
				p.set_meta("nome", "Pedra")
				p.set_meta("casa", k)
				mapa.objetos.add_child(p)
				mapa.ocupacao[k] = p
				cerca.append(p)
	var teleportes: int = tp.teleportes
	r.checar("sem saida: a tropa estava andando, longe do patio (teste valido)", t.has_meta("rota")
		and not patio.any(func(k): return Vector2(k).distance_to(tp.pos_de(t)) < 1.5))
	tp.passar(DT)
	r.checar("sem saida: a tropa cercada aparece direto na casa dela, sem travar", not t.has_meta("rota")
		and tp.pos_de(t) == Vector2(t.get_meta("casa_patio")) and tp.teleportes == teleportes + 1)
	for p in cerca:
		mapa.ocupacao.erase(p.get_meta("casa"))
		mapa.objetos.remove_child(p)
		p.free()


## 10 tropas atravessando a base ao mesmo tempo: o tempo de passar() por quadro fica baixo
## e a grade nao e refeita a cada quadro.
func _dez_tropas() -> void:
	var tp: Node = mapa.tropas_patio
	_nivel_castelo(3)
	q["nivel"] = 3
	q.fim_obra = jogo.agora() - 1
	jogo.exercito = {"soldado": 4, "arqueiro": 3, "mago": 3}
	jogo.estado_mudou.emit()
	_chegar_todas()
	var longe := Vector2i(-1, -1)
	for y in range(mapa.fim_area(), mapa.inicio_area() - 1, -1):
		for x in range(mapa.fim_area(), mapa.inicio_area() - 1, -1):
			if longe.x < 0 and mapa.motivo_nao_cabe("quartel", Vector2i(x, y), nq, 3) == "":
				longe = Vector2i(x, y)
	if longe.x < 0 or not mapa.mover_construcao(nq, longe):
		r.checar("10 tropas: quartel atravessou a base (teste valido)", false)
		return
	r.checar("10 tropas andando ao mesmo tempo (teste valido)", tp.andando() == 10, str(tp.andando()))
	# o Jogo avisa da mudanca no meio do mover (antes das casas novas): a grade e refeita uma vez
	# no quadro seguinte; dai em diante, nada muda no mapa
	tp.passar(DT)
	var versao: int = tp.caminho.refeitas
	var tempos := []
	var quadros := 0
	while tp.andando() > 0 and quadros < QUADROS_MAXIMOS:
		var t0 := Time.get_ticks_usec()
		tp.passar(DT)
		tempos.append((Time.get_ticks_usec() - t0) / 1000.0)
		quadros += 1
	var erro := RegraTempo.erro_quadros(tempos)
	r.checar("10 tropas: todas chegam ao patio novo andando", _chegaram() and quadros < QUADROS_MAXIMOS)
	r.checar("10 tropas: a grade nao e refeita a cada quadro (nada mudou no mapa)", tp.caminho.refeitas == versao)
	r.checar("10 tropas: passar() leva pouco por quadro (media < %.1f ms, p95 < %.1f ms, no maximo 1%% dos quadros acima de %.1f ms)" % [
		RegraTempo.MEDIA_MS, RegraTempo.P95_MS, RegraTempo.PICO_MS], erro == "", erro)
	print("    (10 tropas: %s)" % RegraTempo.resumo(tempos))


# ---------------------------------------------------------------- pedidos do QA (T3)

const TropasPatio := preload("res://tropas/tropas_patio.gd")


## Lugares do quartel no canto de cima e do outro lado da base (castelo 1).
func _lugares_do_quartel() -> Array:
	var perto := Vector2i(-1, -1)
	var longe := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			if perto.x < 0 and mapa.motivo_nao_cabe("quartel", Vector2i(x, y), nq) == "":
				perto = Vector2i(x, y)
	for y in range(mapa.fim_area(), mapa.inicio_area() - 1, -1):
		for x in range(mapa.fim_area(), mapa.inicio_area() - 1, -1):
			if longe.x < 0 and mapa.motivo_nao_cabe("quartel", Vector2i(x, y), nq) == "":
				longe = Vector2i(x, y)
	return [perto, longe]


## Roda o cenario com o tropas_patio de verdade (s = null) ou com uma copia dele, e volta tudo.
func _com_tropas(s: GDScript, cenario: Callable) -> bool:
	var real: Node = mapa.tropas_patio
	var tp: Node = real
	if s:
		for n in real.tropas():
			mapa.objetos.remove_child(n)
			n.free()
		real._assinatura = []
		real._lista = []
		tp = s.new()
		mapa.add_child(tp)
		mapa.tropas_patio = tp
		tp.configurar(mapa)
	var lugares := _lugares_do_quartel()
	var passou: bool = cenario.call(tp, lugares[0], lugares[1])
	if s:
		for n in tp.tropas():
			mapa.objetos.remove_child(n)
			n.free()
		mapa.remove_child(tp)
		tp.free()
		mapa.tropas_patio = real
		real.atualizar()
		_chegar_todas()
	return passou


## Manda o quartel para o outro lado e deixa a tropa andar n quadros (ela fica no meio da base).
func _comecar_travessia(tp: Node, longe: Vector2i, n: int) -> Node2D:
	if not mapa.mover_construcao(nq, longe):
		return null
	q = nq.dados
	for i in n:
		tp.passar(DT)
	var t: Node2D = tp.tropas()[0] if not tp.tropas().is_empty() else null
	return t if t and t.has_meta("rota") else null


## Volta o quartel para o canto e tira as construcoes do teste.
func _voltar_quartel(tp: Node, perto: Vector2i, tirar: Array) -> void:
	for n in tirar:
		if is_instance_valid(n):
			_tirar_construcao(n)
	mapa.mover_construcao(nq, perto)
	q = nq.dados
	for i in QUADROS_MAXIMOS:
		if tp.andando() == 0:
			break
		tp.passar(DT)


## QA 1: Alt+Tab (ou o celular em segundo plano) no meio da andada: o primeiro quadro ao
## voltar chega com um tempo grande (5 s). A tropa nao pula de lugar (anda no maximo o que
## andaria num quadro de PASSO_MAXIMO) e nao atravessa a fazenda construida na rota enquanto
## o jogo estava fora; depois chega andando.
func _cenario_alt_tab(tp: Node, perto: Vector2i, longe: Vector2i) -> bool:
	var t := _comecar_travessia(tp, longe, 15)
	if t == null:
		return false
	var rota: Array = t.get_meta("rota")
	var k := _canto_para_fazenda(rota.slice(int(t.get_meta("passo")) + 2))
	var fazenda: Node2D = null
	if k.x >= 0 and mapa.construir("fazenda", k):
		fazenda = mapa.ocupacao.get(k)
	jogo.mudar_modo_camera("chao")
	t.get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	jogo.mudar_modo_camera("torre")
	var antes := TropasPatio.pos_de(t)
	var teleportes: int = tp.teleportes
	tp.passar(5.0)  # o quadro de quem voltou do Alt+Tab
	var depois := TropasPatio.pos_de(t)
	var vel: float = jogo.ficha_tropa("soldado").velocidade  # casas/s
	var nao_pulou := antes.distance_to(depois) <= vel * TropasPatio.PASSO_MAXIMO + 0.01
	var ok: bool = fazenda != null and nao_pulou and mapa.pode_andar(Vector2i(depois.round())) \
		and _andar_ate_parar() and _chegaram() and tp.teleportes == teleportes
	print("    (alt+tab: andou %.2f casas no quadro de 5 s; fazenda %s)" % [antes.distance_to(depois), fazenda != null])
	_voltar_quartel(tp, perto, [fazenda])
	return ok


## QA 2: construir uma fazenda em cima da casa onde a tropa esta passando: ela sai dali
## para uma casa livre e refaz o caminho andando (nao fica presa, nao aparece direto) e,
## depois de sair, nao volta a pisar na fazenda.
func _cenario_construir_em_cima(tp: Node, perto: Vector2i, longe: Vector2i) -> bool:
	var t := _comecar_travessia(tp, longe, 5)
	if t == null:
		return false
	var fazenda: Node2D = null
	for i in QUADROS_MAXIMOS:
		if not t.has_meta("rota"):
			break
		var aqui := Vector2i(TropasPatio.pos_de(t).round())
		for canto in [aqui, aqui - Vector2i(1, 0), aqui - Vector2i(0, 1), aqui - Vector2i.ONE]:
			if fazenda == null and not mapa.no_caminho(aqui) and mapa.motivo_nao_cabe("fazenda", canto) == "" \
					and mapa.construir("fazenda", canto):
				fazenda = mapa.ocupacao.get(canto)
		if fazenda:
			break
		tp.passar(DT)
	var teleportes: int = tp.teleportes
	var em_cima: bool = fazenda != null and mapa.ocupacao.get(Vector2i(TropasPatio.pos_de(t).round())) == fazenda
	var saiu_em := -1
	var voltou := false
	for i in QUADROS_MAXIMOS:
		if not t.has_meta("rota"):
			break
		tp.passar(DT)
		var dentro: bool = mapa.ocupacao.get(Vector2i(TropasPatio.pos_de(t).round())) == fazenda
		if saiu_em < 0 and not dentro:
			saiu_em = i
		elif saiu_em >= 0 and dentro:
			voltou = true
	var ok: bool = em_cima and saiu_em >= 0 and saiu_em < 60 and not voltou and _chegaram() and tp.teleportes == teleportes
	print("    (construir em cima: saiu da fazenda em %d quadros, voltou %s, teleportes %d)" % [saiu_em, voltou, tp.teleportes - teleportes])
	_voltar_quartel(tp, perto, [fazenda])
	return ok


func _alt_tab_e_construir_em_cima() -> void:
	var tp: Node = mapa.tropas_patio
	jogo.exercito = {"soldado": 1}
	jogo.estado_mudou.emit()
	_chegar_todas()
	var lugares := _lugares_do_quartel()
	r.checar("QA T3: achei os dois lugares do quartel, longe um do outro (teste valido)", lugares[0].x >= 0
		and lugares[1].x >= 0 and Vector2(lugares[0]).distance_to(Vector2(lugares[1])) >= 6, str(lugares))
	r.checar("QA T3: Alt+Tab (quadro de 5 s) no meio da andada: a tropa nao pula de lugar nem atravessa a fazenda, e chega andando",
		_com_tropas(null, _cenario_alt_tab))
	r.checar("QA T3: construir em cima de onde a tropa passa: ela sai dali, refaz o caminho andando e nao fica presa",
		_com_tropas(null, _cenario_construir_em_cima))
	var fonte := FileAccess.get_file_as_string("res://tropas/tropas_patio.gd")
	var quebras := {
		"anda o tempo todo do quadro": ["	var passo := minf(dt, PASSO_MAXIMO)\n", "	var passo := dt\n", _cenario_alt_tab, "Alt+Tab"],
		"nao sai da construcao": ["	if r.is_empty() and not caminho.livre(de):\n		r = _rota_saindo(de, casa, pos)\n", "",
			_cenario_construir_em_cima, "construir em cima"],
	}
	for nome in quebras:
		var q_: Array = quebras[nome]
		var s: GDScript = null
		if q_[0] in fonte:
			s = GDScript.new()
			s.source_code = fonte.replace(q_[0], q_[1])
			if s.reload() != OK:
				s = null
		r.checar("copia quebrada (%s): o teste \"%s\" REPROVA" % [nome, q_[3]], s != null and not _com_tropas(s, q_[2]))