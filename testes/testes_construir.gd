extends RefCounted
## Testes do construir: loja, regras da area, posicionador verde/vermelho (centrado no
## dedo), confirmar (cobra uma vez so), limite por base, obra com barra de tempo e hora do
## sistema (lote C1); producao, icone de cheia e coleta nas duas visoes (lote C2);
## mover construcao segurando e arrastando (lote C3); limpar terreno e melhorar o castelo
## (lote C4).
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save). Deixa a partida como achou.

const T0 := 1_900_000_000  ## hora simulada (Jogo.relogio_teste)

var r
var tam_s := Vector2i.ONE  ## area da serraria (3x3 desde o lote C2)
var jogo: Node
var mapa: Node
var save: Node
var hud: CanvasLayer
var pos: Node2D   ## o posicionador do mapa
var _ids_antes := []


func rodar(executor, j: Node, m: Node, s: Node) -> void:
	r = executor
	jogo = j
	tam_s = j.ficha("serraria").tamanho
	mapa = m
	save = s
	hud = mapa.hud
	pos = mapa.posicionador
	var guardado := {"construcoes": jogo.construcoes.duplicate(true), "recursos": jogo.recursos.duplicate(),
		"proximo_id": jogo.proximo_id, "modo": jogo.modo_camera, "relogio": jogo.relogio_teste,
		"hora_maxima": jogo.hora_maxima, "removidos": jogo.removidos.duplicate(true)}
	_ids_antes = jogo.construcoes.map(func(c): return c.id_unico)
	jogo.relogio_teste = T0
	jogo.hora_maxima = T0
	jogo.mudar_modo_camera("torre")
	await r.process_frame

	_loja()
	_regras_da_area()
	_posicionador()
	_confirmar_uma_vez()
	_recurso_igual_ao_custo()
	_limite_conta_obra()
	await _obra_e_hora()
	_descer_cancela()
	_descer_nao_desfaz_obra()
	_coleta()
	_gravar_ao_sair()
	await _mover()
	await _mover_casos_do_qa()
	await _painel_segundo_dedo_e_casas_livres()
	_producao_casos_do_qa()
	await _limpar_terreno()
	_melhorar_castelo()
	await _toque_cortado()

	_limpar()
	jogo.construcoes = guardado.construcoes
	jogo.recursos = guardado.recursos
	jogo.proximo_id = guardado.proximo_id
	jogo.relogio_teste = guardado.relogio
	jogo.hora_maxima = guardado.hora_maxima
	jogo.removidos = guardado.removidos
	jogo.mudar_modo_camera(guardado.modo)
	jogo.recursos_mudaram.emit()
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

func _dar(ouro: int, madeira: int, pedra: int, comida := 0) -> void:
	jogo.recursos = {"ouro": ouro, "madeira": madeira, "pedra": pedra, "comida": comida}
	jogo.recursos_mudaram.emit()


## Primeiro canto (varrendo a base) onde a construcao cabe inteira.
func _canto_livre(tipo: String, pular := []) -> Vector2i:
	for y in range(mapa.INICIO_BASE, mapa.INICIO_BASE + mapa.TAMANHO_BASE):
		for x in range(mapa.INICIO_BASE, mapa.INICIO_BASE + mapa.TAMANHO_BASE):
			var c := Vector2i(x, y)
			if not c in pular and mapa.motivo_nao_cabe(tipo, c) == "":
				return c
	return Vector2i(-1, -1)


## No do mapa de uma entrada de Jogo.construcoes.
func _no_de(c: Dictionary) -> Node2D:
	for n in mapa.objetos.get_children():
		if n.has_meta("id_unico") and n.get_meta("id_unico") == c.id_unico:
			return n
	return null


## Tira do mapa e do Jogo as construcoes criadas por estes testes.
func _limpar() -> void:
	pos.cancelar()
	for n in mapa.objetos.get_children():
		if n.has_meta("id_unico") and not n.get_meta("id_unico") in _ids_antes:
			for casa in mapa.ocupacao.keys():
				if mapa.ocupacao[casa] == n:
					mapa.ocupacao.erase(casa)
			mapa.objetos.remove_child(n)
			n.queue_free()
	jogo.construcoes = jogo.construcoes.filter(func(c): return c.id_unico in _ids_antes)


# ---------------------------------------------------------------- testes

func _loja() -> void:
	var loja = hud.loja
	_dar(1000, 1000, 1000)
	loja.abrir()
	r.checar("loja: um cartao por construcao da loja, na ordem", loja.cartoes.keys() == jogo.TIPOS_LOJA
		and loja.visible, str(loja.cartoes.keys()))
	var travadas := []
	for t in ["pedreira", "mina_de_ouro", "torre_arqueiros"]:
		if not loja.cartoes[t].disabled or jogo.motivo_nao_compra(t) != jogo.MOTIVO_NIVEL % 2:
			travadas.append(t)
	r.checar("castelo nivel 1: pedreira, mina e torre travadas com \"Castelo nível 2\"", travadas.is_empty()
		and jogo.nivel_castelo() == 1, str(travadas))
	r.checar("castelo nivel 1: serraria, fazenda e quartel liberadas com recurso",
		["serraria", "fazenda", "quartel"].all(func(t): return not loja.cartoes[t].disabled))
	_dar(49, 0, 0)
	r.checar("sem recurso: cartao apagado com \"Falta recurso\" (atualiza na hora)", loja.cartoes["serraria"].disabled
		and jogo.motivo_nao_compra("serraria") == jogo.MOTIVO_RECURSO)
	loja.cartoes["serraria"].pressed.emit()
	r.checar("cartao apagado nao comeca a posicionar", loja.visible and not pos.ativo)
	_dar(1000, 1000, 1000)
	loja.cartoes["serraria"].pressed.emit()
	r.checar("escolher na loja fecha a loja e comeca a posicionar a serraria", not loja.visible
		and pos.ativo and pos.tipo == "serraria")
	pos.cancelar()
	r.checar("cancelar tira a previa sem cobrar", not pos.ativo and jogo.recursos.ouro == 1000)


func _regras_da_area() -> void:
	var livre := _canto_livre("serraria")
	r.checar("achei area livre 2x2 na base (teste valido)", livre.x >= 0, str(livre))
	r.checar("area livre: cabe", mapa.motivo_nao_cabe("serraria", livre) == "")

	# borda da area da base: a casa tocada e da area, mas a area 2x2 passa para fora
	var ultima: int = mapa.fim_area()
	var borda := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), ultima):
		var c := Vector2i(ultima, y)
		# as 2 casas da base servem: o unico problema da area e sair da base
		if mapa.motivo_casa_nao_serve(c) == "" and mapa.motivo_casa_nao_serve(c + Vector2i(0, 1)) == "":
			borda = c
			break
	r.checar("borda da base: casa tocada serve, mas a area sai da base = nao pode", borda.x >= 0
		and mapa.motivo_nao_cabe("serraria", borda) == mapa.MOTIVO_FORA, str(borda))

	# area inteira: casa tocada livre, outra casa da area com arvore ou pedra
	var meio_ocupado := Vector2i(-1, -1)
	for casa in mapa.ocupacao:
		var obj: Node = mapa.ocupacao[casa]
		if obj.get_meta("nome", "") in ["Árvore", "Pedra"]:
			var c: Vector2i = casa - Vector2i(1, 0)
			if mapa.motivo_casa_nao_serve(c) == "":
				meio_ocupado = c
				break
	r.checar("area inteira: casa tocada livre e arvore/pedra na area = nao pode", meio_ocupado.x >= 0
		and mapa.motivo_nao_cabe("serraria", meio_ocupado) == mapa.MOTIVO_OCUPADA, str(meio_ocupado))

	r.checar("caminho de terra nao serve", mapa.motivo_casa_nao_serve(
		Vector2i(mapa.inicio_area() + 2, mapa.CENTRO_BASE)) == mapa.MOTIVO_CAMINHO)
	r.checar("fosso, agua e fora do mapa nao servem", mapa.motivo_casa_nao_serve(mapa.CASAS_PONTE[0]) != ""
		and mapa.motivo_casa_nao_serve(Vector2i(0, 0)) != "")
	r.checar("lugar onde o heroi nasce nao serve", mapa.motivo_casa_nao_serve(mapa.casa_inicial_heroi())
		== mapa.MOTIVO_RESERVADA)
	r.checar("casa onde o heroi esta nao serve", mapa.casas_do_heroi().all(
		func(c): return mapa.motivo_casa_nao_serve(c) != ""))
	r.checar("castelo e torre de comando ocupam as casas", mapa.motivo_casa_nao_serve(mapa.CASA_TORRE_COMANDO)
		== mapa.MOTIVO_OCUPADA and mapa.motivo_casa_nao_serve(Vector2i(mapa.CENTRO_BASE, mapa.CENTRO_BASE)) != "")


