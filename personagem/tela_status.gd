extends Control
## Tela de status "Status A" (ficha a luz da tocha), antes da abertura: o jogador gasta as
## 12 brasas nos 6 status com + e -. Tocar num status mostra o que ele faz no painel da
## direita. "Seguir" so aparece com as 12 brasas usadas; ai grava os status no Jogo e
## avisa (sinal terminou). Montada em codigo, no tamanho da tela (1280 a 1600 de largura).
## Desenho e textos: canvas "Criacao de personagem", pagina Escolhidas (Status A).

signal terminou(status: Dictionary)
signal voltou   ## testes: o Voltar foi tocado (com navegar = false)

const Status := preload("res://personagem/status.gd")
const BotaoVoltar := preload("res://ui/botao_voltar.gd")
const MARGEM_BOTAO := 14.0   ## margem interna dos botoes: o texto nunca encosta na borda
const ALTURA_TOQUE := 80.0   ## area de toque minima de todo botao (uns 8 mm no Redmi 13C)
const RETRATO := preload("res://assets/ui/retratos/heroi_topdown.png")
const ESCALA_RETRATO := 5                      ## 48x48 -> 240x240 (zoom inteiro)
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")

const COR_FUNDO := Color("0E0B12")
const COR_PAINEL := Color("15101A")
const COR_BORDA := Color("4A3424")
const COR_BORDA_DENTRO := Color("1F1611")
const COR_TEXTO := Color("FFF7E0")
const COR_TEXTO_2 := Color("CFC4B8")
const COR_TEXTO_3 := Color("A89BB0")
const COR_OURO := Color("E8B04A")
const COR_LARANJA := Color("C8602E")
const COR_BRASA := Color("E8892E")
const COR_BRASA_SOMBRA := Color("9C4A1E")
const COR_BRASA_APAGADA := Color("241A20")
const COR_PIP_BASE := Color("8A7A62")
const COR_PIP_VAZIO := Color("2E2230")
const COR_VERDE := Color("7FC36A")
const COR_MAIS := Color("3B7BD9")
const COR_MENOS := Color("7A2A24")
const COR_DESLIGADO := Color("2E2836")
const COR_TEXTO_DESLIGADO := Color("8F86A0")
const COR_TAG_JA := Color("3C5A2E")
const COR_TAG_DEPOIS := Color("3A2E44")
const COR_LINHA_ATIVA := Color("221824")
const COR_BORDA_LINHA := Color("33261F")

## nome tecnico -> [nome na tela, o que faz, ja vale no comeco?, quando vale]
const TEXTOS := {
	"forca": ["Força", "Quanto mais alto, mais forte o golpe da espada.", true, ""],
	"vigor": ["Vigor", "Aumenta a vida máxima. Aguenta mais pancada antes de cair.", true, ""],
	"agilidade": ["Agilidade", "Anda mais rápido e golpeia de novo mais cedo.", true, ""],
	"inteligencia": ["Inteligência", "Deixa a magia mais forte e dá mais mana. Para quem quer ser mago.", false,
		"Vale quando chegar a magia"],
	"percepcao": ["Percepção", "No portão, nota detalhes e mentiras, como um brasão escondido. Na floresta, vê bicho de longe à noite.",
		false, "Vale quando chegar o porteiro"],
	"labia": ["Lábia", "No portão, arranca a verdade de quem chega e convence gente a entrar na vila.", false,
		"Vale quando chegar o porteiro"],
}
const TEXTO_JA_VALE := "Já vale no começo"
const TEXTO_NIVEL := "nível %d de %d"
const TEXTO_FALTA_1 := "Falta 1 brasa"
const TEXTO_FALTAM := "Faltam %d brasas"

## false nos testes: Seguir grava direto no Jogo e Voltar so avisa (sem trocar de cena).
var navegar := true
var valores := {}          ## nome -> 1 a 6
var selecionado := "forca"

