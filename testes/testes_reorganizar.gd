extends RefCounted
## Lote C1: reorganizar a base (save antigo com construcoes sobrepostas) e construcoes
## guardadas (sem lugar: ficam na loja e voltam de graca). Com os ajustes do qa no plano.

const CopiaMapa := preload("res://testes/copia_mapa.gd")  ## M5f2: copias da base pela cadeia (camada da vila)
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
	# ajustes do qa na revisao do C1
	_cancelar_com_guardado()
	_dois_quarteis()
	_lugar_novo_segue_as_regras()
	await _heroi_no_bolso()
	await _grava_depois_de_reorganizar()
	await _grava_ao_por_de_volta()
	_guardada_em_ao_carregar()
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
	return [_c(1, "castelo", mapa.CANTO_CASTELO),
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
	# lote C2 (ajuste 3 do qa): fora da area, no caminho, na agua e o quartel sem o patio do
	# nivel dele tambem mudam de lugar (no C1 so a sobreposicao movia)
	var fora := Vector2i(mapa.INICIO_BASE + 1, mapa.INICIO_BASE + 1)
	var no_caminho := Vector2i(mapa.inicio_area(), mapa.CENTRO_BASE - 2)  # 3x3 pega a fileira 31
	var agua := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			if agua.x < 0 and mapa.chao_bloqueia(Vector2i(x, y)):
				agua = Vector2i(x, y)
	var sem_patio := Vector2i(mapa.CENTRO_BASE + 1, mapa.CENTRO_BASE - 5)  # patio cai no castelo
	var lista := _fixas() + [_c(10, "serraria", fora), _c(11, "quartel", sem_patio),
		_c(12, "fazenda", no_caminho), _c(13, "pedreira", agua)]
	var plano := Reorganizar.planejar(mapa, lista)
	r.checar("fora da area, no caminho, na agua e quartel sem patio: as 4 mudam de lugar (achei a agua: teste valido)",
		agua.x >= 0 and [10, 11, 12, 13].all(func(id): return plano.has(id)) and not mapa.dentro_da_area(fora)
		and mapa.motivo_nao_cabe("quartel", sem_patio) == mapa.MOTIVO_SEM_PATIO, str(plano))
	# copia quebrada: so a sobreposicao move (a regra do C1)
	var s2 := _copia_script("res://base/reorganizar_base.gd",
		"if not serve(mapa, c.tipo, f.tamanho, nivel, canto, ocupadas, patios, chao_fica):",
		"if mapa.casas_da_area(canto, f.tamanho).any(func(k): return ocupadas.has(k)):")
	var pq: Dictionary = s2.planejar(mapa, lista) if s2 != null else {}
	r.checar("copia quebrada (so a sobreposicao move, como no C1): as 4 ficariam, o teste REPROVA",
		s2 != null and pq.is_empty(), str(pq))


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
	lista = _fixas() + [_c(10, "serraria", mapa.CANTO_CASTELO),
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
			for dy in 3:
				for dx in 3:
					var canto: Vector2i = k - Vector2i(dx, dy)
					if achou == Vector2i(-1, -1) and Reorganizar.serve(mapa, "serraria", Vector2i(3, 3), 1, canto, _casas_das(_fixas()), {}):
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
			if Reorganizar.serve(mapa, "serraria", Vector2i(3, 3), 1, k, ocupadas, {}):
				lista.append(_c(id, "serraria", k))
				for o in mapa.casas_da_area(k, Vector2i(3, 3)):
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
		and int(depois.ultima_coleta) == int(antes.ultima_coleta) and int(bruto.versao) == save.VERSAO, str(depois))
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
		v_arquivo == save.VERSAO and mudou, "v%d %s" % [v_arquivo, s2.casa])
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


# ---------------------------------------------------------------- revisao do qa (C1)

## Copia de um script com a troca dada (devolve null se a troca nao achou o trecho).
func _copia_script(caminho: String, de: String, para: String) -> GDScript:
	if caminho == CopiaMapa.BASE:
		return CopiaMapa.copia(caminho, de, para)  # parte das regras mora na camada da vila (M5f2)
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


