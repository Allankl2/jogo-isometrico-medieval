extends RefCounted
## Testes do Lote D1: heroi (movimento, colisao, animacao, estado), camera do heroi,
## troca de modo da camera e joystick. Chamado por rodar_testes.gd.

const ROCHA := 3
const AGUA := 2

var r        ## o rodar_testes.gd (checar, eventos falsos, viewport)
var jogo
var mapa
var save
var heroi
var joy


func rodar(runner, j, m, s) -> void:
	r = runner
	jogo = j
	mapa = m
	save = s
	heroi = mapa.heroi
	joy = mapa.joystick
	var heroi_salvo: Dictionary = jogo.heroi.duplicate(true)
	jogo.mudar_modo_camera("chao")
	await r.process_frame

	heroi.ativo = false  # testes de conta: so passo() mexe no heroi
	_cena()
	_conversao()
	var livre := _area_livre(3)
	r.checar("achei uma area livre 7x7 para os testes (teste valido)", livre.x >= 0, "nenhuma")
	if livre.x < 0:
		return
	_velocidade(livre)
	_colisao()
	_animacao(livre)
	_estado(livre)
	# no meio do mundo, longe dos limites da camera
	_colocar(Vector2(mapa.CASA_TORRE_COMANDO + Vector2i(0, 1)))
	heroi.ativo = true
	await _cameras()
	await _modos()
	await _joystick(livre)
	await _na_frente()

	jogo.mudar_modo_camera("chao")
	jogo.heroi = heroi_salvo


# ---------------------------------------------------------------- ajudantes

## Vetor de tela que anda nessa direcao do mapa.
func _tela_de(d_mapa: Vector2) -> Vector2:
	return (heroi.mundo_de(d_mapa) - heroi.mundo_de(Vector2.ZERO)).normalized()


func _andar(entrada: Vector2, segundos: float, dt := 0.05) -> bool:
	## Anda por "segundos"; devolve false se o pe ficou em casa proibida em algum quadro.
	var sempre_ok := true
	for i in roundi(segundos / dt):
		heroi.passo(entrada, dt)
		if not heroi.pode_ficar(heroi.pos_mapa):
			sempre_ok = false
	return sempre_ok


func _colocar(p: Vector2) -> void:
	heroi.pos_mapa = p
	heroi.position = heroi.mundo_de(p)
	heroi.andando = false


## Casa com todas as casas num quadrado de "raio" livres para andar.
func _area_livre(raio: int) -> Vector2i:
	for y in range(mapa.INICIO_BASE + raio, mapa.INICIO_BASE + mapa.TAMANHO_BASE - raio):
		for x in range(mapa.INICIO_BASE + raio, mapa.INICIO_BASE + mapa.TAMANHO_BASE - raio):
			var ok := true
			for dy in range(-raio, raio + 1):
				for dx in range(-raio, raio + 1):
					if not mapa.pode_andar(Vector2i(x + dx, y + dy)):
						ok = false
						break
				if not ok:
					break
			if ok:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _perto(a: Vector2, b: Vector2, tol := 0.01) -> bool:
	return a.distance_to(b) <= tol


# ---------------------------------------------------------------- testes

func _cena() -> void:
	r.checar("heroi existe dentro de Objetos (y_sort)", heroi != null and heroi.get_parent() == mapa.objetos)
	var inicio: Vector2i = mapa.CASA_TORRE_COMANDO + Vector2i(-1, 1)
	r.checar("heroi comeca na casa na diagonal da torre de comando", mapa.casa_da_posicao(heroi.position) == inicio,
		"esta em %s" % mapa.casa_da_posicao(heroi.position))
	var sp: AnimatedSprite2D = heroi.sprite
	r.checar("sprite do heroi pisa no tile (centered = false, offset = -pe 32,55 do quadro 64x64)",
		not sp.centered and sp.offset == Vector2(-32, -55), "offset %s" % sp.offset)
	var anims := ["parado", "correndo", "ataque", "morrer"]
	var faltando := []
	for a in anims:
		for d in ["direita", "baixo", "cima", "esquerda"]:
			if not sp.sprite_frames.has_animation("%s_%s" % [a, d]):
				faltando.append("%s_%s" % [a, d])
	r.checar("animacoes parado_, correndo_, ataque_ e morrer_ nas 4 direcoes retas", faltando.is_empty(), str(faltando))
	var erros := []
	for p in [Vector2(10, 20), Vector2(10.3, 20.4), Vector2(33.6, 31.2), Vector2(0.2, 63.4)]:
		if mapa.casa_da_posicao(heroi.mundo_de(p)) != heroi.casa_de(p):
			erros.append("%s -> mapa %s, heroi %s" % [p, mapa.casa_da_posicao(heroi.mundo_de(p)), heroi.casa_de(p)])
	r.checar("conta de casas do heroi bate com a do mapa", erros.is_empty(), str(erros))
	r.checar("pode_andar: fosso bloqueia o heroi, a ponte deixa passar",
		not mapa.pode_andar(Vector2i(mapa.ULTIMA_CASA, mapa.LINHA_PONTE + 2))
		and mapa.pode_andar(mapa.CASA_SAIDA_PONTE))


