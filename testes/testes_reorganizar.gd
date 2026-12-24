extends RefCounted
## Lote C1: reorganizar a base (save antigo com construcoes sobrepostas) e construcoes
## guardadas (sem lugar: ficam na loja e voltam de graca). Com os ajustes do qa no plano.

const Reorganizar := preload("res://base/reorganizar_base.gd")
const UiCabe := preload("res://testes/ui_cabe.gd")
const T0 := 1_950_000_000  ## hora simulada (Jogo.relogio_teste)

var r
var jogo: Node
var mapa: Node2D
var save: Node
var _guardado: Dictionary
var _originais: Array  ## a lista de antes (os nos da base dos testes apontam para ela)
var _relogio_antes := -1


func rodar(executor, j: Node, m: Node2D, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	_guardado = jogo.exportar_estado()
	_originais = jogo.construcoes
	_relogio_antes = jogo.relogio_teste
	jogo.relogio_teste = T0
	_apagar_copia()
	_so_sobreposicao()
	_ordem_e_fixas()
	_natureza_conta_livre()
	_sem_lugar_guarda()
	_mesma_conta()
	_guardada_no_save()
	await _v8_salvo_na_rua()
	await _copia_do_save()
	await _nada_muda_nao_grava()
	_guardada_no_jogo()
	_fila_parada()
	_producao_guardada()
	await _por_de_volta()
	await _loja_com_guardadas()
	_heroi_com_caminho()
	await _tempo_base_lotada()
	# volta a partida dos outros testes
	jogo.relogio_teste = _relogio_antes
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	_apagar_copia()
	save.salvar()
	mapa._aplicar_modo(jogo.modo_camera)
	await r.process_frame


func _apagar_copia() -> void:
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())


## Entrada de construcao para os planos (pronta, sem producao guardada).
func _c(id: int, tipo: String, casa: Vector2i, extra := {}) -> Dictionary:
	var d := {"id_unico": id, "tipo": tipo, "casa": [casa.x, casa.y], "fim_obra": T0 - 10,
		"ultima_coleta": T0 - 10}
	d.merge(extra, true)
	return d


## Castelo e torre de comando nos lugares de sempre (ids 1 e 2).
func _fixas() -> Array:
	return [_c(1, "castelo", Vector2i(mapa.CENTRO_BASE - 1, mapa.CENTRO_BASE - 1)),
		_c(2, "torre_comando", mapa.CASA_TORRE_COMANDO)]


## Primeiro canto (y, depois x) da area em que "tipo" cabe pela regra de construir.
func _canto_livre(tipo: String, depois := Vector2i(-1, -1), nivel := 1) -> Vector2i:
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var k := Vector2i(x, y)
			if (y > depois.y or (y == depois.y and x > depois.x)) and mapa.motivo_nao_cabe(tipo, k, null, nivel) == "":
				return k
	return Vector2i(-1, -1)


# ---------------------------------------------------------------- regra (sem cena nova)

func _so_sobreposicao() -> void:
	# fora da area (castelo nivel 1) e quartel sem patio ficam onde estao
	var fora := Vector2i(mapa.INICIO_BASE + 1, mapa.INICIO_BASE + 1)
	var sem_patio := Vector2i(mapa.CENTRO_BASE + 1, mapa.CENTRO_BASE - 3)  # patio cai no caminho/castelo
	var lista := _fixas() + [_c(10, "serraria", fora), _c(11, "quartel", sem_patio)]
	var plano := Reorganizar.planejar(mapa, lista)
	r.checar("save com construcao fora da area e quartel sem patio: abre igual (so a sobreposicao muda de lugar)",
		plano.is_empty() and not mapa.dentro_da_area(fora)
		and mapa.motivo_nao_cabe("quartel", sem_patio) != "", str(plano))
	# copia quebrada: usar a regra de construir (motivo_nao_cabe) para todas
	var moveria := []
	for c in lista:
		if jogo.ficha(c.tipo).construivel and mapa.motivo_nao_cabe(c.tipo, Vector2i(c.casa[0], c.casa[1])) != "":
			moveria.append(c.tipo)
	r.checar("copia quebrada (motivo_nao_cabe para todas): mexeria nas duas, o teste REPROVA",
		moveria.size() == 2, str(moveria))


