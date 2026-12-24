extends RefCounted
## Testes do lote T1: treinar no quartel (fila pela hora do sistema, cancelar, limites por
## nivel do quartel, exercito), painel do quartel, melhorar o quartel e o save v5.
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save). Deixa a partida como achou.

const T0 := 1_960_000_000
const UiCabe := preload("res://testes/ui_cabe.gd")

var r
var jogo: Node
var mapa: Node
var save: Node
var hud: CanvasLayer
var painel: PanelContainer
var _ids_antes := []
var q: Dictionary      ## a entrada do quartel criado aqui
var nq: Node2D         ## o no dele


func rodar(executor, j: Node, m: Node, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	hud = mapa.hud
	painel = hud.painel_quartel
	var guardado := {"construcoes": jogo.construcoes.duplicate(true), "recursos": jogo.recursos.duplicate(),
		"proximo_id": jogo.proximo_id, "modo": jogo.modo_camera, "relogio": jogo.relogio_teste,
		"hora_maxima": jogo.hora_maxima, "removidos": jogo.removidos.duplicate(true),
		"fila": jogo.fila.duplicate(true), "exercito": jogo.exercito.duplicate(),
		"heroi": jogo.heroi.duplicate(true), "cena": jogo.cena_atual, "saque": jogo.saque_saida,
		"batalhas": jogo.batalhas_desde_ataque}
	_ids_antes = jogo.construcoes.map(func(c): return c.id_unico)
	_hora(T0)
	jogo.mudar_modo_camera("torre")
	await r.process_frame

	_sem_quartel()
	_construir_quartel()
	_treinar_e_fila()
	_cancelar()
	await _x_novo_e_treino_terminado()
	_limites()
	_fechado_e_hora_voltada()
	_melhorar_quartel()
	_treina_durante_melhoria()
	_mover_com_fila()
	await _painel_e_toque()
	await _painel_de_polegar()
	_save_v4_para_v5()

	painel.fechar()
	_limpar()
	jogo.construcoes = guardado.construcoes
	jogo.recursos = guardado.recursos
	jogo.proximo_id = guardado.proximo_id
	jogo.relogio_teste = guardado.relogio
	jogo.hora_maxima = guardado.hora_maxima
	jogo.removidos = guardado.removidos
	jogo.fila = guardado.fila
	jogo.exercito = guardado.exercito
	jogo.heroi = guardado.heroi  # o save estragado do fim comeca um jogo novo
	jogo.cena_atual = guardado.cena
	jogo.saque_saida = guardado.saque
	jogo.batalhas_desde_ataque = guardado.batalhas
	_religar_nos()
	jogo.mudar_modo_camera(guardado.modo)
	# o "jogo novo" do save estragado muda o modo sem avisar o mapa (no jogo o save so e
	# lido antes de o mapa existir): reaplica para o mapa ficar igual ao Jogo
	mapa._aplicar_modo(jogo.modo_camera)
	jogo.recursos_mudaram.emit()
	mapa.atualizar_aviso_patio()
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

func _hora(t: int) -> void:
	jogo.relogio_teste = t
	jogo.hora_maxima = maxi(jogo.hora_maxima, t)


func _dar(ouro: int, madeira: int, pedra: int, comida: int) -> void:
	jogo.recursos = {"ouro": ouro, "madeira": madeira, "pedra": pedra, "comida": comida}
	jogo.recursos_mudaram.emit()


func _nivel_castelo(n: int) -> void:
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
	if not q.is_empty():
		for k in jogo.construcoes:
			if k.id_unico == q.id_unico:
				q = k


func _limpar() -> void:
	for n in mapa.objetos.get_children():
		if n.has_meta("id_unico") and not n.get_meta("id_unico") in _ids_antes:
			for casa in mapa.ocupacao.keys():
				if mapa.ocupacao[casa] == n:
					mapa.ocupacao.erase(casa)
			mapa.objetos.remove_child(n)
			n.queue_free()
	jogo.construcoes = jogo.construcoes.filter(func(c): return c.id_unico in _ids_antes)


## Tira o quartel que ja existir (de testes anteriores) para comecar do zero.
func _tirar_quarteis() -> void:
	for n in mapa.objetos.get_children():
		if "ficha" in n and n.ficha != null and n.ficha.id == "quartel":
			for casa in mapa.ocupacao.keys():
				if mapa.ocupacao[casa] == n:
					mapa.ocupacao.erase(casa)
			mapa.objetos.remove_child(n)
			n.queue_free()
	jogo.construcoes = jogo.construcoes.filter(func(c): return c.tipo != "quartel")


## Deixa o quartel no nivel n (pronto) e zera fila e exercito.
func _quartel_nivel(n: int) -> void:
	q["nivel"] = n
	q.fim_obra = jogo.agora() - 1
	jogo.fila = []
	jogo.exercito = {}


# ---------------------------------------------------------------- testes

func _sem_quartel() -> void:
	_tirar_quarteis()
	_dar(1000, 1000, 1000, 1000)
	r.checar("sem quartel: nao treina (\"Construa um quartel\") e o nivel e 0",
		jogo.motivo_nao_treinar("soldado") == jogo.MOTIVO_SEM_QUARTEL and jogo.nivel_quartel() == 0
		and jogo.treinar("soldado").is_empty())
	painel.abrir()
	r.checar("botao Tropas sem quartel: painel abre com os cartoes apagados", painel.visible
		and painel.cartoes.values().all(func(b): return b.disabled))
	painel.fechar()


func _construir_quartel() -> void:
	_nivel_castelo(3)
	_dar(1000, 1000, 1000, 1000)
	var canto := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			# o patio do nivel 3 (4x4) tambem tem que caber, para o teste de melhorar
			if canto.x < 0 and mapa.motivo_nao_cabe("quartel", Vector2i(x, y), null, 3) == "":
				canto = Vector2i(x, y)
	r.checar("achei lugar para o quartel com patio 4x4 (teste valido)", canto.x >= 0)
	mapa.construir("quartel", canto)
	q = jogo.quartel()
	nq = _no_de(q)
	r.checar("quartel em obra: nao treina (\"Quartel em obra\")",
		jogo.motivo_nao_treinar("soldado") == jogo.MOTIVO_QUARTEL_OBRA)
	_hora(int(q.fim_obra) + 1)
	r.checar("quartel pronto: nivel 1, so soldado; arqueiro pede quartel nivel 2, mago nivel 3",
		jogo.nivel_quartel() == 1 and jogo.motivo_nao_treinar("soldado") == ""
		and jogo.motivo_nao_treinar("arqueiro") == jogo.MOTIVO_NIVEL_QUARTEL % 2
		and jogo.motivo_nao_treinar("mago") == jogo.MOTIVO_NIVEL_QUARTEL % 3)


func _treinar_e_fila() -> void:
	_quartel_nivel(1)
	_dar(0, 0, 0, 30)
	var t0: int = jogo.agora()
	var gravacoes: int = save.gravacoes
	painel.abrir()
	painel.cartoes["soldado"].pressed.emit()
	r.checar("treinar soldado cobra 10 comida, entra na fila e grava na hora", jogo.recursos.comida == 20
		and jogo.fila.size() == 1 and jogo.fila[0].tipo == "soldado" and save.gravacoes == gravacoes + 1)
	painel.cartoes["soldado"].pressed.emit()
	r.checar("o segundo comeca quando o primeiro termina (5 s + 5 s)", jogo.fila.size() == 2
		and jogo.fila[0].fim == t0 + 5 and jogo.fila[1].inicio == t0 + 5 and jogo.fila[1].fim == t0 + 10)
	nq._atualizar()
	r.checar("quartel mostra a barra do treino da vez (5 s)", nq.barra.visible and nq.barra.faltam == 5)
	_hora(t0 + 5)
	jogo.atualizar_treino()
	r.checar("5 s depois: 1 soldado no exercito, 1 na fila", jogo.exercito.get("soldado", 0) == 1
		and jogo.fila.size() == 1)
	_hora(t0 + 10)
	jogo.atualizar_treino()
	nq._atualizar()
	r.checar("10 s depois: 2 soldados, fila vazia, barra some", jogo.exercito.get("soldado", 0) == 2
		and jogo.fila.is_empty() and not nq.barra.visible)
	painel.fechar()


func _cancelar() -> void:
	_quartel_nivel(1)
	_dar(0, 0, 0, 30)
	var t0: int = jogo.agora()
	jogo.treinar("soldado")
	jogo.treinar("soldado")
	jogo.treinar("soldado")
	r.checar("3 na fila (o maximo do quartel 1) e a comida acabou", jogo.fila.size() == 3
		and jogo.recursos.comida == 0)
	_hora(t0 + 2)  # o primeiro ja andou 2 s
	painel.abrir()
	var gravacoes: int = save.gravacoes
	var segundo_id: int = jogo.fila[1].id
	painel.botoes_cancelar[1].pressed.emit()
	painel.botoes_cancelar[1].pressed.emit()  # segundo toque rapido no mesmo X
	r.checar("cancelar devolve o custo inteiro uma vez so, mesmo com dois toques", jogo.recursos.comida == 10
		and jogo.fila.size() == 2 and not jogo.fila.any(func(t): return t.id == segundo_id)
		and save.gravacoes == gravacoes + 1, "comida %d fila %d" % [jogo.recursos.comida, jogo.fila.size()])
	r.checar("os que vinham depois andam para a frente (o terceiro termina em 10 s, nao 15)",
		jogo.fila[1].inicio == t0 + 5 and jogo.fila[1].fim == t0 + 10)
	var primeiro_id: int = jogo.fila[0].id
	jogo.cancelar_treino(primeiro_id)
	r.checar("cancelar o que ja estava treinando: devolve tudo e o proximo comeca agora", jogo.recursos.comida == 20
		and jogo.fila.size() == 1 and jogo.fila[0].inicio == t0 + 2 and jogo.fila[0].fim == t0 + 7)
	r.checar("cancelar um id que ja saiu nao devolve de novo", not jogo.cancelar_treino(primeiro_id)
		and jogo.recursos.comida == 20)
	painel.fechar()
	jogo.fila = []


func _limites() -> void:
	_quartel_nivel(1)
	_dar(0, 0, 0, 1000)
	for i in 3:
		jogo.treinar("soldado")
	painel.abrir()
	r.checar("fila cheia (3 no quartel 1): o botao trava com \"Fila cheia\"", painel.cartoes["soldado"].disabled
		and jogo.motivo_nao_treinar("soldado") == jogo.MOTIVO_FILA_CHEIA)
	painel.cartoes["soldado"].pressed.emit()
	r.checar("botao travado nao cobra nem enfileira", jogo.fila.size() == 3 and jogo.recursos.comida == 970)
	# tropa na fila conta no exercito: 2 prontos + 2 na fila = 4 (o maximo do quartel 1)
	jogo.fila = []
	jogo.exercito = {"soldado": 2}
	jogo.treinar("soldado")
	jogo.treinar("soldado")
	painel.atualizar()
	r.checar("tropa na fila conta no limite do exercito (2 prontos + 2 na fila = 4/4): trava",
		jogo.total_exercito() == 4 and jogo.motivo_nao_treinar("soldado") == jogo.MOTIVO_EXERCITO_CHEIO
		and painel.cartoes["soldado"].disabled)
	_dar(0, 0, 0, 5)
	jogo.fila = []
	jogo.exercito = {}
	painel.atualizar()
	r.checar("sem comida: \"Falta recurso\"", jogo.motivo_nao_treinar("soldado") == jogo.MOTIVO_RECURSO
		and painel.cartoes["soldado"].disabled)
	var regras := []
	for n in [1, 2, 3]:
		_quartel_nivel(n)
		regras.append([jogo.regras_quartel().fila, jogo.regras_quartel().exercito])
	r.checar("quartel 1/2/3: fila 3/4/5 e exercito 4/7/10", regras == [[3, 4], [4, 7], [5, 10]], str(regras))
	painel.fechar()


func _fechado_e_hora_voltada() -> void:
	_quartel_nivel(1)
	_dar(0, 0, 0, 30)
	var t0: int = jogo.agora()
	jogo.treinar("soldado")
	jogo.treinar("soldado")
	save.salvar()
	_hora(t0 + 7)   # fechado 7 s: o primeiro terminou, o segundo esta no meio
	var ok: bool = save.carregar()
	_religar_nos()
	r.checar("fila anda com o jogo fechado: ao abrir, 1 soldado pronto e 1 na fila (3 s)", ok
		and jogo.exercito.get("soldado", 0) == 1 and jogo.fila.size() == 1
		and int(jogo.fila[0].fim) - jogo.agora() == 3)
	jogo.relogio_teste = t0 + 7 - 3600   # a hora do PC voltou 1 h
	jogo.verificar_relogio()
	r.checar("hora do PC voltou: o treino continua faltando 3 s (nao quebra nem acelera)",
		int(jogo.fila[0].fim) - jogo.agora() == 3 and jogo.exercito.get("soldado", 0) == 1)
	jogo.relogio_teste = t0 + 7 - 3600 + 3
	jogo.atualizar_treino()
	r.checar("3 s depois, pela hora nova, o segundo fica pronto", jogo.exercito.get("soldado", 0) == 2
		and jogo.fila.is_empty())
	_hora(T0)
	jogo.hora_maxima = T0


func _melhorar_quartel() -> void:
	_hora(T0 + 1000)
	_quartel_nivel(1)
	_nivel_castelo(1)
	_dar(1000, 1000, 1000, 1000)
	r.checar("o quartel nao passa o nivel do castelo", jogo.motivo_nao_melhorar_quartel()
		== jogo.MOTIVO_NIVEL_CASTELO_QUARTEL and not mapa.melhorar_quartel())
	# QA 2: mesmo com recurso sobrando, quartel 2 com castelo 2 nao vai para 3
	_nivel_castelo(2)
	_quartel_nivel(2)
	_dar(99999, 99999, 99999, 99999)
	painel.abrir()
	r.checar("QA: quartel 2 com castelo 2 e recurso sobrando nao passa para 3 (\"Melhore o castelo antes\")",
		jogo.motivo_nao_melhorar_quartel() == jogo.MOTIVO_NIVEL_CASTELO_QUARTEL and not mapa.melhorar_quartel()
		and painel.melhorar_botao.disabled and jogo.recursos.madeira == 99999 and jogo.nivel_quartel() == 2)
	painel.fechar()
	_quartel_nivel(1)
	_nivel_castelo(3)
	_dar(1000, 1000, 1000, 1000)
	# QA 1: dois toques rapidos em Melhorar cobram uma vez so
	var gravacoes: int = save.gravacoes
	painel.abrir()
	painel.melhorar_botao.pressed.emit()
	painel.melhorar_botao.pressed.emit()
	r.checar("QA: dois toques rapidos em Melhorar cobram uma vez so (60 madeira, 40 pedra), em obra, grava",
		jogo.recursos.madeira == 940 and jogo.recursos.pedra == 960 and not jogo.obra_pronta(q)
		and q.nivel == 2 and save.gravacoes == gravacoes + 1, str(jogo.recursos))
	painel.fechar()
	r.checar("durante a melhoria: vale o nivel 1 (o novo so quando a obra termina)", jogo.nivel_quartel() == 1
		and jogo.quartel_melhorando())
	_hora(int(q.fim_obra))
	r.checar("melhoria pronta: quartel nivel 2 libera o arqueiro", jogo.nivel_quartel() == 2
		and jogo.motivo_nao_treinar("arqueiro") == "")
	# nivel 3: o patio cresce para 4x4; se nao couber, nao melhora
	var patio4: Array = mapa.casas_patio("quartel", Vector2i(q.casa[0], q.casa[1]), 3)
	var extra: Vector2i = patio4.back()  # casa que so o patio 4x4 usa
	var pedra := Sprite2D.new()
	pedra.set_meta("nome", "Pedra")
	pedra.set_meta("casa", extra)
	mapa.objetos.add_child(pedra)
	mapa.ocupacao[extra] = pedra
	var madeira_antes: int = jogo.recursos.madeira
	r.checar("QA: nivel 3 com o patio 4x4 bloqueado: a melhoria fica bloqueada (nada cobrado, sem obra)",
		mapa.motivo_patio_melhoria_quartel() == mapa.MOTIVO_MOVER_QUARTEL and not mapa.melhorar_quartel()
		and jogo.recursos.madeira == madeira_antes and jogo.obra_pronta(q) and jogo.nivel_quartel() == 2)
	painel.abrir()
	r.checar("QA: o painel mostra o aviso \"mova o quartel\" embaixo do Melhorar (desligado)", painel.melhorar_botao.disabled
		and painel.melhorar_motivo.text == mapa.MOTIVO_MOVER_QUARTEL and "mova o quartel" in painel.melhorar_motivo.text
		and painel.melhorar_motivo.is_visible_in_tree())
	painel.fechar()
	mapa.ocupacao.erase(extra)
	mapa.objetos.remove_child(pedra)
	pedra.free()
	r.checar("patio 4x4 livre: melhora para o nivel 3", mapa.melhorar_quartel())
	_hora(int(q.fim_obra))
	r.checar("quartel nivel 3: libera o mago, o patio vira 4x4 e nao passa de 3", jogo.nivel_quartel() == 3
		and jogo.motivo_nao_treinar("mago") == "" and mapa.patios().keys().filter(
			func(k): return mapa.patios()[k] == nq).size() == 16
		and jogo.motivo_nao_melhorar_quartel() == jogo.MOTIVO_NIVEL_MAXIMO)
	var f = load("res://tropas/fichas/soldado.tres")
	var d = ResourceLoader.load("res://tropas/fichas/soldado.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	r.checar("ficha do soldado igual ao disco depois de treinar e cancelar", f.custo == d.custo
		and f.tempo_treino == d.tempo_treino)


func _painel_e_toque() -> void:
	painel.fechar()
	_quartel_nivel(1)
	for modo in ["torre", "chao"]:
		jogo.mudar_modo_camera(modo)
		await r.process_frame
		# um ponto do desenho do quartel que nenhuma arvore na frente cobre
		var ponto := Vector2.ZERO
		for k in mapa.casas_da_area(Vector2i(q.casa[0], q.casa[1]), jogo.ficha("quartel").tamanho):
			for dy in [0, -10, -20, -30, -40]:
				var p: Vector2 = mapa.centro_da_casa(k) + Vector2(0, dy)
				if ponto == Vector2.ZERO and mapa.ocupacao.get(mapa.casa_tocada(p)) == nq:
					ponto = p
		var tocada: Vector2i = mapa.casa_tocada(ponto)
		mapa._ao_tocar(ponto)
		r.checar("tocar no quartel (%s) abre o painel do quartel" % modo, mapa.ocupacao.get(tocada) == nq
			and painel.visible and painel.titulo.text == "Quartel nível 1",
			"casa %s -> %s (quartel %s) visivel %s titulo %s" % [tocada, mapa.ocupacao.get(tocada), nq,
			painel.visible, painel.titulo.text])
		painel.fechar()
	hud.tropas.pressed.emit()
	r.checar("botao Tropas (chao) abre o painel", painel.visible)
	jogo.mudar_modo_camera("torre")
	r.checar("trocar de modo fecha o painel", not painel.visible)


func _save_v4_para_v5() -> void:
	_quartel_nivel(2)
	jogo.exercito = {"soldado": 1}
	var v4: Dictionary = jogo.exportar_estado()
	v4.erase("fila")
	v4.erase("exercito")
	v4["versao"] = 4
	v4["recursos"] = {"ouro": 444, "madeira": 1, "pedra": 2, "comida": 3}
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(v4))
	f.close()
	var ok: bool = save.carregar()
	_religar_nos()
	r.checar("save v4 vira v5: carrega com fila e exercito vazios, sem perder o resto", ok
		and jogo.recursos.ouro == 444 and jogo.fila.is_empty() and jogo.exercito.is_empty()
		and jogo.quartel().get("nivel") == 2 and jogo.removidos is Array)
	_dar(0, 0, 0, 100)
	jogo.treinar("arqueiro")
	jogo.exercito = {"soldado": 3}
	save.salvar()
	var bruto = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	ok = save.carregar()
	r.checar("fila e exercito voltam do arquivo (versao atual)", ok and int(bruto.versao) == save.VERSAO
		and jogo.fila.size() == 1 and jogo.fila[0].tipo == "arqueiro" and jogo.exercito.get("soldado") == 3)
	var ruim: Dictionary = jogo.exportar_estado()
	ruim["versao"] = save.VERSAO
	ruim["fila"] = [{"id": 1, "tipo": "dragao", "inicio": 0, "fim": 1}]
	f = FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(ruim))
	f.close()
	r.checar("fila com tropa que nao existe: nao carrega (vira corrompido)", not save.carregar())
	save.bloqueado = false  # o teste recusou de proposito: libera a gravacao para os proximos
	_religar_nos()



