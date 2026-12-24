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
## Lote M5e: fundar a vila. O botao "Fundar vila" do HUD abre a previa (fundar/previa_fundar.gd)
## que segue o heroi; com ela aberta ele anda, mas o toque nao ataca. Confirmar confere o lugar
## de novo e funda uma vez so (Jogo.fundar): castelo nivel 1 e torre de comando nos lugares da
## vila, o portao na ponta da cruz mais perto do caminho do mundo, sem as arvores e pedras do
## 14x14 e as do trajeto do portao ate ele (mundo/fundacao.gd: casas_limpas, que sai pela
## regra e volta igual ao reabrir), o saque vira ouro, o heroi vai para uma casa livre ao lado
## da torre e o jogo grava. Castelo e torre aparecem e barram o passo (o castelo so nas 2
## fileiras da frente, como na base); menu e modo torre ficam para o M5f.

const NOME_MUNDO := "mundo"      ## a mesma Jogo.CENA_MUNDO (posicao do heroi em Jogo.heroi.posicoes)
const MARGEM_CAMERA := 0         ## casas alem do mundo que a camera pode mostrar
const DIRECAO_NASCIMENTO := "baixo"
const TEXTO_DESMAIO_MUNDO := "Você desmaiou… e acordou no mesmo lugar"
const Fundacao := preload("res://mundo/fundacao.gd")
const PreviaFundar := preload("res://fundar/previa_fundar.gd")
const MapaBase := preload("res://base/mapa_base.gd")
const CENA_CONSTRUCAO := preload("res://construcoes/construcao.tscn")

var previa: Node2D = null     ## fundar/previa_fundar.gd aberta (null = fechada)
var limpas := {}              ## casas da vila sem arvore nem pedra (Fundacao.casas_limpas)
var construcoes_nos := {}     ## id_unico -> no da construcao (castelo e torre, lote M5e)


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
	if mundo.tabelas_fundar.is_empty():
		Fundacao.preparar_tabelas(mundo)  # a previa de fundar nao pode pesar (o Telas ja faz)
	montar_vila()  # antes dos pedacos (as arvores limpas nem aparecem) e do heroi (nasce livre)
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
	joystick.toque_rapido.connect(_ao_toque_rapido)
	heroi.desmaiou.connect(_ao_desmaiar)
	hud.fundar_pedido.connect(abrir_previa)
	goblins = preload("res://inimigos/gerador_goblins.gd").new()
	goblins.name = "Goblins"
	add_child(goblins)
	goblins.seguir_heroi = true  # o bando segue o heroi pelo mundo (antes do configurar)
	goblins.configurar(self, heroi)


## Toque rapido do joystick: a estocada (como na rua), menos com a previa de fundar aberta.
func _ao_toque_rapido(pos_tela: Vector2) -> void:
	if previa == null:
		pedir_golpe(Mira.ESTOCADA, pos_tela)


# ---------------------------------------------------------------- fundar a vila (M5e)

## Abre a previa de fundar (botao "Fundar vila"). Ja fundada, desmaiado ou ja aberta: nada.
func abrir_previa() -> void:
	if previa != null or Jogo.vila_fundada() or heroi == null or heroi.desmaiado:
		return
	previa = PreviaFundar.new()
	previa.name = "PreviaFundar"
	add_child(previa)
	move_child(previa, objetos.get_index())  # por cima do chao, por baixo do heroi e da natureza
	previa.configurar(self)
	previa.confirmou.connect(fundar_aqui)
	previa.cancelou.connect(fechar_previa)
	entrada_ataque.definir_ativo(false)  # com a previa o toque nao ataca (o joystick anda)
	hud.mostrar_previa(true)


## Fecha a previa (Cancelar, Voltar do Android ou depois de fundar): o toque volta a atacar.
func fechar_previa() -> void:
	if previa == null:
		return
	remove_child(previa)  # sai da arvore ja (tira o texto e os botoes do HUD)
	previa.queue_free()   # pode estar no meio do sinal dela (Confirmar, Cancelar)
	previa = null
	if heroi != null and not heroi.desmaiado:
		entrada_ataque.definir_ativo(true)
	hud.mostrar_previa(false)


## Confirmar: confere de novo a casa do heroi e funda ali, uma vez so. false se nao fundou
## (lugar ruim, ja fundada, desmaiado). Depois grava na hora.
func fundar_aqui() -> bool:
	if Jogo.vila_fundada() or heroi == null or heroi.desmaiado:
		return false
	var lugar: Vector2i = heroi.casa_de(heroi.pos_mapa)
	if Fundacao.motivo_pela_tabela(mundo, lugar) != "":
		if previa != null:
			previa.atualizar(true)
		return false
	if not Jogo.fundar(lugar, Fundacao.portao(mundo, lugar)):
		return false
	montar_vila()
	_heroi_ao_lado_da_torre()
	_soltar_presos()
	fechar_previa()
	Save.salvar_agora()  # fundar e mudanca importante: grava na hora
	return true