func _posicionador() -> void:
	_dar(1000, 1000, 1000)
	pos.comecar("serraria")
	var livre := _canto_livre("serraria")
	pos.mover_para(livre)
	var cores: Dictionary = pos.cores()
	r.checar("previa na area livre: 9 quadrados verdes (3x3) e Construir ligado", cores.size() == 9
		and cores.values().all(func(v): return v) and not pos.confirmar.disabled and pos.pode())
	var c := Vector2i(mapa.INICIO_BASE + 2, mapa.CENTRO_BASE - 2)  # embaixo dela: caminho
	pos.mover_para(c)
	cores = pos.cores()
	r.checar("previa em cima do caminho: losangos vermelhos onde nao pode, Construir desligado",
		cores.values().has(false) and pos.confirmar.disabled and not pos.pode(), str(cores))
	pos.confirmar.pressed.emit()
	r.checar("confirmar no vermelho nao constroi nem cobra", pos.ativo and jogo.recursos.ouro == 1000
		and jogo.contar("serraria") == 0)
	# tocar no mundo move a previa (o mapa manda o toque para o posicionador), com o MEIO
	# da area embaixo do dedo
	var meio_livre: Vector2 = mapa.centro_da_area(livre, tam_s)
	mapa._ao_tocar(meio_livre)
	r.checar("tocar no chao centraliza a previa 3x3 no dedo", pos.canto == livre, str(pos.canto))
	var erros := []
	for k in [Vector2(-10, 0), Vector2(10, 0), Vector2(0, -5), Vector2(0, 5)]:
		mapa._ao_tocar(meio_livre + k)  # perto do meio: continua a mesma area
		if pos.canto != livre:
			erros.append([k, pos.canto])
	r.checar("toque perto do meio da area continua centrado nela", erros.is_empty(), str(erros))
	mapa._ao_tocar(meio_livre)
	var previa: Sprite2D = pos._previa
	var esperado: Vector2 = mapa.pe_da_area(livre, tam_s)
	r.checar("previa meio transparente, no pe certo (meio da borda de baixo, como a construcao de verdade)",
		previa.position.is_equal_approx(esperado) and previa.offset == -Vector2(64, 168)
		and previa.modulate.a < 1.0)
	pos.cancelar()


func _confirmar_uma_vez() -> void:
	_dar(100, 0, 0)  # da para 2 serrarias: so o toque duplo poderia cobrar 2 vezes
	var gravacoes: int = save.gravacoes
	pos.comecar("serraria")
	var livre := _canto_livre("serraria")
	pos.mover_para(livre)
	pos.confirmar.pressed.emit()
	pos.confirmar.pressed.emit()  # segundo toque rapido
	r.checar("tocar duas vezes rapido em Construir cobra uma vez so", jogo.recursos.ouro == 50
		and jogo.contar("serraria") == 1 and not pos.ativo, "ouro %d, serrarias %d" % [jogo.recursos.ouro,
		jogo.contar("serraria")])
	var c: Dictionary = jogo.construcoes.back()
	var n := _no_de(c)
	r.checar("a construcao entra no mapa na casa escolhida e ocupa as 4 casas", n != null
		and c.casa == [livre.x, livre.y] and mapa.casas_da_area(livre, tam_s).all(
		func(k): return mapa.ocupacao.get(k) == n))
	r.checar("construir grava na hora", save.gravacoes == gravacoes + 1 and not save.tem_mudanca(),
		"gravacoes %d -> %d" % [gravacoes, save.gravacoes])
	r.checar("obra em andamento ocupa a area: nao da para construir em cima",
		mapa.motivo_nao_cabe("serraria", livre) == mapa.MOTIVO_OCUPADA
		and mapa.motivo_nao_cabe("serraria", livre + Vector2i(1, 1)) == mapa.MOTIVO_OCUPADA)
	r.checar("construir direto no mapa sem area valida nao cobra", not mapa.construir("serraria", livre)
		and jogo.recursos.ouro == 50)
	var f = load("res://construcoes/fichas/serraria.tres")
	var d = ResourceLoader.load("res://construcoes/fichas/serraria.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	r.checar("ficha da serraria continua igual ao disco depois de construir", f.custo == d.custo
		and f.tempo_obra == d.tempo_obra)


func _recurso_igual_ao_custo() -> void:
	_dar(0, 30, 0)  # fazenda custa exatamente 30 madeira
	r.checar("recurso igual ao custo: pode comprar", jogo.motivo_nao_compra("fazenda") == "")
	var ok: bool = mapa.construir("fazenda", _canto_livre("fazenda"))
	r.checar("recurso igual ao custo: constroi e o saldo fica em zero", ok and jogo.recursos.madeira == 0
		and jogo.contar("fazenda") == 1, str(jogo.recursos))
	r.checar("depois, sem recurso: \"Falta recurso\"", jogo.motivo_nao_compra("fazenda") == jogo.MOTIVO_RECURSO)


func _limite_conta_obra() -> void:
	_dar(0, 200, 200)
	r.checar("quartel: limite 1 por base (provisorio)", jogo.ficha("quartel").maximo_por_base == 1
		and jogo.motivo_nao_compra("quartel") == "")
	var ok: bool = mapa.construir("quartel", _canto_livre("quartel"))
	var q: Dictionary = jogo.construcoes.back()
	r.checar("obra do quartel em andamento ja conta no limite", ok and not jogo.obra_pronta(q)
		and jogo.motivo_nao_compra("quartel") == jogo.MOTIVO_LIMITE % 1)
	hud.loja.abrir()
	r.checar("loja: cartao do quartel apagado com \"Limite: 1\"", hud.loja.cartoes["quartel"].disabled)
	hud.loja.fechar()
	r.checar("Jogo.construir tambem recusa acima do limite", jogo.construir("quartel", Vector2i(0, 0)).is_empty()
		and jogo.contar("quartel") == 1 and jogo.recursos.madeira == 140)


