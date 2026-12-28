extends CanvasLayer
## Menu de pausa (lote pausa/menu): a engrenagem no canto de cima a esquerda do HUD (no chao e
## na torre) e o menu que ela abre. O HUD cria (ui/hud.gd) e passa as margens da area segura.
## - Engrenagem, Esc e o Voltar do Android abrem e fecham. Com loja, quartel, previa, construir
##   ou mover aberto, o Esc e o Voltar fecham isso primeiro (fechar_outro, do HUD).
## - Aberto: get_tree().paused. Obras, producao e treino seguem pela hora do sistema
##   (Jogo.agora()); o relogio do dia para (ja para com a arvore pausada).
## - Itens: Continuar, Musica, Efeitos, Tela cheia (so no PC) e Voltar ao menu (grava, despausa
##   e abre a tela inicial). Volumes e tela cheia por inicio/opcoes.gd, valendo na hora.
## - Abre no Continuar; mouse, setas (cima/baixo escolhem, esquerda/direita mudam) e Enter.
## Camada propria (CAMADA), acima do HUD e dos botoes da previa; anda com a arvore pausada.

signal foi_para_inicio  ## testes: "Voltar ao menu" com navegar = false

const Opcoes := preload("res://inicio/opcoes.gd")
const Estilo := preload("res://construir/estilo.gd")
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")
const ICONE := preload("res://assets/ui/icones/engrenagem.png")
const ICONE_APERTADO := preload("res://assets/ui/icones/engrenagem_apertada.png")
const LANTERNA := preload("res://assets/ui/inicial/marca_lanterna.png")   ## 144x36: 6 quadros

const CAMADA := 20   ## acima do HUD (3) e dos botoes da previa (5), abaixo do "Carregando" (100)
const TITULO := "Pausa"
const FRASE := "O jogo é salvo antes de sair."
const ITENS := ["continuar", "musica", "efeitos", "tela_cheia", "menu"]
const NOMES := {"continuar": "Continuar", "musica": "Música", "efeitos": "Efeitos",
	"tela_cheia": "Tela cheia", "menu": "Voltar ao menu"}
const TEXTO_LIGADA := "ligada"
const TEXTO_DESLIGADA := "desligada"

# engrenagem
const TOQUE_ENGRENAGEM := Vector2(80, 80)     ## em (0, 0)
const QUADRADO := Rect2(14, 6, 48, 48)
const RECT_ICONE := Rect2(22, 14, 32, 32)
# menu
const COR_VEU := Color(5 / 255.0, 4 / 255.0, 7 / 255.0, 0.6)          ## 050407 60%
const COR_FAIXA := Color(8 / 255.0, 6 / 255.0, 11 / 255.0, 0.94)      ## 08060B 94%
const COR_BORDA := Color("5C402E")
const LARGURA_FAIXA := 600.0
const BORDA := 3
const COR_TITULO := Color("FFF7E0")
const LETRA_TITULO := 64
const POS_TITULO := Vector2(100, 40)
const RISCOS := [[Rect2(100, 123, 180, 6), Color("C8602E")], [Rect2(100, 129, 180, 6), Color("5A2A20")]]
const X_LINHA := 32.0
const TAMANHO_LINHA := Vector2(560, 80)
const TOPO_PRIMEIRA := 157.0      ## no PC; no celular (sem Tela cheia) tudo DESCE_CELULAR mais baixo
const DESCE_CELULAR := 40.0
const X_NOME := 100.0
const LETRA_GRANDE := 44          ## Continuar e Voltar ao menu
const LETRA_PEQUENA := 30         ## Musica, Efeitos e Tela cheia
const SOMBRA := 3
const COR_SOMBRA := Color("050407")
const COR_ITEM := Color("CFC4B8")
const COR_ESCOLHIDO := Color("E8B04A")
const LETRA_FRASE := 18
const COR_FRASE := Color("A79DB8")
const QUADRO_LANTERNA := Vector2(24, 36)
const QUADROS_LANTERNA := 6
const MS_POR_QUADRO := 110
const TAMANHO_LANTERNA := Vector2(48, 72)
const DESCE_LANTERNA := 4.0       ## topo da linha + 4
# volume
const X_BARRA := 224.0
const TAMANHO_BARRA := Vector2(260, 16)
const DESCE_BARRA := 32.0
const COR_BARRA := Color("1E140F")
const COR_CHEIO := Color("F2C14E")
const TAMANHO_PINO := Vector2(20, 36)
const COR_PINO := Color("FFF7E0")
const PX_POR_PONTO := 2.4         ## pino em x 224 + volume * 2,4
const X_NUMERO := 502.0
const LETRA_NUMERO := 26
const PASSO := 5
# tela cheia
const X_CHAVE := 272.0
const TAMANHO_CHAVE := Vector2(72, 36)
const DESCE_CHAVE := 22.0
const LADO_PINO_CHAVE := 30.0
const X_TEXTO_CHAVE := 362.0