## QA 3 (regra do Allan): o quartel continua treinando durante a melhoria, com as tropas e
## os limites do nivel atual; os do nivel novo so quando a melhoria termina. Tambem com o
## jogo fechado no meio da melhoria e treino na fila.
func _treina_durante_melhoria() -> void:
	_hora(T0 + 5000)
	_quartel_nivel(1)
	_nivel_castelo(3)
	_dar(1000, 1000, 1000, 1000)
	jogo.treinar("soldado")  # ja tinha um na fila: a melhoria comeca com a fila andando
	r.checar("QA: da para melhorar com treino na fila (a fila continua)", mapa.melhorar_quartel()
		and jogo.fila.size() == 1 and jogo.quartel_melhorando())
	var t0: int = jogo.agora()
	r.checar("QA: durante a melhoria treina soldado (nivel 1)", jogo.motivo_nao_treinar("soldado") == ""
		and not jogo.treinar("soldado").is_empty())
	r.checar("QA: durante a melhoria o arqueiro ainda pede o nivel 2", jogo.motivo_nao_treinar("arqueiro")
		== jogo.MOTIVO_NIVEL_QUARTEL % 2)
	jogo.treinar("soldado")
	r.checar("QA: durante a melhoria vale a fila do nivel 1 (3) e nao a do 2 (4)", jogo.fila.size() == 3
		and jogo.motivo_nao_treinar("soldado") == jogo.MOTIVO_FILA_CHEIA)
	painel.abrir()
	r.checar("QA: o painel diz que esta melhorando e treina como nivel 1", painel.titulo.text.contains("melhorando")
		and painel.cartoes["arqueiro"].disabled and painel.cartoes["soldado"].disabled)  # fila do nivel 1 cheia (3)
	painel.fechar()
	# fecha o jogo no meio da melhoria, com 3 na fila; abre depois que tudo acabou
	save.salvar()
	var fim_melhoria: int = int(q.fim_obra)
	_hora(t0 + 60)   # melhoria (20 s) e os 3 soldados (15 s) acabaram com o jogo fechado
	var ok: bool = save.carregar()
	_religar_nos()
	r.checar("QA: fechado no meio da melhoria: ao abrir, quartel nivel 2 e os 3 soldados prontos", ok
		and jogo.nivel_quartel() == 2 and not jogo.quartel_melhorando() and jogo.fila.is_empty()
		and jogo.exercito.get("soldado", 0) == 3 and fim_melhoria <= jogo.agora(), str(jogo.exercito))
	r.checar("QA: depois da melhoria valem as regras do nivel 2 (arqueiro, fila 4, exercito 7)",
		jogo.motivo_nao_treinar("arqueiro") == "" and jogo.regras_quartel().fila == 4
		and jogo.regras_quartel().exercito == 7)
	# fecha no meio da melhoria com treino ainda pela metade
	_quartel_nivel(1)
	_dar(1000, 1000, 1000, 1000)
	var t1: int = jogo.agora()
	mapa.melhorar_quartel()
	jogo.treinar("soldado")
	save.salvar()
	_hora(t1 + 3)   # 3 s: soldado (5 s) e melhoria (20 s) ainda no meio
	ok = save.carregar()
	_religar_nos()
	r.checar("QA: fechado 3 s no meio: ao abrir, ainda melhorando (nivel 1) e o soldado faltando 2 s", ok
		and jogo.quartel_melhorando() and jogo.nivel_quartel() == 1 and jogo.fila.size() == 1
		and int(jogo.fila[0].fim) - jogo.agora() == 2)
	_hora(int(q.fim_obra))
	jogo.atualizar_treino()
	_quartel_nivel(1)


