extends "res://rua/mapa_rua.gd"
## O mundo grande (lote M5d, atras da chave Jogo.mundo_grande; o jogo de hoje nao abre esta
## cena): 192x192 casas do gerador do M5b (mundo/mundo_grande.gd), com mar nos 4 lados e
## ainda sem vila. So andar, bater nos goblins e pegar as moedas: nada de construir, tropas,
## modo torre ou ataque a base (o botao "Fundar vila" vem no M5e).
##
## Herda da rua tudo o que ja serve sem mudar: os pedacos de 16x16 que seguem o heroi (3x3
## montados, com reserva de nos), o chao e os objetos por nivel de corrupcao, a entrada de
## ataque e o bando de goblins (que so nasce no nivel 2 da parte montada; aqui ele segue o
## heroi: seguir_heroi). A rua continua igual. O que muda aqui:
## - sem ponte e sem fosso: o mar da borda e agua (o heroi nao pisa) e nao ha saida;
## - o heroi nasce no lugar sorteado pelo gerador na faixa seca (DadosMundo.nascimento); com
##   posicao salva no mundo, volta onde estava;
## - a camera nao mostra nada fora do mundo (MARGEM_CAMERA = 0; a rua deixa 2 casas);
## - desmaiar acorda no mesmo lugar, com a vida cheia, sem perder o saque, e com um bando
##   novo (que nasce a 8 casas ou mais do heroi): a cena abre de novo pelo Telas.
## O Telas gera os dados numa thread durante o "Carregando..."; aqui so monta os pedacos.

const NOME_MUNDO := "mundo"      ## a mesma Jogo.CENA_MUNDO (posicao do heroi em Jogo.heroi.posicoes)
const MARGEM_CAMERA := 0         ## casas alem do mundo que a camera pode mostrar
const DIRECAO_NASCIMENTO := "baixo"
const TEXTO_DESMAIO_MUNDO := "Você desmaiou… e acordou no mesmo lugar"


func _ready() -> void:
	if Telas.abrir_cena_salva(NOME_MUNDO):
		return
	semente = Jogo.semente_mundo
	usar_mundo(Telas.mundo_grande_de(semente))
	var salva: Dictionary = Jogo.posicao_heroi(NOME_MUNDO)
	if not salva.is_empty() and not dentro_do_mapa(Vector2i(salva.casa[0], salva.casa[1])):
		Jogo.heroi.posicoes.erase(NOME_MUNDO)  # casa fora do mundo: nasce no sorteado
		salva = {}
	var onde := casa_inicial_heroi()
	if not salva.is_empty():
		onde = Vector2i(salva.casa[0], salva.casa[1])
	atualizar_pedacos(onde, -1)  # monta a janela inteira ja (atras do "Carregando...")
	trabalho_us = 0
	_criar_heroi()
	hud.configurar_cena(NOME_MUNDO)
	if Jogo.modo_camera != "chao":
		Jogo.mudar_modo_camera("chao")  # antes de fundar nao ha torre
	heroi.camera.make_current()
	heroi.camera.reset_smoothing()
	entrada_ataque = preload("res://ui/entrada_ataque.gd").new()
	entrada_ataque.name = "EntradaAtaque"
	entrada_ataque.joystick = joystick
	hud.get_node("Raiz").add_child(entrada_ataque)
	entrada_ataque.golpe_pedido.connect(pedir_golpe)
	entrada_ataque.carga_mudou.connect(heroi.mostrar_carga)
	joystick.toque_rapido.connect(func(pos_tela: Vector2): pedir_golpe(Mira.ESTOCADA, pos_tela))
	heroi.desmaiou.connect(_ao_desmaiar)
	goblins = preload("res://inimigos/gerador_goblins.gd").new()
	goblins.name = "Goblins"
	add_child(goblins)
	goblins.seguir_heroi = true  # o bando segue o heroi pelo mundo (antes do configurar)
	goblins.configurar(self, heroi)


## Heroi com vida 0 antes de fundar: escurece, mostra o aviso e abre o mundo de novo pelo
## Telas ("desmaio_mundo": mesmo lugar, vida cheia, saque guardado, bando novo).
func _ao_desmaiar() -> void:
	joystick.definir_ativo(false)
	entrada_ataque.definir_ativo(false)
	tela_desmaio = ColorRect.new()
	tela_desmaio.name = "TelaDesmaio"
	tela_desmaio.color = Color(0, 0, 0, 0)
	tela_desmaio.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(tela_desmaio)
	tela_desmaio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var texto := Label.new()
	texto.text = TEXTO_DESMAIO_MUNDO
	texto.add_theme_font_size_override("font_size", 26)
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto.modulate.a = 0.0
	tela_desmaio.add_child(texto)
	texto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t := create_tween()
	t.tween_property(tela_desmaio, "color:a", ESCURO, TEMPO_ESCURECER)
	t.tween_property(texto, "modulate:a", 1.0, 0.3)
	t.tween_interval(TEMPO_DESMAIO - TEMPO_ESCURECER - 0.3)
	t.tween_callback(func(): Telas.ir_para(NOME_MUNDO, "desmaio_mundo"))


func nome_cena() -> String:
	return NOME_MUNDO


## Sem fosso no mundo grande (o mar da borda e agua comum).
func no_fosso(_casa: Vector2i) -> bool:
	return false


## Onde o gerador sorteou o nascimento (na faixa seca, perto do centro).
func casa_inicial_heroi() -> Vector2i:
	return mundo.nascimento


func direcao_inicial_heroi() -> String:
	return DIRECAO_NASCIMENTO


## O mundo inteiro, sem margem (MARGEM_CAMERA): a camera para na borda do mundo.
func _area_do_mundo() -> Rect2:
	var r := _casas_do_mundo().grow(MARGEM_CAMERA)
	var meio_tile := Vector2(chao.tile_set.tile_size) / 2.0
	var a := Rect2(chao.to_global(chao.map_to_local(r.position) - meio_tile), Vector2.ZERO)
	return a.expand(chao.to_global(chao.map_to_local(r.end - Vector2i.ONE) + meio_tile))