func _ordem_e_fixas() -> void:
	var a := _canto_livre("serraria")
	var lista := _fixas() + [_c(10, "serraria", a), _c(11, "serraria", a)]
	var plano := Reorganizar.planejar(mapa, lista)
	r.checar("duas serrarias no mesmo lugar: a de id menor fica, a outra muda para um lugar que serve",
		plano.size() == 1 and plano.has(11) and plano[11].has("casa")
		and mapa.motivo_nao_cabe("serraria", Vector2i(plano[11].casa[0], plano[11].casa[1])) == "", str(plano))
	# quartel entra primeiro (precisa do patio), mesmo com id maior
	var q := _canto_livre("quartel")
	lista = _fixas() + [_c(10, "serraria", q), _c(12, "quartel", q)]
	plano = Reorganizar.planejar(mapa, lista)
	r.checar("quartel em cima de uma serraria de id menor: o quartel fica, a serraria muda",
		plano.size() == 1 and plano.has(10), str(plano))
	# em cima do castelo e da torre de comando: elas nunca saem do lugar
	lista = _fixas() + [_c(10, "serraria", Vector2i(mapa.CENTRO_BASE - 1, mapa.CENTRO_BASE - 1)),
		_c(11, "torre_arqueiros", mapa.CASA_TORRE_COMANDO)]
	plano = Reorganizar.planejar(mapa, lista)
	r.checar("em cima do castelo e da torre de comando: quem sai e a outra; castelo e torre ficam",
		plano.has(10) and plano.has(11) and not plano.has(1) and not plano.has(2), str(plano))


func _natureza_conta_livre() -> void:
	# uma serraria com uma casa em cima de uma arvore (e o resto livre)
	var achou := Vector2i(-1, -1)
	for k in mapa.ocupacao:
		var o: Node = mapa.ocupacao[k]
		if o.get_meta("nome", "") in mapa.NATUREZA and mapa.dentro_da_area(k):
			for canto in [k, k - Vector2i(1, 0), k - Vector2i(0, 1), k - Vector2i(1, 1)]:
				if achou == Vector2i(-1, -1) and Reorganizar.serve(mapa, "serraria", Vector2i(2, 2), 1, canto, _casas_das(_fixas()), {}):
					achou = canto
	var regra_construir: String = mapa.motivo_nao_cabe("serraria", achou) if achou != Vector2i(-1, -1) else "?"
	r.checar("reorganizar: arvore e pedra contam como casa livre (a regra de construir diz que nao cabe)",
		achou != Vector2i(-1, -1) and regra_construir != "", "%s %s" % [achou, regra_construir])
	r.checar("copia quebrada (usar motivo_nao_cabe, com a arvore ocupada): nao serviria, o teste REPROVA",
		regra_construir != "")


func _casas_das(lista: Array) -> Dictionary:
	var d := {}
	for c in lista:
		for k in mapa.casas_da_area(Vector2i(c.casa[0], c.casa[1]), jogo.ficha(c.tipo).tamanho):
			d[k] = true
	return d


## Enche a area com serrarias (pela regra da reorganizacao) e poe mais uma em cima da
## primeira: ela fica guardada.
func _base_cheia() -> Array:
	var lista := _fixas()
	var ocupadas := _casas_das(lista)
	var id := 10
	for y in range(mapa.inicio_area(), mapa.fim_area()):
		for x in range(mapa.inicio_area(), mapa.fim_area()):
			var k := Vector2i(x, y)
			if Reorganizar.serve(mapa, "serraria", Vector2i(2, 2), 1, k, ocupadas, {}):
				lista.append(_c(id, "serraria", k))
				for o in mapa.casas_da_area(k, Vector2i(2, 2)):
					ocupadas[o] = true
				id += 1
	return lista


func _sem_lugar_guarda() -> void:
	var lista := _base_cheia()
	var extra := _c(999, "serraria", Vector2i(lista[2].casa[0], lista[2].casa[1]))
	lista.append(extra)
	var plano := Reorganizar.planejar(mapa, lista)
	r.checar("base cheia: a que nao cabe em lugar nenhum fica guardada (e so ela)",
		plano.size() == 1 and plano.has(999) and plano[999].has("guardada"), str(plano))


func _mesma_conta() -> void:
	var a := _canto_livre("serraria")
	var outra := _fixas() + [_c(10, "serraria", a), _c(11, "serraria", a), _c(12, "fazenda", a)]
	var p1 := Reorganizar.planejar(mapa, outra)
	var p2 := Reorganizar.planejar(mapa, outra.duplicate(true))
	# aplicar o plano na copia e planejar de novo: nada mais a fazer
	var depois := outra.duplicate(true)
	for c in depois:
		if p1.has(int(c.id_unico)) and p1[int(c.id_unico)].has("casa"):
			c.casa = p1[int(c.id_unico)].casa
	r.checar("a reorganizacao e sempre a mesma (sem sorteio) e, feita, nao tem mais o que fazer (fechar no meio e abrir de novo da a mesma conta)",
		p1 == p2 and not p1.is_empty() and Reorganizar.planejar(mapa, depois).is_empty(), "%s %s" % [p1, p2])