# pecas (para atualizar e para os testes)
var brasas: Array[ColorRect] = []
var sobra_texto: Label
var linhas := {}           ## nome -> {fundo: PanelContainer, pips: [ColorRect], mais: Button, menos: Button, valor: Label, nome: Button}
var sel_nome: Label
var sel_nivel: Label
var sel_texto: Label
var sel_tag: Label
var sel_tag_fundo: PanelContainer
var botao_seguir: Button
var botao_faltam: Button
var botao_recomecar: Button
var retrato: TextureRect
var botao_voltar: Button
var _seguiu := false       ## Seguir trava depois do primeiro toque


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# na criacao, mostra os status ja escolhidos (voltou da tela de nome) ou os do save antigo
	valores = Telas.status_para_mostrar() if navegar else Status.iniciais()
	if navegar:
		get_tree().quit_on_go_back = false  # o Voltar do Android volta ao inicio (nao fecha o jogo)
	_montar()
	atualizar()


func _exit_tree() -> void:
	if navegar:
		get_tree().quit_on_go_back = true


## Voltar do Android: faz o mesmo que o botao Voltar.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and navegar:
		voltar()


## Brasas que ainda sobram (12 - pontos usados).
func sobra() -> int:
	var usados := 0
	for n in valores:
		usados += valores[n] - Status.MINIMO
	return Status.PONTOS - usados


## Poe um ponto no status (se nao passar de 6 e houver brasa).
func mais(nome: String) -> void:
	selecionado = nome
	if valores[nome] < Status.MAXIMO and sobra() > 0:
		valores[nome] += 1
	atualizar()


## Tira um ponto do status (nao fica abaixo de 1).
func menos(nome: String) -> void:
	selecionado = nome
	if valores[nome] > Status.MINIMO:
		valores[nome] -= 1
	atualizar()


func escolher(nome: String) -> void:
	selecionado = nome
	atualizar()


func recomecar() -> void:
	valores = Status.iniciais()
	atualizar()


## Seguir: so com as 12 brasas usadas, e uma vez so (trava depois do primeiro toque).
## Na criacao, o Telas so guarda os status e segue (abertura ou nome): nada grava nem apaga
## ate o Comecar da tela de nome. Fora dela (testes), grava direto no Jogo.
func seguir() -> void:
	if _seguiu or sobra() != 0:
		return
	if _na_criacao():
		_seguiu = true
		botao_seguir.disabled = true
		terminou.emit(valores.duplicate())
		Telas.terminou_status(valores.duplicate())
		return
	if not Jogo.definir_status(valores):
		return
	_seguiu = true
	botao_seguir.disabled = true
	terminou.emit(valores.duplicate())


## Voltar: volta para a tela inicial sem mexer no save (num Novo jogo, o save antigo fica).
func voltar() -> void:
	if _seguiu:
		return
	voltou.emit()
	if _na_criacao():
		Telas.voltar_da_criacao()


func _na_criacao() -> bool:
	return navegar and is_inside_tree() and get_tree().current_scene == self


## Redesenha tudo a partir dos valores.
func atualizar() -> void:
	var s := sobra()
	sobra_texto.text = str(s)
	sobra_texto.add_theme_color_override("font_color", COR_BRASA if s > 0 else COR_VERDE)
	for i in brasas.size():
		var acesa := i < s
		brasas[i].color = COR_BRASA if acesa else COR_BRASA_APAGADA
	for n in Status.NOMES:
		var l: Dictionary = linhas[n]
		var v: int = valores[n]
		var ativo: bool = n == selecionado
		l.fundo.add_theme_stylebox_override("panel", _caixa(COR_LINHA_ATIVA if ativo else COR_PAINEL,
			COR_OURO if ativo else COR_BORDA_LINHA, 4, 0))
		for i in l.pips.size():
			l.pips[i].color = COR_PIP_BASE if i == 0 else (COR_OURO if i < v else COR_PIP_VAZIO)
		l.valor.text = str(v)
		var sem_mais: bool = v >= Status.MAXIMO or s <= 0
		var sem_menos: bool = v <= Status.MINIMO
		l.mais.disabled = sem_mais
		l.menos.disabled = sem_menos
		_pintar_botao(l.mais, COR_DESLIGADO if sem_mais else COR_MAIS, COR_TEXTO_DESLIGADO if sem_mais else COR_TEXTO)
		_pintar_botao(l.menos, COR_DESLIGADO if sem_menos else COR_MENOS, COR_TEXTO_DESLIGADO if sem_menos else COR_TEXTO)
	var t: Array = TEXTOS[selecionado]
	sel_nome.text = t[0]
	sel_nivel.text = TEXTO_NIVEL % [valores[selecionado], Status.MAXIMO]
	sel_texto.text = t[1]
	sel_tag.text = TEXTO_JA_VALE if t[2] else t[3]
	sel_tag_fundo.add_theme_stylebox_override("panel", _caixa(COR_TAG_JA if t[2] else COR_TAG_DEPOIS, Color(0, 0, 0, 0), 0, 8))
	botao_seguir.visible = s == 0
	botao_faltam.visible = s > 0
	botao_faltam.text = TEXTO_FALTA_1 if s == 1 else TEXTO_FALTAM % s