func _casa_do_tipo(tipo: int) -> Vector2i:
	for c in mapa.chao.get_used_cells():
		if mapa.chao.get_cell_source_id(c) == tipo:
			return c
	return Vector2i(-1, -1)


func _conversao() -> void:
	var ex := _tela_de(Vector2(1, 0))
	r.checar("joystick no sentido do eixo x do mapa anda so no eixo x",
		_perto(heroi.direcao_mapa(ex), Vector2(1, 0)), str(heroi.direcao_mapa(ex)))
	# grade quadrada (lote 3 da etapa 2): a tela e o mapa andam juntos
	r.checar("joystick para a direita da tela anda reto no mapa (x+)",
		_perto(heroi.direcao_mapa(Vector2(1, 0)), Vector2(1, 0), 0.001), str(heroi.direcao_mapa(Vector2(1, 0))))
	r.checar("joystick para cima da tela anda reto no mapa (y-)",
		_perto(heroi.direcao_mapa(Vector2(0, -1)), Vector2(0, -1), 0.001),
		str(heroi.direcao_mapa(Vector2(0, -1))))
	r.checar("meio joystick = meia forca", is_equal_approx(heroi.direcao_mapa(Vector2(0.5, 0)).length(), 0.5))
	r.checar("entrada maior que 1 fica em 1", is_equal_approx(heroi.direcao_mapa(Vector2(3, 4)).length(), 1.0))
	r.checar("joystick parado nao anda", heroi.direcao_mapa(Vector2.ZERO) == Vector2.ZERO)


func _velocidade(livre: Vector2i) -> void:
	var v: float = heroi.velocidade
	r.checar("velocidade padrao 1,7 casa/s (decisao do Allan, etapa 2)", is_equal_approx(v, 1.7), str(v))
	for caso in [["eixo do mapa", _tela_de(Vector2(1, 0))], ["direita da tela", Vector2(1, 0)],
			["cima da tela", Vector2(0, -1)]]:
		_colocar(Vector2(livre))
		_andar(caso[1], 1.0, 0.1)
		var andou: float = (heroi.pos_mapa - Vector2(livre)).length()
		r.checar("1 s andando (%s) = %s casas no chao" % [caso[0], v], absf(andou - v) < 0.01, "andou %s" % andou)
	_colocar(Vector2(livre))
	_andar(Vector2(0.5, 0), 1.0, 0.1)
	var meia: float = (heroi.pos_mapa - Vector2(livre)).length()
	r.checar("meio joystick anda metade", absf(meia - v / 2.0) < 0.01, "andou %s" % meia)


