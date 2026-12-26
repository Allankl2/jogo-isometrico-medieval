extends Control
## Tela de nome "Nome B" (canvas "Criacao de personagem"): o heroi na clareira a noite com a
## placa do nome em cima, que muda enquanto o jogador digita; a caixa "Como voce se chama?"
## no canto de cima a esquerda. O nome tem de 2 a 12 caracteres (letras com acento, espaco e
## hifen; o resto nem entra). Confirma em 2 etapas: Confirmar -> Comecar. O Comecar trava
## depois do primeiro toque e so ai o Telas grava (num Novo jogo, so ai apaga o save antigo).
## Voltar (botao ou Voltar do Android) volta um passo, para a tela de status, sem gravar nada.

signal comecou(nome: String)   ## Comecar tocado (uma vez so)
signal voltou                  ## testes: o Voltar foi tocado (com navegar = false)

const Nome := preload("res://personagem/nome.gd")
const BotaoVoltar := preload("res://ui/botao_voltar.gd")
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")
const FUNDO := preload("res://assets/ui/nome/clareira_noite.png")
const ANIMACOES := preload("res://heroi/heroi_cima.tres")  ## heroi de cima (etapa 2, lote 5)
const QUADRO_HEROI := "parado_baixo"
## Espaco entre a placa e o quadro do heroi (px). Negativo porque o topo do quadro de 64x64
## (aumentado 4x) e vazio: com -42 a placa fica uns 14 px acima do cabelo, como antes (QA).
const ESPACO_PLACA := -42
const ESCALA_HEROI := 4          ## quadro 64x64 -> 256x256 (zoom inteiro; o corpo fica do tamanho do 24x24 em 8x)
const ALTURA_TOQUE := 80.0       ## area de toque minima de todo botao

const TEXTO_TOPO := "VOCÊ ACORDOU"
const TEXTO_PERGUNTA := "Como você se chama?"
const TEXTO_DICA_VAZIO := "Digite seu nome"
const TEXTO_CONFIRMAR := "Confirmar"
const TEXTO_COMECAR := "Começar"
const TEXTO_FALTA := "Escreva pelo menos 2 letras."
const TEXTO_PODE := "Seu nome vai aparecer no alto da tela."
const TEXTO_CONFIRMADO := "Nome guardado. A noite vai cair."
## Lote M5h1 (o fim e do M5h2): sem espaco para a copia do jogo antigo, em duas linhas.
const TEXTO_SEM_COPIA := "Não deu para guardar o jogo antigo. Nada foi apagado.\nLibere espaço no celular e tente de novo."
const TEXTO_TITULO_PLACA := "Sobrevivente"
const TEXTO_SEM_NOME := "???"
const TEXTO_CONTAGEM := "%d/%d"

const COR_PAINEL := Color(21 / 255.0, 16 / 255.0, 26 / 255.0, 0.94)
const COR_BORDA := Color("4A3424")
const COR_BORDA_DENTRO := Color("1F1611")
const COR_CAMPO := Color("0B0910")
const COR_TEXTO := Color("FFF7E0")
const COR_TEXTO_2 := Color("B3AABD")
const COR_TEXTO_3 := Color("A89BB0")
const COR_VAZIO := Color("7D7490")
const COR_LARANJA := Color("C8602E")
const COR_OURO := Color("E8B04A")
const COR_AZUL := Color("3B7BD9")
const COR_DESLIGADO := Color("2E2836")
const COR_AVISO := Color(1.0, 0.6, 0.5)  ## cor de aviso do jogo (a do aviso do patio e do posicionador)
const COR_PLACA := Color(5 / 255.0, 4 / 255.0, 7 / 255.0, 0.8)
const MARGEM_TELA := 40.0
const LARGURA_PAINEL := 640.0

## false nos testes: Comecar e Voltar so avisam (sinais), sem trocar de cena.
var navegar := true
var confirmado := false
var campo: LineEdit
var botao: Button          ## Confirmar e, depois, Comecar
var dica: Label
var contagem: Label
var placa_nome: Label
var heroi: TextureRect
var placa: VBoxContainer   ## placa + heroi, no meio da clareira
var painel: PanelContainer
var botao_voltar: Button
var _comecou := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_montar()
	if navegar:
		get_tree().quit_on_go_back = false  # o Voltar do Android volta um passo (nao fecha o jogo)
	get_viewport().size_changed.connect(_posicionar)
	_posicionar()
	atualizar()


