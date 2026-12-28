extends Control
## Tela inicial (primeira cena do jogo), lote "castelo": o castelo grande animado ao fundo,
## os degrades de cima e de baixo, o titulo Hollowstone (imagem), o menu numa fila no centro
## com a lanterna marcando o item, a frase e a versao. Medidas pensadas para 720 de altura
## (a tela do jogo tem sempre 720; so a largura muda). Itens:
## - Continuar: so com save que carregou certo. Leva a cena salva; um save antigo sem a
##   criacao feita passa antes pelas telas de status e de nome, uma vez (sem a abertura);
##   o save do P3 (status ja escolhidos, sem nome) passa so pela tela de nome, uma vez.
## - Novo jogo: sem save comeca direto; com save (mesmo estragado) pergunta antes de apagar.
##   Apagar vai para a criacao (status -> abertura -> nome -> base); o save antigo so e
##   apagado (guardando save.anterior.json) no Comecar da tela de nome. Voltar e fechar o
##   jogo antes disso deixam o save antigo intacto.
## - Opcoes: volume da musica, dos efeitos e tela cheia (so no PC), em user://opcoes.cfg.
## - Sair: so no PC. No celular, o Voltar do Android fecha o painel aberto ou o jogo.
## Sair e fechar pelo Voltar gravam antes (nada e gravado se o save foi recusado).
## Paineis (Opcoes, pergunta de apagar) tem o botao Voltar no canto de baixo a esquerda.
## Com um painel aberto, o menu, a lanterna e a frase somem (o Voltar fica no canto deles).
## Versao do jogo no canto. A musica (ainda sem arquivo) fica pronta em silencio.

signal foi_para(cena: String, destino: String)   ## testes: para onde iria (com navegar = false)

const Opcoes := preload("res://inicio/opcoes.gd")
const Estilo := preload("res://construir/estilo.gd")
const BotaoVoltar := preload("res://ui/botao_voltar.gd")
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")
## Arte recebida pronta (assets/LISTA.md); filtro Nearest.
const FUNDO := preload("res://assets/ui/inicial/fundo_castelo_anim.png")    ## 3200x1080: 12 quadros
const DEGRADE_CIMA := preload("res://assets/ui/inicial/degrade_cima.png")   ## 4x150
const DEGRADE_BAIXO := preload("res://assets/ui/inicial/degrade_baixo.png") ## 4x170
const TITULO := preload("res://assets/ui/inicial/titulo_hollowstone.png")   ## 484x60
const LANTERNA := preload("res://assets/ui/inicial/marca_lanterna.png")     ## 144x36: 6 quadros
const FRASE := "Siga as luzes até o castelo."
const PERGUNTA_APAGAR := "Começar de novo apaga o seu reino atual. Tem certeza?"
const ALTURA_TOQUE := 80.0        ## area de toque minima de todo botao

# medidas (com 720 de altura; L = largura da tela)
const QUADRO_FUNDO := Vector2(800, 360)   ## cada quadro do fundo (4 colunas x 3 linhas)
const COLUNAS_FUNDO := 4
const QUADROS_FUNDO := 12
const QUADRO_LANTERNA := Vector2(24, 36)  ## cada quadro da lanterna (6 numa fila)
const QUADROS_LANTERNA := 6
const MS_POR_QUADRO := 110                ## fundo e lanterna, em ciclo
const ZOOM := 2.0                         ## fundo e lanterna em dobro
const ALTURA_DEGRADE_CIMA := 150.0
const ALTURA_DEGRADE_BAIXO := 170.0
const LARGURA_TITULO := 480.0             ## o titulo fica em x (L - 480) / 2
const Y_TITULO := 18.0
const Y_MENU := 584.0                     ## a fila do menu vai de 584 a 664 (80 de altura)
const ANTES_DO_TEXTO := 68.0              ## item: 68 antes do texto (a lanterna) e 24 depois
const DEPOIS_DO_TEXTO := 24.0
const VAO_MENU := 24.0                    ## entre um item e outro
const LETRA_MENU := 44
const Y_LANTERNA := 588.0
const Y_FRASE := 666.0
const LETRA_FRASE := 22
const MARGEM_VERSAO := 32.0               ## da direita
const Y_VERSAO := 672.0
const LETRA_VERSAO := 20
const SOMBRA_ITEM := 3                    ## px da sombra dos itens (e dos textos dos paineis)
const SOMBRA_FRASE := 2                   ## px da sombra da frase e da versao

