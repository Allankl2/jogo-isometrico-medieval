extends RefCounted
## Testes do lote T2: tropas paradas no patio do quartel (uma por casa, na ordem fixa),
## a fila nao aparece, treino terminado com o jogo fechado, arranjo igual depois de fechar
## e abrir, mover o quartel leva as tropas, a melhoria nao mexe nelas, quartel sem patio
## nao mostra ninguem (e nada some), o heroi passa pelas tropas, o toque continua achando
## o quartel (painel e mover), e copias quebradas reprovam.
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save). Deixa a partida como achou.

const CopiaMapa := preload("res://testes/copia_mapa.gd")  ## M5f2: copias da base pela cadeia (camada da vila)
const T0 := 1_970_000_000
const TropasPatio := preload("res://tropas/tropas_patio.gd")

var r
var jogo: Node
var mapa: Node
var save: Node
var q: Dictionary      ## a entrada do quartel criado aqui
var nq: Node2D         ## o no dele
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
	jogo.mudar_modo_camera("torre")
	await r.process_frame

	_sem_quartel()
	if not _construir_quartel():
		_restaurar(guardado, relogio)
		return
	_nivel_1_e_fila()
	_niveis_2_e_3()
	_fechado_e_reaberto()
	_mover_e_melhorar()
	_sem_patio()
	_reserva_na_melhoria()
	_heroi_passa()
	await _toque_no_quartel()
	await _copias_quebradas()
	_save_quartel_3_sem_espaco()

	_restaurar(guardado, relogio)
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

func _hora(t: int) -> void:
	jogo.relogio_teste = t
	jogo.hora_maxima = maxi(jogo.hora_maxima, t)


func _no_de(c: Dictionary) -> Node2D:
	for n in mapa.objetos.get_children():
		if n.has_meta("id_unico") and n.get_meta("id_unico") == c.id_unico:
			return n
	return null


func _quartel_nivel(n: int, exercito: Dictionary) -> void:
	q["nivel"] = n
	q.fim_obra = jogo.agora() - 1
	jogo.fila = []
	jogo.exercito = exercito.duplicate()
	jogo.estado_mudou.emit()


## Deixa as tropas andarem ate chegar (T3: elas andam ate a casa), quadro a quadro (100 s no maximo).
func _chegar() -> void:
	for i in 3000:
		if mapa.tropas_patio.andando() == 0:
			return
		mapa.tropas_patio.passar(1.0 / 30.0)


func _tropas() -> Array:
	return mapa.tropas_patio.tropas()


func _casas_tropas() -> Array:
	return _tropas().map(func(t): return t.get_meta("casa_patio"))


## As tropas na tela batem com o exercito pronto: quantidade, uma por casa, todas no patio
## do nivel em uso, fora da ocupacao, na ordem fixa, paradas e viradas para longe do quartel.
func _confere(motivo: Array) -> bool:
	_chegar()
	var tropas := _tropas()
	var tipos: Array[String] = TropasPatio.tipos_em_ordem(jogo.exercito)
	var patio: Array = mapa.casas_patio("quartel", Vector2i(q.casa[0], q.casa[1]), jogo.nivel_quartel())
	var casas := _casas_tropas()
	var unicas := {}
	for c in casas:
		unicas[c] = true
	var frente: String = TropasPatio.Tropa.direcao_de(mapa.mundo_de(Vector2(0, 1)) - mapa.mundo_de(Vector2.ZERO))
	var ok := tropas.size() == tipos.size() and unicas.size() == casas.size()
	ok = ok and casas.all(func(c): return c in patio and not mapa.ocupacao.has(c))
	ok = ok and tropas.map(func(t): return t.get_meta("tropa")) == Array(tipos)
	for t in tropas:
		ok = ok and _tropa_certa(t, frente)
	for i in range(1, casas.size()):  # fileira da frente primeiro, depois da esquerda para a direita
		var a: Vector2i = casas[i - 1]
		var b: Vector2i = casas[i]
		if not (a.y < b.y or (a.y == b.y and a.x < b.x)):
			ok = false
	motivo.clear()
	motivo.append("tropas %d exercito %d casas %s patio %s" % [tropas.size(), tipos.size(), casas, patio])
	return ok