func _exit_tree() -> void:
	if navegar:
		get_tree().quit_on_go_back = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and navegar:
		voltar()


## Nome como esta escrito agora (sem os espacos das pontas).
func nome() -> String:
	return Nome.limpo(campo.text)


## Troca o que esta escrito (como se o jogador digitasse): tira o que nao vale e volta para
## o Confirmar.
func escrever(texto: String) -> void:
	var filtrado := Nome.filtrar(texto)
	if campo.text != filtrado:
		var caret := mini(campo.caret_column, filtrado.length())
		campo.text = filtrado
		campo.caret_column = caret
	confirmado = false
	atualizar()


## Botao: Confirmar (com nome valido) vira Comecar; Comecar comeca o jogo.
func apertar() -> void:
	if _comecou or not Nome.valido(campo.text):
		return
	if not confirmado:
		confirmado = true
		atualizar()
		return
	comecar()


## Comecar: uma vez so (o segundo toque nao faz nada: um heroi so).
func comecar() -> void:
	if _comecou or not confirmado or not Nome.valido(campo.text):
		return
	_comecou = true
	botao.disabled = true
	campo.editable = false
	var n := nome()
	comecou.emit(n)
	if navegar and not Telas.comecou(n):
		_comecou = false  # nao deu (nao deveria acontecer): deixa tentar de novo
		botao.disabled = false
		campo.editable = true
		if Telas.sem_copia_anterior:
			dica.text = TEXTO_SEM_COPIA  # sem espaco para a copia do jogo antigo: nada foi apagado
			dica.add_theme_color_override("font_color", COR_AVISO)  # M5h2: aviso, nao a cor da dica


## Voltar: volta para a tela de status, sem gravar nada (o save antigo fica intacto).
func voltar() -> void:
	if _comecou:
		return
	voltou.emit()
	if navegar:
		Telas.voltar_do_nome()


## Redesenha a placa, o botao e a dica a partir do que esta escrito.
func atualizar() -> void:
	var ok := Nome.valido(campo.text)
	var n := nome()
	placa_nome.text = n if n != "" else TEXTO_SEM_NOME
	placa_nome.add_theme_color_override("font_color", COR_OURO if n != "" else COR_VAZIO)
	botao.text = TEXTO_COMECAR if confirmado else TEXTO_CONFIRMAR
	botao.disabled = not ok or _comecou
	dica.text = TEXTO_CONFIRMADO if confirmado else (TEXTO_PODE if ok else TEXTO_FALTA)
	dica.add_theme_color_override("font_color", COR_TEXTO_2)  # a dica de sempre (o aviso sai)
	contagem.text = TEXTO_CONTAGEM % [campo.text.length(), Nome.MAXIMO]
	_posicionar()  # a placa muda de largura com o nome: centraliza de novo


# ---------------------------------------------------------------- montagem

## Painel no canto de cima a esquerda; heroi e placa no meio da clareira, a direita do painel.
func _posicionar() -> void:
	var tela := get_viewport_rect().size
	painel.position = Vector2(MARGEM_TELA, MARGEM_TELA)
	painel.size = Vector2(LARGURA_PAINEL, 0)
	placa.reset_size()
	var fim_painel := MARGEM_TELA + LARGURA_PAINEL
	var meio := maxf(tela.x / 2.0 + 20.0, fim_painel + placa.size.x / 2.0 + 20.0)
	meio = minf(meio, tela.x - placa.size.x / 2.0 - MARGEM_TELA)
	placa.position = (Vector2(meio - placa.size.x / 2.0, 210.0)).round()