const COR_TEXTO := Color("FFF7E0")
const COR_ITEM := Color("CFC4B8")
const COR_ITEM_MARCADO := Color("E8B04A")
const COR_SOMBRA_TEXTO := Color("050407")
const COR_FRASE := Color("A79DB8")

## false nos testes: em vez de trocar de cena, emite foi_para(cena, destino).
var navegar := true
## true no celular (esconde Sair e Tela cheia). Os testes trocam antes de montar.
var eh_celular := OS.has_feature("mobile")
## O que fazer ao sair (os testes trocam para so anotar).
var pedir_saida: Callable = func(): get_tree().quit()

var itens := {}            ## "continuar"/"novo"/"opcoes"/"sair" -> Button
var marcado := ""
var fundo: TextureRect
var degrade_cima: TextureRect
var degrade_baixo: TextureRect
var titulo: TextureRect
var lanterna: TextureRect   ## marca o item escolhido (no canto esquerdo dele)
var painel_confirmar: PanelContainer
var painel_opcoes: PanelContainer
var slider_musica: HSlider
var slider_efeitos: HSlider
var caixa_tela_cheia: Button   ## botao liga/desliga (toggle) "Tela cheia: ligada/desligada"
var versao: Label
var frase: Label
var botao_voltar: Button   ## so aparece com um painel aberto (fecha o painel)
var pediu_novo := false    ## testes: o ultimo foi_para("status") e um Novo jogo
var menu: Control          ## a fila dos itens (e a lanterna); some com um painel aberto
var _quadro_fundo := -1
var _quadro_lanterna := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if navegar:
		Telas.marcar_abertura()
		Telas.tocar_musica_inicio()
		get_tree().quit_on_go_back = false  # o Voltar fecha um painel antes de fechar o jogo
	_montar()
	atualizar_menu()
	resized.connect(arrumar)
	arrumar()


func _exit_tree() -> void:
	if navegar:
		get_tree().quit_on_go_back = true


func _process(_delta: float) -> void:
	animar(Time.get_ticks_msec())


## Mostra o quadro do fundo e da lanterna para o tempo "ms" (110 ms por quadro, em ciclo).
@warning_ignore("integer_division")
func animar(ms: int) -> void:
	var passo := ms / MS_POR_QUADRO
	var qf := passo % QUADROS_FUNDO
	if qf != _quadro_fundo:
		_quadro_fundo = qf
		(fundo.texture as AtlasTexture).region = Rect2(Vector2(qf % COLUNAS_FUNDO, qf / COLUNAS_FUNDO)
			* QUADRO_FUNDO, QUADRO_FUNDO)
	var ql := passo % QUADROS_LANTERNA
	if ql != _quadro_lanterna:
		_quadro_lanterna = ql
		(lanterna.texture as AtlasTexture).region = Rect2(Vector2(ql * QUADRO_LANTERNA.x, 0), QUADRO_LANTERNA)


## Quadro que o fundo e a lanterna mostram agora (testes).
func quadros() -> Vector2i:
	return Vector2i(_quadro_fundo, _quadro_lanterna)


## Poe cada peca no lugar pela largura da tela (chamado ao montar e quando o tamanho muda).
func arrumar() -> void:
	var lado := size
	var zoom := maxf(ZOOM, maxf(lado.x / QUADRO_FUNDO.x, lado.y / QUADRO_FUNDO.y))  # cobre a tela
	fundo.size = QUADRO_FUNDO * zoom
	fundo.position = ((lado - fundo.size) / 2.0).round()
	degrade_cima.position = Vector2.ZERO
	degrade_cima.size = Vector2(lado.x, ALTURA_DEGRADE_CIMA)
	degrade_baixo.position = Vector2(0, lado.y - ALTURA_DEGRADE_BAIXO)
	degrade_baixo.size = Vector2(lado.x, ALTURA_DEGRADE_BAIXO)
	titulo.position = Vector2(roundf((lado.x - LARGURA_TITULO) / 2.0), Y_TITULO)
	menu.position.y = lado.y - 720.0  # janela mais alta que 16:9: o de baixo desce junto
	_arrumar_fila()
	frase.size = frase.get_minimum_size()
	frase.position = Vector2(roundf((lado.x - frase.size.x) / 2.0), Y_FRASE + menu.position.y)
	versao.size = versao.get_minimum_size()
	versao.position = Vector2(lado.x - MARGEM_VERSAO - versao.size.x, Y_VERSAO + menu.position.y)
	for p in [painel_confirmar, painel_opcoes]:
		if p.visible:
			_centralizar(p)


