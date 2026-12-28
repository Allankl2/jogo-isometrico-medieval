extends RefCounted
## Testes do Lote D2: botao "Subir na torre" (distancia), troca de modo pelos botoes
## (com gravacao na hora), camera da torre ao subir, HUD de cada modo, aviso de ataque,
## recursos na hora e contador de desempenho; botoes da base com area de toque de 80 px.
## Chamado por rodar_testes.gd.

const UiCabe := preload("res://testes/ui_cabe.gd")

var r
var jogo
var mapa
var save
var hud
var heroi
var cam


func rodar(runner, j, m, s) -> void:
	r = runner
	jogo = j
	mapa = m
	save = s
	hud = mapa.hud
	heroi = mapa.heroi
	cam = mapa.camera
	var heroi_salvo: Dictionary = jogo.heroi.duplicate(true)
	jogo.mudar_modo_camera("chao")
	heroi.ativo = false  # so o teste mexe no heroi

	await _distancia()
	await r.checar_hud_bloqueia("modo chao")
	_hud_chao()
	await _subir_descer()
	await _carregar_na_torre()
	_aviso_e_recursos()
	await _desempenho()
	await _botoes_de_polegar()

	jogo.mudar_modo_camera("chao")
	_colocar(Vector2(mapa.CASA_TORRE_COMANDO + Vector2i(0, 1)))
	heroi.ativo = true
	jogo.heroi = heroi_salvo


func _colocar(p: Vector2) -> void:
	heroi.pos_mapa = p
	heroi.position = heroi.mundo_de(p)


## Cor igual com a tolerancia do arquivo .tscn (guarda 3 casas decimais).
func _mesma_cor(a: Color, hex: String) -> bool:
	var b := Color(hex)
	return absf(a.r - b.r) < 0.002 and absf(a.g - b.g) < 0.002 and absf(a.b - b.b) < 0.002 and absf(a.a - b.a) < 0.002


func _quadros(n := 2) -> void:
	for i in n:
		await r.process_frame


func _distancia() -> void:
	var torre := Vector2(mapa.CASA_TORRE_COMANDO)
	r.checar("distancia para subir na torre = 1.5 casas (provisoria)",
		is_equal_approx(mapa.DISTANCIA_SUBIR_TORRE, 1.5), str(mapa.DISTANCIA_SUBIR_TORRE))
	var casos := [
		[torre + Vector2(0, 1), true, "na casa ao lado"],
		[torre + Vector2(0, 1.5), true, "a 1.5 casa"],
		[torre + Vector2(0, 1.6), false, "a 1.6 casa"],
		[torre + Vector2(-4, 3), false, "longe"],
		[torre + Vector2(1, 1), true, "na diagonal (1.41 casa)"],
	]
	for c in casos:
		_colocar(c[0])
		await _quadros()
		r.checar("botao Subir na torre %s: %s" % ["aparece" if c[1] else "some", c[2]],
			hud.subir.visible == c[1], "visivel %s" % hud.subir.visible)
	_colocar(torre + Vector2(0, 1))
	await _quadros()


func _hud_chao() -> void:
	r.checar("modo chao: retrato e barra de vida do heroi", hud.heroi_info.visible
		and hud.get_node("Raiz/Topo/Linha/Heroi/Retrato").texture != null)
	var vida: ProgressBar = hud.get_node("Raiz/Topo/Linha/Heroi/Vida")
	var cheia: StyleBoxFlat = vida.get_theme_stylebox("fill")
	r.checar("barra de vida verde #5FBF5A e cheia", _mesma_cor(cheia.bg_color, "5fbf5a")
		and is_equal_approx(vida.value, vida.max_value), "cor %s valor %s" % [cheia.bg_color, vida.value])
	r.checar("modo chao: Tropas e Atacar a mostra, Construir e Descer escondidos, sem selo",
		hud.tropas.visible and hud.atacar.visible and not hud.construir.visible
		and not hud.descer.visible and not hud.selo.visible)
	var cor: Color = hud.subir.get_theme_color("font_color")
	var fundo: StyleBoxFlat = hud.subir.get_theme_stylebox("normal")
	r.checar("botao Subir dourado #F2C14E, texto #3B2A20, contorno #1E140F",
		_mesma_cor(fundo.bg_color, "f2c14e") and _mesma_cor(cor, "3b2a20")
		and _mesma_cor(fundo.border_color, "1e140f"))