func _colisao() -> void:
	# castelo 4x4: ocupa 30..33, mas so as 2 fileiras da frente (y 32 e 33) barram o passo;
	# o heroi vem de x = 34 indo para x menor, na fileira y = 32
	var inicio := Vector2(mapa.CENTRO_BASE + 2, mapa.CENTRO_BASE)
	_colocar(inicio)
	r.checar("casa ao lado do castelo esta livre (teste valido)", heroi.pode_ficar(inicio))
	var ok := _andar(_tela_de(Vector2(-1, 0)), 2.0)
	r.checar("indo contra o castelo, o pe nunca entra numa casa ocupada", ok)
	r.checar("para encostado no castelo", heroi.pos_mapa.x >= mapa.CENTRO_BASE + 1.75 - 0.001
		and heroi.pos_mapa.x < mapa.CENTRO_BASE + 1.9, "x = %s" % heroi.pos_mapa.x)

	# escorregar: empurra na diagonal contra a parede do castelo -> anda no outro eixo
	_colocar(inicio)
	ok = _andar(_tela_de(Vector2(-1, 0.4)), 0.5)
	r.checar("na diagonal contra o castelo, escorrega pela parede", ok
		and heroi.pos_mapa.y > inicio.y + 0.3 and heroi.pos_mapa.x >= mapa.CENTRO_BASE + 1.75 - 0.001,
		"pos %s" % heroi.pos_mapa)

	# agua: acha uma casa livre ao lado e empurra para dentro
	for tipo in [[AGUA, "agua"]]:
		var achou := false
		for c in mapa.chao.get_used_cells():
			if mapa.chao.get_cell_source_id(c) != tipo[0]:
				continue
			for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var vizinha: Vector2i = c + dir
				if mapa.dentro_do_mapa(vizinha) and heroi.pode_ficar(Vector2(vizinha)):
					_colocar(Vector2(vizinha))
					ok = _andar(_tela_de(Vector2(-dir)), 2.0)
					r.checar("o heroi nao entra na %s" % tipo[1], ok and heroi.casa_de(heroi.pos_mapa) != c,
						"de %s para %s, parou em %s" % [vizinha, c, heroi.pos_mapa])
					achou = true
					break
			if achou:
				break
		r.checar("achei %s com casa livre ao lado (teste valido)" % tipo[1], achou)

	# ponte: entra pela divisa, mas nao cai no fosso pelos lados
	# (a troca de cena fica desligada aqui; e testada de verdade em PONTE E RUA)
	mapa._saindo = true
	var ponte: Vector2i = mapa.CASAS_PONTE[0]
	_colocar(Vector2(mapa.CASA_CHEGADA_PONTE))
	ok = _andar(_tela_de(Vector2(1, 0)), 0.5)
	r.checar("da divisa o heroi entra na ponte", ok and heroi.casa_de(heroi.pos_mapa) in mapa.CASAS_PONTE,
		"pos %s" % heroi.pos_mapa)
	for lado in [Vector2(0, 1), Vector2(0, -1)]:
		_colocar(Vector2(ponte))
		ok = _andar(_tela_de(lado), 1.0)
		r.checar("na ponte, andando para o lado %s nao cai na agua" % lado, ok
			and heroi.casa_de(heroi.pos_mapa) in mapa.CASAS_PONTE, "pos %s" % heroi.pos_mapa)
	mapa._saindo = false


func _animacao(livre: Vector2i) -> void:
	# direcao reta (etapa 2) com a arte de cima da mesma direcao (lote 4); a corrida passa os
	# quadros pelo chao andado (o sprite fica pausado e o heroi troca o quadro)
	for caso in [[Vector2(1, 0), "direita", "direita"], [Vector2(-1, 0), "esquerda", "esquerda"],
			[Vector2(0, 1), "baixo", "baixo"], [Vector2(0, -1), "cima", "cima"]]:
		_colocar(Vector2(livre))
		heroi.passo(_tela_de(caso[0]), 0.05)
		var nome: String = "correndo_" + caso[2]
		r.checar("andando no mapa %s: direcao %s, animacao %s" % [caso[0], caso[1], nome],
			heroi.direcao == caso[1] and heroi.sprite.animation == nome,
			"%s %s" % [heroi.direcao, heroi.sprite.animation])
		heroi.passo(Vector2.ZERO, 0.05)
		r.checar("parou: animacao parado_" + caso[2], heroi.sprite.animation == "parado_" + caso[2],
			str(heroi.sprite.animation))


func _estado(livre: Vector2i) -> void:
	_colocar(Vector2(livre))
	heroi.passo(Vector2.ZERO, 0.05)
	save.salvar()  # comeca sem nada pendente
	var gravacoes: int = save.gravacoes
	_andar(_tela_de(Vector2(1, 0)), 1.0, 0.1)
	var casa: Vector2i = heroi.casa_de(heroi.pos_mapa)
	var pos: Dictionary = jogo.posicao_heroi("base")
	r.checar("Jogo guarda a casa do heroi na base", Vector2i(pos.casa[0], pos.casa[1]) == casa
		and casa != livre, "Jogo %s, heroi %s" % [pos, casa])
	r.checar("andar marca mudanca mas nao grava na hora", save.tem_mudanca() and save.gravacoes == gravacoes,
		"pendente %s, gravacoes %d -> %d" % [save.tem_mudanca(), gravacoes, save.gravacoes])
	heroi.passo(_tela_de(Vector2(0, 1)), 0.01)
	heroi.passo(Vector2.ZERO, 0.01)
	r.checar("ao parar guarda a direcao", jogo.posicao_heroi("base").direcao == "baixo", str(jogo.heroi))
	save.salvar()
	var antes: int = save.gravacoes
	for i in 20:
		heroi.passo(Vector2.ZERO, 0.05)
	r.checar("heroi parado nao marca mudanca", not save.tem_mudanca() and save.gravacoes == antes)