## false nos testes: "Voltar ao menu" so grava, despausa e emite foi_para_inicio.
var navegar := true
## true no celular (sem Tela cheia, tudo 40 px mais baixo). Os testes trocam antes de por na arvore.
var eh_celular := OS.has_feature("mobile")
## O HUD poe aqui quem fecha loja, quartel, previa, construir ou mover (true se fechou algo).
var fechar_outro: Callable = func() -> bool: return false
## O HUD diz se a previa de fundar esta aberta: o Voltar do Android ela mesma trata.
var previa_aberta: Callable = func() -> bool: return false

var raiz: Control               ## area segura (margens do HUD)
var engrenagem: Button
var quadrado: Panel
var icone: TextureRect
var painel: Control             ## o menu (veu, faixa e linhas); escondido = fechado
var linhas := {}                ## item -> Button
var lanterna: TextureRect
var frase: Label
var escolhido := ""
var volumes := {"musica": 80, "efeitos": 80}   ## 0 a 100
var tela_cheia := false
var _cartao := {}               ## "normal"/"apertado" -> StyleBox (cores do Estilo.aplicar_cartao)
var _quadro := -1


func _ready() -> void:
	layer = CAMADA
	process_mode = Node.PROCESS_MODE_ALWAYS
	var molde := Button.new()
	Estilo.aplicar_cartao(molde)
	_cartao.normal = molde.get_theme_stylebox("normal")
	_cartao.apertado = molde.get_theme_stylebox("pressed")
	molde.free()
	raiz = Control.new()
	raiz.name = "Raiz"
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)
	_montar_menu()
	_montar_engrenagem()
	arrumar()
	escolher("continuar")
	painel.hide()
	_atualizar_engrenagem()


func _exit_tree() -> void:
	if aberto() and is_inside_tree():
		get_tree().paused = false


func _process(_delta: float) -> void:
	if aberto():
		animar(Time.get_ticks_msec())


## Margens da area segura do celular (as mesmas da Raiz do HUD).
func definir_margens(esquerda: float, cima: float, direita: float, baixo: float) -> void:
	raiz.offset_left = esquerda
	raiz.offset_top = cima
	raiz.offset_right = -direita
	raiz.offset_bottom = -baixo
	for n in [$Raiz/Menu/Veu, $Raiz/Menu/Faixa]:
		n.offset_left = -esquerda
		n.offset_top = -cima
		n.offset_bottom = baixo
	$Raiz/Menu/Veu.offset_right = direita


func aberto() -> bool:
	return painel != null and painel.visible


## Abre o menu: pausa a arvore, le as opcoes e escolhe o Continuar.
func abrir() -> void:
	if aberto():
		return
	var d := Opcoes.carregar()
	volumes.musica = int(roundf(d.musica * 100.0 / PASSO)) * PASSO
	volumes.efeitos = int(roundf(d.efeitos * 100.0 / PASSO)) * PASSO
	tela_cheia = d.tela_cheia
	painel.show()
	arrumar()
	escolher("continuar")
	animar(Time.get_ticks_msec())
	get_tree().paused = true
	_atualizar_engrenagem()


## Fecha o menu e despausa.
func fechar() -> void:
	if not aberto():
		return
	painel.hide()
	get_tree().paused = false
	_atualizar_engrenagem()


func alternar() -> void:
	if aberto():
		fechar()
	else:
		abrir()


## Esc e Voltar do Android: fecha o menu; sem menu, fecha o que estiver aberto (loja,
## quartel, previa, construir, mover); sem nada, abre o menu. android = true: com a previa de
## fundar aberta nao faz nada (a previa trata o Voltar dela).
func voltar(android := false) -> void:
	if aberto():
		fechar()
	elif android and previa_aberta.call():
		return
	elif not fechar_outro.call():
		abrir()


## Itens que aparecem, na ordem (no celular sem a Tela cheia).
func itens_visiveis() -> Array:
	return ITENS.filter(func(k): return k != "tela_cheia" or not eh_celular)