# ---------------------------------------------------------------- montagem

func _caixa(fundo: Color, borda: Color, largura: int, margem: float) -> StyleBoxFlat:
	var c := StyleBoxFlat.new()
	c.bg_color = fundo
	c.border_color = borda
	c.set_border_width_all(largura)
	c.set_content_margin_all(margem)
	return c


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


func _botao(t: String, tamanho: int, lado: Vector2) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = lado
	b.add_theme_font_override("font", FONTE)
	b.add_theme_font_size_override("font_size", tamanho)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _pintar_botao(b: Button, fundo: Color, texto: Color) -> void:
	for estado in ["normal", "hover", "pressed", "disabled"]:
		var c := _caixa(fundo, COR_BORDA_DENTRO, 4, 0)
		c.content_margin_left = MARGEM_BOTAO
		c.content_margin_right = MARGEM_BOTAO
		b.add_theme_stylebox_override(estado, c)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, texto)


func _montar() -> void:
	var fundo := ColorRect.new()
	fundo.color = COR_FUNDO
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var margem := MarginContainer.new()
	margem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "top", "right", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 24)
	add_child(margem)
	var colunas := HBoxContainer.new()
	colunas.add_theme_constant_override("separation", 20)
	margem.add_child(colunas)
	colunas.add_child(_coluna_esquerda())
	colunas.add_child(_coluna_meio())
	colunas.add_child(_coluna_direita())
	botao_voltar = BotaoVoltar.criar(self, voltar)


func _coluna_esquerda() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(300, 0)
	col.add_theme_constant_override("separation", 12)
	var moldura := PanelContainer.new()
	moldura.add_theme_stylebox_override("panel", _caixa(COR_PAINEL, COR_BORDA, 4, 20))
	col.add_child(moldura)
	retrato = TextureRect.new()
	retrato.texture = RETRATO
	retrato.custom_minimum_size = RETRATO.get_size() * ESCALA_RETRATO
	retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	retrato.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	moldura.add_child(retrato)
	var sub := _texto("Filho de condenados", 18, COR_TEXTO_3)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	var titulo := _texto("Sobrevivente", 30, COR_OURO)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(titulo)
	var caixa := PanelContainer.new()
	caixa.add_theme_stylebox_override("panel", _caixa(COR_PAINEL, COR_BORDA, 4, 14))
	col.add_child(caixa)
	var dentro := VBoxContainer.new()
	dentro.add_theme_constant_override("separation", 10)
	caixa.add_child(dentro)
	var topo := HBoxContainer.new()
	dentro.add_child(topo)
	var rotulo := _texto("Brasas livres", 20, COR_TEXTO_2)
	rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(rotulo)
	sobra_texto = _texto("12", 30, COR_BRASA)
	topo.add_child(sobra_texto)
	var grade := GridContainer.new()
	grade.columns = 6
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 8)
	dentro.add_child(grade)
	for i in Status.PONTOS:
		var b := ColorRect.new()
		b.custom_minimum_size = Vector2(36, 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grade.add_child(b)
		brasas.append(b)
	return col


func _coluna_meio() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)   # 6 linhas de 80 px cabem em 720
	col.add_child(_texto("ANTES DA FLORESTA", 18, COR_LARANJA))
	col.add_child(_texto("Do que você é feito?", 40, COR_TEXTO))
	var dica := _texto("Toque num status para ler o que ele faz. Gaste as 12 brasas com + e -.", 19, COR_TEXTO_2)
	dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(dica)
	for n in Status.NOMES:
		col.add_child(_linha(n))
	return col


