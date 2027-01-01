extends CanvasLayer
## HUD da base. Muda com o modo da camera (sinal Jogo.modo_camera_mudou):
## - chao: retrato e vida do heroi, botoes Tropas e Atacar, e "Subir na torre"
##   quando o mapa avisa que o heroi esta perto da torre (mostrar_subir).
## - torre: selo "Torre de comando", botoes Construir (abre a loja) e Descer.
## - rua (configurar_cena("rua")): retrato e vida, selo do saque (ouro juntado na rua,
##   vira ouro ao voltar pela ponte), sem torre e sem os botoes da base.
## Nivel do castelo no canto de cima (so na base), como o GDD pede; atualiza com o
## estado e a cada segundo (a melhoria termina pelo relogio).
## - mundo (configurar_cena("mundo"), lote M5e): como a rua, com o titulo do heroi ao lado do
##   nome ("Sobrevivente" ou "Rei") e, antes de fundar, o botao "Fundar vila" embaixo a
##   direita (longe do joystick, que nasce na metade esquerda, e da barra de cima).
## Pausa (ui/menu_pausa.gd, lote pausa/menu): a engrenagem no canto de cima a esquerda (o que
## fica a esquerda na barra anda MARGEM_ENGRENAGEM px) e o menu que ela abre. Esc e o Voltar do
## Android fecham antes a loja, o quartel e o que o mapa tiver aberto (fechar_aberto); no mapa o
## Voltar nao fecha mais o jogo.
## Mochila (ui/mochila.gd, lote L1): no mundo grande, no chao, o botao "Mochila" embaixo da barra
## de cima, a direita, abre o painel com o que o heroi tem (so para ver). Esc e o Voltar fecham.
## Recursos no topo (atualizam na hora, pelo sinal Jogo.recursos_mudaram) e aviso de
## ataque embaixo deles. Os paineis e botoes estao no grupo "hud_bloqueia": a camera e
## o joystick ignoram toques que comecam neles.

signal construcao_escolhida(tipo: String)  ## escolheu na loja: o mapa comeca a posicionar
signal guardada_escolhida(id: int)  ## escolheu uma guardada na loja: o mapa poe de volta (lote C1)
signal fundar_pedido  ## tocou em "Fundar vila" (mundo grande): o mapa abre a previa

const TEMPO_EM_BREVE := 1.2  ## s que o aviso "Em breve" fica na tela
const Loja := preload("res://construir/loja.gd")
const PainelQuartel := preload("res://quartel/painel_quartel.gd")
const MenuPausa := preload("res://ui/menu_pausa.gd")
const Mochila := preload("res://ui/mochila.gd")
const TEXTO_MOCHILA := "Mochila"
const TAMANHO_BOTAO_MOCHILA := Vector2(140, 80)  ## lote L1: 80 px de toque, como os outros
const Y_BOTAO_MOCHILA := 104.0                   ## px do topo: embaixo da barra de cima e do aviso de ataque (72 a 98)
const MARGEM_ENGRENAGEM := 72.0  ## o que fica a esquerda na barra de cima anda isto (lugar da engrenagem)
const TEXTO_NIVEL_CASTELO := "Castelo nível %d"
const TEXTO_FUNDAR := "Fundar vila"
const TAMANHO_BOTAO := Vector2(170, 80)  ## botoes de texto de baixo (como o "Subir na torre")
const MARGEM := 16.0                     ## da borda da tela ate os botoes de baixo
const COR_TITULO := Color(0.96, 0.77, 0.32)  ## titulo do heroi: dourado claro, legivel na barra escura
const COR_FUNDO_DESLIGADO := Color(0.36, 0.30, 0.22)  ## fundo do botao desligado (apagado, mas visivel)
const COR_TEXTO_DESLIGADO := Color(0.86, 0.81, 0.70)  ## texto do botao desligado

@onready var _valores := {
	"ouro": $Raiz/Topo/Linha/Ouro/Valor,
	"madeira": $Raiz/Topo/Linha/Madeira/Valor,
	"pedra": $Raiz/Topo/Linha/Pedra/Valor,
	"comida": $Raiz/Topo/Linha/Comida/Valor,
}

@onready var _raiz: Control = $Raiz
@onready var heroi_info: Control = $Raiz/Topo/Linha/Heroi
@onready var selo: Label = $Raiz/Topo/Linha/Selo
@onready var saque: Label = $Raiz/Topo/Linha/Saque
@onready var vida: ProgressBar = $Raiz/Topo/Linha/Heroi/Vida
@onready var construir: Button = $Raiz/Botoes/Construir
@onready var tropas: Button = $Raiz/Botoes/Tropas
@onready var atacar: Button = $Raiz/Botoes/Atacar
@onready var subir: Button = $Raiz/Subir
const TEXTO_SUBIR := "Subir na torre"
const TEXTO_CONSTRUIR_FOGUEIRA := "Construir"  ## lote F2: perto da fogueira
const TEXTO_SELO_TORRE := "Torre de comando"
const TEXTO_SELO_FOGUEIRA := "Fogueira"  ## lote F2: o selo da visao de cima com a fogueira
@onready var descer: Button = $Raiz/Descer
@onready var aviso: Label = $Raiz/Aviso
@onready var em_breve: Label = $Raiz/EmBreve