## Poe a vila de Jogo.vila (se fundada): tira as arvores e pedras das casas limpas (as ja
## montadas vao para a reserva) e monta o castelo e a torre. Sem vila: nada.
func montar_vila() -> void:
	if not Jogo.vila_fundada():
		return
	var v: Dictionary = Jogo.vila
	var c := Vector2i(int(v.centro[0]), int(v.centro[1]))
	var p := Vector2i(int(v.portao[0]), int(v.portao[1]))
	limpas.clear()
	for k in Fundacao.casas_limpas(mundo, c, p):
		limpas[k] = true
	for pedaco in montados:
		var ficam: Array = []
		for s: Sprite2D in montados[pedaco]:
			var casa: Vector2i = s.get_meta("casa")
			if not limpas.has(casa):
				ficam.append(s)
				continue
			ocupacao.erase(casa)
			_na_frente.erase(s)
			_clareados.erase(s)
			objetos.remove_child(s)
			_reserva.append(s)
		montados[pedaco] = ficam
	for dados in Jogo.construcoes:
		if not construcoes_nos.has(dados.id_unico) and not Jogo.esta_guardada(dados):
			_colocar(dados)


## Monta o no de uma construcao do Jogo (castelo e torre, por enquanto sem menu).
func _colocar(dados: Dictionary) -> Node2D:
	var f: DadosConstrucao = Jogo.ficha(dados.tipo)
	var n: Node2D = CENA_CONSTRUCAO.instantiate()
	n.configurar(dados, f, self)
	objetos.add_child(n)
	for k in casas_da_area(Vector2i(dados.casa[0], dados.casa[1]), f.tamanho):
		ocupacao[k] = n
	construcoes_nos[dados.id_unico] = n
	return n


## Depois de fundar o heroi (que estava no centro, embaixo do castelo) vai para a casa livre
## mais perto do lado da torre, como na base.
func _heroi_ao_lado_da_torre() -> void:
	var c := Vector2i(int(Jogo.vila.centro[0]), int(Jogo.vila.centro[1]))
	var casa: Vector2i = heroi.casa_livre_perto(MapaBase.no_centro_em(MapaBase.CASA_INICIAL_HEROI, c))
	heroi.pos_mapa = Vector2(casa)
	heroi.position = heroi.mundo_de(heroi.pos_mapa)
	Jogo.guardar_posicao_heroi(NOME_MUNDO, casa, heroi.direcao)


## Goblins e moedas que ficaram embaixo do castelo ou da torre vao para a casa livre mais perto.
func _soltar_presos() -> void:
	if goblins == null:
		return
	var todos: Array = goblins.vivos() + goblins.moedas
	for n in todos:
		if not is_instance_valid(n) or cabe(n.pos_mapa, heroi.RAIO_PE):
			continue
		var casa: Vector2i = heroi.casa_livre_perto(heroi.casa_de(n.pos_mapa))
		n.pos_mapa = Vector2(casa)
		n.position = mundo_de(n.pos_mapa)


## Arvore e pedra da casa, menos nas casas limpas da vila.
func objeto_da_casa(casa: Vector2i) -> int:
	return Dados.NADA if limpas.has(casa) else mundo.objeto_em(casa)


## Como na base: o castelo so barra o passo nas fileiras da frente (o heroi passa atras dele).
func bloqueia_passo(dono: Node, casa: Vector2i) -> bool:
	if not ("ficha" in dono) or dono.ficha == null or dono.ficha.fileiras_bloqueiam_passo <= 0:
		return true
	var canto := Vector2i(dono.dados.casa[0], dono.dados.casa[1])
	return casa.y >= canto.y + dono.ficha.tamanho.y - dono.ficha.fileiras_bloqueiam_passo


## Pe de uma construcao (o meio da borda de baixo da area), como no mapa_base.
func pe_da_area(canto: Vector2i, tamanho: Vector2i) -> Vector2:
	var o := centro_da_casa(canto)
	var ex := centro_da_casa(canto + Vector2i(1, 0)) - o
	var ey := centro_da_casa(canto + Vector2i(0, 1)) - o
	return o + ex * ((tamanho.x - 1) / 2.0) + ey * (tamanho.y - 0.5)


func casas_da_area(canto: Vector2i, tamanho: Vector2i) -> Array[Vector2i]:
	var casas: Array[Vector2i] = []
	for dx in tamanho.x:
		for dy in tamanho.y:
			casas.append(canto + Vector2i(dx, dy))
	return casas


## Heroi com vida 0 antes de fundar: escurece, mostra o aviso e abre o mundo de novo pelo
## Telas ("desmaio_mundo": mesmo lugar, vida cheia, saque guardado, bando novo).
func _ao_desmaiar() -> void:
	fechar_previa()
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