func _subir_descer() -> void:
	# mexe na camera da torre antes, para ver que ela recomeca no centro com zoom 1
	cam.position += Vector2(300, 120)
	cam.zoom = Vector2(2, 2)
	save.salvar()
	var gravacoes: int = save.gravacoes
	await r._clique(hud.subir.get_global_rect().get_center(), 0)
	r.checar("clicar em Subir na torre troca para o modo torre", jogo.modo_camera == "torre", jogo.modo_camera)
	r.checar("subir grava na hora", save.gravacoes == gravacoes + 1 and not save.tem_mudanca(),
		"gravacoes %d -> %d" % [gravacoes, save.gravacoes])
	r.checar("modo torre: heroi escondido, joystick desligado", not heroi.visible and not mapa.joystick.ativo)
	r.checar("modo torre: camera da torre no meio do castelo (e da base) com zoom 1", cam.is_current()
		and cam.zoom == Vector2.ONE and cam.position.distance_to(mapa._meio_do_castelo()) < 0.5,
		"zoom %s pos %s (meio do castelo %s)" % [cam.zoom, cam.position, mapa._meio_do_castelo()])
	r.checar("modo torre: selo, Construir e Descer a mostra; sem heroi, Tropas, Atacar e Subir",
		hud.selo.visible and hud.selo.text == "Torre de comando" and hud.construir.visible
		and not hud.construir.disabled and hud.descer.visible and not hud.heroi_info.visible
		and not hud.tropas.visible and not hud.atacar.visible and not hud.subir.visible)

	# rodinha na torre (bug do PC): 1 clique aproxima de verdade e a camera nao volta
	var ponto: Vector2 = r._tela() / 2.0 + Vector2(100, 40)
	var mundo_antes: Vector2 = cam.tela_para_mundo(ponto)
	r._rodinha(true, ponto)
	await _esperar_real(500)
	r.checar("torre: 1 clique de rodinha aproxima para 2x e fica (a camera nao volta)",
		is_equal_approx(cam.zoom.x, 2.0) and cam.is_current() and jogo.modo_camera == "torre",
		"zoom %s" % cam.zoom.x)
	r.checar("torre: o ponto embaixo do mouse fica parado no zoom da rodinha",
		cam.tela_para_mundo(ponto).distance_to(mundo_antes) < 1.0,
		"%s -> %s" % [mundo_antes, cam.tela_para_mundo(ponto)])
	r._rodinha(true, ponto)
	await _esperar_real(500)
	r.checar("torre: outro clique para dentro fica no maximo (2x)", is_equal_approx(cam.zoom.x, 2.0))
	r._rodinha(false, ponto)
	await _esperar_real(500)
	r.checar("torre: 1 clique de rodinha para fora volta para 1x e fica", is_equal_approx(cam.zoom.x, 1.0),
		"zoom %s" % cam.zoom.x)

	# Construir: abre a loja (o resto da loja e testado em testes_construir.gd)
	var sel_antes: Vector2 = mapa.selecao.global_position
	await r._clique(hud.construir.get_global_rect().get_center(), 0)
	r.checar("Construir abre a loja e nao seleciona o chao", hud.loja.visible
		and mapa.selecao.global_position == sel_antes)
	await r._clique(hud.loja.fechar_botao.get_global_rect().get_center(), 0)
	r.checar("Fechar fecha a loja", not hud.loja.visible)
	hud.loja.abrir()

	gravacoes = save.gravacoes
	await r._clique(hud.descer.get_global_rect().get_center(), 0)
	await _quadros()
	r.checar("clicar em Descer volta ao chao e grava na hora", jogo.modo_camera == "chao"
		and save.gravacoes == gravacoes + 1, "modo %s" % jogo.modo_camera)
	r.checar("descer da torre fecha a loja", not hud.loja.visible)
	r.checar("modo chao: heroi de volta, com a camera dele", heroi.visible and heroi.camera.is_current()
		and mapa.joystick.ativo and hud.subir.visible and not hud.descer.visible)


