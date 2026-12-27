extends PanelContainer
## Loja de construcoes (modo torre, botao Construir do HUD). Um cartao por construcao
## de Jogo.TIPOS_LOJA: arte, nome e custo. O cartao fica apagado e com o motivo quando
## nao da para comprar (Jogo.motivo_nao_compra: nivel do castelo, limite ou recurso).
## Escolher um cartao emite "escolheu" e fecha; quem posiciona e o mapa.
## Guardadas (lote C1): se ha uma construcao guardada do tipo, o cartao dele fica aceso,
## sem custo e com "Guardada, grátis" (ou "N guardadas"): escolher emite
## "escolheu_guardada" com o id_unico da primeira, para por de volta de graca. A guardada
## conta no limite do tipo (Jogo.motivo_nao_compra continua dizendo o limite).
## Fica no grupo "hud_bloqueia": tocar na loja nao seleciona o chao.

signal escolheu(tipo: String)
signal escolheu_guardada(id: int)

const Estilo := preload("res://construir/estilo.gd")
const TITULO := "Construir"
const TEXTO_FECHAR := "Fechar"
const LADO_ARTE := 64.0           ## px da arte no cartao (128 / 2)
const LARGURA_CARTAO := 150.0
const ICONES := {
	"ouro": preload("res://assets/ui/icones/ouro.png"),
	"madeira": preload("res://assets/ui/icones/madeira.png"),
	"pedra": preload("res://assets/ui/icones/pedra.png"),
	"comida": preload("res://assets/ui/icones/comida.png"),
}
const LADO_ICONE := 20.0
const COR_APAGADO := Color(1, 1, 1, 0.45)
const COR_MOTIVO := Color(1.0, 0.55, 0.45)
const COR_GUARDADA := Color(0.55, 0.9, 0.55)
const TEXTO_GUARDADA := "Guardada, grátis"
const TEXTO_GUARDADAS := "%d guardadas"
const GRUPO_HUD := "hud_bloqueia"

## tipo -> Button do cartao (para os testes e para atualizar).
var cartoes := {}
var _motivos := {}   ## tipo -> Label do motivo
var _custos := {}    ## tipo -> linha do custo (some no cartao da guardada)
var _artes := {}     ## tipo -> desenho do cartao (o estagio pela regra de Jogo.estagio_desenho)
var _grade: GridContainer
var fechar_botao: Button


func _ready() -> void:
	add_to_group(GRUPO_HUD)
	theme = load("res://ui/tema.tres")
	add_theme_stylebox_override("panel", Estilo.painel())
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 12)
	add_child(coluna)
	var topo := HBoxContainer.new()
	coluna.add_child(topo)
	var titulo := Label.new()
	titulo.text = TITULO
	titulo.add_theme_font_size_override("font_size", 22)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(titulo)
	fechar_botao = Button.new()
	fechar_botao.text = TEXTO_FECHAR
	fechar_botao.custom_minimum_size = Vector2(100, 80)
	fechar_botao.pressed.connect(fechar)
	Estilo.aplicar_ouro(fechar_botao)
	topo.add_child(fechar_botao)
	_grade = GridContainer.new()
	_grade.columns = 4  # 8 cartoes (o muro do C4 e a tocha do F3) em 2 linhas: a loja nao cresce para baixo
	_grade.add_theme_constant_override("h_separation", 12)
	_grade.add_theme_constant_override("v_separation", 12)
	coluna.add_child(_grade)
	for tipo in Jogo.TIPOS_LOJA:
		_criar_cartao(tipo)
	Jogo.recursos_mudaram.connect(atualizar)
	Jogo.estado_mudou.connect(atualizar)
	hide()


## Mostra a loja no meio da tela, com os cartoes atualizados.
func abrir() -> void:
	atualizar()
	show()
	reset_size()
	var tela := get_viewport().get_visible_rect().size
	position = ((tela - size) / 2.0).round()


func fechar() -> void:
	hide()


## Apaga os cartoes que nao da para comprar e mostra o motivo.
func atualizar() -> void:
	for tipo in cartoes:
		var motivo := Jogo.motivo_nao_compra(tipo)
		var b: Button = cartoes[tipo]
		var g := Jogo.guardadas(tipo)
		var n := g.size()
		_artes[tipo].texture = Jogo.ficha(tipo).textura_do_estagio(
			Jogo.estagio_desenho(g[0] if n > 0 else {}, tipo))
		_artes[tipo].texture = Jogo.ficha(tipo).primeiro_quadro(_artes[tipo].texture)
		var l: Label = _motivos[tipo]
		_custos[tipo].visible = n == 0
		if n > 0:
			b.disabled = false
			b.modulate = Color.WHITE
			l.text = TEXTO_GUARDADA if n == 1 else TEXTO_GUARDADAS % n
			l.add_theme_color_override("font_color", COR_GUARDADA)
			l.visible = true
			continue
		b.disabled = motivo != ""
		b.modulate = COR_APAGADO if motivo != "" else Color.WHITE
		l.text = motivo
		l.add_theme_color_override("font_color", COR_MOTIVO)
		l.visible = motivo != ""


func _criar_cartao(tipo: String) -> void:
	var f := Jogo.ficha(tipo)
	var b := Button.new()
	b.name = tipo.to_pascal_case()
	b.custom_minimum_size = Vector2(LARGURA_CARTAO, 0)
	Estilo.aplicar_cartao(b)
	b.pressed.connect(func(): _escolher(tipo))
	var caixa := VBoxContainer.new()
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caixa.add_theme_constant_override("separation", 4)
	b.add_child(caixa)
	var arte := TextureRect.new()
	arte.texture = f.textura
	_artes[tipo] = arte
	arte.custom_minimum_size = Vector2(LADO_ARTE, LADO_ARTE)
	arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(arte)
	var nome := Label.new()
	nome.text = f.nome
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(nome)
	var custo := HBoxContainer.new()
	custo.alignment = BoxContainer.ALIGNMENT_CENTER
	custo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	custo.add_theme_constant_override("separation", 4)
	caixa.add_child(custo)
	for recurso in f.custo:
		var icone := TextureRect.new()
		icone.texture = ICONES.get(recurso)
		icone.custom_minimum_size = Vector2(LADO_ICONE, LADO_ICONE)
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		custo.add_child(icone)
		var valor := Label.new()
		valor.text = str(f.custo[recurso])
		valor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		custo.add_child(valor)
	var motivo := Label.new()
	motivo.add_theme_color_override("font_color", COR_MOTIVO)
	motivo.add_theme_font_size_override("font_size", 14)
	motivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	motivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(motivo)
	_grade.add_child(b)
	cartoes[tipo] = b
	_motivos[tipo] = motivo
	_custos[tipo] = custo
	# o Button nao cresce sozinho com os filhos: o tamanho vem da caixa (mais a margem)
	Estilo.encaixar_conteudo(b, caixa, LARGURA_CARTAO)


func _escolher(tipo: String) -> void:
	var g := Jogo.guardadas(tipo)
	if not g.is_empty():
		fechar()
		escolheu_guardada.emit(int(g[0].id_unico))
		return
	if Jogo.motivo_nao_compra(tipo) != "":
		return
	fechar()
	escolheu.emit(tipo)