func _cameras() -> void:
	var cam: Camera2D = mapa.camera
	var hc: Camera2D = heroi.camera
	r.checar("modo chao: camera do heroi e a atual", hc.is_current() and not cam.is_current())
	r.checar("camera do heroi com zoom 2 (decisao do Allan, etapa 2)", hc.zoom == Vector2(2, 2), str(hc.zoom))
	r.checar("camera do heroi suaviza o movimento", hc.position_smoothing_enabled)
	r.checar("camera da torre presa no modo chao", not cam.livre)
	hc.reset_smoothing()
	hc.force_update_scroll()
	await r.process_frame
	var tela: Vector2 = r._tela()
	var na_tela: Vector2 = r.vp.get_canvas_transform() * heroi.global_position
	r.checar("camera do heroi deixa ele no meio da tela", na_tela.distance_to(tela / 2.0) < 1.5,
		"heroi na tela em %s" % na_tela)
	heroi.passo(_tela_de(Vector2(1, 0)), 0.2)
	r.checar("camera do heroi anda junto com ele", hc.global_position.is_equal_approx(heroi.global_position))

	# camera da torre nao mexe no modo chao
	var pos: Vector2 = cam.position
	var zoom: Vector2 = cam.zoom
	var direita := Vector2(tela.x * 0.8, tela.y * 0.5)
	await r._clique(direita, 80)
	r._rodinha(true, direita)
	r._rodinha(true, direita)
	await r._esperar(0.4)
	r.checar("modo chao: arrastar e rodinha nao mexem na camera da torre",
		cam.position == pos and cam.zoom == zoom, "pos %s -> %s, zoom %s -> %s" % [pos, cam.position, zoom, cam.zoom])

	# toque com o mouse continua selecionando a casa certa
	hc.reset_smoothing()
	hc.force_update_scroll()
	await r.process_frame
	var mundo: Vector2 = r.vp.get_canvas_transform().affine_inverse() * direita
	await r._clique(direita, 0)
	var sel: Sprite2D = mapa.selecao
	r.checar("modo chao: clique seleciona a casa embaixo do ponteiro",
		sel.visible and sel.global_position.is_equal_approx(mapa.centro_da_casa(mapa.casa_tocada(mundo))),
		"selecionou %s, esperado %s" % [mapa.casa_da_posicao(sel.global_position), mapa.casa_tocada(mundo)])


func _modos() -> void:
	var cam: Camera2D = mapa.camera
	var sinais := []
	var guardar := func(m): sinais.append(m)
	jogo.modo_camera_mudou.connect(guardar)
	save.salvar()
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	r.checar("modo torre: camera da torre atual e livre", cam.is_current() and cam.livre)
	r.checar("modo torre: heroi e joystick parados", not heroi.ativo and not joy.ativo)
	r.checar("trocar de modo avisa o Save (sem gravar na hora)", save.tem_mudanca())
	jogo.mudar_modo_camera("torre")
	jogo.mudar_modo_camera("voar")
	r.checar("modo igual ou invalido nao muda nada", sinais == ["torre"] and jogo.modo_camera == "torre",
		"sinais %s, modo %s" % [sinais, jogo.modo_camera])
	jogo.mudar_modo_camera("chao")
	await r.process_frame
	r.checar("de volta ao chao: camera do heroi atual, heroi e joystick ativos",
		heroi.camera.is_current() and heroi.ativo and joy.ativo and not cam.livre)
	jogo.modo_camera_mudou.disconnect(guardar)