## QA 4: mover o quartel com treino na fila: a fila continua do mesmo ponto.
func _mover_com_fila() -> void:
	_hora(T0 + 8000)
	_quartel_nivel(1)
	_nivel_castelo(3)
	_dar(0, 0, 0, 100)
	var t0: int = jogo.agora()
	jogo.treinar("soldado")
	jogo.treinar("soldado")
	_hora(t0 + 2)
	var fila_antes: Array = jogo.fila.duplicate(true)
	var destino := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var k := Vector2i(x, y)
			if destino.x < 0 and k != Vector2i(q.casa[0], q.casa[1]) and mapa.motivo_nao_cabe("quartel", k, nq) == "":
				destino = k
	r.checar("QA: mover o quartel com 2 na fila", mapa.mover_construcao(nq, destino))
	r.checar("QA: a fila continua do mesmo ponto (mesmos inicios e fins, nenhuma tropa perdida)",
		jogo.fila == fila_antes and jogo.exercito.is_empty())
	_hora(t0 + 10)
	jogo.atualizar_treino()
	r.checar("QA: depois de mover, os 2 soldados ficam prontos na hora de antes (10 s)",
		jogo.exercito.get("soldado", 0) == 2 and jogo.fila.is_empty())
	_quartel_nivel(1)