# ---------------------------------------------------------------- save

func _guardada_no_save() -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var c: Dictionary = jogo.adicionar_construcao("quartel", _canto_livre("quartel"))  # obra em andamento
	c["nivel"] = 2
	c.ultima_coleta = T0 - 50
	jogo.guardar_construcao(c)
	var antes: Dictionary = c.duplicate()
	save.salvar()
	var bruto = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	jogo.novo_jogo()
	save.carregar()
	var depois: Dictionary = jogo.construcao_por_id(int(antes.id_unico))
	r.checar("guardada: fechar e abrir continua guardada, com nivel, obra e producao (save v9)",
		jogo.esta_guardada(depois) and int(depois.guardada_em) == int(antes.guardada_em)
		and int(depois.nivel) == 2 and int(depois.fim_obra) == int(antes.fim_obra)
		and int(depois.ultima_coleta) == int(antes.ultima_coleta) and int(bruto.versao) == 9, str(depois))
	# copia quebrada: o _validar sem o campo novo (so copia os campos conhecidos)
	var fonte := FileAccess.get_file_as_string("res://autoload/save.gd")
	var s := GDScript.new()
	s.source_code = fonte.replace('if c.has("guardada"):', 'if false:')
	var perdeu := false
	if s.source_code != fonte and s.reload() == OK:
		var copia: Node = s.new()
		var limpo = copia._validar(bruto.duplicate(true))
		perdeu = limpo != null and not limpo.construcoes.any(func(x): return x.get("guardada", false))
		copia.free()
	r.checar("copia quebrada (_validar sem o campo guardada): some ao fechar, o teste REPROVA", perdeu)


## Base nova aberta do jeito do jogo (sem trocar de cena). Devolve o no.
func _abrir_base() -> Node:
	var b: Node = load("res://base/base.tscn").instantiate()
	r.root.add_child(b)
	await r.process_frame
	return b


func _fechar_base(b: Node) -> void:
	r.root.remove_child(b)
	b.free()


## Save v8 com duas serrarias no mesmo lugar, salvo na rua.
func _gravar_v8_sobreposto() -> Array:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var a := _canto_livre("serraria")
	var s1: Dictionary = jogo.adicionar_construcao("serraria", a, true)
	var s2: Dictionary = jogo.adicionar_construcao("serraria", a, true)
	jogo.cena_atual = "rua"
	var d: Dictionary = jogo.exportar_estado()
	d["versao"] = 8
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	return [int(s1.id_unico), int(s2.id_unico), a]


func _v8_salvo_na_rua() -> void:
	var ids := _gravar_v8_sobreposto()
	save.carregar()               # abre na rua
	save.salvar()                 # gravacao automatica: agora o arquivo e v9
	jogo.novo_jogo()
	save.carregar()               # fechar e abrir
	var v_arquivo := int(JSON.parse_string(FileAccess.get_file_as_string(save.caminho)).versao)
	var ainda_sobreposto := not Reorganizar.planejar(mapa, jogo.construcoes).is_empty()
	jogo.cena_atual = "base"      # atravessou a ponte
	var b := await _abrir_base()
	var s2: Dictionary = jogo.construcao_por_id(ids[1])
	var mudou: bool = b.reorganizou and Vector2i(s2.casa[0], s2.casa[1]) != ids[2] \
		and Vector2i(jogo.construcao_por_id(ids[0]).casa[0], jogo.construcao_por_id(ids[0]).casa[1]) == ids[2]
	_fechar_base(b)
	r.checar("save v8 salvo na rua, regravado como v9, fechar, abrir e atravessar a ponte: a base reorganiza",
		v_arquivo == 9 and mudou, "v%d %s" % [v_arquivo, s2.casa])
	r.checar("copia quebrada (marca de reorganizar so na memoria / so no save v8): depois da gravacao v9 nada marcaria, e a sobreposicao continuava; o teste REPROVA",
		v_arquivo == save.VERSAO and ainda_sobreposto)