## Parada, virada para a frente, no centro da casa dela, com as animacoes da ficha dela.
func _tropa_certa(t: AnimatedSprite2D, frente: String) -> bool:
	return t.estado == "parado" and t.direcao == frente and t.visible \
		and t.position.is_equal_approx(mapa.centro_da_casa(t.get_meta("casa_patio"))) \
		and t.sprite_frames == jogo.ficha_tropa(t.get_meta("tropa")).animacoes \
		and t.animation == "parado_" + frente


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


# ---------------------------------------------------------------- testes

func _sem_quartel() -> void:
	jogo.exercito = {"soldado": 2}
	jogo.estado_mudou.emit()
	r.checar("sem quartel: nenhuma tropa no patio (mesmo com exercito)", jogo.quartel().is_empty()
		and _tropas().is_empty())
	jogo.exercito = {}


func _construir_quartel() -> bool:
	var c: Dictionary = jogo.castelo()
	c["nivel"] = 3
	c.fim_obra = jogo.agora() - 1
	jogo.recursos = {"ouro": 5000, "madeira": 5000, "pedra": 5000, "comida": 5000}
	var canto := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			if canto.x < 0 and mapa.motivo_nao_cabe("quartel", Vector2i(x, y), null, 3) == "":
				canto = Vector2i(x, y)
	r.checar("achei lugar para o quartel com patio 4x4 (teste valido)", canto.x >= 0)
	if canto.x < 0 or not mapa.construir("quartel", canto):
		r.checar("quartel construido (teste valido)", false)
		return false
	q = jogo.quartel()
	nq = _no_de(q)
	jogo.exercito = {"soldado": 1}
	jogo.estado_mudou.emit()
	r.checar("quartel recem-construido (em obra) com 1 soldado no exercito: ele aparece no patio",
		_tropas().size() == 1)
	return true


func _nivel_1_e_fila() -> void:
	var m := []
	_quartel_nivel(1, {"soldado": 4})
	r.checar("quartel 1 com 4 soldados: 4 tropas no patio 3x3, uma por casa, na ordem, paradas, viradas para longe do quartel, fora da ocupacao",
		_confere(m), str(m))
	# a fila nao aparece; quando o treino termina, a tropa aparece
	_quartel_nivel(1, {"soldado": 3})
	jogo.recursos.comida = 100
	var t: Dictionary = jogo.treinar("soldado")
	r.checar("tropa na fila (treinando) nao aparece no patio", not t.is_empty() and _tropas().size() == 3, str(_tropas().size()))
	_hora(int(t.fim))
	jogo.atualizar_treino()
	r.checar("treino terminou (pela hora): a tropa aparece no patio na hora", _tropas().size() == 4 and _confere(m), str(m))
	_hora(T0)


func _niveis_2_e_3() -> void:
	var m := []
	_quartel_nivel(2, {"soldado": 4, "arqueiro": 3})
	r.checar("quartel 2 cheio (7): 4 soldados e 3 arqueiros nas 9 casas do patio 3x3, soldados primeiro",
		_confere(m) and _tropas().size() == 7, str(m))
	_quartel_nivel(3, {"soldado": 4, "arqueiro": 3, "mago": 3})
	r.checar("quartel 3 cheio (10): soldados, arqueiros e magos nas 16 casas do patio 4x4",
		_confere(m) and _tropas().size() == 10 and mapa.casas_patio("quartel", Vector2i(q.casa[0], q.casa[1]), 3).size() == 16,
		str(m))
	jogo.mudar_modo_camera("chao")
	r.checar("no modo chao as tropas continuam la", _tropas().size() == 10 and _tropas().all(func(t): return t.is_visible_in_tree()))
	jogo.mudar_modo_camera("torre")
	r.checar("no modo torre tambem", _tropas().size() == 10 and _tropas().all(func(t): return t.is_visible_in_tree()))


