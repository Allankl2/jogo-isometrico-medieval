extends RefCounted
## Testes do construir (lote C1): loja, regras da area, posicionador verde/vermelho,
## confirmar (cobra uma vez so), limite por base, obra com barra de tempo e hora do sistema.
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save). Deixa a partida como achou.

const T0 := 1_900_000_000  ## hora simulada (Jogo.relogio_teste)

var r
var jogo: Node
var mapa: Node
var save: Node
var hud: CanvasLayer
var pos: Node2D   ## o posicionador do mapa
var _ids_antes := []


func rodar(executor, j: Node, m: Node, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	hud = mapa.hud
	pos = mapa.posicionador
	var guardado := {"construcoes": jogo.construcoes.duplicate(true), "recursos": jogo.recursos.duplicate(),
		"proximo_id": jogo.proximo_id, "modo": jogo.modo_camera, "relogio": jogo.relogio_teste,
		"hora_maxima": jogo.hora_maxima}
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

	_limpar()
	jogo.construcoes = guardado.construcoes
	jogo.recursos = guardado.recursos
	jogo.proximo_id = guardado.proximo_id
	jogo.relogio_teste = guardado.relogio
	jogo.hora_maxima = guardado.hora_maxima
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

	# borda da base: a casa tocada e da base, mas a area 2x2 passa para a divisa
	var ultima: int = mapa.INICIO_BASE + mapa.TAMANHO_BASE - 1
	var borda := Vector2i(-1, -1)
	for y in range(mapa.INICIO_BASE, ultima):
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
		Vector2i(mapa.INICIO_BASE + 2, mapa.CENTRO_BASE)) == mapa.MOTIVO_CAMINHO)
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
	r.checar("previa na area livre: 4 losangos verdes e Construir ligado", cores.size() == 4
		and cores.values().all(func(v): return v) and not pos.confirmar.disabled and pos.pode())
	var c := Vector2i(mapa.INICIO_BASE + 2, mapa.CENTRO_BASE - 2)  # embaixo dela: caminho
	pos.mover_para(c)
	cores = pos.cores()
	r.checar("previa em cima do caminho: losangos vermelhos onde nao pode, Construir desligado",
		cores.values().has(false) and pos.confirmar.disabled and not pos.pode(), str(cores))
	pos.confirmar.pressed.emit()
	r.checar("confirmar no vermelho nao constroi nem cobra", pos.ativo and jogo.recursos.ouro == 1000
		and jogo.contar("serraria") == 0)
	# tocar no mundo move a previa (o mapa manda o toque para o posicionador)
	mapa._ao_tocar(mapa.centro_da_casa(livre))
	r.checar("tocar no chao leva a previa para a casa tocada", pos.canto == livre, str(pos.canto))
	var previa: Sprite2D = pos._previa
	var esperado: Vector2 = (mapa.centro_da_casa(livre) + mapa.centro_da_casa(livre + Vector2i.ONE)) / 2.0
	r.checar("previa meio transparente, no pe certo (como a construcao de verdade)",
		previa.position.is_equal_approx(esperado) and previa.offset == -Vector2(64, 104)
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
		and c.casa == [livre.x, livre.y] and mapa.casas_da_area(livre, Vector2i(2, 2)).all(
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
	for k in jogo.construcoes:
		var no := _no_de(k)
		if no:
			no.dados = k


func _descer_cancela() -> void:
	_dar(1000, 1000, 1000)
	pos.comecar("fazenda")
	jogo.mudar_modo_camera("chao")
	r.checar("descer da torre cancela a previa", not pos.ativo and not pos.visible)
	jogo.mudar_modo_camera("torre")