func _copia_do_save() -> void:
	_apagar_copia()
	_gravar_v8_sobreposto()
	save.carregar()
	jogo.cena_atual = "base"
	save.salvar()
	var original := FileAccess.get_file_as_bytes(save.caminho)
	r.checar("antes de reorganizar ainda nao ha copia", not FileAccess.file_exists(save.caminho_antes_reorganizar()))
	var b := await _abrir_base()
	var copia := FileAccess.get_file_as_bytes(save.caminho_antes_reorganizar())
	_fechar_base(b)
	r.checar("a copia do save existe depois da primeira reorganizacao e e igual ao save de antes",
		copia.size() > 0 and copia == original)
	# outra sobreposicao depois: a copia nao e regravada
	var a := _canto_livre("serraria")
	jogo.adicionar_construcao("fazenda", a, true)
	jogo.adicionar_construcao("fazenda", a, true)
	save.salvar()
	b = await _abrir_base()
	_fechar_base(b)
	r.checar("a copia nao e regravada na proxima reorganizacao",
		FileAccess.get_file_as_bytes(save.caminho_antes_reorganizar()) == original)


func _nada_muda_nao_grava() -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	jogo.adicionar_construcao("serraria", _canto_livre("serraria"), true)
	save.salvar()
	_apagar_copia()
	var antes: int = save.gravacoes
	var b := await _abrir_base()
	var re: bool = b.reorganizou
	_fechar_base(b)
	r.checar("tudo no lugar: abrir a base nao reorganiza, nao grava e nao copia o save",
		not re and save.gravacoes == antes and not FileAccess.file_exists(save.caminho_antes_reorganizar()))


# ---------------------------------------------------------------- guardadas no Jogo

func _guardada_no_jogo() -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	for t in ["madeira", "pedra", "ouro", "comida"]:
		jogo.adicionar(t, 5000)
	var q: Dictionary = jogo.adicionar_construcao("quartel", _canto_livre("quartel"), true)
	jogo.guardar_construcao(q)
	r.checar("quartel guardado: conta no limite (a loja diz Limite: 1), nao treina nem melhora",
		jogo.motivo_nao_compra("quartel") == jogo.MOTIVO_LIMITE % 1
		and jogo.motivo_nao_treinar("soldado") == jogo.MOTIVO_QUARTEL_GUARDADO
		and jogo.motivo_nao_melhorar_quartel() == jogo.MOTIVO_QUARTEL_GUARDADO
		and jogo.treinar("soldado").is_empty(), jogo.motivo_nao_compra("quartel"))
	r.checar("copia quebrada (guardadas numa lista separada): o limite nao contaria, o teste REPROVA",
		jogo.construcoes.filter(func(c): return c.tipo == "quartel" and not jogo.esta_guardada(c)).is_empty())
	# hora voltada 1 h: obra e producao da guardada faltam o mesmo
	var s: Dictionary = jogo.adicionar_construcao("serraria", _canto_livre("serraria"))
	jogo.guardar_construcao(s)
	jogo.relogio_teste = T0 + 10
	jogo.verificar_relogio()
	var falta: int = jogo.segundos_para_terminar(s)
	var em: int = int(s.guardada_em)
	jogo.relogio_teste = T0 + 10 - 3600
	jogo.verificar_relogio()
	r.checar("hora voltada 1 h com a guardada: a obra falta o mesmo e a hora de guardar volta junto",
		jogo.segundos_para_terminar(s) == falta and int(s.guardada_em) == em - 3600,
		"%d %d" % [jogo.segundos_para_terminar(s), falta])
	jogo.relogio_teste = T0


func _fila_parada() -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	jogo.adicionar("comida", 500)
	var q: Dictionary = jogo.adicionar_construcao("quartel", _canto_livre("quartel"), true)
	var t: Dictionary = jogo.treinar("soldado")
	jogo.relogio_teste = T0 + 2  # faltam 3 s do soldado (5 s)
	var faltava: int = int(t.fim) - jogo.agora()
	jogo.guardar_construcao(q)
	jogo.relogio_teste = T0 + 500
	jogo.atualizar_treino()
	var parado: bool = jogo.fila.size() == 1 and int(jogo.exercito.get("soldado", 0)) == 0
	jogo.devolver_construcao(q, Vector2i(q.casa[0], q.casa[1]))
	var falta: int = int(jogo.fila[0].fim) - jogo.agora()
	r.checar("quartel guardado: a fila para e nada se perde; de volta, o soldado em andamento falta o mesmo (3 s)",
		parado and falta == faltava and faltava == 3, "%s %d %d" % [parado, falta, faltava])
	jogo.relogio_teste = T0