func _joystick(livre: Vector2i) -> void:
	var tela: Vector2 = r._tela()
	var cam: Camera2D = mapa.camera
	var esq := Vector2(tela.x * 0.2, tela.y * 0.6)
	var dir := Vector2(tela.x * 0.8, tela.y * 0.5)
	var rapidos := []
	var mundo := []
	var g1 := func(p): rapidos.append(p)
	var g2 := func(p): mundo.append(p)
	joy.toque_rapido.connect(g1)
	cam.toque_no_mundo.connect(g2)

	r._dedo(0, esq, true)
	r.checar("dedo na metade esquerda liga o joystick", joy.em_uso())
	r._arrastar_dedo(0, esq, esq + Vector2(56, 0))
	r.checar("arrastar o raio todo = vetor 1 para a direita", _perto(joy.vetor, Vector2(1, 0), 0.001), str(joy.vetor))
	r._arrastar_dedo(0, esq, esq + Vector2(150, 0))
	r.checar("arrastar alem do raio fica em 1", is_equal_approx(joy.vetor.length(), 1.0), str(joy.vetor))
	r._arrastar_dedo(0, esq, esq + Vector2(5, 0))
	r.checar("dentro da zona morta (15%) = parado", joy.vetor == Vector2.ZERO, str(joy.vetor))
	r._arrastar_dedo(0, esq, esq + Vector2(0, -28))
	r.checar("meio raio para cima = forca 0.41 para cima (sem a zona morta)",
		_perto(joy.vetor, Vector2(0, -(0.5 - 0.15) / 0.85), 0.001), str(joy.vetor))

	# o heroi anda com o joystick
	_colocar(Vector2(livre))
	r._arrastar_dedo(0, esq, esq + Vector2(56, 0))
	await r._esperar(0.25)
	r.checar("heroi anda com o joystick", heroi.pos_mapa.distance_to(Vector2(livre)) > 0.2
		and heroi.sprite.animation.begins_with("correndo_"), "pos %s" % heroi.pos_mapa)
	r._dedo(0, esq + Vector2(56, 0), false)
	await r.process_frame
	await r.process_frame  # o _process do heroi roda depois do sinal process_frame
	r.checar("soltar desliga o joystick e o heroi para", not joy.em_uso() and joy.vetor == Vector2.ZERO
		and heroi.sprite.animation.begins_with("parado_"))
	r.checar("arrastar e soltar nao e toque", rapidos.is_empty() and mundo.is_empty(),
		"rapidos %d, mundo %d" % [rapidos.size(), mundo.size()])

	# toque rapido na metade esquerda vira toque no mundo
	r._dedo(0, esq, true)
	r._dedo(0, esq, false)
	# a casa e calculada no instante do toque: depois de andar a camera do heroi ainda
	# desliza (suavizacao) e um quadro depois o mesmo ponto da tela ja e outra casa
	var w: Vector2 = cam.tela_para_mundo(esq)
	await r.process_frame
	r.checar("toque rapido na esquerda vira toque no mundo (1 vez, sem passar pela camera)",
		rapidos.size() == 1 and mundo.is_empty(), "rapidos %d, camera %d" % [rapidos.size(), mundo.size()])
	var sel: Sprite2D = mapa.selecao
	r.checar("toque rapido seleciona a casa embaixo do dedo",
		sel.visible and sel.global_position.is_equal_approx(mapa.centro_da_casa(mapa.casa_tocada(w))),
		"visivel %s, casa %s, dentro %s, sel %s, heroi %s" % [sel.visible, mapa.casa_tocada(w),
		mapa.dentro_do_mapa(mapa.casa_tocada(w)), sel.global_position, heroi.pos_mapa])

	# segurar parado nao e toque
	rapidos.clear()
	r._dedo(0, esq, true)
	# espera pelo relogio real: um timer do jogo pode acabar cedo depois de um quadro lento
	var inicio := Time.get_ticks_msec()
	while Time.get_ticks_msec() - inicio < 350:
		await r.process_frame
	r._dedo(0, esq, false)
	r.checar("segurar o dedo parado (0.35 s) nao vira toque", rapidos.is_empty())

	# metade direita: e da camera (toque), nao do joystick
	r._dedo(0, dir, true)
	r.checar("dedo na metade direita nao liga o joystick", not joy.em_uso())
	r._dedo(0, dir, false)
	await r.process_frame
	r.checar("toque na metade direita chega na camera", mundo.size() == 1, "emitiu %d" % mundo.size())

	# HUD
	var topo: Control = mapa.get_node("HUD/Raiz/Topo")
	var no_topo := Vector2(tela.x * 0.2, topo.get_global_rect().get_center().y)
	r._dedo(0, no_topo, true)
	r.checar("dedo na barra de cima nao liga o joystick", topo.get_global_rect().has_point(no_topo)
		and not joy.em_uso())
	r._dedo(0, no_topo, false)

	# segundo dedo nao rouba o joystick
	r._dedo(0, esq, true)
	r._dedo(1, esq + Vector2(30, 30), true)
	r._arrastar_dedo(1, esq + Vector2(30, 30), esq + Vector2(90, 30))
	r.checar("segundo dedo nao mexe no joystick", joy.em_uso() and joy.vetor == Vector2.ZERO, str(joy.vetor))
	r._dedo(1, esq + Vector2(90, 30), false)
	r.checar("soltar o segundo dedo mantem o primeiro", joy.em_uso())
	r._dedo(0, esq, false)

	# joystick andando + segundo dedo arrastando no mapa (metade direita): o joystick segue
	# so o primeiro dedo, e soltar o segundo nao atrapalha
	r._dedo(0, esq, true)
	r._arrastar_dedo(0, esq, esq + Vector2(40, 0))
	var vetor_antes: Vector2 = joy.vetor
	r._dedo(1, dir, true)
	r._arrastar_dedo(1, dir, dir + Vector2(-80, 50))
	r.checar("joystick andando + segundo dedo arrastando no mapa: o joystick nao muda",
		joy.em_uso() and vetor_antes.x > 0.0 and joy.vetor == vetor_antes, "%s -> %s" % [vetor_antes, joy.vetor])
	r._dedo(1, dir + Vector2(-80, 50), false)
	r._arrastar_dedo(0, esq + Vector2(40, 0), esq + Vector2(0, 40))
	r.checar("soltou o segundo dedo: o primeiro continua mandando no joystick",
		joy.em_uso() and joy.vetor.y > 0.0 and absf(joy.vetor.x) < 0.01, str(joy.vetor))
	r._dedo(0, esq + Vector2(0, 40), false)

	# modo torre: joystick desligado, o toque vai para a camera
	jogo.mudar_modo_camera("torre")
	mundo.clear()
	rapidos.clear()
	r._dedo(0, esq, true)
	r.checar("modo torre: dedo na esquerda nao liga o joystick", not joy.em_uso())
	r._dedo(0, esq, false)
	await r.process_frame
	r.checar("modo torre: toque na esquerda vai para a camera", mundo.size() == 1 and rapidos.is_empty(),
		"camera %d, rapidos %d" % [mundo.size(), rapidos.size()])
	jogo.mudar_modo_camera("chao")

	joy.toque_rapido.disconnect(g1)
	cam.toque_no_mundo.disconnect(g2)


