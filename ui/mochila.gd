extends PanelContainer
## Lote L1: a mochila do heroi (Jogo.inventario), so para ver: o que ele tem e o que cada coisa
## e. Inventario simples (GDD rev 287): sem usar, vender nem jogar fora por aqui. O HUD cria este
## painel e o botao "Mochila" (so no mundo grande, no chao); Esc e o Voltar do Android fecham.
## Atualiza quando o estado muda (ganhou o machado com a mochila aberta).

const Itens := preload("res://inventario/itens.gd")
const Estilo := preload("res://construir/estilo.gd")
const TITULO := "Mochila"
const TEXTO_VAZIA := "A mochila está vazia."
const TEXTO_FECHAR := "Fechar"
const TEXTO_FICA := "Ferramenta. Não se vende e não se perde, nem no desmaio."
const TEXTO_FERRAMENTA := "Ferramenta."
const LARGURA := 440.0
const TAMANHO_FECHAR := Vector2(160, 80)
const TAMANHO_TITULO := 22
const TAMANHO_TEXTO := 16
const LADO_ICONE := 32.0           ## icone do item (Itens.icone), a esquerda do nome
const ESPACO_ICONE := 44.0         ## margem do texto quando a linha tem icone

var lista: VBoxContainer      ## uma linha por item (ou o texto de vazia)
var fechar_botao: Button


func _ready() -> void:
	add_to_group("hud_bloqueia")
	add_theme_stylebox_override("panel", Estilo.painel())
	custom_minimum_size.x = LARGURA
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 12)
	add_child(coluna)
	var titulo := Label.new()
	titulo.name = "Titulo"
	titulo.text = TITULO
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", TAMANHO_TITULO)
	titulo.add_theme_color_override("font_color", Estilo.COR_OURO)
	coluna.add_child(titulo)
	lista = VBoxContainer.new()
	lista.name = "Lista"
	lista.add_theme_constant_override("separation", 8)
	coluna.add_child(lista)
	fechar_botao = Button.new()
	fechar_botao.name = "Fechar"
	fechar_botao.text = TEXTO_FECHAR
	fechar_botao.custom_minimum_size = TAMANHO_FECHAR
	fechar_botao.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Estilo.aplicar_ouro(fechar_botao)
	fechar_botao.pressed.connect(fechar)
	coluna.add_child(fechar_botao)
	Jogo.estado_mudou.connect(_ao_mudar_estado)
	hide()


func abrir() -> void:
	atualizar()
	show()
	reset_size()


func fechar() -> void:
	hide()


## Refaz a lista pelo Jogo.inventario (na ordem de Itens.ITENS).
func atualizar() -> void:
	for c in lista.get_children():
		lista.remove_child(c)
		c.queue_free()
	for id in Itens.ITENS:
		var q := Jogo.quantidade_item(id)
		if q <= 0:
			continue
		var nome := Itens.nome(id) if q == 1 else "%s (%d)" % [Itens.nome(id), q]
		var fica := not Itens.pode_vender(id) and not Itens.perde_no_desmaio(id)
		_linha(nome, TEXTO_FICA if fica else TEXTO_FERRAMENTA, Itens.icone(id))
	if lista.get_child_count() == 0:
		_linha(TEXTO_VAZIA, "")


## Uma linha: o texto e, se tiver, o icone a esquerda (filho do Label, que guarda a margem).
func _linha(nome: String, detalhe: String, icone: Texture2D = null) -> void:
	var l := Label.new()
	l.text = nome if detalhe == "" else "%s\n%s" % [nome, detalhe]
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = LARGURA - 40.0
	l.add_theme_font_size_override("font_size", TAMANHO_TEXTO)
	if icone != null:
		var margem := StyleBoxEmpty.new()
		margem.content_margin_left = ESPACO_ICONE
		l.add_theme_stylebox_override("normal", margem)
		l.custom_minimum_size.y = LADO_ICONE
		var t := TextureRect.new()
		t.name = "Icone"
		t.texture = icone
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.size = Vector2(LADO_ICONE, LADO_ICONE)
		l.add_child(t)
	lista.add_child(l)


func _ao_mudar_estado() -> void:
	if visible:
		atualizar()