## A fila do menu no centro, so com os itens visiveis (recentraliza quando um some).
func _arrumar_fila() -> void:
	var visiveis: Array = ["continuar", "novo", "opcoes", "sair"].filter(func(k): return itens[k].visible)
	var total := 0.0
	for k in visiveis:
		total += itens[k].size.x
	total += VAO_MENU * maxi(visiveis.size() - 1, 0)
	var x := roundf((size.x - total) / 2.0)
	for k in visiveis:
		itens[k].position = Vector2(x, Y_MENU)
		x += itens[k].size.x + VAO_MENU
	_por_lanterna()


func _por_lanterna() -> void:
	if lanterna == null or not itens.has(marcado):
		return
	lanterna.position = Vector2(itens[marcado].position.x, Y_LANTERNA)
	lanterna.visible = itens[marcado].visible


## Mostra so os itens que valem agora, arruma a fila e poe a lanterna no primeiro.
func atualizar_menu() -> void:
	itens.continuar.visible = Save.estado_carga == "ok"
	itens.sair.visible = not eh_celular
	caixa_tela_cheia.visible = not eh_celular
	for k in ["continuar", "novo", "opcoes", "sair"]:
		if itens[k].visible:
			marcar(k)
			break
	_arrumar_fila()


## Poe a lanterna (e a cor dourada) no item.
func marcar(item: String) -> void:
	marcado = item
	for k in itens:
		var b: Button = itens[k]
		var cor := COR_ITEM_MARCADO if k == item else COR_ITEM
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, cor)
		rotulo(k).add_theme_color_override("font_color", cor)
	_por_lanterna()


## O texto de um item do menu.
func rotulo(item: String) -> Label:
	return itens[item].get_node("Texto")


func continuar() -> void:
	if Save.estado_carga != "ok":
		return
	var destino: String = Jogo.cena_atual if Telas.existe(Jogo.cena_atual) else "base"
	destino = Telas.destino_do_continuar(destino)  # M5h1: com a chave, base e rua abrem o mundo
	match Jogo.falta_na_criacao():
		"status":
			_ir("status", destino)  # save antigo: status e nome uma vez (sem abertura)
		"nome":
			_ir("nome", destino)  # save do P3 (status escolhidos, sem nome): so o nome, uma vez
		_:
			_ir(destino, "")


func novo_jogo() -> void:
	if FileAccess.file_exists(Save.caminho):
		_abrir(painel_confirmar)  # com save (mesmo estragado): pergunta antes de apagar
	else:
		_comecar_do_zero()


func cancelar_apagar() -> void:
	_fechar(painel_confirmar)


func confirmar_apagar() -> void:
	if not painel_confirmar.visible:
		return
	_fechar(painel_confirmar)
	_comecar_do_zero()


func abrir_opcoes() -> void:
	var d := Opcoes.carregar()
	slider_musica.set_value_no_signal(d.musica * 100.0)
	slider_efeitos.set_value_no_signal(d.efeitos * 100.0)
	caixa_tela_cheia.set_pressed_no_signal(d.tela_cheia)
	_texto_tela_cheia()
	_abrir(painel_opcoes)


func fechar_opcoes() -> void:
	_fechar(painel_opcoes)


func sair() -> void:
	if not eh_celular:
		_gravar_e_sair()


## Grava (se puder: um save recusado nao e gravado) e fecha o jogo.
func _gravar_e_sair() -> void:
	if not Save.bloqueado:
		Save.salvar_agora()
	pedir_saida.call()


func _abrir(p: Control) -> void:
	p.show()
	botao_voltar.show()
	menu.hide()    # o Voltar fica no canto do menu, da lanterna e da frase
	frase.hide()