func _producao_guardada() -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var s: Dictionary = jogo.adicionar_construcao("serraria", _canto_livre("serraria"), true)
	jogo.guardar_construcao(s)
	jogo.relogio_teste = T0 + 86400
	var rende: int = jogo.producao_acumulada(s)
	var madeira: int = jogo.recursos.madeira
	jogo.devolver_construcao(s, Vector2i(s.casa[0], s.casa[1]))
	var primeira: int = jogo.coletar(s)
	var segunda: int = jogo.coletar(s)
	r.checar("producao guardada: um dia rende o teto (60), coletado uma vez depois de por de volta",
		rende == 60 and primeira == 60 and segunda == 0 and jogo.recursos.madeira == madeira + 60,
		"%d %d %d" % [rende, primeira, segunda])
	jogo.relogio_teste = T0


# ---------------------------------------------------------------- por de volta

func _no_com_id(m: Node, id: int) -> Array:
	return m.objetos.get_children().filter(func(n): return n.has_meta("id_unico") and n.get_meta("id_unico") == id)


func _por_de_volta() -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var cast: Dictionary = jogo.castelo()
	cast["nivel"] = 3
	var q: Dictionary = jogo.adicionar_construcao("quartel", Vector2i(0, 0), true)
	q["nivel"] = 3
	jogo.guardar_construcao(q)
	var b := await _abrir_base()
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	var recursos_antes: Dictionary = jogo.recursos.duplicate()
	var id: int = int(q.id_unico)
	# canto em que o patio 3x3 cabe mas o 4x4 do nivel 3 nao
	var so3 := Vector2i(-1, -1)
	var com4 := Vector2i(-1, -1)
	for y in range(b.inicio_area(), b.fim_area() + 1):
		for x in range(b.inicio_area(), b.fim_area() + 1):
			var k := Vector2i(x, y)
			var cabe3: bool = b.motivo_nao_cabe("quartel", k, null, 1) == ""
			var cabe4: bool = b.motivo_nao_cabe("quartel", k, null, 3) == ""
			if cabe3 and not cabe4 and so3.x < 0:
				so3 = k
			if cabe4 and com4.x < 0:
				com4 = k
	var p: Node = b.posicionador
	p.comecar_guardada(id)
	p.mover_para(so3)
	var verde_so3: bool = p.pode()
	p.mover_para(com4)
	var verde_com4: bool = p.pode()
	r.checar("previa do quartel nivel 3 guardado: so fica verde com o patio 4x4 (com o 3x3 fica vermelha)",
		so3.x >= 0 and com4.x >= 0 and not verde_so3 and verde_com4, "%s %s %s %s" % [so3, verde_so3, com4, verde_com4])
	r.checar("copia quebrada (previa com o patio do nivel 1): ficaria verde com o 3x3, o teste REPROVA",
		b.motivo_nao_cabe("quartel", so3) == "")
	p._ao_confirmar()
	p._ao_confirmar()  # dois toques em Confirmar
	await r.process_frame
	r.checar("por de volta: de graca (recursos iguais), o mesmo id_unico, uma so no mapa (dois toques em Confirmar)",
		jogo.recursos == recursos_antes and not jogo.esta_guardada(q) and _no_com_id(b, id).size() == 1
		and jogo.contar("quartel") == 1 and Vector2i(q.casa[0], q.casa[1]) == com4,
		"%s %s %s" % [jogo.recursos, _no_com_id(b, id).size(), q.casa])
	r.checar("por_de_volta de quem nao esta guardada nao faz nada", not b.por_de_volta(id, com4))
	_fechar_base(b)
	jogo.mudar_modo_camera("chao")


