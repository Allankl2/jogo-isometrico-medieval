extends Control
## Tela inicial (primeira cena do jogo), desenho "B: fogueira na clareira" do canvas: o
## heroi novo ao lado da fogueira, o titulo Hollowstone e o menu so em texto, com a tocha
## marcando o item. Itens:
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
## Versao do jogo no canto. A musica (ainda sem arquivo) fica pronta em silencio.

signal foi_para(cena: String, destino: String)   ## testes: para onde iria (com navegar = false)

const Opcoes := preload("res://inicio/opcoes.gd")
const Estilo := preload("res://construir/estilo.gd")
const BotaoVoltar := preload("res://ui/botao_voltar.gd")
const FUNDO := preload("res://assets/ui/inicial/inicial_fogueira.png")
const CHAMA := preload("res://assets/ui/inicial/chama_menu.png")   ## 48x120 = desenho 24x60 em dobro
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")
const TITULO := "Hollowstone"
const FRASE := "A noite é longa. Mantenha o fogo aceso."
const PERGUNTA_APAGAR := "Começar de novo apaga o seu reino atual. Tem certeza?"
const LARGURA_SOMBRA := 720.0     ## faixa escura da esquerda (como no canvas)
const ALTURA_TOQUE := 80.0        ## area de toque minima de todo botao

const COR_TEXTO := Color("FFF7E0")
const COR_ITEM := Color("CFC4B8")
const COR_ITEM_MARCADO := Color("E8B04A")
const COR_SOMBRA_TEXTO := Color("050407")
const COR_LARANJA := Color("C8602E")
const COR_LARANJA_ESCURO := Color("5A2A20")
const COR_FRASE := Color("8F86A0")
const COR_FAIXA := Color(8 / 255.0, 6 / 255.0, 11 / 255.0, 0.72)

## false nos testes: em vez de trocar de cena, emite foi_para(cena, destino).
var navegar := true
## true no celular (esconde Sair e Tela cheia). Os testes trocam antes de montar.
var eh_celular := OS.has_feature("mobile")
## O que fazer ao sair (os testes trocam para so anotar).
var pedir_saida: Callable = func(): get_tree().quit()

var itens := {}            ## "continuar"/"novo"/"opcoes"/"sair" -> Button
var marcado := ""
var chama: TextureRect
var painel_confirmar: PanelContainer
var painel_opcoes: PanelContainer
var slider_musica: HSlider
var slider_efeitos: HSlider
var caixa_tela_cheia: Button   ## botao liga/desliga (toggle) "Tela cheia: ligada/desligada"
var versao: Label
var frase: Label
var botao_voltar: Button   ## so aparece com um painel aberto (fecha o painel)
var pediu_novo := false    ## testes: o ultimo foi_para("status") e um Novo jogo
var _menu: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if navegar:
		Telas.marcar_abertura()
		Telas.tocar_musica_inicio()
		get_tree().quit_on_go_back = false  # o Voltar fecha um painel antes de fechar o jogo
	_montar()
	atualizar_menu()


func _exit_tree() -> void:
	if navegar:
		get_tree().quit_on_go_back = true


## Mostra so os itens que valem agora e poe a tocha no primeiro.
func atualizar_menu() -> void:
	itens.continuar.visible = Save.estado_carga == "ok"
	itens.sair.visible = not eh_celular
	caixa_tela_cheia.visible = not eh_celular
	for k in ["continuar", "novo", "opcoes", "sair"]:
		if itens[k].visible:
			marcar(k)
			return


## Poe a tocha (e a cor dourada) no item.
func marcar(item: String) -> void:
	marcado = item
	for k in itens:
		var b: Button = itens[k]
		var cor := COR_ITEM_MARCADO if k == item else COR_ITEM
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, cor)
	if chama and itens.has(item):
		for k in itens:  # o espaco da tocha some so no item marcado (a tocha entra no lugar)
			itens[k].get_child(0).get_node("Espaco").visible = k != item
		var linha: Control = itens[item].get_child(0)
		if chama.get_parent() != linha:
			chama.reparent(linha, false)
		linha.move_child(chama, 0)
		chama.visible = true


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
	frase.hide()   # o Voltar fica no canto da frase