func _fechar(p: Control) -> void:
	p.hide()
	if not painel_aberto():
		botao_voltar.hide()
		menu.show()
		frase.show()


## Algum painel (confirmar ou opcoes) aberto?
func painel_aberto() -> bool:
	return painel_confirmar.visible or painel_opcoes.visible


## Botao Voltar (Android): fecha o painel aberto; sem painel, fecha o jogo.
func voltar() -> void:
	if painel_confirmar.visible:
		cancelar_apagar()
	elif painel_opcoes.visible:
		fechar_opcoes()
	else:
		_gravar_e_sair()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and navegar:
		voltar()


## Novo jogo: vai para a criacao. Nada e apagado agora: o Telas apaga o save antigo so no
## Comecar da tela de nome.
func _comecar_do_zero() -> void:
	_ir("status", "base", true)


func _mudou_opcao(_v = null) -> void:
	var d := {"musica": slider_musica.value / 100.0, "efeitos": slider_efeitos.value / 100.0,
		"tela_cheia": caixa_tela_cheia.button_pressed}
	Opcoes.salvar(d)
	Opcoes.aplicar(d, eh_celular)


## Vai para uma cena. "status" comeca a criacao e "nome" so a tela de nome; as duas
## depois seguem para "destino".
func _ir(cena: String, destino: String, novo := false) -> void:
	if not navegar:
		pediu_novo = novo
		foi_para.emit(cena, destino)
		return
	if cena == "status":
		Telas.comecar_criacao(destino, novo)
	elif cena == "nome":
		Telas.comecar_nome(destino)
	else:
		Telas.ir_para(cena, "salvo")


# ---------------------------------------------------------------- montagem

func _texto(t: String, tamanho: int, cor: Color, sombra := SOMBRA_ITEM) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", FONTE)
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", COR_SOMBRA_TEXTO)
	l.add_theme_constant_override("shadow_offset_x", sombra)
	l.add_theme_constant_override("shadow_offset_y", sombra)
	return l


## Imagem da arte pronta, sem pegar toque, com filtro Nearest.
func _imagem(textura: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = textura
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _montar() -> void:
	var quadro := AtlasTexture.new()
	quadro.atlas = FUNDO
	fundo = _imagem(quadro)
	fundo.name = "Fundo"
	degrade_cima = _imagem(DEGRADE_CIMA)   # esticados so na largura
	degrade_cima.name = "DegradeCima"
	degrade_baixo = _imagem(DEGRADE_BAIXO)
	degrade_baixo.name = "DegradeBaixo"
	titulo = _imagem(TITULO)
	titulo.name = "Titulo"
	titulo.size = TITULO.get_size()

	menu = Control.new()
	menu.name = "Menu"
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(menu)
	for par in [["continuar", "Continuar", continuar], ["novo", "Novo jogo", novo_jogo],
			["opcoes", "Opções", abrir_opcoes], ["sair", "Sair", sair]]:
		menu.add_child(_item(par[0], par[1], par[2]))
	var marca := AtlasTexture.new()
	marca.atlas = LANTERNA
	lanterna = _imagem(marca)
	lanterna.name = "Lanterna"
	lanterna.size = QUADRO_LANTERNA * ZOOM
	lanterna.reparent(menu, false)
	animar(0)

	frase = _texto(FRASE, LETRA_FRASE, COR_FRASE, SOMBRA_FRASE)
	frase.name = "Frase"
	add_child(frase)
	versao = _texto("v" + str(ProjectSettings.get_setting("application/config/version", "")), LETRA_VERSAO,
		COR_FRASE, SOMBRA_FRASE)
	versao.name = "Versao"
	add_child(versao)

	painel_confirmar = _painel_confirmar()
	add_child(painel_confirmar)
	painel_opcoes = _painel_opcoes()
	add_child(painel_opcoes)
	botao_voltar = BotaoVoltar.criar(self, voltar)
	botao_voltar.hide()


## Item do menu: botao so com texto (68 px antes, para a lanterna, e 24 depois).
func _item(chave: String, texto: String, acao: Callable) -> Button:
	var b := Button.new()
	b.name = chave.to_pascal_case()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	var largura := ceilf(FONTE.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, LETRA_MENU).x)
	b.size = Vector2(largura + ANTES_DO_TEXTO + DEPOIS_DO_TEXTO, ALTURA_TOQUE)
	var r := _texto(texto, LETRA_MENU, COR_ITEM)
	r.name = "Texto"
	r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.offset_left = ANTES_DO_TEXTO
	r.offset_right = -DEPOIS_DO_TEXTO
	b.add_child(r)
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_entered.connect(func(): if not painel_aberto(): marcar(chave))
	b.pressed.connect(func():
		if painel_aberto():
			return  # com um painel aberto, o menu atras dele nao responde
		marcar(chave)
		acao.call())
	itens[chave] = b
	return b