## Lote C (3): arvore, pedra ou construcao desenhada na frente do heroi e cobrindo ele fica
## meio transparente; atras dele, longe dele ou no modo torre fica normal. So a cor muda:
## nada no Jogo, no mapa (ocupacao) nem no save.
func _na_frente() -> void:
	jogo.mudar_modo_camera("chao")
	await r.process_frame
	heroi.ativo = false
	var alfa: float = mapa.ALFA_NA_FRENTE
	var arvore: Sprite2D = null
	var atras := Vector2i.ZERO
	for n in mapa.objetos.get_children():
		if n is Sprite2D and n.get_meta("nome", "") == "Árvore":
			var c: Vector2i = n.get_meta("casa")
			# grade quadrada: atras = a casa logo acima na tela, na frente = logo abaixo
			if mapa.pode_andar(c + Vector2i.UP) and mapa.pode_andar(c + Vector2i.DOWN):
				arvore = n
				atras = c + Vector2i.UP
				break
	r.checar("achei uma arvore com casa livre atras e na frente (teste valido)", arvore != null)
	if arvore == null:
		return
	var construcoes_antes: Array = jogo.construcoes.duplicate(true)
	var ocupacao_antes: Dictionary = mapa.ocupacao.duplicate()
	var gravacoes: int = save.gravacoes
	var mudancas := [0]
	var contar := func(): mudancas[0] += 1
	jogo.estado_mudou.connect(contar)

	_colocar(Vector2(atras))
	mapa.atualizar_na_frente()
	r.checar("heroi atras da arvore: a arvore fica meio transparente",
		is_equal_approx(arvore.modulate.a, alfa) and arvore in mapa.objetos_na_frente_do_heroi(), str(arvore.modulate))
	await r.process_frame
	r.checar("a cada quadro continua transparente enquanto o heroi esta atras", is_equal_approx(arvore.modulate.a, alfa))
	_colocar(Vector2(arvore.get_meta("casa") + Vector2i.DOWN))
	mapa.atualizar_na_frente()
	r.checar("heroi na frente da arvore: a arvore volta ao normal", is_equal_approx(arvore.modulate.a, 1.0))
	_colocar(Vector2(atras))
	mapa.atualizar_na_frente()
	var cobrem: Array = mapa.objetos_na_frente_do_heroi()
	var normais := true
	for o in mapa.objetos.get_children():
		if o is Sprite2D and o.has_meta("casa") and not o in cobrem and not is_equal_approx(o.modulate.a, 1.0):
			normais = false
	r.checar("so o que cobre o heroi fica transparente (os outros objetos ficam normais)", normais)

	# construcao: a torre de comando (alta: passa 77 px da casa), com o heroi logo atras dela
	var torre: Sprite2D = mapa.get_node("Objetos/TorreComando")
	var atras_torre: Vector2i = mapa.CASA_TORRE_COMANDO + Vector2i.UP
	if mapa.pode_andar(atras_torre):
		_colocar(Vector2(atras_torre))
		mapa.atualizar_na_frente()
		r.checar("heroi atras da torre de comando: a torre fica meio transparente (a obra continua no self_modulate)",
			is_equal_approx(torre.modulate.a, alfa) and is_equal_approx(torre.self_modulate.a, 1.0))
	else:
		r.checar("casa atras da torre livre (teste valido)", false, str(atras_torre))

	jogo.estado_mudou.disconnect(contar)
	r.checar("transparencia nao muda o Jogo, a ocupacao nem o save (nao grava, nao marca mudanca)",
		jogo.construcoes == construcoes_antes and mapa.ocupacao == ocupacao_antes and save.gravacoes == gravacoes
		and mudancas[0] == 0, "gravacoes %d -> %d, mudancas %d" % [gravacoes, save.gravacoes, mudancas[0]])

	# modo torre: heroi escondido, nada transparente
	_colocar(Vector2(atras))
	mapa.atualizar_na_frente()
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	r.checar("modo torre: a arvore e a torre voltam ao normal", is_equal_approx(arvore.modulate.a, 1.0)
		and is_equal_approx(torre.modulate.a, 1.0) and mapa.objetos_na_frente_do_heroi().is_empty())
	jogo.mudar_modo_camera("chao")
	await r.process_frame
	r.checar("de volta ao chao (heroi ainda atras): a arvore fica transparente de novo",
		is_equal_approx(arvore.modulate.a, alfa))

	# P4: o heroi novo nasce ao lado da torre sem nada (arvore, pedra, torre) cobrindo ele
	var casa_nova: Array = jogo.novo_estado_heroi().posicoes.base.casa
	_colocar(Vector2(casa_nova[0], casa_nova[1]))
	var na_frente: Array = mapa.objetos_na_frente_do_heroi()
	r.checar("heroi novo nasce visivel ao lado da torre (nada desenhado na frente dele)",
		na_frente.is_empty() and Vector2i(casa_nova[0], casa_nova[1]) == mapa.casa_inicial_heroi()
		and mapa.pode_andar(mapa.casa_inicial_heroi()),
		str(na_frente.map(func(o): return "%s %s" % [o.get_meta("nome", o.name), o.get_meta("casa")])))

	await _so_o_corpo_conta()
	_colocar(Vector2(arvore.get_meta("casa") + Vector2i.DOWN))
	mapa.atualizar_na_frente()