func _texto(t: String, tamanho: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", FONTE)
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", COR_BORDA_DENTRO)
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func _caixa(fundo: Color, borda: Color, largura: int, margem: float) -> StyleBoxFlat:
	var c := StyleBoxFlat.new()
	c.bg_color = fundo
	c.border_color = borda
	c.set_border_width_all(largura)
	c.set_content_margin_all(margem)
	return c


func _montar() -> void:
	var fundo := TextureRect.new()
	fundo.texture = FUNDO
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # cortada no meio em telas estreitas
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fundo)

	# heroi com a placa do nome em cima
	placa = VBoxContainer.new()
	placa.name = "Placa"
	placa.alignment = BoxContainer.ALIGNMENT_CENTER
	placa.add_theme_constant_override("separation", ESPACO_PLACA)
	placa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(placa)
	var caixa_placa := PanelContainer.new()
	caixa_placa.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var estilo_placa := _caixa(COR_PLACA, COR_BORDA, 3, 0)
	estilo_placa.content_margin_left = 16
	estilo_placa.content_margin_right = 16
	estilo_placa.content_margin_top = 6
	estilo_placa.content_margin_bottom = 6
	caixa_placa.add_theme_stylebox_override("panel", estilo_placa)
	placa.add_child(caixa_placa)
	var linhas_placa := VBoxContainer.new()
	linhas_placa.add_theme_constant_override("separation", 0)
	caixa_placa.add_child(linhas_placa)
	var titulo_placa := _texto(TEXTO_TITULO_PLACA, 16, COR_TEXTO_3)
	titulo_placa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	linhas_placa.add_child(titulo_placa)
	placa_nome = _texto(TEXTO_SEM_NOME, 30, COR_VAZIO)
	placa_nome.name = "PlacaNome"
	placa_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	linhas_placa.add_child(placa_nome)
	heroi = TextureRect.new()
	heroi.name = "Heroi"
	heroi.texture = ANIMACOES.get_frame_texture(QUADRO_HEROI, 0)
	var lado := heroi.texture.get_size() * ESCALA_HEROI if heroi.texture else Vector2.ZERO
	heroi.custom_minimum_size = lado
	heroi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heroi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heroi.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	placa.add_child(heroi)

	# caixa "Como voce se chama?"
	painel = PanelContainer.new()
	painel.name = "Painel"
	var estilo := _caixa(COR_PAINEL, COR_BORDA, 4, 0)
	estilo.content_margin_left = 28
	estilo.content_margin_right = 28
	estilo.content_margin_top = 22
	estilo.content_margin_bottom = 22
	estilo.shadow_color = Color("050407")
	estilo.shadow_size = 0
	estilo.shadow_offset = Vector2(6, 6)
	painel.add_theme_stylebox_override("panel", estilo)
	add_child(painel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	painel.add_child(col)
	col.add_child(_texto(TEXTO_TOPO, 18, COR_LARANJA))
	col.add_child(_texto(TEXTO_PERGUNTA, 36, COR_TEXTO))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	col.add_child(linha)
	campo = LineEdit.new()
	campo.name = "Campo"
	campo.max_length = Nome.MAXIMO
	campo.placeholder_text = TEXTO_DICA_VAZIO
	campo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campo.custom_minimum_size = Vector2(0, ALTURA_TOQUE)
	campo.add_theme_font_override("font", FONTE)
	campo.add_theme_font_size_override("font_size", 30)
	campo.add_theme_color_override("font_color", COR_TEXTO)
	campo.add_theme_color_override("font_placeholder_color", COR_VAZIO)
	var estilo_campo := _caixa(COR_CAMPO, COR_BORDA, 4, 0)
	estilo_campo.content_margin_left = 16
	estilo_campo.content_margin_right = 16
	campo.add_theme_stylebox_override("normal", estilo_campo)
	var estilo_foco := estilo_campo.duplicate()
	estilo_foco.border_color = COR_AZUL
	campo.add_theme_stylebox_override("focus", estilo_foco)
	campo.text_changed.connect(escrever)
	campo.text_submitted.connect(func(_t): apertar())
	linha.add_child(campo)
	botao = Button.new()
	botao.name = "Botao"
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(0, ALTURA_TOQUE)
	botao.add_theme_font_override("font", FONTE)
	botao.add_theme_font_size_override("font_size", 24)
	for e in ["normal", "hover", "pressed"]:
		var c := _caixa(COR_AZUL, COR_BORDA_DENTRO, 4, 0)
		c.content_margin_left = 26
		c.content_margin_right = 26
		botao.add_theme_stylebox_override(e, c)
	var c_desl := _caixa(COR_DESLIGADO, COR_BORDA_DENTRO, 4, 0)
	c_desl.content_margin_left = 26
	c_desl.content_margin_right = 26
	botao.add_theme_stylebox_override("disabled", c_desl)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		botao.add_theme_color_override(c, COR_TEXTO)
	botao.add_theme_color_override("font_disabled_color", COR_TEXTO_2)
	botao.pressed.connect(apertar)
	linha.add_child(botao)
	var baixo := HBoxContainer.new()
	col.add_child(baixo)
	dica = _texto(TEXTO_FALTA, 18, COR_TEXTO_2)
	dica.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	baixo.add_child(dica)
	contagem = _texto("", 18, COR_TEXTO_2)
	baixo.add_child(contagem)

	botao_voltar = BotaoVoltar.criar(self, voltar)