func _loja_com_guardadas() -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var a: Dictionary = jogo.adicionar_construcao("serraria", Vector2i(0, 0), true)
	var bb: Dictionary = jogo.adicionar_construcao("serraria", Vector2i(0, 0), true)
	var q: Dictionary = jogo.adicionar_construcao("quartel", Vector2i(0, 0), true)
	for c in [a, bb, q]:
		jogo.guardar_construcao(c)
	var hud: Node = mapa.hud
	var loja: Control = hud.loja
	var tamanho_antes: Vector2i = r.root.size
	jogo.mudar_modo_camera("torre")
	for lado in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		r.root.size = lado
		loja.abrir()
		for i in 3:
			await r.process_frame
		var p: Array = UiCabe.problemas([hud], Rect2(Vector2.ZERO, Vector2(lado)))
		r.checar("loja com guardadas cabe em %dx%d (cartao aceso, sem custo, \"2 guardadas\")" % [lado.x, lado.y],
			p.is_empty() and not loja.cartoes.serraria.disabled and loja._motivos.serraria.text == loja.TEXTO_GUARDADAS % 2
			and loja._motivos.quartel.text == loja.TEXTO_GUARDADA and not loja._custos.serraria.visible, str(p))
	r.root.size = tamanho_antes
	var escolhidos := []
	var ouvir := func(id): escolhidos.append(id)
	loja.escolheu_guardada.connect(ouvir)
	var madeira: int = jogo.recursos.madeira
	loja._escolher("serraria")
	loja.escolheu_guardada.disconnect(ouvir)
	r.checar("escolher a guardada na loja pede a primeira para por de volta e nao coleta nem cobra nada",
		escolhidos == [int(a.id_unico)] and jogo.recursos.madeira == madeira, str(escolhidos))
	# copia quebrada: uma loja que coleta pela guardada mudaria os recursos
	var fonte := FileAccess.get_file_as_string("res://construir/loja.gd")
	var quebrada := fonte.replace("\t\tfechar()\n\t\tescolheu_guardada.emit", "\t\tJogo.adicionar(\"madeira\", 60)\n\t\tfechar()\n\t\tescolheu_guardada.emit")
	var s := GDScript.new()
	s.source_code = quebrada
	var mudou := false
	if quebrada != fonte and s.reload() == OK:
		var outra: Control = s.new()
		mapa.hud.get_node("Raiz").add_child(outra)
		outra._escolher("serraria")
		mudou = jogo.recursos.madeira != madeira
		outra.queue_free()
	r.checar("copia quebrada (coletar pela loja): o teste REPROVA", mudou)
	loja.fechar()
	jogo.mudar_modo_camera("chao")
	await r.process_frame


# ---------------------------------------------------------------- heroi

func _heroi_com_caminho() -> void:
	# casa livre cercada de casas ocupadas (um bolso sem saida): a regra acha outra
	var bolso := Vector2i(-1, -1)
	for y in range(mapa.inicio_area() + 1, mapa.fim_area()):
		for x in range(mapa.inicio_area() + 1, mapa.fim_area()):
			var k := Vector2i(x, y)
			if bolso.x < 0 and mapa.pode_andar(k) and k != mapa.CASA_TORRE_COMANDO:
				var todos := true
				for v in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
					todos = todos and mapa.pode_andar(k + v)
				if todos:
					bolso = k
	var muro := Node2D.new()
	var postos := []
	for v in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
		mapa.ocupacao[bolso + v] = muro
		postos.append(bolso + v)
	var certa: Vector2i = mapa.casa_com_caminho_ate_torre(bolso)
	var so_perto: Vector2i = mapa.heroi.casa_livre_perto(bolso)
	var antes: Vector2i = mapa.casa_com_caminho_ate_torre(mapa.CASA_INICIAL_HEROI)
	for k in postos:
		mapa.ocupacao.erase(k)
	muro.free()
	r.checar("heroi num bolso sem saida (base lotada): vai para a casa mais perto com caminho ate a torre",
		bolso.x >= 0 and certa != bolso and certa.distance_to(bolso) <= 2.0 and antes == mapa.CASA_INICIAL_HEROI,
		"%s -> %s" % [bolso, certa])
	r.checar("copia quebrada (so casa_livre_perto): ficaria no bolso, o teste REPROVA", so_perto == bolso)


func _tempo_base_lotada() -> void:
	# base do nivel 3 lotada, com tudo empilhado em cima de uma casa: mede o tempo do plano
	var lista := _fixas()
	lista[0]["nivel"] = 3
	jogo.novo_jogo()
	var cast: Dictionary = jogo.castelo()
	cast["nivel"] = 3
	cast.fim_obra = T0 - 1
	var a := _canto_livre("serraria")
	var tipos := ["serraria", "pedreira", "mina_de_ouro", "fazenda"]
	lista.append(_c(9, "quartel", a, {"nivel": 3}))
	for i in 60:
		lista.append(_c(10 + i, tipos[i % tipos.size()], a))
	var t := Time.get_ticks_usec()
	var plano := Reorganizar.planejar(mapa, lista)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	r.checar("base do nivel 3 lotada (60 construcoes empilhadas): o plano leva menos de 300 ms (levou %.0f ms)" % ms,
		ms < 300.0 and plano.size() >= 55, "%d no plano" % plano.size())