## Topo da linha do item (PC: 157, 237, 317, 397, 477; celular: 197, 277, 357, 437).
func topo(item: String) -> float:
	return TOPO_PRIMEIRA + (DESCE_CELULAR if eh_celular else 0.0) + itens_visiveis().find(item) * TAMANHO_LINHA.y


## Poe as linhas, a frase e os desenhos das opcoes no lugar.
func arrumar() -> void:
	linhas.tela_cheia.visible = not eh_celular
	for k in itens_visiveis():
		linhas[k].position = Vector2(X_LINHA, topo(k))
	frase.position = Vector2(X_NOME, TOPO_PRIMEIRA + (DESCE_CELULAR if eh_celular else 0.0)
		+ itens_visiveis().size() * TAMANHO_LINHA.y)
	for k in volumes:
		_desenhar_volume(k)
	_desenhar_chave()
	_por_lanterna()


## Marca o item: dourado e a lanterna no canto dele.
func escolher(item: String) -> void:
	if not item in itens_visiveis():
		return
	escolhido = item
	for k in linhas:
		rotulo(k).add_theme_color_override("font_color", COR_ESCOLHIDO if k == item else COR_ITEM)
	_por_lanterna()


## Anda a escolha "passo" itens (setas cima e baixo), sem dar a volta.
func mover_escolha(passo: int) -> void:
	var lista := itens_visiveis()
	var i := clampi(lista.find(escolhido) + passo, 0, lista.size() - 1)
	escolher(lista[i])


## Enter ou toque no item: Continuar fecha, Tela cheia liga/desliga, Voltar ao menu sai.
func ativar(item := escolhido) -> void:
	match item:
		"continuar":
			fechar()
		"tela_cheia":
			definir_tela_cheia(not tela_cheia)
		"menu":
			voltar_ao_menu()


## Setas esquerda e direita: muda o volume (de 5 em 5) ou a tela cheia.
func ajustar(lado: int) -> void:
	if escolhido in volumes:
		definir_volume(escolhido, volumes[escolhido] + lado * PASSO)
	elif escolhido == "tela_cheia":
		definir_tela_cheia(lado > 0)


## Volume de 0 a 100 (de 5 em 5), gravado e aplicado na hora.
func definir_volume(canal: String, valor: int) -> void:
	volumes[canal] = clampi(int(roundf(float(valor) / PASSO)) * PASSO, 0, 100)
	_desenhar_volume(canal)
	_gravar_opcoes()


func definir_tela_cheia(ligada: bool) -> void:
	tela_cheia = ligada
	_desenhar_chave()
	_gravar_opcoes()


## Grava a partida, despausa e abre a tela inicial.
func voltar_ao_menu() -> void:
	if not Save.bloqueado:
		Save.salvar_agora()
	painel.hide()
	get_tree().paused = false
	_atualizar_engrenagem()
	if navegar:
		Telas.ir_para("inicio", "salvo")
	else:
		foi_para_inicio.emit()


## O texto do item.
func rotulo(item: String) -> Label:
	return linhas[item].get_node("Nome")


## Quadro da lanterna para o tempo "ms" (6 quadros, 110 ms cada, em ciclo).
@warning_ignore("integer_division")
func animar(ms: int) -> void:
	var q := (ms / MS_POR_QUADRO) % QUADROS_LANTERNA
	if q != _quadro:
		_quadro = q
		(lanterna.texture as AtlasTexture).region = Rect2(Vector2(q * QUADRO_LANTERNA.x, 0), QUADRO_LANTERNA)


func quadro_lanterna() -> int:
	return _quadro


func _unhandled_input(event: InputEvent) -> void:
	if not is_inside_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		voltar()
	elif not aberto():
		return
	elif event.is_action_pressed("ui_up"):
		mover_escolha(-1)
	elif event.is_action_pressed("ui_down"):
		mover_escolha(1)
	elif event.is_action_pressed("ui_left"):
		ajustar(-1)
	elif event.is_action_pressed("ui_right"):
		ajustar(1)
	elif event.is_action_pressed("ui_accept"):
		ativar()
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		voltar(true)


func _gravar_opcoes() -> void:
	var d := {"musica": volumes.musica / 100.0, "efeitos": volumes.efeitos / 100.0, "tela_cheia": tela_cheia}
	Opcoes.salvar(d)
	Opcoes.aplicar(d, eh_celular)


func _atualizar_engrenagem() -> void:
	var apertada := aberto() or engrenagem.button_pressed
	icone.texture = ICONE_APERTADO if apertada else ICONE
	quadrado.add_theme_stylebox_override("panel", _cartao.apertado if apertada else _cartao.normal)