func _fechado_e_reaberto() -> void:
	var m := []
	_quartel_nivel(2, {"soldado": 2, "arqueiro": 1})
	var antes: Array = mapa.tropas_patio.arranjo()
	# um treino que termina com o jogo fechado
	jogo.fila = [{"id": jogo.proximo_id, "tipo": "arqueiro", "inicio": T0, "fim": T0 + 8}]
	jogo.proximo_id += 1
	save.bloqueado = false
	save.salvar()
	_hora(T0 + 60)  # o jogo ficou fechado um minuto
	jogo.exercito = {}
	jogo.fila = []
	save.carregar()
	q = jogo.quartel()
	nq.dados = q
	nq.barra.dados = q
	mapa.atualizar_aviso_patio()
	r.checar("treino que terminou com o jogo fechado: ao abrir, a tropa ja esta no patio",
		jogo.exercito.get("arqueiro", 0) == 2 and jogo.fila.is_empty() and _tropas().size() == 4 and _confere(m), str(m))
	var depois: Array = mapa.tropas_patio.arranjo()
	r.checar("fechar e abrir: o arranjo e o mesmo (os 3 que ja estavam ficam nas mesmas casas)",
		depois.slice(0, 3) == antes and depois.size() == 4, "%s -> %s" % [antes, depois])
	_hora(T0)


func _mover_e_melhorar() -> void:
	var m := []
	_quartel_nivel(2, {"soldado": 4, "arqueiro": 3})
	var canto_antes := Vector2i(q.casa[0], q.casa[1])
	var novo := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var k := Vector2i(x, y)
			if novo.x < 0 and (absi(k.x - canto_antes.x) > 5 or absi(k.y - canto_antes.y) > 5) \
					and mapa.motivo_nao_cabe("quartel", k, nq, 3) == "":
				novo = k
	r.checar("achei outro lugar para o quartel (teste valido)", novo.x >= 0)
	if novo.x >= 0:
		mapa.mover_construcao(nq, novo)
		q = nq.dados
		r.checar("mover o quartel leva as 7 tropas para o patio novo (o exercito fica igual)",
			Vector2i(q.casa[0], q.casa[1]) == novo and _confere(m) and jogo.exercito == {"soldado": 4, "arqueiro": 3}, str(m))
	# melhoria para o nivel 3: as tropas ficam onde estao ate a obra terminar
	var antes: Array = _casas_tropas()
	jogo.recursos = {"ouro": 5000, "madeira": 5000, "pedra": 5000, "comida": 5000}
	r.checar("melhorar o quartel para o nivel 3 comecou (teste valido)", mapa.melhorar_quartel())
	q = nq.dados
	r.checar("durante a melhoria as tropas nao mudam de lugar", jogo.quartel_melhorando() and _casas_tropas() == antes
		and _confere(m), str(m))
	_hora(int(q.fim_obra))
	jogo.estado_mudou.emit()
	r.checar("melhoria pronta: as tropas passam para o patio 4x4", jogo.nivel_quartel() == 3 and _confere(m), str(m))
	_hora(T0)


func _sem_patio() -> void:
	_quartel_nivel(3, {"soldado": 4, "arqueiro": 3, "mago": 1})
	var exercito_antes: Dictionary = jogo.exercito.duplicate()
	var casa: Vector2i = mapa.casas_patio("quartel", Vector2i(q.casa[0], q.casa[1]), 3).back()
	var pedra := Sprite2D.new()
	pedra.set_meta("nome", "Pedra")
	pedra.set_meta("casa", casa)
	mapa.objetos.add_child(pedra)
	mapa.ocupacao[casa] = pedra
	mapa.atualizar_aviso_patio()
	r.checar("quartel sem espaco para o patio: nenhuma tropa aparece, o exercito fica igual e o aviso \"mova o quartel\" aparece",
		_tropas().is_empty() and jogo.exercito == exercito_antes and mapa.aviso_patio.visible)
	mapa.ocupacao.erase(casa)
	mapa.objetos.remove_child(pedra)
	pedra.free()
	mapa.atualizar_aviso_patio()
	var m := []
	r.checar("patio livre de novo: as tropas voltam", _confere(m) and _tropas().size() == 8 and not mapa.aviso_patio.visible, str(m))