## Quartel com 3 soldados (faltando 3, 8 e 13 s), guardado por 1000 s e o primeiro
## cancelado. Devolve o que falta dos outros dois depois de por o quartel de volta.
func _cenario_cancelar(j: Object) -> Array:
	j.relogio_teste = T0
	j.novo_jogo()
	j.relogio_teste = T0
	j.adicionar("comida", 500)
	var q: Dictionary = j.adicionar_construcao("quartel", _canto_livre("quartel"), true)
	var primeiro: Dictionary = j.treinar("soldado")
	j.treinar("soldado")
	j.treinar("soldado")
	j.relogio_teste = T0 + 2
	j.guardar_construcao(q)
	j.relogio_teste = T0 + 1002
	j.cancelar_treino(int(primeiro.id))
	j.devolver_construcao(q, Vector2i(q.casa[0], q.casa[1]))
	return j.fila.map(func(t): return int(t.fim) - j.agora())


func _cancelar_com_guardado() -> void:
	var certo := _cenario_cancelar(jogo)
	r.checar("quartel guardado por 1000 s e cancelar o primeiro treino: os outros faltam 5 e 10 s (a conta usa a hora de guardar)",
		certo == [5, 10], str(certo))
	var s := _copia_script("res://autoload/jogo.gd",
		"	var a := hora_da_fila()\n	var adianta", "	var a := agora()\n	var adianta")
	var errado := []
	if s != null:
		var copia: Node = s.new()
		errado = _cenario_cancelar(copia)
		copia.free()
	r.checar("copia quebrada (cancelar com a hora de agora): os outros atrasariam 1000 s, o teste REPROVA",
		s != null and errado.size() == 2 and errado[0] > 900, str(errado))
	jogo.relogio_teste = T0


## Save antigo com dois quarteis: o primeiro treinando (falta 5 s), o segundo guardado ha
## 10000 s. Por o segundo de volta. Devolve o que falta do treino.
func _cenario_dois(j: Object) -> int:
	j.relogio_teste = T0
	j.novo_jogo()
	j.relogio_teste = T0
	j.adicionar("comida", 500)
	var q1: Dictionary = j.adicionar_construcao("quartel", _canto_livre("quartel"), true)
	var q2: Dictionary = j.adicionar_construcao("quartel", Vector2i(0, 0), true)
	j.relogio_teste = T0 - 10000
	j.guardar_construcao(q2)
	j.relogio_teste = T0
	j.treinar("soldado")
	j.devolver_construcao(q2, _canto_livre("quartel", Vector2i(q1.casa[0], q1.casa[1] + 4)))
	return int(j.fila[0].fim) - j.agora()


func _dois_quarteis() -> void:
	var certo := _cenario_dois(jogo)
	r.checar("dois quarteis (save antigo): por de volta o segundo nao mexe na fila do primeiro (continua 5 s)",
		certo == 5, str(certo))
	var s := _copia_script("res://autoload/jogo.gd", "if is_same(c, quartel()):", "if c.tipo == \"quartel\":")
	var errado := -1
	if s != null:
		var copia: Node = s.new()
		errado = _cenario_dois(copia)
		copia.free()
	r.checar("copia quebrada (deslocar a fila para qualquer quartel): iria para 10005 s, o teste REPROVA",
		errado == 10005, str(errado))
	jogo.relogio_teste = T0


## Base do nivel 3 com tudo empilhado perto do caminho: dois quarteis (nivel 3 e 1),
## serrarias e duas ja guardadas. Devolve a lista.
func _base_empilhada() -> Array:
	jogo.novo_jogo()
	var cast: Dictionary = jogo.castelo()
	cast["nivel"] = 3
	cast.fim_obra = T0 - 1
	var lista := _fixas()
	lista[0]["nivel"] = 3
	var a := Vector2i(mapa.CENTRO_BASE + 2, mapa.CENTRO_BASE + 3)  # do lado do caminho e da praca
	# o quartel 9 fica com o corpo num lugar bom e o patio em cima da torre de comando
	lista.append(_c(9, "quartel", mapa.CASA_TORRE_COMANDO + Vector2i(-1, -5), {"nivel": 3}))
	lista.append(_c(8, "quartel", a))
	for i in 24:
		lista.append(_c(10 + i, "serraria", a))
	lista.append(_c(90, "fazenda", a, {"guardada": true, "guardada_em": T0 - 5}))
	lista.append(_c(91, "pedreira", a, {"guardada": true, "guardada_em": T0 - 5}))
	return lista


