extends RefCounted
## Testes da area da base pelo nivel do castelo e do patio do quartel (lote "area e
## patio", antes das tropas). Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save).
## Deixa a partida como achou.

const T0 := 1_950_000_000

var r
var jogo: Node
var mapa: Node
var save: Node
var _ids_antes := []


func rodar(executor, j: Node, m: Node, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	var guardado := {"construcoes": jogo.construcoes.duplicate(true), "recursos": jogo.recursos.duplicate(),
		"proximo_id": jogo.proximo_id, "modo": jogo.modo_camera, "relogio": jogo.relogio_teste,
		"hora_maxima": jogo.hora_maxima, "removidos": jogo.removidos.duplicate(true)}
	_ids_antes = jogo.construcoes.map(func(c): return c.id_unico)
	jogo.relogio_teste = T0
	jogo.hora_maxima = T0
	jogo.mudar_modo_camera("torre")
	await r.process_frame

	_area_por_nivel()
	_construcao_fora_da_area_fica()
	await _castelo_melhorado_fechado()
	await _arrasto_volta_para_fora()
	_aviso_patio_com_area_crescendo()
	_hora_voltada_nao_encolhe_area()
	_quartel_sem_patio_nao_cobra()
	_patio_para_direita_save_antigo()
	await _natureza_nao_nasce_em_construcao()
	_patio()
	await _quartel_antigo_sem_patio()

	_limpar()
	jogo.construcoes = guardado.construcoes
	jogo.recursos = guardado.recursos
	jogo.proximo_id = guardado.proximo_id
	jogo.relogio_teste = guardado.relogio
	jogo.hora_maxima = guardado.hora_maxima
	jogo.removidos = guardado.removidos
	_religar_nos()
	jogo.mudar_modo_camera(guardado.modo)
	jogo.recursos_mudaram.emit()
	mapa.atualizar_aviso_patio()
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

func _dar(ouro: int, madeira: int, pedra: int) -> void:
	jogo.recursos = {"ouro": ouro, "madeira": madeira, "pedra": pedra, "comida": 0}
	jogo.recursos_mudaram.emit()


func _nivel(n: int) -> void:
	var c: Dictionary = jogo.castelo()
	c["nivel"] = n
	c.fim_obra = jogo.agora() - 1


func _no_de(c: Dictionary) -> Node2D:
	for n in mapa.objetos.get_children():
		if n.has_meta("id_unico") and n.get_meta("id_unico") == c.id_unico:
			return n
	return null


func _religar_nos() -> void:
	for k in jogo.construcoes:
		var no := _no_de(k)
		if no:
			no.dados = k
			no.barra.dados = k


## Poe uma construcao no Jogo e no mapa direto (como um save antigo), sem conferir nada.
func _por(tipo: String, canto: Vector2i) -> Node2D:
	var c: Dictionary = jogo.adicionar_construcao(tipo, canto, true)
	return mapa.colocar_construcao(c)


func _limpar() -> void:
	for n in mapa.objetos.get_children():
		if n.has_meta("id_unico") and not n.get_meta("id_unico") in _ids_antes:
			for casa in mapa.ocupacao.keys():
				if mapa.ocupacao[casa] == n:
					mapa.ocupacao.erase(casa)
			mapa.objetos.remove_child(n)
			n.queue_free()
	jogo.construcoes = jogo.construcoes.filter(func(c): return c.id_unico in _ids_antes)


## Primeiro canto (varrendo a area) onde a construcao cabe inteira (com o patio).
func _canto_livre(tipo: String) -> Vector2i:
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			if mapa.motivo_nao_cabe(tipo, Vector2i(x, y)) == "":
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## Canto onde o quartel em si cabe, mas uma arvore ou pedra esta no patio.
func _canto_patio_com_arvore() -> Vector2i:
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var c := Vector2i(x, y)
			var area_ok := true
			for k in mapa.casas_da_area(c, jogo.ficha("quartel").tamanho):
				if mapa.motivo_casa_nao_serve(k) != "":
					area_ok = false
			if not area_ok:
				continue
			for k in mapa.casas_patio("quartel", c):
				var o = mapa.ocupacao.get(k)
				if o != null and o.get_meta("nome", "") in mapa.NATUREZA and mapa.dentro_da_area(k):
					return c
	return Vector2i(-1, -1)


# ---------------------------------------------------------------- testes

func _area_por_nivel() -> void:
	var esperado := {1: [14, 25, 38], 2: [18, 23, 40], 3: [24, 20, 43], 4: [24, 20, 43]}
	var erros := []
	for n in esperado:
		_nivel(n)
		var e: Array = esperado[n]
		if mapa.lado_area() != e[0] or mapa.inicio_area() != e[1] or mapa.fim_area() != e[2]:
			erros.append([n, mapa.lado_area(), mapa.inicio_area(), mapa.fim_area()])
	r.checar("area da base pelo nivel do castelo: 14x14, 18x18, 24x24, 24x24, centrada no castelo",
		erros.is_empty(), str(erros))
	_nivel(1)
	r.checar("nivel 1: castelo e torre de comando dentro da area", mapa.dentro_da_area(Vector2i(31, 31))
		and mapa.dentro_da_area(Vector2i(32, 32)) and mapa.dentro_da_area(mapa.CASA_TORRE_COMANDO))
	var fora := Vector2i(mapa.INICIO_BASE + 2, mapa.INICIO_BASE + 2)  # na base 24x24, fora da 14x14
	r.checar("nivel 1: casa da base fora dos 14x14 nao serve (fora da area)",
		mapa.motivo_casa_nao_serve(fora) == mapa.MOTIVO_FORA)
	# nivel 2 em obra: a area so cresce quando a melhoria termina
	var c: Dictionary = jogo.castelo()
	c["nivel"] = 2
	c.fim_obra = jogo.agora() + 30
	r.checar("melhoria do castelo em obra: a area continua 14x14", mapa.lado_area() == 14)
	c.fim_obra = jogo.agora() - 1
	var anel := Vector2i(mapa.CENTRO_BASE - 9, mapa.CENTRO_BASE - 9)  # 23, 23: anel novo do nivel 2
	r.checar("melhoria pronta: o anel novo (18x18) passa a contar como area", mapa.lado_area() == 18
		and mapa.dentro_da_area(anel) and mapa.motivo_casa_nao_serve(anel) != mapa.MOTIVO_FORA)
	_nivel(1)


## Save antigo com construcao fora da area nova: continua la; so nao entra outra la fora.
func _construcao_fora_da_area_fica() -> void:
	_nivel(1)
	var fora := Vector2i(-1, -1)
	for y in range(mapa.INICIO_BASE, mapa.INICIO_BASE + 4):
		for x in range(mapa.INICIO_BASE, mapa.INICIO_BASE + 4):
			var k := Vector2i(x, y)
			if mapa.esta_livre(k) and not mapa.no_caminho(k):
				fora = k
	r.checar("achei casa livre fora da area (teste valido)", fora.x >= 0 and not mapa.dentro_da_area(fora))
	var n := _por("torre_arqueiros", fora)
	r.checar("construcao fora da area (save antigo) continua no mapa", mapa.ocupacao.get(fora) == n)
	var dentro := _canto_livre("torre_arqueiros")
	r.checar("ela pode ser movida para dentro da area", mapa.mover_construcao(n, dentro))
	r.checar("mas nao volta para fora da area", not mapa.mover_construcao(n, fora)
		and n.dados.casa == [dentro.x, dentro.y])


## A base gera arvores e pedras pela semente; uma construcao (save antigo, ou a area
## crescendo) onde haveria uma arvore ganha dela.
func _natureza_nao_nasce_em_construcao() -> void:
	var arvore: Node2D = null
	for k in mapa.ocupacao:
		var o: Node = mapa.ocupacao[k]
		# dentro da area e fora do caminho (lote C2: fora da area a torre mudaria de lugar)
		if o.get_meta("nome", "") == "Árvore" and mapa.dentro_da_area(k) and not mapa.no_caminho(k) \
				and k != mapa.casa_inicial_heroi():
			arvore = o
	var casa_arvore: Vector2i = arvore.get_meta("casa")
	# no Jogo, uma torre de arqueiros em cima de onde a semente poe a arvore
	var c: Dictionary = jogo.adicionar_construcao("torre_arqueiros", casa_arvore, true)
	var outra: Node = load("res://base/base.tscn").instantiate()
	r.root.add_child(outra)
	await r.process_frame
	var na_casa = outra.ocupacao.get(casa_arvore)
	r.checar("reabrir: a construcao ganha da arvore da semente (a arvore nao nasce em cima)",
		na_casa != null and na_casa.has_meta("id_unico") and na_casa.get_meta("id_unico") == c.id_unico,
		str(na_casa))
	var sobrepostas := 0
	for k in outra.ocupacao:
		var o: Node = outra.ocupacao[k]
		if o.get_meta("nome", "") in outra.NATUREZA and k in outra.casas_da_area(casa_arvore, Vector2i.ONE):
			sobrepostas += 1
	r.checar("nenhuma arvore ou pedra registrada na casa da construcao", sobrepostas == 0)
	r.root.remove_child(outra)
	outra.free()
	jogo.construcoes.erase(c)
	mapa._aplicar_modo(jogo.modo_camera)
	await r.process_frame


func _patio() -> void:
	_nivel(3)  # area grande para achar lugares
	_dar(1000, 1000, 1000)
	var c := Vector2i(30, 25)
	var esperado: Array = mapa.casas_da_area(Vector2i(30, 28), Vector2i(3, 3))
	r.checar("patio do quartel 3x3 nivel 1: 3x3 logo na frente da porta (y maior), da largura do quartel (x 30 a 32)",
		mapa.casas_patio("quartel", c) == esperado, str(mapa.casas_patio("quartel", c)))
	r.checar("patio do quartel nivel 3: 4x4, a casa que sobra a direita (x 30 a 33)",
		mapa.casas_patio("quartel", c, 3).size() == 16 and mapa.casas_patio("quartel", c, 3)[0] == Vector2i(30, 28)
		and mapa.casas_patio("quartel", c, 3).back() == Vector2i(33, 31))
	r.checar("outras construcoes nao tem patio", mapa.casas_patio("serraria", c).is_empty())

	# posicionar: o patio tambem precisa caber (arvore no patio = nao pode)
	var ruim := _canto_patio_com_arvore()
	r.checar("achei lugar com arvore no patio (teste valido)", ruim.x >= 0, str(ruim))
	r.checar("arvore no patio: o quartel nao cabe (sem espaco para o patio)",
		mapa.motivo_nao_cabe("quartel", ruim) == mapa.MOTIVO_SEM_PATIO)
	var pos: Node2D = mapa.posicionador
	pos.comecar("quartel")
	pos.mover_para(ruim)
	var cores: Dictionary = pos.cores()
	r.checar("previa do quartel mostra a area e o patio (9 + 9 quadrados), com vermelho no patio",
		cores.size() == 18 and cores.values().has(false) and not pos.pode(), str(cores.size()))
	pos.cancelar()

	var bom := _canto_livre("quartel")
	r.checar("construir o quartel com o patio livre", mapa.construir("quartel", bom))
	var q: Dictionary = jogo.construcoes.back()
	var nq := _no_de(q)
	var patio: Array = mapa.casas_patio("quartel", bom)
	var reservado := true
	var algum_patio := false
	for k in patio:
		var m: String = mapa.motivo_casa_nao_serve(k)
		if m == "":
			reservado = false
		if m == mapa.MOTIVO_PATIO:
			algum_patio = true
	r.checar("o patio fica reservado: outra construcao nao entra nele", reservado and algum_patio)
	r.checar("o patio nao bloqueia o heroi (e chao de andar)", patio.all(
		func(k): return not mapa.ocupacao.has(k)))

	# mover o quartel leva o patio junto; nao pode deixar o patio em cima de algo
	var destino := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var k := Vector2i(x, y)
			if k == bom or mapa.motivo_nao_cabe("quartel", k, nq) != "":
				continue
			var cobre_patio := false
			for z in mapa.casas_da_area(k, jogo.ficha("quartel").tamanho):
				if z in patio:
					cobre_patio = true
			if not cobre_patio:
				destino = k
	var moveu: bool = mapa.mover_construcao(nq, destino)
	var junto := true
	var p: Dictionary = mapa.patios()
	for k in p:
		if p[k] == nq and not k in mapa.casas_patio("quartel", destino):
			junto = false
	for k in mapa.casas_patio("quartel", destino):
		if p.get(k) != nq:
			junto = false
	r.checar("mover o quartel: o patio vai junto", moveu and junto, str(destino))
	r.checar("mover o quartel para onde o patio cai em arvore: nao deixa", not mapa.mover_construcao(nq, ruim)
		and q.casa == [destino.x, destino.y])
	r.checar("quartel bem posto: sem aviso de mover", not mapa.aviso_patio.visible)
	_nivel(1)


## Save antigo (v4) com quartel sem espaco para o patio: carrega e o jogo avisa para mover.
func _quartel_antigo_sem_patio() -> void:
	_nivel(3)
	var ruim := _canto_patio_com_arvore()
	var c: Dictionary = jogo.adicionar_construcao("quartel", ruim, true)
	var n: Node2D = mapa.colocar_construcao(c)
	mapa.atualizar_aviso_patio()
	r.checar("quartel antigo com arvore no patio: o jogo avisa para mover", mapa.aviso_patio.visible
		and n in mapa.quarteis_sem_patio())
	# o save da versao 4 (sem nivel no quartel) carrega igual
	save.salvar()
	var bruto = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	var ok: bool = save.carregar()
	r.checar("save v4 com esse quartel carrega sem perder nada", ok and int(bruto.versao) == save.VERSAO
		and jogo.construcoes.any(func(k): return k.id_unico == c.id_unico and k.casa == [ruim.x, ruim.y]))
	_religar_nos()
	c = n.dados
	var bom := _canto_livre("quartel")
	r.checar("mover o quartel para um lugar com patio livre tira o aviso", mapa.mover_construcao(n, bom)
		and not mapa.aviso_patio.visible)
	_nivel(1)



# ---------------------------------------------------------------- pedidos do QA

func _tela_de(pos_mundo: Vector2) -> Vector2:
	return mapa.get_viewport().get_canvas_transform() * pos_mundo


## Espera pelo relogio real (um timer do jogo pode acabar cedo depois de um quadro lento).
func _segurar(ms: int) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms:
		await r.process_frame


## Castelo melhorado com o jogo fechado: ao reabrir, a area ja cresceu, sem outra acao.
func _castelo_melhorado_fechado() -> void:
	_nivel(1)
	_dar(200, 0, 0)
	var t: int = jogo.agora()
	r.checar("QA area: comeca a melhoria (nivel 1, area 14x14)", mapa.melhorar_castelo()
		and mapa.lado_area() == 14 and jogo.castelo().nivel == 2)
	save.salvar()
	jogo.relogio_teste = t + 31   # fechado ate depois dos 30 s da melhoria
	var ok: bool = save.carregar()
	_religar_nos()
	var anel := Vector2i(mapa.CENTRO_BASE - 9, mapa.CENTRO_BASE - 9)
	r.checar("QA area: ao reabrir depois da melhoria, a area ja e 18x18 (sem outra acao)", ok
		and jogo.nivel_castelo() == 2 and mapa.lado_area() == 18 and mapa.dentro_da_area(anel))
	jogo.segundo_passou.emit()  # o tique de 1 s que ja roda sozinho no jogo
	r.checar("QA area: o desenho da area na torre acompanha (18x18) no tique seguinte",
		mapa.area_base._lado_desenhado == 18)
	jogo.relogio_teste = T0
	_nivel(1)
	mapa.area_base._atualizar()


## Construcao antiga fora da area: arrasto cancelado ou solto no vermelho volta para o
## lugar dela fora da area, sem sumir.
func _arrasto_volta_para_fora() -> void:
	_nivel(1)
	var mov: Node2D = mapa.movedor
	var cam: Camera2D = mapa.camera
	var fora := Vector2i(-1, -1)
	for y in range(mapa.INICIO_BASE, mapa.INICIO_BASE + 5):
		for x in range(mapa.INICIO_BASE, mapa.INICIO_BASE + 5):
			var k := Vector2i(x, y)
			var vazio: bool = mapa.esta_livre(k) and not mapa.no_caminho(k)
			for v in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				if mapa.ocupacao.has(k + v):
					vazio = false  # nada na frente cobrindo o toque de teste
			if vazio:
				fora = k
	var n := _por("torre_arqueiros", fora)
	var pe: Vector2 = n.position
	for caso in ["solto no vermelho", "toque cortado"]:
		cam.position = n.position
		await r.process_frame
		var dedo := _tela_de(mapa.centro_da_casa(fora) + Vector2(0, -6))
		r.checar("QA area (%s): o toque cai na construcao antiga (teste valido)" % caso,
			mov._construcao_em(dedo) == n)
		r._dedo(0, dedo, true)
		await _segurar(500)
		var vermelho := fora + Vector2i(0, 1)  # continua fora da area: vermelho
		var dedo_vermelho := _tela_de(mapa.centro_da_casa(vermelho) - mov._pega + (n.position - mapa.centro_da_casa(fora)))
		r._arrastar_dedo(0, dedo, dedo_vermelho)
		await r.process_frame
		var levantou_vermelho: bool = mov.movendo and not mov.pode()
		var gravacoes: int = save.gravacoes
		if caso == "solto no vermelho":
			r._dedo(0, dedo_vermelho, false)
		else:
			var e := InputEventScreenTouch.new()
			e.index = 0
			e.position = dedo_vermelho
			e.pressed = false
			e.canceled = true
			r.root.push_input(e, true)
		await r.process_frame
		r.checar("QA area (%s): a construcao antiga volta para o lugar dela fora da area, sem sumir" % caso,
			levantou_vermelho and not mov.movendo and is_instance_valid(n) and n.is_inside_tree()
			and n.position.is_equal_approx(pe) and n.dados.casa == [fora.x, fora.y]
			and mapa.ocupacao.get(fora) == n and n.dados in jogo.construcoes and save.gravacoes == gravacoes,
			"levantou no vermelho %s casa %s" % [levantou_vermelho, n.dados.casa])



## Aviso "mova o quartel" quando a melhoria do castelo termina sozinha pelo relogio: o patio
## que caia fora da area 14x14 passa a caber na 18x18 e o aviso some no tique seguinte.
func _aviso_patio_com_area_crescendo() -> void:
	_nivel(1)
	var canto := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var c := Vector2i(x, y)
			if canto.x >= 0:
				continue
			var area_ok := true
			for k in mapa.casas_da_area(c, jogo.ficha("quartel").tamanho):
				if mapa.motivo_casa_nao_serve(k) != "":
					area_ok = false
			if not area_ok:
				continue
			var patio: Array = mapa.casas_patio("quartel", c)
			var fora := false
			var livre := true
			for k in patio:
				if not mapa.dentro_da_area(k):
					fora = true
				# no 18x18 tem que servir: dentro, sem nada, sem agua
				if k.x < mapa.CENTRO_BASE - 9 or k.y < mapa.CENTRO_BASE - 9 or k.x > mapa.CENTRO_BASE + 8 \
						or k.y > mapa.CENTRO_BASE + 8 or mapa.ocupacao.has(k) \
						or mapa._chao_bloqueia_objeto(mapa.chao.get_cell_source_id(k)) or mapa.patios().has(k):
					livre = false
			if fora and livre:
				canto = c
	r.checar("QA area: achei quartel com patio fora do 14x14 e livre no 18x18 (teste valido)", canto.x >= 0)
	var c: Dictionary = jogo.adicionar_construcao("quartel", canto, true)
	var n: Node2D = mapa.colocar_construcao(c)
	mapa.atualizar_aviso_patio()
	r.checar("QA area: castelo nivel 1: o patio sai da area e o aviso aparece", mapa.aviso_patio.visible)
	var cast: Dictionary = jogo.castelo()
	cast["nivel"] = 2
	cast.fim_obra = jogo.agora() + 30   # melhoria em andamento
	mapa.area_base._atualizar()
	jogo.relogio_teste = jogo.agora() + 31   # a melhoria termina pelo relogio
	jogo.segundo_passou.emit()            # so o tique de 1 s, nenhuma outra acao
	r.checar("QA area: a melhoria terminou sozinha: area 18x18 e o aviso some no tique seguinte",
		mapa.lado_area() == 18 and not mapa.aviso_patio.visible)
	for k in mapa.ocupacao.keys():
		if mapa.ocupacao[k] == n:
			mapa.ocupacao.erase(k)
	mapa.objetos.remove_child(n)
	n.free()
	jogo.construcoes.erase(c)
	jogo.relogio_teste = T0
	jogo.hora_maxima = T0
	_nivel(1)
	mapa.area_base._atualizar()
	mapa.atualizar_aviso_patio()


## Com a melhoria do castelo pronta, voltar a hora do aparelho nao encolhe a area.
func _hora_voltada_nao_encolhe_area() -> void:
	_nivel(1)
	_dar(200, 0, 0)
	var t: int = jogo.agora()
	mapa.melhorar_castelo()
	jogo.relogio_teste = t + 31
	jogo.verificar_relogio()
	r.checar("QA area: melhoria pronta, area 18x18", mapa.lado_area() == 18)
	jogo.relogio_teste = t + 31 - 7200   # hora do aparelho voltou 2 h
	jogo.verificar_relogio()
	jogo.segundo_passou.emit()
	r.checar("QA area: hora do aparelho voltou 2 h: a area continua 18x18 (nao encolhe)",
		mapa.lado_area() == 18 and jogo.nivel_castelo() == 2 and mapa.area_base._lado_desenhado == 18)
	jogo.relogio_teste = T0
	jogo.hora_maxima = T0
	_nivel(1)
	mapa.area_base._atualizar()


## Tentar construir um quartel sem espaco para o patio nao cobra nada.
func _quartel_sem_patio_nao_cobra() -> void:
	_nivel(3)
	_dar(0, 500, 500)
	var ruim := _canto_patio_com_arvore()
	var antes: Dictionary = jogo.recursos.duplicate()
	var qtd: int = jogo.contar("quartel")
	var pos: Node2D = mapa.posicionador
	pos.comecar("quartel")
	pos.mover_para(ruim)
	var desligado: bool = pos.confirmar.disabled
	pos.confirmar.pressed.emit()
	var ok_direto: bool = mapa.construir("quartel", ruim)
	r.checar("QA area: quartel sem espaco para o patio: Construir desligado e nada e cobrado",
		desligado and not ok_direto and jogo.recursos == antes and jogo.contar("quartel") == qtd,
		str(jogo.recursos))
	pos.cancelar()
	_nivel(1)



## O patio 3x3 passou para a direita: um quartel de save antigo cujo patio (que antes ficava
## uma casa a esquerda) deixa de caber mostra o aviso "mova o quartel", sem sumir nada.
func _patio_para_direita_save_antigo() -> void:
	_nivel(3)
	var canto := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var c := Vector2i(x, y)
			if canto.x >= 0:
				continue
			var area_ok := true
			var tq: Vector2i = jogo.ficha("quartel").tamanho
			for k in mapa.casas_da_area(c, tq):
				if mapa.motivo_casa_nao_serve(k) != "":
					area_ok = false
			if not area_ok:
				continue
			# patio 4x4 do nivel 3 com a sobra a esquerda (como era antes)
			var antigo: Array = mapa.casas_da_area(c + Vector2i(-1, tq.y), Vector2i(4, 4))
			var antigo_ok := true
			for k in antigo:
				if mapa.motivo_casa_patio(k) != "":
					antigo_ok = false
			var novo_ok := true
			for k in mapa.casas_patio("quartel", c, 3):
				if mapa.motivo_casa_patio(k) != "":
					novo_ok = false
			if antigo_ok and not novo_ok:
				canto = c
	r.checar("QA patio: achei quartel cujo patio cabia a esquerda e nao cabe a direita (teste valido)",
		canto.x >= 0)
	var c: Dictionary = jogo.adicionar_construcao("quartel", canto, true)
	c["nivel"] = 3
	var n: Node2D = mapa.colocar_construcao(c)
	mapa.atualizar_aviso_patio()
	r.checar("QA patio: quartel de save antigo com o patio agora sem espaco: aviso aparece e nada some",
		mapa.aviso_patio.visible and n in mapa.quarteis_sem_patio() and c in jogo.construcoes
		and mapa.ocupacao.get(canto) == n and is_instance_valid(n) and n.is_inside_tree())
	var pos: Node2D = mapa.posicionador
	pos.comecar("quartel")
	pos.mover_para(canto + Vector2i(0, 0))
	var direita := true
	for k in mapa.casas_patio("quartel", canto, 3):
		if k.x < canto.x:
			direita = false
	r.checar("QA patio: a previa do quartel usa o patio com a sobra a direita", direita
		and pos.cores().size() == 18)
	pos.cancelar()
	for k in mapa.ocupacao.keys():
		if mapa.ocupacao[k] == n:
			mapa.ocupacao.erase(k)
	mapa.objetos.remove_child(n)
	n.free()
	jogo.construcoes.erase(c)
	mapa.atualizar_aviso_patio()
	_nivel(1)