## QA (etapa 2, lote 4): o quadro do heroi de cima tem 64x64 e quase tudo e vazio. Para a
## transparencia so conta o corpo pintado: algo na frente cobrindo so o vazio do quadro fica
## normal; cobrindo o corpo fica transparente. Com o heroi parado olhando para a direita, o
## corpo (quadro 0) vai de x -16 a 17 e y -38 a 1 a partir do pe.
func _so_o_corpo_conta() -> void:
	var casa: Array = jogo.novo_estado_heroi().posicoes.base.casa
	_colocar(Vector2(casa[0], casa[1]))
	heroi.direcao = "direita"
	heroi.passo(Vector2.ZERO, 0.0)
	heroi.sprite.play("parado_direita")
	heroi.sprite.pause()
	heroi.sprite.frame = 0
	var vazio := _objeto_falso(Rect2(-30, -50, 16, 14))  # canto de cima e da esquerda do quadro
	var corpo := _objeto_falso(Rect2(-6, -32, 12, 24))   # meio do corpo
	var cobrem: Array = mapa.objetos_na_frente_do_heroi()
	r.checar("QA: o que cobre so o vazio do quadro 64x64 fica normal; o que cobre o corpo fica transparente",
		not vazio in cobrem and corpo in cobrem, "vazio %s, corpo %s" % [vazio in cobrem, corpo in cobrem])
	r.checar("os pontos conferidos ficam todos no corpo pintado", _pontos_fora_do_corpo(mapa) == 0,
		str(_pontos_fora_do_corpo(mapa)))
	var fonte := FileAccess.get_file_as_string("res://mundo/mapa_iso.gd")
	var quadro_todo := GDScript.new()
	quadro_todo.source_code = fonte.replace("	var corpo := parte_pintada(tex)\n	var lista := []", "	var corpo := Rect2(Vector2.ZERO, tex.get_size())\n	var lista := []") \
		.replace("			if img == null or _pintado(img, p):", "			if true:")
	r.checar("copia quebrada (pontos no quadro inteiro de 64x64, vazio incluido): o teste REPROVA",
		quadro_todo.source_code != fonte and quadro_todo.reload() == OK and _pontos_fora_do_corpo(quadro_todo) > 0)
	# C3 (correcao anotada pelo qa): so contam os pontos que caem num pixel pintado
	r.checar("C3: os pontos conferidos caem todos em pixel pintado do quadro (o vazio entre os bracos nao conta)",
		_pontos_em_vazio(mapa) == 0, str(_pontos_em_vazio(mapa)))
	var sem_filtro := GDScript.new()
	sem_filtro.source_code = fonte.replace("			if img == null or _pintado(img, p):", "			if true:")
	r.checar("copia quebrada (grade sem conferir o pixel): algum ponto cairia no vazio, o teste REPROVA",
		sem_filtro.source_code != fonte and sem_filtro.reload() == OK and _pontos_em_vazio(sem_filtro) > 0)
	for o in [vazio, corpo]:
		mapa.objetos.remove_child(o)
		o.free()
	mapa.atualizar_na_frente()
	heroi.sprite.play()