func _carregar_na_torre() -> void:
	# partida salva no modo torre: a base ja abre na torre
	jogo.modo_camera = "torre"
	var outra: Node = load("res://base/base.tscn").instantiate()
	r.root.add_child(outra)
	await _quadros()
	r.checar("abrir uma partida salva na torre ja comeca na torre",
		outra.camera.is_current() and not outra.heroi.visible and outra.hud.selo.visible
		and not outra.joystick.ativo and outra.camera.zoom == Vector2.ONE)
	outra.free()
	jogo.modo_camera = "torre"
	jogo.mudar_modo_camera("chao")  # devolve a camera para esta base
	await _quadros()


func _aviso_e_recursos() -> void:
	var antes: int = jogo.batalhas_desde_ataque
	jogo.batalhas_desde_ataque = 0
	jogo.marcar_mudanca()
	r.checar("sem batalha desde o ultimo ataque: sem aviso", not hud.aviso.visible)
	jogo.batalhas_desde_ataque = 1
	jogo.marcar_mudanca()
	r.checar("depois de 1 batalha: aviso de ataque embaixo dos recursos", hud.aviso.visible
		and hud.aviso.get_global_rect().position.y >= hud.get_node("Raiz/Topo").get_global_rect().end.y)
	jogo.batalhas_desde_ataque = antes
	jogo.marcar_mudanca()

	var valor: Label = hud.get_node("Raiz/Topo/Linha/Ouro/Valor")
	var ouro: int = jogo.recursos.ouro
	jogo.adicionar("ouro", 7)
	r.checar("HUD mostra o recurso novo na hora (sem esperar o segundo)", valor.text == str(ouro + 7), valor.text)
	jogo.adicionar("ouro", -7)


func _desempenho() -> void:
	var d: Label = hud.get_node("Desempenho")
	r.checar("contador de desempenho comeca escondido", not d.visible)
	var topo: Control = hud.get_node("Raiz/Topo")
	r.checar("contador de desempenho fica abaixo da barra de cima",
		d.get_global_rect().position.y >= topo.get_global_rect().end.y)
	var resto := [topo, hud.get_node("Raiz/Botoes"), hud.subir, hud.descer, hud.aviso, hud.em_breve]
	r.checar("loja e painel do quartel ficam por cima do resto do HUD", resto.all(func(c):
		return c.get_index() < mini(hud.loja.get_index(), hud.painel_quartel.get_index())))
	r.checar("versao de teste (debug) para o contador funcionar (teste valido)", OS.is_debug_build())
	_tecla(KEY_F3)
	await _quadros(1)
	r.checar("F3 mostra o contador com FPS, ms e nos", d.visible and d.text.begins_with("FPS")
		and "ms" in d.text and "nos" in d.text, d.text)
	_tecla(KEY_F3)
	r.checar("F3 de novo esconde", not d.visible)
	var tela: Vector2 = r._tela()
	var pontos := [tela * Vector2(0.6, 0.4), tela * Vector2(0.7, 0.5), tela * Vector2(0.8, 0.4)]
	for i in 3:
		r._dedo(i, pontos[i], true)
	r.checar("3 dedos na tela mostram o contador", d.visible)
	for i in 3:
		r._dedo(i, pontos[i], false)
	for i in 2:
		r._dedo(i, pontos[i], true)
	r.checar("2 dedos nao mexem no contador", d.visible)
	r._dedo(2, pontos[2], true)
	r.checar("3 dedos de novo escondem", not d.visible)
	for i in 3:
		r._dedo(i, pontos[i], false)
	await _quadros()


func _tecla(k: Key) -> void:
	for apertada in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = apertada
		r.vp.push_input(e, true)


## Espera pelo relogio real (um timer do jogo pode acabar cedo depois de um quadro lento).
func _esperar_real(ms: int) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms:
		await r.process_frame