## QA (correcao 1): durante a melhoria para o nivel 3, o patio 4x4 inteiro fica reservado
## nos 20 s da obra: nada se constroi nem se move para as casas que so o 4x4 usa.
func _reserva_na_melhoria() -> void:
	_quartel_nivel(2, {"soldado": 4, "arqueiro": 3})
	jogo.recursos = {"ouro": 5000, "madeira": 5000, "pedra": 5000, "comida": 5000}
	r.checar("QA reserva: a melhoria para o nivel 3 comecou (teste valido)", mapa.melhorar_quartel()
		and jogo.quartel_melhorando())
	q = nq.dados
	var canto := Vector2i(q.casa[0], q.casa[1])
	var patio3: Array = mapa.casas_patio("quartel", canto, 2)
	var extras: Array = mapa.casas_patio("quartel", canto, 3).filter(func(k): return not k in patio3)
	r.checar("QA reserva: durante a obra as 7 casas que so o 4x4 usa ja sao do patio do quartel",
		extras.size() == 7 and extras.all(func(k): return mapa.patios().get(k) == nq), str(extras))
	r.checar("QA reserva: durante a obra a reserva vale o nivel novo (3)", _reserva_ok(mapa, q, extras))
	var livre: Array = extras.filter(func(k): return mapa.motivo_casa_nao_serve(k) == mapa.MOTIVO_PATIO)
	r.checar("QA reserva: alguma casa so do 4x4 serviria se nao fosse o patio (teste valido)", not livre.is_empty())
	var madeira: int = jogo.recursos.madeira
	r.checar("QA reserva: construir uma torre numa casa so do 4x4 durante a obra nao deixa (nada cobrado)",
		extras.all(func(k): return not mapa.construir("torre_arqueiros", k)) and jogo.recursos.madeira == madeira)
	# uma torre construida longe tenta ser movida para dentro do 4x4
	var longe := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			if longe.x < 0 and mapa.motivo_nao_cabe("torre_arqueiros", Vector2i(x, y)) == "":
				longe = Vector2i(x, y)
	r.checar("QA reserva: torre construida fora do patio (teste valido)", longe.x >= 0
		and mapa.construir("torre_arqueiros", longe))
	var torre: Node2D = mapa.ocupacao.get(longe)
	if torre and not livre.is_empty():
		r.checar("QA reserva: mover uma construcao para dentro do 4x4 durante a obra nao deixa",
			not mapa.mover_construcao(torre, livre[0]) and Vector2i(torre.dados.casa[0], torre.dados.casa[1]) == longe)
		for k in mapa.ocupacao.keys():
			if mapa.ocupacao[k] == torre:
				mapa.ocupacao.erase(k)
		jogo.construcoes.erase(torre.dados)
		mapa.objetos.remove_child(torre)
		torre.free()
	r.checar("QA reserva: e as tropas continuam no 3x3 durante a obra",
		_casas_tropas().all(func(k): return k in patio3) and _tropas().size() == 7)
	# a copia que reserva so o patio do nivel em uso (3x3) durante a obra reprova
	var de := "static func nivel_do_patio(dados: Dictionary) -> int:\n	return int(dados.get(\"nivel\", 1))\n"
	# M5f2: a regra mora na camada da vila (a copia vem pela cadeia)
	var copia: GDScript = CopiaMapa.copia(CopiaMapa.BASE, de, "static func nivel_do_patio(dados: Dictionary) -> int:\n"
		+ "	return int(dados.get(\"nivel\", 1)) if Jogo.obra_pronta(dados) else maxi(1, int(dados.get(\"nivel\", 1)) - 1)\n")
	r.checar("copia quebrada (reserva so o 3x3 durante a obra): o teste da reserva REPROVA",
		copia != null and not _reserva_ok(copia, q, extras))
	_hora(int(q.fim_obra))
	jogo.estado_mudou.emit()
	_hora(T0)