func _obra_e_hora() -> void:
	_dar(1000, 0, 0)
	jogo.relogio_teste = T0
	mapa.construir("serraria", _canto_livre("serraria"))
	var c: Dictionary = jogo.construcoes.back()
	var n := _no_de(c)
	r.checar("obra termina daqui a tempo_obra (10 s), pela hora do sistema", c.fim_obra == T0 + 10
		and not jogo.obra_pronta(c))
	r.checar("obra: meio transparente e com barra de tempo (10 s)", n.self_modulate.a < 1.0
		and n.barra.visible and n.barra.faltam == 10 and is_equal_approx(n.barra.fracao, 0.0))
	jogo.relogio_teste = T0 + 4
	jogo.verificar_relogio()  # o tique de 1 s do Jogo anota a hora (hora_maxima)
	n._atualizar()
	r.checar("barra anda com a hora: faltam 6 s, 40%", n.barra.faltam == 6 and is_equal_approx(n.barra.fracao, 0.4),
		"faltam %d fracao %s" % [n.barra.faltam, n.barra.fracao])
	r.checar("barra em cima da arte", n.barra.position.y < -n.ficha.ponto_apoio.y + 60.0, str(n.barra.position))
	r.checar("barra por cima de tudo (camada absoluta acima do mapa e da previa) e texto maior",
		not n.barra.z_as_relative and n.barra.z_index > pos.z_index and n.barra.TAMANHO_TEXTO >= 14,
		"z %d relativo %s texto %d" % [n.barra.z_index, n.barra.z_as_relative, n.barra.TAMANHO_TEXTO])

	# relogio voltando: a obra nao quebra nem acelera (continua faltando 6 s)
	jogo.relogio_teste = T0 + 4 - 3600
	jogo.verificar_relogio()
	r.checar("hora do PC voltou 1 h: a obra continua faltando 6 s", jogo.segundos_para_terminar(c) == 6
		and not jogo.obra_pronta(c), "faltam %d" % jogo.segundos_para_terminar(c))
	jogo.relogio_teste = T0 + 4 - 3600 + 6
	r.checar("6 s depois, pela hora nova, a obra termina", jogo.obra_pronta(c))
	n._atualizar()
	r.checar("obra pronta: barra some e a construcao fica inteira", not n.barra.visible
		and is_equal_approx(n.self_modulate.a, 1.0))

	# jogo fechado: grava com a obra no comeco e abre de novo depois do tempo
	jogo.relogio_teste = T0 + 100
	jogo.hora_maxima = T0 + 100
	mapa.construir("serraria", _canto_livre("serraria"))
	var id_obra: int = jogo.construcoes.back().id_unico
	r.checar("obra nova em andamento antes de fechar", not jogo.obra_pronta(jogo.construcoes.back()))
	save.salvar()
	jogo.relogio_teste = T0 + 100 + 60  # "fechado" por 1 minuto
	var ok: bool = save.carregar()
	var depois: Dictionary = {}
	for k in jogo.construcoes:
		if k.id_unico == id_obra:
			depois = k
	r.checar("a obra termina com o jogo fechado (ao abrir ja esta pronta)", ok and not depois.is_empty()
		and jogo.obra_pronta(depois), str(depois))
	# o carregar trocou as entradas do Jogo: os nos do mapa passam a apontar para as novas
	_religar_nos()


func _descer_cancela() -> void:
	_dar(1000, 1000, 1000)
	pos.comecar("fazenda")
	jogo.mudar_modo_camera("chao")
	r.checar("descer da torre cancela a previa", not pos.ativo and not pos.visible)
	jogo.mudar_modo_camera("torre")


## Descer da torre cancela so a previa: a obra ja paga continua, sem devolver nem perder.
func _descer_nao_desfaz_obra() -> void:
	_dar(50, 0, 0)
	jogo.relogio_teste = T0 + 1000
	jogo.hora_maxima = T0 + 1000
	var canto := _canto_livre("serraria")
	mapa.construir("serraria", canto)
	var c: Dictionary = jogo.construcoes.back()
	var fim: int = c.fim_obra
	var qtd: int = jogo.contar("serraria")
	pos.comecar("fazenda")  # uma previa aberta junto, que deve sumir
	jogo.mudar_modo_camera("chao")
	r.checar("descer com obra paga: a previa some, a obra continua (mesmo fim) no Jogo e no mapa",
		not pos.ativo and jogo.contar("serraria") == qtd and c in jogo.construcoes and c.fim_obra == fim
		and _no_de(c) != null and mapa.ocupacao.get(canto) == _no_de(c))
	r.checar("descer com obra paga: o recurso nao volta nem some de novo", jogo.recursos.ouro == 0
		and jogo.recursos.madeira == 0)
	jogo.mudar_modo_camera("torre")
	r.checar("subir de novo: a obra continua la", _no_de(c) != null and not jogo.obra_pronta(c))


## Producao e coleta (lote C2): enche com a hora do sistema, icone quando cheia, tocar
## coleta qualquer quantidade nas duas visoes, "+N recurso" subindo.
func _coleta() -> void:
	_dar(1000, 0, 0)
	jogo.relogio_teste = T0 + 5000
	jogo.hora_maxima = T0 + 5000
	var canto := _canto_livre("serraria")
	mapa.construir("serraria", canto)
	var c: Dictionary = jogo.construcoes.back()
	var n := _no_de(c)
	var ponto: Vector2 = mapa.centro_da_casa(canto + Vector2i.ONE)  # casa da frente: a arte cobre
	r.checar("toque na serraria acha a serraria (teste valido)", mapa.casa_tocada(ponto) in
		mapa.casas_da_area(canto, tam_s) and mapa.ocupacao.get(mapa.casa_tocada(ponto)) == n)

	# em obra: nao produz, nao coleta
	mapa._ao_tocar(ponto)
	r.checar("em obra: tocar nao coleta nada", jogo.recursos.madeira == 0 and not n.icone_cheia.visible)

	# pronta ha 5 min: 30 de 60, ainda nao cheia
	jogo.relogio_teste = c.fim_obra + 300
	n._atualizar()
	r.checar("producao pela hora do sistema: 5 min = 30 madeira (6/min), sem icone de cheia",
		jogo.producao_acumulada(c) == 30 and not n.cheia() and not n.icone_cheia.visible)
	var gravacoes: int = save.gravacoes
	mapa._ao_tocar(ponto)
	r.checar("modo torre: tocar coleta o que tem (30 madeira) e zera a contagem", jogo.recursos.madeira == 30
		and jogo.producao_acumulada(c) == 0 and c.ultima_coleta == c.fim_obra + 300, str(jogo.recursos))
	var texto: Label = mapa.objetos.get_node_or_null("TextoColeta")
	r.checar("coleta mostra \"+30 madeira\" subindo em cima da construcao", texto != null
		and texto.text == "+30 madeira")
	r.checar("coleta grava na hora", save.gravacoes == gravacoes + 1 and not save.tem_mudanca(),
		"gravacoes %d -> %d" % [gravacoes, save.gravacoes])
	# fechar logo depois de coletar: o arquivo ja tem a coleta (abrir de novo nao perde a
	# madeira nem deixa a serraria cheia outra vez)
	var id_serraria: int = c.id_unico
	var ok: bool = save.carregar()
	var lida: Dictionary = {}
	for k in jogo.construcoes:
		if k.id_unico == id_serraria:
			lida = k
	r.checar("coletar e fechar logo: ao abrir, a madeira coletada esta la e a serraria nao enche de novo",
		ok and jogo.recursos.madeira == 30 and not lida.is_empty() and jogo.producao_acumulada(lida) == 0,
		"madeira %d, guardado %s" % [jogo.recursos.madeira, jogo.producao_acumulada(lida) if not lida.is_empty() else -1])
	_religar_nos()  # o carregar trocou as entradas: os nos apontam para as novas
	c = lida
	n = _no_de(c)
	mapa._ao_tocar(ponto)
	r.checar("tocar de novo logo depois nao coleta nada", jogo.recursos.madeira == 30)

	# cheia: icone aparece e nao passa da capacidade
	jogo.relogio_teste = c.fim_obra + 300 + 3600
	n._atualizar()
	r.checar("1 h depois: cheia (60, a capacidade), com o icone da madeira em cima",
		jogo.producao_acumulada(c) == 60 and n.cheia() and n.icone_cheia.visible
		and n.icone_cheia.texture == n.ICONES.madeira and n.icone_cheia.position.y < n.topo)
	r.checar("icone por cima de tudo (como a barra)", not n.icone_cheia.z_as_relative
		and n.icone_cheia.z_index > pos.z_index)

	# modo chao: o mesmo toque (vem do joystick ou da camera) tambem coleta
	jogo.mudar_modo_camera("chao")
	mapa._ao_tocar(ponto)
	r.checar("modo chao: tocar na construcao cheia coleta (60) e o icone some", jogo.recursos.madeira == 90
		and not n.icone_cheia.visible, str(jogo.recursos))
	jogo.mudar_modo_camera("torre")

	# previa aberta: o toque move a previa, nao coleta
	jogo.relogio_teste = c.fim_obra + 300 + 3600 + 600
	pos.comecar("fazenda")
	mapa._ao_tocar(ponto)
	r.checar("com a previa aberta, tocar move a previa e nao coleta", jogo.recursos.madeira == 90
		and jogo.producao_acumulada(c) == 60)
	pos.cancelar()

	# construcao que nao produz: nada acontece
	var q: Dictionary = {}
	for k in jogo.construcoes:
		if k.tipo == "quartel":
			q = k
	if not q.is_empty():
		var antes: Dictionary = jogo.recursos.duplicate()
		var nq := _no_de(q)
		r.checar("quartel (nao produz): sem icone e tocar nao muda recurso", nq.coletar() == 0
			and not nq.icone_cheia.visible and jogo.recursos == antes)
	var f = load("res://construcoes/fichas/serraria.tres")
	var d = ResourceLoader.load("res://construcoes/fichas/serraria.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	r.checar("ficha da serraria igual ao disco depois da coleta", f.capacidade == d.capacidade
		and f.producao_por_minuto == d.producao_por_minuto)