func _por_lanterna() -> void:
	if lanterna == null or not linhas.has(escolhido):
		return
	lanterna.position = Vector2(X_LINHA, topo(escolhido) + DESCE_LANTERNA)


func _desenhar_volume(canal: String) -> void:
	var linha: Button = linhas[canal]
	var v: int = volumes[canal]
	var barra: Panel = linha.get_node("Barra")
	var cheio: ColorRect = barra.get_node("Cheio")
	cheio.size = Vector2((TAMANHO_BARRA.x - 2 * BORDA) * v / 100.0, TAMANHO_BARRA.y - 2 * BORDA)
	var pino: ColorRect = linha.get_node("Pino")
	pino.position = Vector2(X_BARRA - X_LINHA + v * PX_POR_PONTO,
		DESCE_BARRA + (TAMANHO_BARRA.y - TAMANHO_PINO.y) / 2.0)
	var numero: Label = linha.get_node("Numero")
	numero.text = str(v)
	numero.size = Vector2(0, TAMANHO_LINHA.y)


func _desenhar_chave() -> void:
	var linha: Button = linhas.tela_cheia
	var chave: Panel = linha.get_node("Chave")
	var fundo: StyleBoxFlat = chave.get_theme_stylebox("panel")
	fundo.bg_color = COR_CHEIO if tela_cheia else COR_BARRA
	var pino: ColorRect = chave.get_node("Pino")
	pino.position = Vector2(TAMANHO_CHAVE.x - BORDA - LADO_PINO_CHAVE if tela_cheia else float(BORDA),
		(TAMANHO_CHAVE.y - LADO_PINO_CHAVE) / 2.0)
	var texto: Label = linha.get_node("Estado")
	texto.text = TEXTO_LIGADA if tela_cheia else TEXTO_DESLIGADA
	texto.size = Vector2(0, TAMANHO_LINHA.y)


# ---------------------------------------------------------------- montagem