func _linha(n: String) -> Control:
	var fundo := PanelContainer.new()
	fundo.custom_minimum_size = Vector2(0, ALTURA_TOQUE)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)   # espaco entre os botoes (polegar)
	fundo.add_child(linha)
	var nome := _botao("", 26, Vector2(0, ALTURA_TOQUE))
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nome.flat = true
	nome.pressed.connect(func(): escolher(n))
	var dentro := HBoxContainer.new()
	dentro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dentro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dentro.add_theme_constant_override("separation", 12)
	nome.add_child(dentro)
	var rotulo := _texto(TEXTOS[n][0], 26, COR_TEXTO)
	rotulo.custom_minimum_size = Vector2(150, 0)
	rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dentro.add_child(Control.new())  # pequena margem a esquerda
	dentro.get_child(0).custom_minimum_size = Vector2(4, 0)
	dentro.add_child(rotulo)
	var pips: Array[ColorRect] = []
	var caixa_pips := HBoxContainer.new()
	caixa_pips.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa_pips.add_theme_constant_override("separation", 5)
	caixa_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dentro.add_child(caixa_pips)
	for i in Status.MAXIMO:
		var p := ColorRect.new()
		p.custom_minimum_size = Vector2(22, 16)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caixa_pips.add_child(p)
		pips.append(p)
	linha.add_child(nome)
	var b_menos := _botao("-", 34, Vector2(ALTURA_TOQUE, ALTURA_TOQUE))
	b_menos.pressed.connect(func(): menos(n))
	linha.add_child(b_menos)
	var valor := _texto("1", 34, COR_TEXTO)
	valor.custom_minimum_size = Vector2(40, 0)
	valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	valor.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(valor)
	var b_mais := _botao("+", 34, Vector2(ALTURA_TOQUE, ALTURA_TOQUE))
	b_mais.pressed.connect(func(): mais(n))
	linha.add_child(b_mais)
	linhas[n] = {"fundo": fundo, "pips": pips, "mais": b_mais, "menos": b_menos, "valor": valor, "nome": nome}
	return fundo


func _coluna_direita() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(340, 0)
	col.add_theme_constant_override("separation", 14)
	var painel := PanelContainer.new()
	painel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	painel.add_theme_stylebox_override("panel", _caixa(COR_PAINEL, COR_BORDA, 4, 22))
	col.add_child(painel)
	var dentro := VBoxContainer.new()
	dentro.add_theme_constant_override("separation", 12)
	painel.add_child(dentro)
	dentro.add_child(_texto("Status escolhido", 18, COR_TEXTO_3))
	var topo := HBoxContainer.new()
	dentro.add_child(topo)
	sel_nome = _texto("", 40, COR_OURO)
	sel_nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(sel_nome)
	sel_nivel = _texto("", 20, COR_TEXTO_2)
	sel_nivel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	topo.add_child(sel_nivel)
	var linha := ColorRect.new()
	linha.color = COR_PIP_VAZIO
	linha.custom_minimum_size = Vector2(0, 4)
	dentro.add_child(linha)
	dentro.add_child(_texto("O que muda no jogo", 18, COR_TEXTO_3))
	sel_texto = _texto("", 22, COR_TEXTO)
	sel_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sel_texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dentro.add_child(sel_texto)
	sel_tag_fundo = PanelContainer.new()
	sel_tag_fundo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dentro.add_child(sel_tag_fundo)
	sel_tag = _texto("", 18, COR_TEXTO)
	sel_tag_fundo.add_child(sel_tag)
	# um embaixo do outro, cada um na largura toda: nada encosta nem sai cortado
	var baixo := VBoxContainer.new()
	baixo.add_theme_constant_override("separation", 12)
	col.add_child(baixo)
	botao_faltam = _botao("", 22, Vector2(0, ALTURA_TOQUE))
	botao_faltam.disabled = true
	_pintar_botao(botao_faltam, COR_DESLIGADO, Color("B3AABD"))
	baixo.add_child(botao_faltam)
	botao_seguir = _botao("Seguir", 24, Vector2(0, ALTURA_TOQUE))
	_pintar_botao(botao_seguir, COR_MAIS, COR_TEXTO)
	botao_seguir.pressed.connect(seguir)
	baixo.add_child(botao_seguir)
	botao_recomecar = _botao("Recomeçar", 20, Vector2(0, ALTURA_TOQUE))
	_pintar_botao(botao_recomecar, Color("2A2030"), COR_TEXTO)
	botao_recomecar.pressed.connect(recomecar)
	baixo.add_child(botao_recomecar)
	return col