var loja: PanelContainer  ## construir/loja.gd (criada aqui, dentro da Raiz)
var nivel_castelo: Label  ## selo "Castelo nível N" no topo (criado aqui)
var nome_heroi: Label  ## nome do heroi ao lado do retrato (criado aqui; some sem nome)
var painel_quartel: PanelContainer  ## quartel/painel_quartel.gd (botao Tropas e toque no quartel)
var titulo_heroi: Label  ## "Sobrevivente" ou "Rei" ao lado do nome (so no mundo grande)
var fundar: Button       ## "Fundar vila" (so no mundo grande, antes de fundar e sem a previa)
var previa_aberta := false  ## a previa de fundar esta na tela (o mapa avisa): o botao some
var pausa: CanvasLayer     ## ui/menu_pausa.gd: a engrenagem e o menu de pausa (criado aqui)
var mochila: PanelContainer  ## ui/mochila.gd (lote L1): o que o heroi tem (criado aqui)
var botao_mochila: Button    ## "Mochila" (so no mundo grande, no chao)
## O mapa poe aqui quem fecha a previa, o construir e o mover (true se fechou algo): o Esc e o
## Voltar do Android fecham isso antes de abrir a pausa.
var fechar_aberto: Callable = func() -> bool: return false
var _perto_torre := false
var _cena := "base"
var _tween_em_breve: Tween


func _ready() -> void:
	Jogo.recursos_mudaram.connect(_atualizar)
	Jogo.estado_mudou.connect(_atualizar_aviso)
	Jogo.estado_mudou.connect(_atualizar_heroi)
	Jogo.modo_camera_mudou.connect(_aplicar_modo)
	subir.pressed.connect(_ao_subir)
	descer.pressed.connect(_ao_descer)
	nivel_castelo = Label.new()
	nivel_castelo.name = "NivelCastelo"
	nivel_castelo.add_theme_stylebox_override("normal", selo.get_theme_stylebox("normal"))
	nivel_castelo.add_theme_color_override("font_color", selo.get_theme_color("font_color"))
	nivel_castelo.add_theme_constant_override("outline_size", 0)
	nivel_castelo.add_theme_font_size_override("font_size", selo.get_theme_font_size("font_size"))
	nivel_castelo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	saque.add_sibling(nivel_castelo)
	nome_heroi = Label.new()
	nome_heroi.name = "NomeHeroi"
	nome_heroi.add_theme_font_size_override("font_size", 18)
	nome_heroi.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heroi_info.add_child(nome_heroi)
	heroi_info.move_child(nome_heroi, 1)  # entre o retrato e a vida
	titulo_heroi = Label.new()
	titulo_heroi.name = "TituloHeroi"
	titulo_heroi.add_theme_font_size_override("font_size", 14)
	titulo_heroi.add_theme_color_override("font_color", COR_TITULO)
	titulo_heroi.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heroi_info.add_child(titulo_heroi)
	heroi_info.move_child(titulo_heroi, 2)  # depois do nome
	fundar = criar_botao("Fundar", TEXTO_FUNDAR, 0.0)
	fundar.pressed.connect(func(): fundar_pedido.emit())
	Jogo.estado_mudou.connect(_atualizar_fundar)
	Jogo.estado_mudou.connect(_atualizar_nivel)
	Jogo.segundo_passou.connect(_atualizar_nivel)
	_atualizar_nivel()
	loja = Loja.new()
	loja.name = "Loja"
	_raiz.add_child(loja)
	construir.pressed.connect(loja.abrir)
	painel_quartel = PainelQuartel.new()
	painel_quartel.name = "PainelQuartel"
	_raiz.add_child(painel_quartel)
	tropas.pressed.connect(painel_quartel.abrir)
	mochila = Mochila.new()
	mochila.name = "Mochila"
	_raiz.add_child(mochila)
	botao_mochila = _criar_botao_mochila()
	botao_mochila.pressed.connect(mochila.abrir)
	loja.escolheu.connect(func(tipo: String): construcao_escolhida.emit(tipo))
	loja.escolheu_guardada.connect(func(id: int): guardada_escolhida.emit(id))
	var topo: PanelContainer = $Raiz/Topo
	var fundo_topo: StyleBox = topo.get_theme_stylebox("panel").duplicate()
	fundo_topo.content_margin_left += MARGEM_ENGRENAGEM
	topo.add_theme_stylebox_override("panel", fundo_topo)
	topo.custom_minimum_size.y = 60.0
	pausa = MenuPausa.new()
	pausa.name = "Pausa"
	pausa.fechar_outro = _fechar_outro
	pausa.previa_aberta = func() -> bool: return previa_aberta
	add_child(pausa)
	get_tree().quit_on_go_back = false  # no mapa o Voltar do Android abre a pausa
	_atualizar()
	_atualizar_aviso()
	_atualizar_heroi()
	_aplicar_modo(Jogo.modo_camera)
	get_viewport().size_changed.connect(_ajustar_area_segura)
	_ajustar_area_segura()