## Problemas do plano: lugar novo fora das regras de construir, ou guardada no plano.
func _problemas_do_plano(lista: Array, plano: Dictionary) -> Array:
	var prob := []
	var final := []
	for c in lista:
		if c.get("guardada", false):
			if plano.has(int(c.id_unico)):
				prob.append("guardada %d no plano" % c.id_unico)
			continue
		var p = plano.get(int(c.id_unico))
		if p != null and p.has("guardada"):
			continue
		var canto := Vector2i(c.casa[0], c.casa[1]) if p == null else Vector2i(p.casa[0], p.casa[1])
		final.append({"c": c, "canto": canto, "moveu": p != null})
	var corpo := {}
	var patio := {}
	for f in final:
		for k in mapa.casas_da_area(f.canto, jogo.ficha(f.c.tipo).tamanho):
			corpo[k] = corpo.get(k, 0) + 1
		for k in mapa.casas_patio(f.c.tipo, f.canto, int(f.c.get("nivel", 1))):
			patio[k] = patio.get(k, 0) + 1
	for f in final:
		if not jogo.ficha(f.c.tipo).construivel:
			continue  # castelo e torre de comando nunca saem do lugar
		var id: int = int(f.c.id_unico)
		for k in mapa.casas_da_area(f.canto, jogo.ficha(f.c.tipo).tamanho):
			if not mapa.dentro_da_area(k) or mapa.chao_bloqueia(k):
				prob.append("%d fora da area ou na agua" % id)
			if corpo[k] > 1:
				prob.append("%d em cima de outra" % id)
			if mapa.no_caminho(k):
				prob.append("%d no caminho" % id)
			if k == mapa.casa_inicial_heroi() and f.moveu:  # quem ja estava la fica (save antigo)
				prob.append("%d no lugar do heroi" % id)
			if patio.has(k):
				prob.append("%d no patio de um quartel" % id)
		for k in mapa.casas_patio(f.c.tipo, f.canto, int(f.c.get("nivel", 1))):
			if not mapa.dentro_da_area(k) or mapa.chao_bloqueia(k) or corpo.has(k) or patio[k] > 1:
				prob.append("patio do %d sem lugar" % id)
	return prob


func _lugar_novo_segue_as_regras() -> void:
	var lista := _base_empilhada()
	var plano := Reorganizar.planejar(mapa, lista)
	var prob := _problemas_do_plano(lista, plano)
	r.checar("base empilhada perto do caminho: todo lugar novo segue a regra de construir (caminho, patios, heroi) e guardada nao entra no plano",
		prob.is_empty() and plano.size() >= 20, "%s (%d no plano)" % [prob, plano.size()])
	var quebras := {
		"ignorar o caminho": ["if mapa.no_caminho(k) or k == mapa.casa_inicial_heroi():", "if k == mapa.casa_inicial_heroi():"],
		"ignorar o patio dos outros": ["!= SO_CORPO) or ocupadas.has(k) or patios.has(k):", "!= SO_CORPO) or ocupadas.has(k):"],
		"ignorar o patio do proprio quartel": ["\tfor k in mapa.casas_patio(tipo, canto, nivel):\n\t\tvar ch := _chao(mapa, chao, k)\n\t\tif ch == NADA or ch == SO_CORPO or ocupadas.has(k) or patios.has(k):\n\t\t\treturn false\n", ""],
		"reorganizar tambem as guardadas": ["if bool(c.get(\"guardada\", false)):", "if false:"],
	}
	for nome in quebras:
		var s := _copia_script("res://base/reorganizar_base.gd", quebras[nome][0], quebras[nome][1])
		var pq := []
		if s != null:
			var l2 := _base_empilhada()
			pq = _problemas_do_plano(l2, s.planejar(mapa, l2))
		r.checar("copia quebrada (%s): o teste REPROVA" % nome, s != null and not pq.is_empty(),
			str(pq.slice(0, 3)))
	jogo.relogio_teste = T0


## Base de verdade com o script dado (null = o de verdade). Devolve o no.
func _abrir_base_com(s: GDScript) -> Node:
	var b: Node = load("res://base/base.tscn").instantiate()
	if s != null:
		b.set_script(s)
	r.root.add_child(b)
	await r.process_frame
	return b