## Segundo plano e fechar gravam a mudanca pendente (o celular pode matar o app depois).
func _gravar_ao_sair() -> void:
	var erros := []
	for o in [[Node.NOTIFICATION_APPLICATION_PAUSED, "segundo plano"],
			[Node.NOTIFICATION_APPLICATION_FOCUS_OUT, "perdeu o foco"],
			[Node.NOTIFICATION_WM_CLOSE_REQUEST, "fechar"]]:
		jogo.marcar_mudanca()
		var antes: int = save.gravacoes
		save.notification(o[0])
		if save.gravacoes != antes + 1 or save.tem_mudanca():
			erros.append(o[1])
	r.checar("segundo plano, perder o foco e fechar gravam a mudanca pendente", erros.is_empty(), str(erros))
	var antes2: int = save.gravacoes
	save.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	r.checar("sem mudanca pendente, perder o foco nao grava de novo", save.gravacoes == antes2)


# ---------------------------------------------------------------- mover (lote C3)

## Ponto da tela que mostra esse ponto do mundo (camera atual).
func _tela_de(pos_mundo: Vector2) -> Vector2:
	return mapa.get_viewport().get_canvas_transform() * pos_mundo


## Espera pelo relogio real (um timer do jogo pode acabar cedo depois de um quadro lento).
func _segurar(ms: int) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms:
		await r.process_frame


## Canto onde a construcao cabe e nao ha nada nas casas em volta (nenhuma arvore na
## frente cobrindo o toque de teste), longe da borda da base.
func _canto_isolado(tipo: String, pular := []) -> Vector2i:
	var tam: Vector2i = jogo.ficha(tipo).tamanho
	for y in range(mapa.INICIO_BASE + 2, mapa.INICIO_BASE + mapa.TAMANHO_BASE - 3):
		for x in range(mapa.INICIO_BASE + 2, mapa.INICIO_BASE + mapa.TAMANHO_BASE - 3):
			var c := Vector2i(x, y)
			if c in pular or mapa.motivo_nao_cabe(tipo, c) != "":
				continue
			var vazio := true
			# nada nas 2 fileiras da frente (uma arvore ali cobriria o toque de teste)
			for k in mapa.casas_da_area(c + Vector2i(-1, tam.y), Vector2i(tam.x + 2, 2)):
				if mapa.ocupacao.has(k):
					vazio = false
			if vazio:
				return c
	return Vector2i(-1, -1)


## Cantos de uma serraria que pegariam alguma casa da serraria com canto em "canto".
func _cantos_que_cruzam(canto: Vector2i) -> Array:
	var l := []
	for dy in range(-tam_s.y + 1, tam_s.y):
		for dx in range(-tam_s.x + 1, tam_s.x):
			l.append(canto + Vector2i(dx, dy))
	return l


## Pe da construcao (posicao do no) se o canto fosse "canto".
func _pe_em(canto: Vector2i, tam: Vector2i) -> Vector2:
	return mapa.pe_da_area(canto, tam)