## Espera pelo relogio real.
func _segurar(ms: int) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms:
		await r.process_frame


## Quando um treino termina com o painel aberto, a fila e remontada e o X do proximo cai
## embaixo do dedo: um toque logo depois (no X NOVO) nao cancela. E um treino que ja
## terminou pelo relogio nao pode mais ser cancelado, mesmo antes do tique de 1 s.
func _x_novo_e_treino_terminado() -> void:
	_quartel_nivel(1)
	_dar(0, 0, 0, 30)
	var t0: int = jogo.agora()
	jogo.treinar("soldado")
	jogo.treinar("soldado")
	painel.abrir()
	await _segurar(400)  # passa a trava de abrir
	var x_antigo: Button = painel.botoes_cancelar[0]
	_hora(t0 + 5)          # o primeiro terminou
	jogo.atualizar_treino()  # o tique: estado_mudou remonta a fila no painel
	var x_novo: Button = painel.botoes_cancelar[0]
	var segundo_id: int = jogo.fila[0].id
	x_novo.pressed.emit()  # o toque chega logo depois, no X que ficou embaixo do dedo
	r.checar("QA: treino terminou e a fila foi remontada: o toque no X NOVO logo depois nao cancela o proximo",
		x_novo != x_antigo and jogo.fila.size() == 1 and jogo.fila[0].id == segundo_id
		and jogo.recursos.comida == 10 and jogo.exercito.get("soldado", 0) == 1)
	await _segurar(400)
	painel.botoes_cancelar[0].pressed.emit()
	r.checar("QA: depois da trava (0,35 s), o X cancela normalmente", jogo.fila.is_empty()
		and jogo.recursos.comida == 20)
	painel.fechar()

	# treino que ja terminou pelo relogio, antes do tique: cancelar nao devolve
	_quartel_nivel(1)
	_dar(0, 0, 0, 10)
	var t1: int = jogo.agora()
	var t: Dictionary = jogo.treinar("soldado")
	_hora(t1 + 6)  # ja passou do fim (5 s), sem o tique rodar
	r.checar("QA: treino ja terminado nao pode ser cancelado: vai para o exercito e nao devolve a comida",
		not jogo.cancelar_treino(t.id) and jogo.exercito.get("soldado", 0) == 1 and jogo.fila.is_empty()
		and jogo.recursos.comida == 0)
	_quartel_nivel(1)