## Objeto opaco na frente do heroi (mais abaixo na tela), cobrindo o retangulo dado (px a
## partir do pe do heroi).
func _objeto_falso(ret: Rect2) -> Sprite2D:
	var img := Image.create(int(ret.size.x), int(ret.size.y), false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.centered = false
	s.set_meta("casa", Vector2i(-50, -50))
	s.set_meta("nome", "teste")
	mapa.objetos.add_child(s)
	s.global_position = heroi.global_position + Vector2(ret.position.x, 2)
	s.offset = Vector2(0, ret.position.y - 2)
	return s


## Quantos pontos do corpo (pela funcao do script dado) caem num pixel vazio do quadro, em
## todos os quadros de todas as animacoes do heroi.
func _pontos_em_vazio(script) -> int:
	var sp: AnimatedSprite2D = heroi.sprite
	var anim := sp.animation
	var quadro := sp.frame
	var vazio := 0
	for a in sp.sprite_frames.get_animation_names():
		sp.animation = a
		for f in sp.sprite_frames.get_frame_count(a):
			sp.frame = f
			var img := sp.sprite_frames.get_frame_texture(a, f).get_image()
			for p in script.pontos_do_corpo(sp, {}):
				var k := Vector2i(sp.to_local(p) - sp.offset)
				if not Rect2i(Vector2i.ZERO, img.get_size()).has_point(k) or img.get_pixelv(k).a <= 0.5:
					vazio += 1
	sp.animation = anim
	sp.frame = quadro
	return vazio


## Quantos pontos do corpo (pela funcao do script dado) caem fora da parte pintada do quadro.
func _pontos_fora_do_corpo(script) -> int:
	var sp: AnimatedSprite2D = heroi.sprite
	var tex: Texture2D = sp.sprite_frames.get_frame_texture(sp.animation, sp.frame)
	var pintado: Rect2 = mapa.parte_pintada(tex)
	var fora := 0
	for p in script.pontos_do_corpo(sp, {}):
		if not pintado.grow(0.5).has_point(sp.to_local(p) - sp.offset):
			fora += 1
	return fora
