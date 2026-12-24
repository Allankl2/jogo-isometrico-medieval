extends RefCounted
## Testes do lote R2: bioma (nivel de corrupcao), chao e objetos da rua, HUD da rua e
## a seta para a ponte. Chamado com a rua aberta (depois de atravessar a ponte).

const Bioma := preload("res://rua/bioma.gd")

var r
var rua: Node


func rodar(executor, jogo: Node, mapa_rua: Node) -> void:
	r = executor
	rua = mapa_rua
	_regra()
	_semente()
	_chao()
	_objetos()
	await _hud(jogo)


func _regra() -> void:
	var erros := []
	for i in 11:
		var ruido := i / 10.0
		for d in [0.0, 2.0, 4.0]:
			if Bioma.nivel_corrupcao(d, ruido) != 0:
				erros.append(["perto", d, ruido])
		for d in [16.0, 20.0, 40.0]:
			if Bioma.nivel_corrupcao(d, ruido) != 2:
				erros.append(["longe", d, ruido])
	r.checar("regra: ate 4 casas da ponte e nivel 0 e de 16 em diante e nivel 2, com qualquer ruido",
		erros.is_empty(), str(erros.slice(0, 5)))
	# t = 0.5 em 10 casas: v = 0.65 - ruido * 0.6
	r.checar("regra: no meio o ruido decide (10 casas: ruido 0 -> 2, 0.5 -> 1, 1 -> 0)",
		Bioma.nivel_corrupcao(10.0, 0.0) == 2 and Bioma.nivel_corrupcao(10.0, 0.5) == 1
		and Bioma.nivel_corrupcao(10.0, 1.0) == 0)


func _semente() -> void:
	var a := Bioma.new(rua.semente)
	var b := Bioma.new(rua.semente)
	var c := Bioma.new(rua.semente + 1)
	var iguais := true
	var diferente := false
	var bate_com_mapa := true
	for y in rua.TAMANHO:
		for x in rua.TAMANHO:
			var casa := Vector2i(x, y)
			var n: int = a.nivel(casa, rua.ORIGEM_CORRUPCAO)
			iguais = iguais and n == b.nivel(casa, rua.ORIGEM_CORRUPCAO)
			diferente = diferente or n != c.nivel(casa, rua.ORIGEM_CORRUPCAO)
			bate_com_mapa = bate_com_mapa and n == rua.nivel_em(casa)
	r.checar("mesma semente, mesmos niveis (e iguais aos do mapa)", iguais and bate_com_mapa)
	r.checar("outra semente muda a borda", diferente)
	var perto := []
	var longe := []
	var anel := {}
	for y in rua.TAMANHO:
		for x in rua.TAMANHO:
			var casa := Vector2i(x, y)
			var d := Vector2(casa).distance_to(Vector2(rua.ORIGEM_CORRUPCAO))
			var n: int = rua.nivel_em(casa)
			if d <= 4.0 and n != 0:
				perto.append(casa)
			if d >= 16.0 and n != 2:
				longe.append(casa)
			if d >= 9.0 and d <= 11.0:
				anel[n] = anel.get(n, 0) + 1
	r.checar("perto da ponte e sempre nivel 0", perto.is_empty(), str(perto.slice(0, 5)))
	r.checar("longe da ponte e nivel 2", longe.is_empty(), str(longe.slice(0, 5)))
	r.checar("borda irregular: a 9-11 casas da ponte ha mais de um nivel", anel.size() >= 2, str(anel))


func _chao() -> void:
	var chao: TileMapLayer = rua.chao
	checar_rect(chao)
	var erradas := []
	for y in rua.TAMANHO:
		for x in rua.TAMANHO:
			var casa := Vector2i(x, y)
			var n: int = rua.nivel_em(casa)
			var f := chao.get_cell_source_id(casa)
			var certo: bool
			if rua.no_fosso(casa):
				certo = f == rua.AGUA[n]
			elif rua.no_caminho(casa):
				certo = f == rua.CAMINHO[n]
			else:
				certo = f == rua.CHAO[n] or f == rua.AGUA[n]
			if not certo:
				erradas.append([casa, n, f])
	r.checar("cada casa usa o tile do seu nivel (chao, caminho, agua)", erradas.is_empty(), str(erradas.slice(0, 5)))
	var lagoa := 0
	for c in chao.get_used_cells():
		if chao.get_cell_source_id(c) in rua.AGUA and not rua.no_fosso(c):
			lagoa += 1
	r.checar("tem lagoas na rua", lagoa > 0, "%d casas" % lagoa)
	# caminho ligado da ponte ate a outra borda
	var inicio: Vector2i = rua.CASA_CHEGADA_PONTE
	var visto := {inicio: true}
	var fila := [inicio]
	var chegou := false
	while not fila.is_empty():
		var c: Vector2i = fila.pop_back()
		chegou = chegou or c.x == rua.TAMANHO - 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if rua.no_caminho(c + d) and not visto.has(c + d):
				visto[c + d] = true
				fila.append(c + d)
	r.checar("caminho sai da ponte e chega na outra borda, sem buraco", rua.no_caminho(inicio) and chegou)
	# o heroi alcanca o outro lado andando
	visto = {inicio: true}
	fila = [inicio]
	var alcancou := 0
	while not fila.is_empty():
		var c: Vector2i = fila.pop_back()
		if c.x == rua.TAMANHO - 1:
			alcancou += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if rua.pode_andar(c + d) and not visto.has(c + d):
				visto[c + d] = true
				fila.append(c + d)
	r.checar("andando, o heroi alcanca o fundo da rua", alcancou > 0)