## Painel do quartel com a fila cheia (nivel 3: 5 na fila, um X em cada), em 1280x720 (PC)
## e 1600x720 (Redmi 13C): todo botao (Fechar, cartoes, X, Melhorar) com area de toque de
## 80 px ou mais, tudo cabe na tela e nenhum botao por cima de outro.
func _painel_de_polegar() -> void:
	var tamanho_antes: Vector2i = r.root.size
	jogo.mudar_modo_camera("torre")
	_quartel_nivel(3)
	_dar(5000, 5000, 5000, 5000)
	for tipo in ["soldado", "arqueiro", "mago", "soldado", "arqueiro"]:
		jogo.treinar(tipo)
	for nivel in [3, 1]:
		if nivel == 1:
			_quartel_nivel(1)  # nivel 1: o Melhorar fica ligado (texto e cor de botao ligado)
			jogo.treinar("soldado")
		for lado in [Vector2i(1280, 720), Vector2i(1600, 720)]:
			r.root.size = lado
			painel.abrir()
			await r.process_frame
			await r.process_frame
			painel.abrir()  # centraliza de novo com o tamanho final
			await r.process_frame
			var nome := "painel do quartel nivel %d, fila com %d, %dx%d" % [nivel, jogo.fila.size(), lado.x, lado.y]
			var p: Array = UiCabe.problemas(painel, Rect2(Vector2.ZERO, Vector2(lado)))
			if not Rect2(Vector2.ZERO, Vector2(lado)).encloses(painel.get_global_rect()):
				p.append("painel fora da tela: %s" % painel.get_global_rect())
			r.checar(nome + ": tudo cabe na tela e nenhum texto encosta na borda do botao", p.is_empty(), str(p))
			var peq: Array = UiCabe.botoes_pequenos(painel)
			r.checar(nome + ": todo botao com area de toque de 80 px ou mais", peq.is_empty(), str(peq))
			var sob: Array = UiCabe.sobrepostos(painel)
			r.checar(nome + ": nenhum botao por cima de outro", sob.is_empty(), str(sob))
			if nivel == 3:
				r.checar(nome + ": a fila cheia tem um X para cada um dos 5", painel.botoes_cancelar.size() == 5
					and jogo.fila.size() == 5, "%d X, fila %d" % [painel.botoes_cancelar.size(), jogo.fila.size()])
			# QA: a area de toque medida e a do proprio X (o botao), nao a do item da fila em volta
			var xs_pequenos := []
			for x: Button in painel.botoes_cancelar:
				var area := x.get_global_rect()
				if area.size.x < 79.5 or area.size.y < 79.5 or not Rect2(Vector2.ZERO, Vector2(lado)).encloses(area):
					xs_pequenos.append(area)
			r.checar(nome + ": cada X da fila tem area de toque propria de 80x80 px ou mais, dentro da tela",
				not painel.botoes_cancelar.is_empty() and xs_pequenos.is_empty(), str(xs_pequenos))
	painel.fechar()
	r.root.size = tamanho_antes
	_quartel_nivel(1)