func _caixa_painel() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme = load("res://ui/tema.tres")
	p.add_theme_stylebox_override("panel", Estilo.painel())
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.hide()
	return p


func _centralizar(p: Control) -> void:
	p.reset_size()
	p.position = ((size - p.size) / 2.0).round()


func _painel_confirmar() -> PanelContainer:
	var p := _caixa_painel()
	p.custom_minimum_size = Vector2(560, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	p.add_child(col)
	var t := _texto(PERGUNTA_APAGAR, 26, COR_TEXTO)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(520, 0)
	col.add_child(t)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 24)   # espaco para o polegar
	linha.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(linha)
	var cancelar := Button.new()
	cancelar.name = "Cancelar"
	cancelar.text = "Cancelar"
	cancelar.custom_minimum_size = Vector2(180, ALTURA_TOQUE)
	Estilo.aplicar_ouro(cancelar)
	cancelar.pressed.connect(cancelar_apagar)
	linha.add_child(cancelar)
	var apagar := Button.new()
	apagar.name = "Apagar"
	apagar.text = "Apagar"
	apagar.custom_minimum_size = Vector2(180, ALTURA_TOQUE)
	Estilo.aplicar_ouro(apagar)
	apagar.add_theme_stylebox_override("normal", _caixa_vermelha())
	apagar.add_theme_stylebox_override("hover", _caixa_vermelha())
	apagar.add_theme_color_override("font_color", COR_TEXTO)
	apagar.add_theme_color_override("font_hover_color", COR_TEXTO)
	apagar.pressed.connect(confirmar_apagar)
	linha.add_child(apagar)
	p.visibility_changed.connect(func(): if p.visible: _centralizar(p))
	return p


func _caixa_vermelha() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("7A2A24")
	s.border_color = Color("1F1611")
	s.set_border_width_all(3)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(6)
	s.content_margin_left = Estilo.MARGEM_BOTAO_LADO
	s.content_margin_right = Estilo.MARGEM_BOTAO_LADO
	return s


func _painel_opcoes() -> PanelContainer:
	var p := _caixa_painel()
	p.custom_minimum_size = Vector2(520, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	p.add_child(col)
	col.add_child(_texto("Opções", 32, COR_TEXTO))
	slider_musica = _linha_slider(col, "Música")
	slider_efeitos = _linha_slider(col, "Efeitos")
	caixa_tela_cheia = Button.new()
	caixa_tela_cheia.name = "TelaCheia"
	caixa_tela_cheia.toggle_mode = true
	caixa_tela_cheia.custom_minimum_size = Vector2(0, ALTURA_TOQUE)
	Estilo.aplicar_ouro(caixa_tela_cheia)
	caixa_tela_cheia.add_theme_font_size_override("font_size", 22)
	caixa_tela_cheia.toggled.connect(_mudou_opcao)
	caixa_tela_cheia.toggled.connect(func(_l): _texto_tela_cheia())
	_texto_tela_cheia()
	col.add_child(caixa_tela_cheia)  # fechar: o botao Voltar do canto
	p.visibility_changed.connect(func(): if p.visible: _centralizar(p))
	return p


func _texto_tela_cheia() -> void:
	caixa_tela_cheia.text = "Tela cheia: ligada" if caixa_tela_cheia.button_pressed else "Tela cheia: desligada"


func _linha_slider(col: Control, nome: String) -> HSlider:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 16)
	col.add_child(linha)
	var l := _texto(nome, 24, COR_TEXTO)
	l.custom_minimum_size = Vector2(120, 0)
	linha.add_child(l)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.custom_minimum_size = Vector2(320, 40)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(_mudou_opcao)
	linha.add_child(s)
	return s