## true se o patio que o mapa (ou a copia) reserva para esse quartel cobre todas as casas extras.
func _reserva_ok(script_mapa, dados: Dictionary, extras: Array) -> bool:
	var nivel: int = script_mapa.nivel_do_patio(dados)
	var reservado: Array = mapa.casas_patio("quartel", Vector2i(dados.casa[0], dados.casa[1]), nivel)
	return nivel == 3 and extras.all(func(k): return k in reservado)


## QA (correcao 2): save com quartel nivel 3 num lugar onde o 4x4 nao cabe: ao abrir, as
## tropas nao aparecem, o aviso "mova o quartel" fica e ninguem sai do exercito.
func _save_quartel_3_sem_espaco() -> void:
	var ruim := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var k := Vector2i(x, y)
			if ruim.x >= 0 or mapa.motivo_nao_cabe("quartel", k, nq, 2) != "":
				continue
			for casa in mapa.casas_patio("quartel", k, 3):
				if mapa.motivo_casa_patio(casa, nq) != "":
					ruim = k
					break
	r.checar("QA save: achei lugar onde o 3x3 cabe e o 4x4 nao (teste valido)", ruim.x >= 0)
	if ruim.x < 0:
		return
	var d: Dictionary = jogo.exportar_estado()
	for c in d.construcoes:
		if c.tipo == "quartel":
			c.casa = [ruim.x, ruim.y]
			c["nivel"] = 3
			c.fim_obra = jogo.agora() - 1
	d.exercito = {"soldado": 4, "arqueiro": 3, "mago": 3}
	d.fila = []
	d["versao"] = save.VERSAO
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	var ok: bool = save.carregar()
	# como o mapa monta as construcoes ao abrir: tira o no antigo e poe o quartel do save
	for k in mapa.ocupacao.keys():
		if mapa.ocupacao[k] == nq:
			mapa.ocupacao.erase(k)
	mapa.objetos.remove_child(nq)
	nq.free()
	q = jogo.quartel()
	nq = mapa.colocar_construcao(q)
	mapa.atualizar_aviso_patio()
	var cheio := {"soldado": 4, "arqueiro": 3, "mago": 3}
	var certo := func() -> bool:
		return _tropas().is_empty() and mapa.aviso_patio.visible and nq in mapa.quarteis_sem_patio() \
			and jogo.exercito == cheio
	r.checar("QA save: quartel 3 sem espaco para o 4x4: nenhuma tropa aparece, o aviso \"mova o quartel\" fica e o exercito continua com 10",
		ok and jogo.nivel_quartel() == 3 and certo.call(), "tropas %d aviso %s exercito %s" % [_tropas().size(),
		mapa.aviso_patio.visible, jogo.exercito])
	mapa.atualizar_aviso_patio()
	r.checar("QA save: e continua assim depois de outro estado_mudou (ninguem sai do exercito)", certo.call())
	var s := _copia("	if q == null or q in mapa.quarteis_sem_patio():\n", "	if q == null:\n")
	r.checar("copia quebrada (mostra tropas com o quartel sem patio): o teste do save REPROVA",
		s != null and not _com_copia(s, certo))
	r.checar("e o de verdade passa de novo", certo.call())


func _heroi_passa() -> void:
	_quartel_nivel(3, {"soldado": 4, "arqueiro": 3, "mago": 3})
	var casas := _casas_tropas()
	r.checar("o heroi passa pelas tropas: as casas delas continuam andaveis", casas.size() == 10
		and casas.all(func(c): return mapa.pode_andar(c) and mapa.heroi.pode_ficar(Vector2(c))))


## Ponto do mundo em cima de um pixel desenhado de alguma tropa que tambem esta em cima do
## desenho do quartel (a tropa da frente cobrindo o quartel); Vector2.INF se nao houver.
## Na grade quadrada (etapa 2) o patio fica todo abaixo do desenho do quartel: a primeira
## tropa e posta logo na frente do pe do quartel, cobrindo a parte de baixo do desenho.
func _ponto_tropa_sobre_quartel() -> Vector2:
	_chegar()
	var lista := _tropas()
	if not lista.is_empty():
		lista[0].global_position = nq.global_position + Vector2(0, 4)
	for t: AnimatedSprite2D in lista:
		var tex: Texture2D = t.sprite_frames.get_frame_texture(t.animation, t.frame)
		var img := tex.get_image()
		for py in range(0, img.get_height(), 2):
			for px in range(0, img.get_width(), 2):
				if img.get_pixel(px, py).a < 0.5:
					continue
				var p: Vector2 = t.global_position + t.offset + Vector2(px, py)
				if mapa.objeto_na_posicao(p) == nq:
					return p
	return Vector2.INF