func checar_rect(chao: TileMapLayer) -> void:
	r.checar("rua 48x48 toda pintada", chao.get_used_rect() == Rect2i(0, 0, rua.TAMANHO, rua.TAMANHO),
		str(chao.get_used_rect()))


func _objetos() -> void:
	var arvores := 0
	var pedras := 0
	var erros := []
	for o in rua.objetos.get_children():
		var nome: String = o.get_meta("nome", "")
		if nome == "":
			continue
		var casa: Vector2i = o.get_meta("casa")
		var n: int = rua.nivel_em(casa)
		var tex: Texture2D
		if nome == "Árvore":
			arvores += 1
			tex = rua.TEX_ARVORE[n][rua.variacao_objeto(rua.semente, casa, 2)]
		elif nome == "Pedra":
			pedras += 1
			tex = rua.TEX_PEDRA[n][rua.variacao_objeto(rua.semente, casa, 2)]
		else:
			continue
		if o.texture != tex:
			erros.append([casa, "textura do nivel errada"])
		if rua.no_caminho(casa) or rua.chao.get_cell_source_id(casa) in rua.AGUA:
			erros.append([casa, "no caminho ou na agua"])
		if Vector2(casa).distance_to(Vector2(rua.CASA_CHEGADA_PONTE)) <= rua.LIVRE_PERTO_DA_PONTE:
			erros.append([casa, "perto da ponte"])
		if rua.ocupacao.get(casa) != o or rua.esta_livre(casa):
			erros.append([casa, "ocupacao"])
	var no_mundo := {}
	for o in rua.mundo.objeto:
		no_mundo[o] = no_mundo.get(o, 0) + 1
	r.checar("arvores e pedras da rua: as dos dados do mundo (mais de 50 arvores e de 15 pedras)",
		arvores == no_mundo.get(rua.Dados.ARVORE, 0) and pedras == no_mundo.get(rua.Dados.PEDRA, 0)
		and arvores > 50 and pedras > 15, "%d arvores, %d pedras" % [arvores, pedras])
	r.checar("arvores e pedras com a arte do nivel, fora do caminho, da agua e da chegada",
		erros.is_empty(), str(erros.slice(0, 5)))
	var niveis := {}
	for o in rua.objetos.get_children():
		if o.get_meta("nome", "") == "Árvore":
			niveis[rua.nivel_em(o.get_meta("casa"))] = true
	r.checar("ha arvore seca e arvore roxa", niveis.has(2) and (niveis.has(0) or niveis.has(1)), str(niveis))


func _hud(jogo: Node) -> void:
	var hud: Node = rua.hud
	jogo.saque_saida = 12
	jogo.heroi.vida = 70
	jogo.marcar_mudanca()
	r.checar("HUD da rua: selo do saque com o valor, sem selo da torre",
		hud.saque.visible and hud.saque.text == "Saque: 12" and not hud.selo.visible, hud.saque.text)
	r.checar("HUD da rua: sem o nivel do castelo (so na base)", not hud.nivel_castelo.visible)
	r.checar("barra de vida mostra a vida do heroi", is_equal_approx(hud.vida.value, 70.0), str(hud.vida.value))
	jogo.saque_saida = 0
	jogo.heroi.vida = jogo.vida_maxima_heroi()
	jogo.marcar_mudanca()
	var seta: Control = rua.seta_ponte
	var heroi: Node2D = rua.heroi
	var guardado: Vector2 = heroi.pos_mapa
	await r.process_frame
	seta.atualizar()
	r.checar("perto da ponte: sem seta", seta != null and not seta.apontando)
	heroi.pos_mapa = Vector2(30, rua.LINHA_PONTE)
	heroi.position = heroi.mundo_de(heroi.pos_mapa)
	heroi.camera.reset_smoothing()
	await r.process_frame
	await r.process_frame
	seta.atualizar()
	var tela: Rect2 = seta.get_global_rect()
	r.checar("longe da ponte: seta na borda da tela, do lado da ponte", seta.apontando
		and tela.has_point(seta.ponta) and seta.ponta.x < tela.get_center().x and seta._texto.visible,
		"apontando %s em %s, tela %s, alvo %s, camera %s" % [seta.apontando, seta.ponta, tela, seta.get_viewport().get_canvas_transform() * seta.alvo_mundo, heroi.camera.get_screen_center_position()])
	r.checar("seta nao pega toque", seta.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	heroi.pos_mapa = guardado
	heroi.position = heroi.mundo_de(guardado)
	heroi.camera.reset_smoothing()