## Monta uma base com o heroi salvo numa casa cercada por 4 serrarias (um bolso sem
## saida). Devolve a casa do bolso (-1 se nao achou).
func _gravar_heroi_no_bolso() -> Vector2i:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var cast: Dictionary = jogo.castelo()
	cast["nivel"] = 3  # area grande: o cata-vento de 4 construcoes 3x3 precisa de 7x7 fora do caminho
	cast.fim_obra = T0 - 1
	var b0 := await _abrir_base()
	var ocupadas := _casas_das(_fixas())
	var bolso := Vector2i(-1, -1)
	var cantos := []
	for y in range(b0.inicio_area() + 2, b0.fim_area() - 2):
		for x in range(b0.inicio_area() + 2, b0.fim_area() - 2):
			var k := Vector2i(x, y)
			if bolso.x >= 0 or not b0.pode_andar(k) or Vector2(k - b0.CASA_TORRE_COMANDO).length() < 3.0:
				continue
			# cata-vento: direita, baixo, esquerda e cima, cada uma tapando um vizinho
			var cs := [k + Vector2i(1, -2), k + Vector2i(0, 1), k + Vector2i(-3, 0), k + Vector2i(-2, -3)]
			var oc := ocupadas.duplicate()
			var ok := true
			for c in cs:
				ok = ok and Reorganizar.serve(b0, "serraria", Vector2i(3, 3), 1, c, oc, {})
				for o in b0.casas_da_area(c, Vector2i(3, 3)):
					oc[o] = true
			if ok:
				bolso = k
				cantos = cs
	_fechar_base(b0)
	for c in cantos:
		jogo.adicionar_construcao("serraria", c, true)
	jogo.cena_atual = "base"
	jogo.guardar_posicao_heroi("base", bolso, "baixo")
	return bolso


func _heroi_no_bolso() -> void:
	var bolso := await _gravar_heroi_no_bolso()
	var b := await _abrir_base_com(null)
	var vizinhos_fechados := [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN].all(
		func(v): return not b.pode_andar(bolso + v))
	var casa: Vector2i = b.heroi.casa_de(b.heroi.pos_mapa)
	var esperada: Vector2i = b.casa_com_caminho_ate_torre(bolso)
	var salva: Dictionary = jogo.posicao_heroi("base")
	_fechar_base(b)
	r.checar("heroi salvo num bolso sem saida: acorda na casa com caminho mais perto e a posicao guardada muda junto",
		bolso.x >= 0 and vizinhos_fechados and casa != bolso and casa == esperada
		and Vector2i(salva.casa[0], salva.casa[1]) == casa, "%s -> %s %s" % [bolso, casa, salva])
	# copia quebrada: sem tirar do bolso (so a casa livre mais perto)
	await _gravar_heroi_no_bolso()
	var s := _copia_script("res://base/mapa_base.gd", "func _heroi_com_caminho() -> void:\n\tvar casa",
		"func _heroi_com_caminho() -> void:\n\treturn\n\tvar casa")
	var ficou := false
	if s != null:
		var bq := await _abrir_base_com(s)
		ficou = bq.heroi.casa_de(bq.heroi.pos_mapa) == bolso
		_fechar_base(bq)
	r.checar("copia quebrada (sem tirar do bolso): o heroi acordaria no bolso, o teste REPROVA", ficou)


func _grava_depois_de_reorganizar() -> void:
	_gravar_v8_sobreposto()
	save.carregar()
	jogo.cena_atual = "base"
	save.salvar()
	var antes: int = save.gravacoes
	var b := await _abrir_base_com(null)
	var vezes: int = save.gravacoes - antes
	_fechar_base(b)
	var disco = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	r.checar("depois de reorganizar o arquivo no disco ja esta mudado (nada sobreposto), com uma gravacao so",
		vezes == 1 and Reorganizar.planejar(mapa, disco.construcoes).is_empty(), "%d gravacoes" % vezes)
	# copia quebrada: sem o salvar_agora do fim do _ready
	_gravar_v8_sobreposto()
	save.carregar()
	jogo.cena_atual = "base"
	save.salvar()
	var s := _copia_script("res://base/mapa_base.gd",
		"\tif reorganizou or limpou_patios:\n\t\tSave.salvar_agora()", "\tif reorganizou or limpou_patios:\n\t\tpass")
	var sobreposto := false
	if s != null:
		var bq := await _abrir_base_com(s)
		_fechar_base(bq)
		var d2 = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
		sobreposto = not Reorganizar.planejar(mapa, d2.construcoes).is_empty()
	r.checar("copia quebrada (sem gravar depois de reorganizar): o disco continuaria sobreposto, o teste REPROVA", sobreposto)


