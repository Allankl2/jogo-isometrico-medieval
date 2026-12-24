extends PanelContainer
## Painel do quartel (tocar no quartel, no chao ou na torre, ou o botao Tropas do HUD).
## Cartoes das tropas (arte, nome, custo, tempo; apagados com o motivo: nivel do quartel,
## fila cheia, exercito cheio, recurso), a fila de treino (com o tempo do primeiro e um X
## para cancelar cada um), o exercito e o botao Melhorar quartel.
## Treinar, cancelar e melhorar gravam na hora. Fica no grupo "hud_bloqueia".

signal pediu_melhorar   ## o mapa confere o patio do nivel novo e melhora

const Estilo := preload("res://construir/estilo.gd")
const ICONES := {
	"ouro": preload("res://assets/ui/icones/ouro.png"),
	"madeira": preload("res://assets/ui/icones/madeira.png"),
	"pedra": preload("res://assets/ui/icones/pedra.png"),
	"comida": preload("res://assets/ui/icones/comida.png"),
}
const TEXTO_TITULO := "Quartel nível %d"
const TEXTO_MELHORANDO := " (melhorando: treina como nível %d)"
const TEXTO_SEM_QUARTEL := "Sem quartel"
const TEXTO_FILA := "Fila de treino (%d/%d)"
const TEXTO_EXERCITO := "Exército: %d/%d (a fila conta)"
const TEXTO_MELHORAR := "Melhorar quartel (%s, %d s)"
const TEXTO_FECHAR := "Fechar"
const TEXTO_TEMPO := "%d s"
## Sempre que a fila e remontada com o painel aberto (cancelou, ou um treino terminou), os X
## andam e o X seguinte cai embaixo do dedo: um toque logo depois nao pode cancelar outro
## treino. ms (gesto de interface, nada salvo).
const TRAVA_CANCELAR_MS := 350
const LADO_ARTE := 48.0
const LARGURA_CARTAO := 150.0
const LADO_TOQUE := 80.0   ## area de toque minima (px) de todo botao, o X da fila tambem
const LADO_ICONE := 18.0
const COR_APAGADO := Color(1, 1, 1, 0.45)
const COR_MOTIVO := Color(1.0, 0.55, 0.45)
const GRUPO_HUD := "hud_bloqueia"

var titulo: Label
var fechar_botao: Button
var cartoes := {}          ## tipo -> Button
var _motivos := {}         ## tipo -> Label
var fila_titulo: Label
var fila_caixa: HBoxContainer
var botoes_cancelar := []  ## Button por item da fila, na ordem
var _tempos := []          ## Label do tempo de cada item da fila
var _ids_fila := []        ## ids da fila desenhada (remonta so quando muda)
var _trava_x_ms := -100000   ## hora (ms) em que a fila foi remontada ou um X foi usado
var exercito_texto: Label
var melhorar_botao: Button
var melhorar_motivo: Label
## O mapa diz se o patio do nivel novo nao cabe (Callable que devolve o motivo ou "").
var checar_patio: Callable


func _ready() -> void:
	add_to_group(GRUPO_HUD)
	theme = load("res://ui/tema.tres")
	add_theme_stylebox_override("panel", Estilo.painel())
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 10)
	add_child(coluna)
	var topo := HBoxContainer.new()
	coluna.add_child(topo)
	titulo = Label.new()
	titulo.add_theme_font_size_override("font_size", 22)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(titulo)
	fechar_botao = Button.new()
	fechar_botao.text = TEXTO_FECHAR
	fechar_botao.custom_minimum_size = Vector2(100, 80)
	Estilo.aplicar_ouro(fechar_botao)
	fechar_botao.pressed.connect(fechar)
	topo.add_child(fechar_botao)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	coluna.add_child(linha)
	for tipo in Jogo.TROPAS_TREINO:
		linha.add_child(_criar_cartao(tipo))

	fila_titulo = Label.new()
	coluna.add_child(fila_titulo)
	fila_caixa = HBoxContainer.new()
	fila_caixa.add_theme_constant_override("separation", 8)
	fila_caixa.custom_minimum_size = Vector2(0, 80)
	coluna.add_child(fila_caixa)
	exercito_texto = Label.new()
	coluna.add_child(exercito_texto)

	var baixo := HBoxContainer.new()
	baixo.add_theme_constant_override("separation", 12)
	coluna.add_child(baixo)
	melhorar_botao = Button.new()
	melhorar_botao.custom_minimum_size = Vector2(0, 80)
	Estilo.aplicar_ouro(melhorar_botao)
	melhorar_botao.pressed.connect(func(): if not melhorar_botao.disabled: pediu_melhorar.emit())
	baixo.add_child(melhorar_botao)
	melhorar_motivo = Label.new()
	melhorar_motivo.add_theme_color_override("font_color", COR_MOTIVO)
	melhorar_motivo.add_theme_font_size_override("font_size", 14)
	baixo.add_child(melhorar_motivo)

	Jogo.estado_mudou.connect(func(): if visible: atualizar())
	Jogo.recursos_mudaram.connect(func(): if visible: atualizar())
	Jogo.segundo_passou.connect(func(): if visible: atualizar())
	hide()


## Mostra o painel no meio da tela, atualizado.
func abrir() -> void:
	Jogo.atualizar_treino()
	_ids_fila = []  # ao abrir, a fila e montada do zero (sem trava)
	_trava_x_ms = -100000
	show()
	atualizar()
	reset_size()
	var tela := get_viewport().get_visible_rect().size
	position = ((tela - size) / 2.0).round()


func fechar() -> void:
	hide()