func _exit_tree() -> void:
	get_tree().quit_on_go_back = true


## Esc e Voltar do Android, antes de abrir a pausa: fecha a loja, o painel do quartel ou o que o
## mapa tiver aberto (previa, construir, mover). true se fechou algo.
func _fechar_outro() -> bool:
	if loja != null and loja.visible:
		loja.fechar()
		return true
	if painel_quartel != null and painel_quartel.visible:
		painel_quartel.fechar()
		return true
	if mochila != null and mochila.visible:
		mochila.fechar()
		return true
	return fechar_aberto.call()


## Lote L1: o botao "Mochila", como o "Subir na torre", no canto de cima a direita, logo embaixo
## da barra (longe dos botoes de baixo e do joystick).
func _criar_botao_mochila() -> Button:
	var b := criar_botao("BotaoMochila", TEXTO_MOCHILA, 0.0)
	b.custom_minimum_size = TAMANHO_BOTAO_MOCHILA
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_right = -MARGEM
	b.offset_left = b.offset_right - TAMANHO_BOTAO_MOCHILA.x
	b.offset_top = Y_BOTAO_MOCHILA
	b.offset_bottom = Y_BOTAO_MOCHILA + TAMANHO_BOTAO_MOCHILA.y
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.grow_vertical = Control.GROW_DIRECTION_END
	b.visible = false
	return b


## O mapa diz em que cena o HUD esta ("base" ou "rua") e o HUD se arruma.
func configurar_cena(nome: String) -> void:
	_cena = nome
	_aplicar_modo(Jogo.modo_camera)


## Botao de texto dourado (como o "Subir na torre") de TAMANHO_BOTAO no canto de baixo a direita,
## "direita" px antes da margem da direita. No grupo hud_bloqueia: o toque nele nao ataca nem
## mexe o joystick. Fica na Raiz (longe do recorte da tela no celular).
func criar_botao(nome: String, texto: String, direita: float) -> Button:
	var b := Button.new()
	b.name = nome
	b.text = texto
	b.add_to_group("hud_bloqueia")
	for estilo in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(estilo, subir.get_theme_stylebox(estilo))
	for cor in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(cor, subir.get_theme_color(cor))
	var desligado: StyleBoxFlat = subir.get_theme_stylebox("normal").duplicate()
	desligado.bg_color = COR_FUNDO_DESLIGADO
	b.add_theme_stylebox_override("disabled", desligado)
	b.add_theme_color_override("font_disabled_color", COR_TEXTO_DESLIGADO)
	b.add_theme_font_size_override("font_size", subir.get_theme_font_size("font_size"))
	b.custom_minimum_size = TAMANHO_BOTAO
	_raiz.add_child(b)
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_right = -MARGEM - direita
	b.offset_left = b.offset_right - TAMANHO_BOTAO.x
	b.offset_bottom = -MARGEM
	b.offset_top = b.offset_bottom - TAMANHO_BOTAO.y
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return b


## O mapa do mundo avisa quando a previa de fundar abre ou fecha (o botao some enquanto isso).
func mostrar_previa(aberta: bool) -> void:
	previa_aberta = aberta
	_atualizar_fundar()


func _atualizar_fundar() -> void:
	if fundar:
		fundar.visible = _cena == Jogo.CENA_MUNDO and not Jogo.vila_fundada() and not previa_aberta


## true se a loja ou o painel do quartel esta aberto: enquanto isso o mapa nao reage a
## toque nem a segurar (nada de mover construcao por baixo do painel).
func painel_aberto() -> bool:
	return (loja != null and loja.visible) or (painel_quartel != null and painel_quartel.visible) \
		or (mochila != null and mochila.visible)


## Lote F2: com a fogueira (sem torre) o mesmo botao diz "Construir" e abre a mesma visao de
## cima, e o selo do topo diz "Fogueira"; com a torre voltam "Subir na torre" e "Torre de comando".
func definir_texto_subir(com_fogueira: bool) -> void:
	var texto := TEXTO_CONSTRUIR_FOGUEIRA if com_fogueira else TEXTO_SUBIR
	if subir.text != texto:
		subir.text = texto
	selo.text = TEXTO_SELO_FOGUEIRA if com_fogueira else TEXTO_SELO_TORRE