func _toque_no_quartel() -> void:
	_quartel_nivel(3, {"soldado": 4, "arqueiro": 3, "mago": 3})
	var painel: Control = mapa.hud.painel_quartel
	var p := _ponto_tropa_sobre_quartel()
	r.checar("achei um ponto onde uma tropa cobre o desenho do quartel (teste valido)", p != Vector2.INF)
	if p == Vector2.INF:
		return
	r.checar("toque em cima da tropa que cobre o quartel ainda acha o quartel (o mover pega o quartel)",
		mapa.ocupacao.get(mapa.casa_tocada(p)) == nq and mapa.movedor.pode_mover(mapa.ocupacao.get(mapa.casa_tocada(p))))
	for modo in ["torre", "chao"]:
		jogo.mudar_modo_camera(modo)
		await r.process_frame
		painel.fechar()
		mapa._ao_tocar(p)
		r.checar("toque em cima da tropa que cobre o quartel (%s) abre o painel do quartel" % modo, painel.visible)
		painel.fechar()
	jogo.mudar_modo_camera("torre")
	# toque numa casa do patio (so tropa): nao abre nada nem quebra
	var casa: Vector2i = _casas_tropas()[-1]
	mapa._ao_tocar(mapa.centro_da_casa(casa))
	r.checar("toque numa tropa no meio do patio nao abre o painel nem seleciona tropa", not painel.visible
		and not mapa.ocupacao.has(casa))


# ---------------------------------------------------------------- copias quebradas

## Copia do tropas_patio.gd com um trecho trocado.
func _copia(de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string("res://tropas/tropas_patio.gd")
	if not de in fonte:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


## Troca o tropas_patio do mapa pela copia s, roda o teste e volta o de verdade.
func _com_copia(s: GDScript, teste: Callable) -> bool:
	var real: Node = mapa.tropas_patio
	for n in real.tropas():
		mapa.objetos.remove_child(n)
		n.free()
	real._assinatura = []
	real._lista = []
	var copia: Node = s.new()
	mapa.add_child(copia)
	mapa.tropas_patio = copia
	copia.configurar(mapa)
	var passou: bool = teste.call()
	for n in copia.tropas():
		for k in mapa.ocupacao.keys():
			if mapa.ocupacao[k] == n:
				mapa.ocupacao.erase(k)
		mapa.objetos.remove_child(n)
		n.free()
	mapa.remove_child(copia)
	copia.free()
	mapa.tropas_patio = real
	real.atualizar()
	return passou


func _copias_quebradas() -> void:
	_quartel_nivel(3, {"soldado": 4, "arqueiro": 3, "mago": 3})
	var uma_por_casa := func() -> bool:
		var m := []
		return _confere(m)
	var heroi_passa := func() -> bool:
		return _casas_tropas().all(func(c): return mapa.pode_andar(c))
	var s := _copia("		lista.append([tipos[i], casas[i]])", "		lista.append([tipos[i], casas[0]])")
	r.checar("copia quebrada (todas as tropas na mesma casa): o teste de uma por casa REPROVA",
		s != null and not _com_copia(s, uma_por_casa))
	s = _copia("	mapa.objetos.add_child(t)\n	return t\n", "	mapa.objetos.add_child(t)\n	mapa.ocupacao[casa] = t\n	return t\n")
	r.checar("copia quebrada (tropa ocupando a casa): o teste do heroi passar REPROVA",
		s != null and not _com_copia(s, heroi_passa))
	r.checar("e o de verdade passa nos dois testes", uma_por_casa.call() and heroi_passa.call())
	await r.process_frame