func _mover() -> void:
	_limpar()  # 3x3 (lote C2): as serrarias dos testes de antes enchem a area do nivel 1
	var mov: Node2D = mapa.movedor
	var cam: Camera2D = mapa.camera
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	_dar(1000, 0, 0)
	jogo.relogio_teste = T0 + 20000
	jogo.hora_maxima = T0 + 20000
	var origem := _canto_isolado("serraria")
	mapa.construir("serraria", origem)
	var c: Dictionary = jogo.construcoes.back()
	var n := _no_de(c)
	var fim_obra: int = c.fim_obra
	# o meio da tela em cima da serraria, para os toques cairem nela
	cam.position = n.position
	await r.process_frame
	var dedo_tela := _tela_de(mapa.centro_da_casa(origem + Vector2i.ONE))
	r.checar("mover: o toque de teste cai na serraria (teste valido)", mov._construcao_em(dedo_tela) == n,
		"origem %s no %s tocou %s" % [origem, n, mov._construcao_em(dedo_tela)])

	# toque rapido nao levanta (continua sendo toque)
	r._dedo(0, dedo_tela, true)
	await _segurar(100)
	r._dedo(0, dedo_tela, false)
	await r.process_frame
	r.checar("toque rapido na construcao nao levanta", not mov.movendo and c.casa == [origem.x, origem.y])

	# andar antes do tempo: arrasta o mapa, nao levanta
	var cam_antes: Vector2 = cam.position
	r._dedo(0, dedo_tela, true)
	r._arrastar_dedo(0, dedo_tela, dedo_tela + Vector2(40, 0))
	await _segurar(500)
	r.checar("andar antes de 0,4 s arrasta o mapa e nao levanta", not mov.movendo
		and cam.position != cam_antes)
	r._dedo(0, dedo_tela + Vector2(40, 0), false)
	await r.process_frame
	cam.position = n.position
	await r.process_frame
	dedo_tela = _tela_de(mapa.centro_da_casa(origem + Vector2i.ONE))

	# segurar parado levanta
	r._dedo(0, dedo_tela, true)
	await _segurar(500)
	r.checar("segurar 0,4 s parado em cima levanta a construcao", mov.movendo and mov.alvo == n
		and n.modulate.a < 1.0)
	# arrastar para o caminho: vermelho, e a camera nao se mexe
	cam_antes = cam.position
	var caminho := Vector2i(mapa.INICIO_BASE + 2, mapa.CENTRO_BASE - 1)
	var dedo_caminho := _tela_de(_pe_em(caminho, tam_s) - mov._pega)
	r._arrastar_dedo(0, dedo_tela, dedo_caminho)
	await r.process_frame
	r.checar("arrastando: a camera nao se mexe", cam.position == cam_antes)
	r.checar("arrastando para o caminho: segue o dedo e fica vermelho", mov.canto == caminho and not mov.pode()
		and n.position.is_equal_approx(_pe_em(caminho, tam_s)), "canto %s" % mov.canto)
	var gravacoes: int = save.gravacoes
	r._dedo(0, dedo_caminho, false)
	await r.process_frame
	r.checar("soltar no vermelho volta para onde estava (nada muda, nao grava)", not mov.movendo
		and c.casa == [origem.x, origem.y] and n.position.is_equal_approx(_pe_em(origem, tam_s))
		and mapa.ocupacao.get(origem) == n and save.gravacoes == gravacoes and is_equal_approx(n.modulate.a, 1.0))

	# soltar no verde: muda de lugar e grava
	var destino := _canto_isolado("serraria", [origem])
	var antigas: Array = mapa.casas_da_area(origem, tam_s)
	r._dedo(0, dedo_tela, true)
	await _segurar(500)
	var dedo_destino := _tela_de(_pe_em(destino, tam_s) - mov._pega)
	r._arrastar_dedo(0, dedo_tela, dedo_destino)
	await r.process_frame
	r.checar("arrastando para area livre: verde", mov.movendo and mov.canto == destino and mov.pode(),
		"canto %s destino %s" % [mov.canto, destino])
	r._dedo(0, dedo_destino, false)
	await r.process_frame
	var novas: Array = mapa.casas_da_area(destino, tam_s)
	r.checar("soltar no verde: muda de lugar no Jogo, na ocupacao e no desenho", c.casa == [destino.x, destino.y]
		and novas.all(func(k): return mapa.ocupacao.get(k) == n)
		and antigas.filter(func(k): return not k in novas).all(func(k): return not mapa.ocupacao.has(k))
		and n.position.is_equal_approx(_pe_em(destino, tam_s)), str(c.casa))
	r.checar("mover grava na hora e a obra continua igual", save.gravacoes == gravacoes + 1
		and not save.tem_mudanca() and c.fim_obra == fim_obra)

	# passo de 1 casa: a area nova pode cobrir a antiga (as casas dela mesma contam como livres)
	var proprias: Array = mapa.casas_da_area(destino, tam_s)
	var ok_proprias := true
	for k in proprias:
		if mapa.motivo_casa_nao_serve(k) != mapa.MOTIVO_OCUPADA or mapa.motivo_casa_nao_serve(k, n) != "":
			ok_proprias = false
	r.checar("as casas da propria construcao contam como livres para ela (pode cair por cima da area antiga)",
		ok_proprias and mapa.motivo_nao_cabe("serraria", destino, n) == "")

	# castelo e torre de comando nao se movem
	var torre: Node = mapa.ocupacao.get(mapa.CASA_TORRE_COMANDO)
	r.checar("castelo e torre de comando nao levantam nem mudam de lugar (movivel = false)",
		not mov.pode_mover(mapa.castelo) and not mov.pode_mover(torre) and mov.pode_mover(n)
		and not mapa.mover_construcao(mapa.castelo, destino + Vector2i(0, 3)),
		"castelo %s torre %s (%s) serraria %s" % [mov.pode_mover(mapa.castelo), mov.pode_mover(torre), torre, mov.pode_mover(n)])

	# descer da torre com a construcao levantada: volta para onde estava
	cam.position = n.position
	await r.process_frame
	var dedo_n := _tela_de(mapa.centro_da_casa(destino + Vector2i.ONE))
	var tocada: Vector2i = mapa.casa_tocada(mapa.camera.tela_para_mundo(dedo_n))
	r.checar("o toque de teste cai na serraria no lugar novo (teste valido)", mov._construcao_em(dedo_n) == n,
		"tela %s casa tocada %s -> %s; cam %s" % [dedo_n, tocada, mapa.ocupacao.get(tocada), mapa.camera.position])
	r._dedo(0, dedo_n, true)
	await _segurar(500)
	var levantou: bool = mov.movendo
	r._arrastar_dedo(0, dedo_n, dedo_n + Vector2(60, 30))
	jogo.mudar_modo_camera("chao")
	r._dedo(0, dedo_n + Vector2(60, 30), false)
	await r.process_frame
	r.checar("descer da torre com a construcao levantada: ela volta, nada muda", levantou and not mov.movendo
		and c.casa == [destino.x, destino.y] and n.position.is_equal_approx(_pe_em(destino, tam_s)),
		"levantou %s, movendo %s, casa %s, no certo %s" % [levantou, mov.movendo, c.casa,
		n.position.is_equal_approx(_pe_em(destino, tam_s))])

	# no chao nao se move
	await r.process_frame
	r._dedo(0, dedo_n, true)
	await _segurar(500)
	r.checar("no modo chao segurar nao levanta", not mov.movendo)
	r._dedo(0, dedo_n, false)
	await r.process_frame
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	var f = load("res://construcoes/fichas/serraria.tres")
	var d = ResourceLoader.load("res://construcoes/fichas/serraria.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	r.checar("ficha da serraria igual ao disco depois de mover", f.tamanho == d.tamanho and f.movivel == d.movivel)



## Troca as entradas dos nos do mapa (e das barras de obra) pelas do Jogo, depois de
## save.carregar() (no jogo o carregar so acontece antes de o mapa existir).
func _religar_nos() -> void:
	for k in jogo.construcoes:
		var no := _no_de(k)
		if no:
			no.dados = k
			no.barra.dados = k


func _entrada(id_unico: int) -> Dictionary:
	for k in jogo.construcoes:
		if k.id_unico == id_unico:
			return k
	return {}


## Os 5 casos que o QA pediu para o mover (lote C3).
func _mover_casos_do_qa() -> void:
	_limpar()  # 3x3 (lote C2): as serrarias dos testes de antes enchem a area do nivel 1
	var mov: Node2D = mapa.movedor
	var cam: Camera2D = mapa.camera
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	_dar(1000, 0, 0)
	jogo.relogio_teste = T0 + 30000
	jogo.hora_maxima = T0 + 30000

	# 1) obra em andamento: mover nao zera nem pausa o tempo
	var o1 := _canto_isolado("serraria")
	mapa.construir("serraria", o1)
	var obra: Dictionary = jogo.construcoes.back()
	var n_obra := _no_de(obra)
	jogo.relogio_teste = T0 + 30004
	jogo.verificar_relogio()
	var faltam: int = jogo.segundos_para_terminar(obra)
	var d1 := _canto_isolado("serraria", [o1])
	var moveu: bool = mapa.mover_construcao(n_obra, d1)
	r.checar("QA C3: mover obra em andamento nao zera nem pausa o tempo (faltam os mesmos 6 s)", moveu
		and faltam == 6 and jogo.segundos_para_terminar(obra) == 6 and not jogo.obra_pronta(obra))
	jogo.relogio_teste = T0 + 30010
	n_obra._atualizar()
	r.checar("QA C3: a obra movida termina na hora de antes", jogo.obra_pronta(obra) and not n_obra.barra.visible)

	# 2) producao guardada continua depois de mover
	jogo.relogio_teste = obra.fim_obra + 300  # 30 de madeira guardados
	var guardado: int = jogo.producao_acumulada(obra)
	var ultima: int = obra.ultima_coleta
	var d2 := _canto_isolado("serraria", [o1, d1])
	moveu = mapa.mover_construcao(n_obra, d2)
	r.checar("QA C3: a producao guardada continua la depois de mover (30)", moveu and guardado == 30
		and jogo.producao_acumulada(obra) == 30 and obra.ultima_coleta == ultima)

	# 3) lugar parecido: soltar em parte do proprio lugar antigo da verde (arrastando de verdade)
	cam.position = n_obra.position
	await r.process_frame
	var dedo := _tela_de(mapa.centro_da_casa(d2 + Vector2i.ONE))
	r.checar("QA C3: o toque cai na serraria (teste valido)", mov._construcao_em(dedo) == n_obra)
	r._dedo(0, dedo, true)
	await _segurar(500)
	var parecido := d2 + Vector2i(1, 0)
	var dedo_parecido := _tela_de(_pe_em(parecido, tam_s) - mov._pega)
	r._arrastar_dedo(0, dedo, dedo_parecido)
	await r.process_frame
	var verde: bool = mov.movendo and mov.canto == parecido and mov.pode() \
		and mov.alvo != null and mapa.casas_da_area(parecido, tam_s).all(
			func(k): return mapa.motivo_casa_nao_serve(k, n_obra) == "")
	var gravacoes: int = save.gravacoes
	r._dedo(0, dedo_parecido, false)
	await r.process_frame
	r.checar("QA C3: soltar em parte do proprio lugar antigo da verde e muda", verde
		and obra.casa == [parecido.x, parecido.y], "verde %s casa %s" % [verde, obra.casa])

	# 4) salvar na hora: mover e fechar logo em seguida mantem o lugar novo
	r.checar("QA C3: mover grava na hora", save.gravacoes == gravacoes + 1 and not save.tem_mudanca())
	var id_obra: int = obra.id_unico
	var ok: bool = save.carregar()  # "fechou e abriu": le so o que esta no arquivo
	var lida := _entrada(id_obra)
	r.checar("QA C3: mover e fechar logo em seguida: ao abrir, o lugar novo esta salvo", ok
		and lida.get("casa") == [parecido.x, parecido.y], str(lida.get("casa")))
	_religar_nos()

	# 5) descer da torre no meio do arrasto: volta para onde estava
	n_obra = _no_de(lida)
	cam.position = n_obra.position
	await r.process_frame
	dedo = _tela_de(mapa.centro_da_casa(parecido + Vector2i.ONE))
	r._dedo(0, dedo, true)
	await _segurar(500)
	var levantou: bool = mov.movendo
	r._arrastar_dedo(0, dedo, dedo + Vector2(-80, 40))
	await r.process_frame
	var andou: bool = not n_obra.position.is_equal_approx(_pe_em(parecido, tam_s))
	jogo.mudar_modo_camera("chao")
	r._dedo(0, dedo + Vector2(-80, 40), false)
	await r.process_frame
	r.checar("QA C3: descer da torre no meio do arrasto: a construcao volta para onde estava", levantou
		and andou and not mov.movendo and lida.casa == [parecido.x, parecido.y]
		and n_obra.position.is_equal_approx(_pe_em(parecido, tam_s))
		and mapa.ocupacao.get(parecido) == n_obra, "levantou %s andou %s" % [levantou, andou])
	jogo.mudar_modo_camera("torre")
	await r.process_frame


## As pendencias do QA no C2: producao com o jogo fechado, hora do PC voltada e o resto
## da producao guardado na coleta.
func _producao_casos_do_qa() -> void:
	_dar(1000, 0, 0)
	jogo.relogio_teste = T0 + 40000
	jogo.hora_maxima = T0 + 40000
	mapa.construir("serraria", _canto_livre("serraria"))
	var c: Dictionary = jogo.construcoes.back()
	var id_c: int = c.id_unico
	var pronta: int = c.fim_obra

	# grava, fecha, reabre depois: a producao encheu com o jogo fechado
	jogo.relogio_teste = pronta
	jogo.verificar_relogio()
	save.salvar()
	jogo.relogio_teste = pronta + 300   # fechado 5 min
	var ok: bool = save.carregar()
	c = _entrada(id_c)
	r.checar("QA C2: fechado 5 min, ao abrir a producao tem 30 (encheu com o jogo fechado)", ok
		and jogo.producao_acumulada(c) == 30, str(jogo.producao_acumulada(c)))
	save.salvar()
	jogo.relogio_teste = pronta + 3600  # fechado mais tempo: para na capacidade
	ok = save.carregar()
	c = _entrada(id_c)
	r.checar("QA C2: fechado 1 h, ao abrir esta cheia (60, a capacidade)", ok
		and jogo.producao_acumulada(c) == 60)
	_religar_nos()
	var n := _no_de(c)
	r.checar("QA C2: coletar cheia passa os 60", n.coletar() == 60)

	# hora do PC voltada: o que ja foi produzido nao some e a contagem segue normal
	jogo.relogio_teste = pronta + 3600 + 100   # 10 de madeira
	jogo.verificar_relogio()
	r.checar("QA C2: 100 s depois de coletar, 10 guardados", jogo.producao_acumulada(c) == 10)
	jogo.relogio_teste = pronta + 3600 + 100 - 7200  # hora do PC voltou 2 h
	jogo.verificar_relogio()
	r.checar("QA C2: hora do PC voltou 2 h: continua com 10 (nao some, nao zera)", jogo.producao_acumulada(c) == 10,
		str(jogo.producao_acumulada(c)))
	jogo.relogio_teste = pronta + 3600 + 100 - 7200 + 50
	r.checar("QA C2: depois de voltar a hora, conta normal (50 s = +5)", jogo.producao_acumulada(c) == 15,
		str(jogo.producao_acumulada(c)))
	n.coletar()

	# resto guardado: coletar no meio de uma unidade nao joga fora o tempo ja feito
	var t: int = jogo.agora()
	var madeira: int = jogo.recursos.madeira
	jogo.relogio_teste = t + 25   # 2 unidades (20 s) e 5 s de uma terceira
	r.checar("QA C2: 25 s = 2 de madeira", n.coletar() == 2 and jogo.recursos.madeira == madeira + 2)
	jogo.relogio_teste = t + 30   # mais 5 s: a terceira completa com os 5 s que sobraram
	r.checar("QA C2: os 5 s que sobraram contam (5 s depois ja tem 1)", jogo.producao_acumulada(c) == 1,
		str(jogo.producao_acumulada(c)))
	jogo.relogio_teste = t + 29
	r.checar("QA C2: e nao antes da hora (4 s depois ainda 0)", jogo.producao_acumulada(c) == 0)



# ---------------------------------------------------------------- lote C4

## Primeiro objeto da natureza (nome) no mapa, de preferencia longe da borda.
func _natureza(nome: String) -> Node2D:
	for casa in mapa.ocupacao:
		var o: Node = mapa.ocupacao[casa]
		if o.get_meta("nome", "") == nome:
			return o
	return null


func _limpar_terreno() -> void:
	jogo.mudar_modo_camera("torre")
	_dar(0, 0, 0)
	var arvore := _natureza("Árvore")
	var casa_arvore: Vector2i = arvore.get_meta("casa")
	# no chao: so o nome (limpar e na torre)
	jogo.mudar_modo_camera("chao")
	mapa._ao_tocar(arvore.position + Vector2(0, -10))
	r.checar("no chao, tocar na arvore nao oferece Limpar", not mapa.balao_acao.visible)
	jogo.mudar_modo_camera("torre")
	mapa._ao_tocar(arvore.position + Vector2(0, -10))
	var b = mapa.balao_acao
	r.checar("na torre, tocar na arvore mostra o balao com \"Limpar (+15 madeira)\"", b.visible
		and b.titulo.text == "Árvore" and b.botao.text == "Limpar (+15 madeira)" and not b.botao.disabled,
		"%s / %s" % [b.titulo.text, b.botao.text])
	var gravacoes: int = save.gravacoes
	b.botao.pressed.emit()
	b.botao.pressed.emit()  # segundo toque rapido
	r.checar("Limpar: a arvore sai do mapa e da ocupacao, +15 madeira uma vez so, de graca",
		not is_instance_valid(arvore) or arvore.is_queued_for_deletion()
		and not mapa.ocupacao.has(casa_arvore) and jogo.recursos.madeira == 15 and jogo.recursos.ouro == 0,
		str(jogo.recursos))
	r.checar("Limpar grava na hora e guarda a casa em removidos", save.gravacoes == gravacoes + 1
		and [casa_arvore.x, casa_arvore.y] in jogo.removidos)
	r.checar("Limpar mostra \"+15 madeira\" subindo", mapa.objetos.get_node_or_null("TextoGanho") != null
		and mapa.objetos.get_node("TextoGanho").text == "+15 madeira")
	r.checar("a casa limpa fica livre", mapa.esta_livre(casa_arvore))
	r.checar("a mesma casa nao rende de novo", jogo.limpar_terreno(casa_arvore, "Árvore") == 0
		and jogo.recursos.madeira == 15)

	var pedra := _natureza("Pedra")
	var casa_pedra: Vector2i = pedra.get_meta("casa")
	mapa._ao_tocar(pedra.position + Vector2(0, -8))
	r.checar("pedra: balao \"Limpar (+15 pedra)\"", b.visible and b.botao.text == "Limpar (+15 pedra)")
	b.botao.pressed.emit()
	r.checar("Limpar a pedra: +15 pedra e a casa fica livre", jogo.recursos.pedra == 15
		and not mapa.ocupacao.has(casa_pedra))

	# reabrir o jogo: a base nasce de novo pela semente, mas o que foi limpo nao volta
	save.salvar()
	var ok: bool = save.carregar()
	var outra: Node = load("res://base/base.tscn").instantiate()
	r.root.add_child(outra)
	await r.process_frame
	var volta_arvore = outra.ocupacao.get(casa_arvore)
	var volta_pedra = outra.ocupacao.get(casa_pedra)
	r.checar("reabrir: a arvore e a pedra limpas nao voltam (issue #8)", ok
		and (volta_arvore == null or volta_arvore.get_meta("nome", "") != "Árvore")
		and (volta_pedra == null or volta_pedra.get_meta("nome", "") != "Pedra"),
		"%s %s" % [volta_arvore, volta_pedra])
	var arvores_outra := 0
	var arvores_esta := 0
	for k in outra.ocupacao:
		if outra.ocupacao[k].get_meta("nome", "") == "Árvore":
			arvores_outra += 1
	for k in mapa.ocupacao:
		if mapa.ocupacao[k].get_meta("nome", "") == "Árvore":
			arvores_esta += 1
	r.checar("reabrir: as outras arvores continuam no mesmo lugar", arvores_outra == arvores_esta
		and arvores_esta == mapa.QTD_ARVORES - 1, "%d / %d" % [arvores_outra, arvores_esta])
	r.root.remove_child(outra)
	outra.free()
	_religar_nos()
	mapa._aplicar_modo(jogo.modo_camera)  # a outra base tinha trocado a camera atual
	await r.process_frame


func _melhorar_castelo() -> void:
	jogo.mudar_modo_camera("torre")
	jogo.relogio_teste = T0 + 50000
	jogo.hora_maxima = T0 + 50000
	_dar(199, 1000, 1000)
	var b = mapa.balao_acao
	var cast: Node2D = mapa.castelo
	mapa._ao_tocar(mapa.centro_da_casa(Vector2i(mapa.CENTRO_BASE, mapa.CENTRO_BASE)))
	r.checar("tocar no castelo (torre): \"Castelo nível 1\" e Melhorar (200 ouro, 30 s)", b.visible
		and b.titulo.text == "Castelo nível 1" and b.botao.text == "Melhorar (200 ouro, 30 s)",
		"%s / %s" % [b.titulo.text, b.botao.text])
	r.checar("sem 200 ouro: Melhorar desligado com \"Falta recurso\"", b.botao.disabled
		and b.motivo.text == jogo.MOTIVO_RECURSO)
	_dar(400, 1000, 1000)
	mapa._ao_tocar(mapa.centro_da_casa(Vector2i(mapa.CENTRO_BASE, mapa.CENTRO_BASE)))
	var gravacoes: int = save.gravacoes
	b.botao.pressed.emit()
	b.botao.pressed.emit()  # segundo toque rapido
	var c: Dictionary = jogo.castelo()
	r.checar("Melhorar: cobra 200 ouro uma vez so e o castelo entra em obra (30 s)", jogo.recursos.ouro == 200
		and c.fim_obra == T0 + 50030 and c.nivel == 2, str(c))
	r.checar("Melhorar grava na hora", save.gravacoes == gravacoes + 1)
	r.checar("HUD: \"Castelo nível 1\" no canto de cima durante a melhoria", hud.nivel_castelo.visible
		and hud.nivel_castelo.text == "Castelo nível 1", hud.nivel_castelo.text)
	cast._atualizar()
	r.checar("durante a melhoria: castelo com a barra de 30 s e ainda nivel 1 (loja travada)",
		cast.barra.visible and cast.barra.faltam == 30 and jogo.nivel_castelo() == 1
		and jogo.motivo_nao_compra("pedreira") == jogo.MOTIVO_NIVEL % 2,
		"barra %s faltam %d nivel %d pedreira '%s' mesmo dict %s" % [cast.barra.visible, cast.barra.faltam,
		jogo.nivel_castelo(), jogo.motivo_nao_compra("pedreira"), cast.dados == c])
	r.checar("durante a melhoria: nao melhora de novo", jogo.motivo_nao_melhorar() == jogo.MOTIVO_MELHORANDO
		and not mapa.melhorar_castelo() and jogo.recursos.ouro == 200)
	r.checar("castelo continua sem mover e ocupando as 4 casas", not mapa.movedor.pode_mover(cast)
		and mapa.ocupacao.get(Vector2i(mapa.CENTRO_BASE, mapa.CENTRO_BASE)) == cast)

	# hora do PC voltada no meio: nao quebra nem acelera a melhoria
	jogo.relogio_teste = T0 + 50010
	jogo.verificar_relogio()
	jogo.relogio_teste = T0 + 50010 - 3600
	jogo.verificar_relogio()
	r.checar("hora do PC voltou: a melhoria continua faltando 20 s", jogo.segundos_para_terminar(c) == 20)

	# fechar e abrir no meio: o nivel em andamento fica salvo
	save.salvar()
	jogo.relogio_teste = T0 + 50010 - 3600 + 25   # passou o tempo com o jogo fechado
	var ok: bool = save.carregar()
	c = jogo.castelo()
	r.checar("fechado ate o fim da melhoria: ao abrir, castelo nivel 2 (o campo nivel e salvo)", ok
		and c.get("nivel") == 2 and jogo.nivel_castelo() == 2, str(c))
	_religar_nos()
	cast._atualizar()
	r.checar("nivel 2: barra some e a loja libera pedreira, mina e torre de arqueiros",
		not cast.barra.visible and jogo.motivo_nao_compra("pedreira") == ""
		and jogo.motivo_nao_compra("mina_de_ouro") == "" and jogo.motivo_nao_compra("torre_arqueiros") == "")
	mapa._ao_tocar(mapa.centro_da_casa(Vector2i(mapa.CENTRO_BASE, mapa.CENTRO_BASE)))
	r.checar("balao mostra \"Castelo nível 2\"", b.visible and b.titulo.text == "Castelo nível 2")
	jogo.segundo_passou.emit()  # o tique de 1 s atualiza o canto quando a melhoria termina
	r.checar("HUD: o canto passa para \"Castelo nível 2\"", hud.nivel_castelo.text == "Castelo nível 2",
		hud.nivel_castelo.text)
	b.esconder()

	# nivel maximo (4: estagio fortificado; a area para em 24x24)
	_dar(1000, 0, 0)
	mapa.melhorar_castelo()
	jogo.relogio_teste = jogo.relogio_teste + 31
	r.checar("nivel 3: area 24x24", jogo.nivel_castelo() == 3 and mapa.lado_area() == 24)
	mapa.melhorar_castelo()
	jogo.relogio_teste = jogo.relogio_teste + 31
	r.checar("nivel 4 e o maximo: Melhorar desligado com \"Nível máximo\" e a area continua 24x24",
		jogo.nivel_castelo() == 4 and mapa.lado_area() == 24
		and jogo.motivo_nao_melhorar() == jogo.MOTIVO_NIVEL_MAXIMO and not mapa.melhorar_castelo())
	var f = load("res://construcoes/fichas/castelo.tres")
	var d = ResourceLoader.load("res://construcoes/fichas/castelo.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	r.checar("ficha do castelo igual ao disco depois de melhorar", f.custo == d.custo and f.tempo_obra == d.tempo_obra)
	c.erase("nivel")
	c.fim_obra = jogo.agora() - 1



## Toque cortado pelo sistema (barra de notificacoes) ou perder o foco no meio do
## arrasto de mover: cancela, a construcao volta e nada grava.
func _toque_cortado() -> void:
	_limpar()  # 3x3 (lote C2): as serrarias dos testes de antes enchem a area do nivel 1
	var mov: Node2D = mapa.movedor
	var cam: Camera2D = mapa.camera
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	_dar(1000, 0, 0)
	var origem := _canto_isolado("serraria")
	mapa.construir("serraria", origem)
	var c: Dictionary = jogo.construcoes.back()
	var n := _no_de(c)
	var pe: Vector2 = _pe_em(origem, tam_s)
	for caso in ["toque cortado pelo sistema", "app perdeu o foco"]:
		cam.position = n.position
		await r.process_frame
		var dedo := _tela_de(mapa.centro_da_casa(origem + Vector2i.ONE))
		r._dedo(0, dedo, true)
		await _segurar(500)
		var destino := _canto_isolado("serraria", [origem])
		var dedo_destino := _tela_de(_pe_em(destino, tam_s) - mov._pega)
		r._arrastar_dedo(0, dedo, dedo_destino)
		await r.process_frame
		var verde: bool = mov.movendo and mov.pode()
		var gravacoes: int = save.gravacoes
		if caso == "toque cortado pelo sistema":
			var e := InputEventScreenTouch.new()
			e.index = 0
			e.position = dedo_destino
			e.pressed = false
			e.canceled = true
			r.root.push_input(e, true)
		else:
			mov.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			r._dedo(0, dedo_destino, false)  # o soltar que chega depois nao muda nada
		await r.process_frame
		r.checar("%s no meio do arrasto (no verde): volta ao lugar antigo e nao grava" % caso, verde
			and not mov.movendo and c.casa == [origem.x, origem.y] and n.position.is_equal_approx(pe)
			and mapa.ocupacao.get(origem) == n and save.gravacoes == gravacoes
			and is_equal_approx(n.modulate.a, 1.0), "verde %s casa %s" % [verde, c.casa])


# ---------------------------------------------------------------- lote C (bugs)

## Lote C: (2) com o painel do quartel aberto, segurar uma construcao nao levanta e tocar
## no mapa fora do painel nao faz nada; (4) com a construcao levantada, um segundo dedo
## nao arrasta nem da zoom no mapa e a construcao segue o primeiro dedo; (6) depois de
## mover, as casas antigas ficam livres (outra construcao cabe, o heroi anda), tambem
## depois de salvar e carregar.
func _painel_segundo_dedo_e_casas_livres() -> void:
	_limpar()  # 3x3 (lote C2): as serrarias dos testes de antes enchem a area do nivel 1
	var mov: Node2D = mapa.movedor
	var cam: Camera2D = mapa.camera
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	_dar(1000, 0, 0)
	jogo.relogio_teste = T0 + 40000
	jogo.hora_maxima = T0 + 40000
	var canto := _canto_isolado("serraria")
	mapa.construir("serraria", canto)
	var c: Dictionary = jogo.construcoes.back()
	var n := _no_de(c)
	# a serraria perto do canto de baixo a esquerda da tela, longe do painel (que fica no meio)
	var tela: Vector2 = mapa.get_viewport().get_visible_rect().size
	var zoom_teste: Vector2 = cam.zoom
	cam.zoom = Vector2(2, 2)  # perto: sobra espaco para levar a serraria ao canto da tela
	cam.position = n.position
	await r.process_frame
	var dedo := _tela_de(mapa.centro_da_casa(canto + Vector2i.ONE))
	cam.position += (dedo - Vector2(200, tela.y - 220)) / cam.zoom.x
	await r.process_frame
	dedo = _tela_de(mapa.centro_da_casa(canto + Vector2i.ONE))
	hud.painel_quartel.abrir()
	await r.process_frame

	# (2) painel aberto
	r.checar("painel aberto: o toque de teste cai na serraria, fora do painel (teste valido)",
		mov._construcao_em(dedo) == n and not mov._sobre_hud(dedo) and hud.painel_quartel.visible, str(dedo))
	mapa.selecao.hide()
	r._dedo(0, dedo, true)
	await _segurar(500)
	r.checar("painel do quartel aberto: segurar a construcao 0,4 s nao levanta", not mov.movendo
		and c.casa == [canto.x, canto.y] and is_equal_approx(n.modulate.a, 1.0))
	r._dedo(0, dedo, false)
	await r.process_frame
	r.checar("painel aberto: soltar depois de segurar nao seleciona nada e o painel fica",
		not mapa.selecao.visible and hud.painel_quartel.visible)
	r._dedo(0, dedo, true)
	await r.process_frame
	r._dedo(0, dedo, false)
	await r.process_frame
	r.checar("painel aberto: toque rapido no mapa fora dele nao faz nada (nem seleciona) e o painel fica",
		not mapa.selecao.visible and hud.painel_quartel.visible)
	hud.painel_quartel.fechar()
	await r.process_frame

	# (4) segundo dedo com a construcao levantada
	r._dedo(0, dedo, true)
	await _segurar(500)
	r.checar("painel fechado: segurar levanta de novo (teste valido)", mov.movendo and mov.alvo == n)
	var cam_antes: Vector2 = cam.position
	var zoom_antes: Vector2 = cam.zoom
	var outro := dedo + Vector2(300, -150)
	r._dedo(1, outro, true)
	r._arrastar_dedo(1, outro, outro + Vector2(120, 60))
	r._magnify(1.5, outro)
	await r.process_frame
	r.checar("construcao levantada + segundo dedo: o mapa nao anda nem muda o zoom",
		cam.position == cam_antes and cam.zoom == zoom_antes, "%s -> %s, zoom %s" % [cam_antes, cam.position, cam.zoom])
	var destino := _canto_isolado("serraria", _cantos_que_cruzam(canto))
	var dedo_destino := _tela_de(_pe_em(destino, tam_s) - mov._pega)
	r._arrastar_dedo(0, dedo, dedo_destino)
	await r.process_frame
	r.checar("com o segundo dedo na tela, a construcao segue o primeiro dedo", mov.movendo and mov.canto == destino
		and n.position.is_equal_approx(_pe_em(destino, tam_s)), "canto %s destino %s" % [mov.canto, destino])
	r._dedo(1, outro + Vector2(120, 60), false)
	await r.process_frame
	r.checar("soltar o segundo dedo nao solta a construcao", mov.movendo and mov.canto == destino)
	r._dedo(0, dedo_destino, false)
	await r.process_frame
	r.checar("soltar o primeiro dedo: a construcao muda de lugar e o mapa nao andou", not mov.movendo
		and c.casa == [destino.x, destino.y] and cam.position == cam_antes)
	var p := Vector2(tela.x * 0.75, tela.y * 0.5)
	r._dedo(0, p, true)
	r._arrastar_dedo(0, p, p + Vector2(40, 0))
	await r.process_frame
	r._dedo(0, p + Vector2(40, 0), false)
	await r.process_frame
	r.checar("depois de soltar, arrastar com um dedo volta a mexer o mapa", cam.position != cam_antes)

	# (6) casas antigas livres
	var novas: Array = mapa.casas_da_area(destino, tam_s)
	var antigas: Array = mapa.casas_da_area(canto, tam_s).filter(func(k): return not k in novas)
	r.checar("depois de mover: outra construcao cabe nas casas antigas", antigas.size() == tam_s.x * tam_s.y
		and mapa.motivo_nao_cabe("serraria", canto) == "" and antigas.all(func(k): return not mapa.ocupacao.has(k)),
		mapa.motivo_nao_cabe("serraria", canto))
	r.checar("depois de mover: o heroi anda nas casas antigas", antigas.all(func(k): return mapa.pode_andar(k)))
	cam.zoom = zoom_teste
	var id_unico: int = c.id_unico
	save.salvar()
	save.carregar()
	_religar_nos()
	var cobre := false
	for k in jogo.construcoes:
		var f = jogo.ficha(k.tipo)
		for casa in mapa.casas_da_area(Vector2i(k.casa[0], k.casa[1]), f.tamanho):
			if casa in antigas:
				cobre = true
	var e := _entrada(id_unico)
	r.checar("depois de salvar e carregar: a serraria esta no lugar novo e nada no Jogo ocupa as casas antigas",
		not e.is_empty() and e.casa == [destino.x, destino.y] and not cobre)