## O mapa chama quando o heroi chega perto da torre de comando ou se afasta.
func mostrar_subir(perto: bool) -> void:
	_perto_torre = perto
	subir.visible = perto and Jogo.modo_camera == "chao" and tem_torre()


## true se esta cena tem modo torre: a base, e o mundo grande depois de fundar (lote M5f1).
func tem_torre() -> bool:
	return _cena == "base" or (_cena == Jogo.CENA_MUNDO and Jogo.vila_fundada())


## Aviso rapido "Em breve" no meio da tela (funcoes que ainda nao existem).
func mostrar_em_breve() -> void:
	em_breve.modulate.a = 1.0
	em_breve.show()
	if _tween_em_breve:
		_tween_em_breve.kill()
	_tween_em_breve = create_tween()
	_tween_em_breve.tween_interval(TEMPO_EM_BREVE)
	_tween_em_breve.tween_property(em_breve, "modulate:a", 0.0, 0.3)
	_tween_em_breve.tween_callback(em_breve.hide)


func _aplicar_modo(modo: String) -> void:
	var na_base := _cena == "base"
	var com_vila := tem_torre()  # a base, ou o mundo grande com a vila fundada (M5f2)
	var no_chao := modo == "chao" or not com_vila  # na rua (e no mundo sem vila) nao ha torre
	heroi_info.visible = no_chao
	tropas.visible = no_chao and com_vila
	atacar.visible = no_chao and na_base
	subir.visible = no_chao and tem_torre() and _perto_torre
	selo.visible = not no_chao
	saque.visible = not na_base
	construir.visible = not no_chao and com_vila
	if nivel_castelo:
		nivel_castelo.visible = na_base
	if titulo_heroi:
		titulo_heroi.visible = _cena == Jogo.CENA_MUNDO
	_atualizar_fundar()
	descer.visible = not no_chao
	em_breve.hide()
	if loja:
		loja.fechar()
	if painel_quartel:
		painel_quartel.fechar()
	if botao_mochila:
		botao_mochila.visible = _cena == Jogo.CENA_MUNDO and no_chao
	if mochila:
		mochila.fechar()


func _ao_subir() -> void:
	Jogo.mudar_modo_camera("torre")
	Save.salvar_agora()  # troca de modo e mudanca importante: grava na hora


func _ao_descer() -> void:
	Jogo.mudar_modo_camera("chao")
	Save.salvar_agora()


## A cada 2 batalhas a base e atacada: depois de 1 batalha, avisa que a proxima traz ataque.
func _atualizar_aviso() -> void:
	aviso.visible = Jogo.batalhas_desde_ataque >= 1


## Afasta a barra de cima e os botoes do recorte da camera / cantos arredondados
## do celular (DisplayServer.get_display_safe_area). Refeito ao girar a tela.
## No PC a "area segura" e a area sem a barra de tarefas, que nao tem a ver com a
## janela do jogo; por isso so vale no celular.
func _ajustar_area_segura() -> void:
	var m := Rect2()  # margens: position = esquerda/cima, size = direita/baixo
	if OS.has_feature("mobile"):
		var seguro := Rect2(DisplayServer.get_display_safe_area())
		var janela := Vector2(DisplayServer.window_get_size())
		var vista := get_viewport().get_visible_rect().size
		if seguro.size.x > 0 and janela.x > 0 and vista.x > 0:
			var escala := vista / janela  # pixels da tela -> coordenadas da HUD
			m.position = seguro.position * escala
			m.size = (janela - seguro.end) * escala
	_raiz.offset_left = maxf(m.position.x, 0.0)
	_raiz.offset_top = maxf(m.position.y, 0.0)
	_raiz.offset_right = -maxf(m.size.x, 0.0)
	_raiz.offset_bottom = -maxf(m.size.y, 0.0)
	if pausa:
		pausa.definir_margens(_raiz.offset_left, _raiz.offset_top, -_raiz.offset_right, -_raiz.offset_bottom)


## Nome e vida do heroi ao lado do retrato e o saque no selo (rua).
func _atualizar_heroi() -> void:
	nome_heroi.text = Jogo.nome_heroi()
	nome_heroi.visible = nome_heroi.text != ""
	titulo_heroi.text = Jogo.titulo_heroi()
	vida.max_value = Jogo.vida_maxima_heroi()
	vida.value = Jogo.heroi.get("vida", Jogo.vida_maxima_heroi())
	saque.text = "Saque: %d" % Jogo.saque_saida


func _atualizar_nivel() -> void:
	nivel_castelo.text = TEXTO_NIVEL_CASTELO % Jogo.nivel_castelo()


func _atualizar() -> void:
	for tipo in _valores:
		_valores[tipo].text = str(Jogo.recursos.get(tipo, 0))