func _texto(t: String, tamanho: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", FONTE)
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", COR_SOMBRA)
	l.add_theme_constant_override("shadow_offset_x", SOMBRA)
	l.add_theme_constant_override("shadow_offset_y", SOMBRA)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _retangulo(pai: Control, r: Rect2, cor: Color, nome := "") -> ColorRect:
	var c := ColorRect.new()
	if nome != "":
		c.name = nome
	c.color = cor
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(c)
	return c


func _caixa(fundo: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.border_color = COR_BORDA
	s.set_border_width_all(BORDA)
	return s


func _montar_engrenagem() -> void:
	engrenagem = Button.new()
	engrenagem.name = "Engrenagem"
	engrenagem.flat = true
	engrenagem.focus_mode = Control.FOCUS_NONE
	engrenagem.position = Vector2.ZERO
	engrenagem.size = TOQUE_ENGRENAGEM
	engrenagem.add_to_group("hud_bloqueia")
	for e in ["normal", "hover", "pressed", "focus", "disabled"]:
		engrenagem.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	raiz.add_child(engrenagem)
	quadrado = Panel.new()
	quadrado.name = "Quadrado"
	quadrado.position = QUADRADO.position
	quadrado.size = QUADRADO.size
	quadrado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	engrenagem.add_child(quadrado)
	icone = TextureRect.new()
	icone.name = "Icone"
	icone.texture = ICONE
	icone.position = RECT_ICONE.position
	icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icone.size = RECT_ICONE.size
	icone.stretch_mode = TextureRect.STRETCH_SCALE
	icone.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	engrenagem.add_child(icone)
	engrenagem.button_down.connect(_atualizar_engrenagem)
	engrenagem.button_up.connect(_atualizar_engrenagem)
	engrenagem.pressed.connect(alternar)


func _montar_menu() -> void:
	painel = Control.new()
	painel.name = "Menu"
	painel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(painel)
	var veu := ColorRect.new()
	veu.name = "Veu"
	veu.color = COR_VEU
	veu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veu.mouse_filter = Control.MOUSE_FILTER_STOP   # nada passa para o jogo por baixo
	painel.add_child(veu)
	var faixa := Panel.new()
	faixa.name = "Faixa"
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = COR_FAIXA
	estilo.border_color = COR_BORDA
	estilo.border_width_right = BORDA
	faixa.add_theme_stylebox_override("panel", estilo)
	faixa.anchor_bottom = 1.0
	faixa.offset_right = LARGURA_FAIXA
	faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.add_child(faixa)
	var titulo := _texto(TITULO, LETRA_TITULO, COR_TITULO)
	titulo.name = "Titulo"
	titulo.position = POS_TITULO
	painel.add_child(titulo)
	for r in RISCOS:
		_retangulo(painel, r[0], r[1])
	for k in ITENS:
		painel.add_child(_linha(k))
	frase = _texto(FRASE, LETRA_FRASE, COR_FRASE)
	frase.name = "Frase"
	frase.remove_theme_color_override("font_shadow_color")
	painel.add_child(frase)
	var marca := AtlasTexture.new()
	marca.atlas = LANTERNA
	lanterna = TextureRect.new()
	lanterna.name = "Lanterna"
	lanterna.texture = marca
	lanterna.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lanterna.size = TAMANHO_LANTERNA
	lanterna.stretch_mode = TextureRect.STRETCH_SCALE
	lanterna.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lanterna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.add_child(lanterna)
	animar(0)


## Linha do menu: botao 560x80 so com texto (o nome em x 100); Musica e Efeitos com a barra,
## o pino e o numero; Tela cheia com a chave e "ligada"/"desligada".
func _linha(item: String) -> Button:
	var b := Button.new()
	b.name = item.to_pascal_case()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.size = TAMANHO_LINHA
	for e in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	var grande: bool = item in ["continuar", "menu"]
	var nome := _texto(NOMES[item], LETRA_GRANDE if grande else LETRA_PEQUENA, COR_ITEM)
	nome.name = "Nome"
	nome.position = Vector2(X_NOME - X_LINHA, 0)
	nome.size = Vector2(nome.get_minimum_size().x, TAMANHO_LINHA.y)
	nome.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(nome)
	if item in volumes:
		var barra := Panel.new()
		barra.name = "Barra"
		barra.add_theme_stylebox_override("panel", _caixa(COR_BARRA))
		barra.position = Vector2(X_BARRA - X_LINHA, DESCE_BARRA)
		barra.size = TAMANHO_BARRA
		barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(barra)
		_retangulo(barra, Rect2(Vector2(BORDA, BORDA), Vector2.ZERO), COR_CHEIO, "Cheio")
		_retangulo(_retangulo(b, Rect2(Vector2.ZERO, TAMANHO_PINO), COR_BARRA, "Pino"), Rect2(3, 3, 14, 30), COR_PINO)
		var numero := _texto("", LETRA_NUMERO, COR_TITULO)
		numero.name = "Numero"
		numero.position = Vector2(X_NUMERO - X_LINHA, 0)
		b.add_child(numero)
		var toque := Control.new()   # toque e arrasto na barra (80 de altura)
		toque.name = "Toque"
		toque.position = Vector2(X_BARRA - X_LINHA, 0)
		toque.size = Vector2(TAMANHO_BARRA.x, TAMANHO_LINHA.y)
		toque.mouse_filter = Control.MOUSE_FILTER_STOP
		toque.gui_input.connect(_toque_na_barra.bind(item, toque))
		toque.mouse_entered.connect(func(): escolher(item))
		b.add_child(toque)
	elif item == "tela_cheia":
		var chave := Panel.new()
		chave.name = "Chave"
		chave.add_theme_stylebox_override("panel", _caixa(COR_BARRA))
		chave.position = Vector2(X_CHAVE - X_LINHA, DESCE_CHAVE)
		chave.size = TAMANHO_CHAVE
		chave.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(chave)
		_retangulo(chave, Rect2(Vector2.ZERO, Vector2(LADO_PINO_CHAVE, LADO_PINO_CHAVE)), COR_PINO, "Pino")
		var estado := _texto("", LETRA_NUMERO, COR_TITULO)
		estado.name = "Estado"
		estado.position = Vector2(X_TEXTO_CHAVE - X_LINHA, 0)
		b.add_child(estado)
	b.mouse_entered.connect(func(): escolher(item))
	b.pressed.connect(func():
		escolher(item)
		ativar(item))
	linhas[item] = b
	return b


## Toque ou arrasto na barra de volume: o volume vai para onde o dedo esta (de 5 em 5).
func _toque_na_barra(event: InputEvent, item: String, toque: Control) -> void:
	var apertou: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	var arrastou: bool = (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT) \
		or event is InputEventScreenDrag
	if not (apertou or arrastou):
		return
	escolher(item)
	var x: float = event.position.x - TAMANHO_PINO.x / 2.0   # o meio do pino no dedo
	definir_volume(item, int(roundf(x / PX_POR_PONTO)))
	toque.accept_event()