func _fechar(p: Control) -> void:
	p.hide()
	if not painel_aberto():
		botao_voltar.hide()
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

func _texto(t: String, tamanho: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", FONTE)
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", COR_SOMBRA_TEXTO)
	l.add_theme_constant_override("shadow_offset_x", 3)
	l.add_theme_constant_override("shadow_offset_y", 3)
	return l


func _montar() -> void:
	var fundo := TextureRect.new()
	fundo.texture = FUNDO
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fundo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(fundo)
	var faixa := ColorRect.new()
	faixa.color = COR_FAIXA
	faixa.anchor_bottom = 1.0
	faixa.offset_right = LARGURA_SOMBRA
	add_child(faixa)

	var coluna := VBoxContainer.new()
	coluna.position = Vector2(80, 80)
	coluna.add_theme_constant_override("separation", 32)
	add_child(coluna)
	var cabeca := VBoxContainer.new()
	cabeca.add_theme_constant_override("separation", 10)
	coluna.add_child(cabeca)
	cabeca.add_child(_texto(TITULO, 88, COR_TEXTO))
	var traco := ColorRect.new()
	traco.color = COR_LARANJA
	traco.custom_minimum_size = Vector2(300, 6)
	traco.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cabeca.add_child(traco)
	var sombra_traco := ColorRect.new()
	sombra_traco.color = COR_LARANJA_ESCURO
	sombra_traco.custom_minimum_size = Vector2(300, 6)
	sombra_traco.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cabeca.add_child(sombra_traco)
	cabeca.move_child(sombra_traco, 2)
	cabeca.add_theme_constant_override("separation", 0)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 4)
	coluna.add_child(_menu)
	for par in [["continuar", "Continuar", continuar], ["novo", "Novo jogo", novo_jogo],
			["opcoes", "Opções", abrir_opcoes], ["sair", "Sair", sair]]:
		_menu.add_child(_item(par[0], par[1], par[2]))
	chama = TextureRect.new()
	chama.texture = CHAMA
	chama.custom_minimum_size = CHAMA.get_size() / 2.0   # 24x60: o desenho em tamanho real
	chama.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chama.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chama.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chama.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(chama)

	frase = _texto(FRASE, 18, COR_FRASE)
	frase.anchor_top = 1.0
	frase.anchor_bottom = 1.0
	frase.offset_left = 80
	frase.offset_top = -64
	add_child(frase)
	versao = _texto("v" + str(ProjectSettings.get_setting("application/config/version", "")), 16, COR_FRASE)
	versao.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	versao.offset_left = -160
	versao.offset_top = -40
	versao.offset_right = -24
	versao.offset_bottom = -16
	versao.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(versao)

	painel_confirmar = _painel_confirmar()
	add_child(painel_confirmar)
	painel_opcoes = _painel_opcoes()
	add_child(painel_opcoes)
	botao_voltar = BotaoVoltar.criar(self, voltar)
	botao_voltar.hide()


## Item do menu: botao so com texto; a tocha entra na frente do marcado.
func _item(chave: String, texto: String, acao: Callable) -> Button:
	var b := Button.new()
	b.name = chave.to_pascal_case()
	b.flat = true
	b.custom_minimum_size = Vector2(420, ALTURA_TOQUE)
	b.focus_mode = Control.FOCUS_NONE
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	linha.add_theme_constant_override("separation", 18)
	b.add_child(linha)
	var espaco := Control.new()   # lugar da tocha nos itens sem ela (alinha o texto)
	espaco.custom_minimum_size = Vector2(24, 0)
	espaco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	espaco.name = "Espaco"
	linha.add_child(espaco)
	var rotulo := _texto(texto, 40, COR_ITEM)
	rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_child(rotulo)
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