## Botoes da base (HUD do chao e da torre, loja, Construir/Cancelar da previa e balao de
## acao) em 1280x720 (PC) e 1600x720 (Redmi 13C): area de toque de 80 px ou mais, tudo
## cabe na tela, o texto cabe dentro do botao e nenhum botao fica por cima de outro.
## (O painel do quartel e conferido em testes_quartel.gd, com a fila cheia.)
func _botoes_de_polegar() -> void:
	var tamanho_antes: Vector2i = r.root.size
	var tipo: String = jogo.TIPOS_LOJA[0]
	for lado in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		r.root.size = lado
		for caso in ["chao", "torre", "loja", "previa", "balao"]:
			match caso:
				"chao":
					jogo.mudar_modo_camera("chao")
					_colocar(Vector2(mapa.CASA_TORRE_COMANDO + Vector2i(0, 1)))
					hud.mostrar_subir(true)
				"torre":
					jogo.mudar_modo_camera("torre")
				"loja":
					hud.loja.abrir()
				"previa":
					hud.loja.fechar()
					mapa.posicionador.comecar(tipo)
				"balao":
					mapa.posicionador.cancelar()
					mapa.balao_acao.mostrar("Árvore", "Limpar", "Falta madeira para limpar",
						cam.get_screen_center_position(), func(): pass)
			await _quadros(3)
			var raizes := [hud, mapa.posicionador._camada]
			var nome := "base %dx%d (%s)" % [lado.x, lado.y, caso]
			var p: Array = UiCabe.problemas(raizes, Rect2(Vector2.ZERO, Vector2(lado)))
			r.checar(nome + ": tudo cabe na tela e nenhum texto encosta na borda do botao", p.is_empty(), str(p))
			var peq: Array = UiCabe.botoes_pequenos(raizes)
			r.checar(nome + ": todo botao com area de toque de 80 px ou mais", peq.is_empty(), str(peq))
			var sob: Array = UiCabe.sobrepostos(raizes)
			r.checar(nome + ": nenhum botao por cima de outro", sob.is_empty(), str(sob))
			if caso == "loja":
				_torre_no_cartao(nome)
		r.checar("base %dx%d: os botoes de cada modo aparecem (Tropas, Atacar e Subir no chao; Construir e Descer na torre)"
			% [lado.x, lado.y], _visiveis_por_modo())
		mapa.balao_acao.esconder()
	r.root.size = tamanho_antes
	jogo.mudar_modo_camera("chao")
	await _quadros(2)


## QA: o texto "Torre de arqueiros" (o texto em si, pela largura da fonte) fica dentro do
## proprio cartao da loja, sem encostar na margem interna; e nenhum texto do cartao sai dele.
func _torre_no_cartao(nome: String) -> void:
	var cartao: Button = hud.loja.cartoes["torre_arqueiros"]
	var rotulo: Label = null
	for l in cartao.find_children("*", "Label", true, false):
		if l.text == jogo.ficha("torre_arqueiros").nome:
			rotulo = l
	var dentro := false
	var info := "sem o texto"
	if rotulo != null:
		var fonte: Font = rotulo.get_theme_font("font")
		var largura: float = fonte.get_string_size(rotulo.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			rotulo.get_theme_font_size("font_size")).x
		var texto: Rect2 = UiCabe.retangulo_texto(rotulo, largura)
		var area: Rect2 = UiCabe.area_interna(cartao)
		dentro = area.grow(0.5).encloses(texto)
		info = "texto %s, cartao por dentro %s" % [texto, area]
	r.checar(nome + ": \"Torre de arqueiros\" fica inteiro dentro do cartao (pelo texto, nao pelo Label)",
		dentro, info)
	var p: Array = UiCabe.problemas(cartao, Rect2(Vector2.ZERO, Vector2(r.root.size)))
	r.checar(nome + ": nenhum texto do cartao da torre sai dele", p.is_empty(), str(p))


## Confere de novo cada modo (o teste acima so serve se os botoes estiverem na tela).
func _visiveis_por_modo() -> bool:
	jogo.mudar_modo_camera("chao")
	hud.mostrar_subir(true)
	var chao: bool = hud.tropas.visible and hud.atacar.visible and hud.subir.visible
	jogo.mudar_modo_camera("torre")
	return chao and hud.construir.visible and hud.descer.visible