## Redesenha tudo a partir do Jogo.
func atualizar() -> void:
	var n := Jogo.nivel_quartel()
	titulo.text = TEXTO_TITULO % n if n > 0 else TEXTO_SEM_QUARTEL
	if Jogo.quartel_melhorando():
		titulo.text += TEXTO_MELHORANDO % n
	for tipo in cartoes:
		var motivo := Jogo.motivo_nao_treinar(tipo)
		var b: Button = cartoes[tipo]
		b.disabled = motivo != ""
		b.modulate = COR_APAGADO if motivo != "" else Color.WHITE
		_motivos[tipo].text = motivo
		_motivos[tipo].visible = motivo != ""
	var regras := Jogo.regras_quartel()
	fila_titulo.text = TEXTO_FILA % [Jogo.fila.size(), regras.get("fila", 0)]
	_montar_fila()
	exercito_texto.text = TEXTO_EXERCITO % [Jogo.total_exercito(), regras.get("exercito", 0)]
	for tipo in Jogo.TROPAS_TREINO:
		var q := int(Jogo.exercito.get(tipo, 0))
		if q > 0:
			exercito_texto.text += "   %s %d" % [Jogo.ficha_tropa(tipo).nome, q]
	var f := Jogo.ficha("quartel")
	var custo := ", ".join(f.custo.keys().map(func(k): return "%d %s" % [f.custo[k], k]))
	melhorar_botao.text = TEXTO_MELHORAR % [custo, f.tempo_obra]
	var m := Jogo.motivo_nao_melhorar_quartel()
	if m == "" and checar_patio.is_valid():
		m = checar_patio.call()
	melhorar_botao.disabled = m != ""
	melhorar_motivo.text = m
	melhorar_motivo.visible = m != ""


func _montar_fila() -> void:
	var ids := Jogo.fila.map(func(t): return int(t.id))
	if ids == _ids_fila:
		_atualizar_tempos()  # mesma fila: so os segundos (o X nao e recriado embaixo do dedo)
		return
	# algum item saiu (terminou ou foi cancelado): os X andaram, trava um instante.
	# (Acrescentar no fim nao mexe nos X que ja estavam la.)
	if visible and _ids_fila.any(func(i): return not i in ids):
		_trava_x_ms = Time.get_ticks_msec()
	_ids_fila = ids
	_tempos.clear()
	for c in fila_caixa.get_children():
		fila_caixa.remove_child(c)
		c.queue_free()
	botoes_cancelar.clear()
	for i in Jogo.fila.size():
		var t: Dictionary = Jogo.fila[i]
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		var arte := TextureRect.new()
		arte.texture = _arte(t.tipo)
		arte.custom_minimum_size = Vector2(36, 36)
		arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		item.add_child(arte)
		var tempo := Label.new()
		item.add_child(tempo)
		_tempos.append(tempo)
		var x := Button.new()
		x.text = "X"
		x.custom_minimum_size = Vector2(LADO_TOQUE, LADO_TOQUE)
		Estilo.aplicar_ouro(x)
		var id := int(t.id)
		x.pressed.connect(func(): _cancelar(id))
		item.add_child(x)
		botoes_cancelar.append(x)
		fila_caixa.add_child(item)
	_atualizar_tempos()


## Segundos de cada item: o primeiro conta para baixo; os outros mostram o tempo inteiro.
## Quartel guardado: a fila esta parada, e o tempo tambem (Jogo.hora_da_fila).
func _atualizar_tempos() -> void:
	var a := Jogo.hora_da_fila()
	for i in mini(_tempos.size(), Jogo.fila.size()):
		var t: Dictionary = Jogo.fila[i]
		var faltam: int = maxi(0, int(t.fim) - maxi(a, int(t.inicio)))
		_tempos[i].text = TEXTO_TEMPO % faltam


func _cancelar(id: int) -> void:
	if Time.get_ticks_msec() - _trava_x_ms < TRAVA_CANCELAR_MS:
		return  # os X acabaram de andar: o toque era para outro treino
	if Jogo.cancelar_treino(id):
		_trava_x_ms = Time.get_ticks_msec()
		Save.salvar_agora()


func _treinar(tipo: String) -> void:
	if Jogo.motivo_nao_treinar(tipo) != "":
		return
	if not Jogo.treinar(tipo).is_empty():
		Save.salvar_agora()


## Primeiro quadro da animacao "parado" (sudeste) da tropa.
func _arte(tipo: String) -> Texture2D:
	var anim: SpriteFrames = Jogo.ficha_tropa(tipo).animacoes
	return anim.get_frame_texture("parado_sudeste", 0) if anim else null


func _criar_cartao(tipo: String) -> Button:
	var f := Jogo.ficha_tropa(tipo)
	var b := Button.new()
	b.name = tipo.to_pascal_case()
	b.custom_minimum_size = Vector2(LARGURA_CARTAO, 0)
	Estilo.aplicar_cartao(b)
	b.pressed.connect(func(): _treinar(tipo))
	var caixa := VBoxContainer.new()
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caixa.add_theme_constant_override("separation", 4)
	b.add_child(caixa)
	var arte := TextureRect.new()
	arte.texture = _arte(tipo)
	arte.custom_minimum_size = Vector2(LADO_ARTE, LADO_ARTE)
	arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(arte)
	var nome := Label.new()
	nome.text = "%s (%d s)" % [f.nome, f.tempo_treino]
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
	cartoes[tipo] = b
	_motivos[tipo] = motivo
	Estilo.encaixar_conteudo(b, caixa, LARGURA_CARTAO)
	return b