## Base com uma serraria guardada; poe de volta por "por_de_volta" da base "b". Devolve
## se, no disco, ela continua guardada.
func _por_e_ler_disco(s: GDScript) -> Array:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var c: Dictionary = jogo.adicionar_construcao("serraria", Vector2i(0, 0), true)
	jogo.guardar_construcao(c)
	save.salvar()
	var b := await _abrir_base_com(s)
	var pos: bool = b.por_de_volta(int(c.id_unico), _canto_livre("serraria"))
	_fechar_base(b)
	var disco = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	var no_disco: Array = disco.construcoes.filter(func(x): return int(x.id_unico) == int(c.id_unico))
	return [pos, no_disco.size() == 1 and no_disco[0].get("guardada", false)]


func _grava_ao_por_de_volta() -> void:
	var certo := await _por_e_ler_disco(null)
	r.checar("logo depois de Colocar, no disco ela ja nao esta guardada", certo == [true, false], str(certo))
	var s := _copia_script("res://base/mapa_base.gd",
		"Jogo.devolver_construcao(c, canto)\n\tcolocar_construcao(c)\n\tatualizar_aviso_patio()\n\tSave.salvar_agora()",
		"Jogo.devolver_construcao(c, canto)\n\tcolocar_construcao(c)\n\tatualizar_aviso_patio()")
	var errado := []
	if s != null:
		errado = await _por_e_ler_disco(s)
	r.checar("copia quebrada (por de volta sem gravar): no disco continuaria guardada, o teste REPROVA",
		errado == [true, true], str(errado))
	# patio do nivel 1 num quartel nivel 3: por_de_volta recusa (a previa tambem)
	jogo.novo_jogo()
	var cast: Dictionary = jogo.castelo()
	cast["nivel"] = 3
	var q: Dictionary = jogo.adicionar_construcao("quartel", Vector2i(0, 0), true)
	q["nivel"] = 3
	jogo.guardar_construcao(q)
	var b := await _abrir_base()
	var so3 := Vector2i(-1, -1)
	for y in range(b.inicio_area(), b.fim_area() + 1):
		for x in range(b.inicio_area(), b.fim_area() + 1):
			var k := Vector2i(x, y)
			if so3.x < 0 and b.motivo_nao_cabe("quartel", k, null, 1) == "" and b.motivo_nao_cabe("quartel", k, null, 3) != "":
				so3 = k
	var recusou: bool = so3.x >= 0 and not b.por_de_volta(int(q.id_unico), so3) and jogo.esta_guardada(q)
	_fechar_base(b)
	r.checar("por_de_volta do quartel nivel 3 num lugar so com patio 3x3: recusa e continua guardado", recusou, str(so3))


func _guardada_em_ao_carregar() -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var c: Dictionary = jogo.adicionar_construcao("serraria", _canto_livre("serraria"), true)
	jogo.guardar_construcao(c)
	save.salvar()
	jogo.relogio_teste = T0 + 500  # abre o jogo em outra hora
	jogo.novo_jogo()
	save.carregar()
	var depois: Dictionary = jogo.construcao_por_id(int(c.id_unico))
	r.checar("salvar numa hora e abrir em outra: a hora de guardar nao muda ao carregar",
		int(depois.get("guardada_em", -1)) == T0, str(depois))
	var bruto = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	var s := _copia_script("res://autoload/save.gd", "limpa[\"guardada_em\"] = int(c.guardada_em)",
		"limpa[\"guardada_em\"] = Jogo.agora()")
	var trocou := false
	if s != null:
		var copia: Node = s.new()
		var limpo = copia._validar(bruto)
		trocou = limpo != null and int(limpo.construcoes.filter(func(x): return x.get("guardada", false))[0].guardada_em) != T0
		copia.free()
	r.checar("copia quebrada (trocar a hora de guardar ao carregar): o teste REPROVA", trocou)
	jogo.relogio_teste = T0
