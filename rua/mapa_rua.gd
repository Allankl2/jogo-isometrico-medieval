extends "res://mundo/mapa_iso.gd"
## A rua: area de luta fora da base. Comeca na outra ponta da ponte, com o fosso atras
## (na borda de x menor). Voltar pela ponte leva para a base (autoload Telas).
## Cada casa tem um nivel de corrupcao (rua/bioma.gd): perto da ponte terra seca,
## longe roxo. O nivel escolhe o chao, o caminho, a agua, a arvore e a pedra
## (tabela em assets/LISTA.md).

const Bioma := preload("res://rua/bioma.gd")

const NOME_CENA := "rua"
const TAMANHO := 48          ## casas de lado (provisorio)
const SEMENTE := 2027        ## mesma rua toda vez
const LARGURA_FOSSO := 2     ## o fosso fica nas colunas x = 0 e 1
const LINHA_PONTE := TAMANHO / 2
## Ponte 2x2: 2 casas de largura (linhas 24 e 25) por 2 de fosso.
const LARGURA_PONTE := 2
const CASAS_PONTE: Array[Vector2i] = [Vector2i(0, LINHA_PONTE), Vector2i(1, LINHA_PONTE),
	Vector2i(0, LINHA_PONTE + 1), Vector2i(1, LINHA_PONTE + 1)]
## Fim da ponte (as 2 casas da ponta): volta para a base.
const CASAS_SAIDA_PONTE: Array[Vector2i] = [Vector2i(0, LINHA_PONTE), Vector2i(0, LINHA_PONTE + 1)]
const CASA_SAIDA_PONTE := Vector2i(0, LINHA_PONTE)
## Onde o heroi aparece ao sair da base: logo depois da ponte, virado para longe dela.
const CASA_CHEGADA_PONTE := Vector2i(LARGURA_FOSSO, LINHA_PONTE)
const DIRECAO_CHEGADA_PONTE := "sudeste"
## A corrupcao e medida a partir da ponta da ponte do lado da rua.
const ORIGEM_CORRUPCAO := Vector2i(LARGURA_FOSSO - 1, LINHA_PONTE)

# ids das fontes em rua/chao_rua.tres: [nivel 0, nivel 1, nivel 2]
const CHAO: Array[int] = [0, 1, 2]
const CAMINHO: Array[int] = [3, 4, 5]
const AGUA: Array[int] = [6, 7, 8]

# objetos (provisorio)
const QTD_ARVORES := 70
const QTD_PEDRAS := 25
const QTD_LAGOAS := 3
const LIVRE_PERTO_DA_PONTE := 4   ## casas sem objeto em volta da chegada da ponte
const CAMINHO_RETO := 6           ## casas retas logo depois da ponte antes de curvar
const CAMINHO_MIN_Y := LINHA_PONTE - 6
const CAMINHO_MAX_Y := LINHA_PONTE + 6
const TEX_ARVORE: Array[Texture2D] = [
	preload("res://assets/natureza/arvore_seca/arvore_seca.png"),
	preload("res://assets/natureza/arvore_seca/arvore_seca.png"),
	preload("res://assets/natureza/arvore_roxa/arvore_roxa.png")]
const TEX_PEDRA: Array[Texture2D] = [
	preload("res://assets/natureza/pedra_grande/pedra_grande.png"),
	preload("res://assets/natureza/pedra_grande/pedra_grande.png"),
	preload("res://assets/natureza/pedra_roxa/pedra_roxa.png")]
const OFFSET_ARVORE := Vector2(0, -24)
const OFFSET_PEDRA := Vector2(0, -18)

## Desmaio (vida 0 na rua)
const TEXTO_DESMAIO := "Você desmaiou… o saque se perdeu"
const TEMPO_ESCURECER := 0.8   ## s
const TEMPO_DESMAIO := 2.5     ## s ate voltar para a base
const ESCURO := 0.75           ## opacidade da tela escura

var bioma: RefCounted
var goblins: Node            ## inimigos/gerador_goblins.gd
var tela_desmaio: ColorRect
var seta_ponte: Control      ## ui/seta_borda.gd: aponta a ponte quando ela sai da tela
var _niveis := PackedByteArray()
var _caminho := {}           ## Vector2i -> true


func _ready() -> void:
	if Telas.abrir_cena_salva(NOME_CENA):
		return
	_rng.seed = SEMENTE
	bioma = Bioma.new(SEMENTE)
	_calcular_niveis()
	_gerar_chao()
	_montar_ponte(CASAS_PONTE, CASAS_SAIDA_PONTE, "base")
	_espalhar(TEX_ARVORE, OFFSET_ARVORE, "Árvore", QTD_ARVORES)
	_espalhar(TEX_PEDRA, OFFSET_PEDRA, "Pedra", QTD_PEDRAS)
	_criar_heroi()
	hud.configurar_cena(NOME_CENA)
	if Jogo.modo_camera != "chao":
		Jogo.mudar_modo_camera("chao")  # na rua nao ha torre
	heroi.camera.make_current()
	heroi.camera.reset_smoothing()
	hud.bolinha_ataque.heroi = heroi
	hud.bolinha_ataque.golpe_pedido.connect(heroi.atacar)
	heroi.desmaiou.connect(_ao_desmaiar)
	goblins = preload("res://inimigos/gerador_goblins.gd").new()
	goblins.name = "Goblins"
	add_child(goblins)
	goblins.configurar(self, heroi)
	seta_ponte = preload("res://ui/seta_borda.gd").new()
	seta_ponte.name = "SetaPonte"
	hud.get_node("Raiz").add_child(seta_ponte)
	seta_ponte.configurar((centro_da_casa(CASAS_SAIDA_PONTE[0]) + centro_da_casa(CASAS_SAIDA_PONTE[1])) / 2.0,
		"Ponte para a base")


## Heroi com vida 0: escurece, mostra o aviso e volta para a base sem o saque.
func _ao_desmaiar() -> void:
	joystick.definir_ativo(false)
	hud.bolinha_ataque.definir_ativo(false)
	tela_desmaio = ColorRect.new()
	tela_desmaio.name = "TelaDesmaio"
	tela_desmaio.color = Color(0, 0, 0, 0)
	tela_desmaio.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(tela_desmaio)
	tela_desmaio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var texto := Label.new()
	texto.text = TEXTO_DESMAIO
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
	t.tween_callback(func(): Telas.ir_para("base", "desmaio"))


func nome_cena() -> String:
	return NOME_CENA


func dentro_do_mapa(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < TAMANHO and casa.y < TAMANHO


## true se a casa e do fosso (agua entre a rua e a base).
func no_fosso(casa: Vector2i) -> bool:
	return dentro_do_mapa(casa) and casa.x < LARGURA_FOSSO


## true se a casa e do caminho de terra que sai da ponte.
func no_caminho(casa: Vector2i) -> bool:
	return _caminho.has(casa)


## Nivel de corrupcao da casa (0, 1 ou 2); -1 fora do mapa.
func nivel_em(casa: Vector2i) -> int:
	if not dentro_do_mapa(casa):
		return -1
	return _niveis[casa.y * TAMANHO + casa.x]


func casa_inicial_heroi() -> Vector2i:
	return CASA_CHEGADA_PONTE


func direcao_inicial_heroi() -> String:
	return DIRECAO_CHEGADA_PONTE


func _chao_bloqueia_objeto(fonte: int) -> bool:
	return fonte in AGUA


# ---------------------------------------------------------------- geracao

func _calcular_niveis() -> void:
	_niveis.resize(TAMANHO * TAMANHO)
	for y in TAMANHO:
		for x in TAMANHO:
			_niveis[y * TAMANHO + x] = bioma.nivel(Vector2i(x, y), ORIGEM_CORRUPCAO)


func _gerar_chao() -> void:
	# caminho: sai reto da ponte e depois serpenteia ate a outra borda
	var y := LINHA_PONTE
	for x in range(LARGURA_FOSSO, TAMANHO):
		_caminho[Vector2i(x, y)] = true
		if x - LARGURA_FOSSO < CAMINHO_RETO:
			_caminho[Vector2i(x, LINHA_PONTE + 1)] = true  # largo como a ponte no comeco
		if x - LARGURA_FOSSO >= CAMINHO_RETO and _rng.randf() < 0.3:
			var novo := clampi(y + (1 if _rng.randf() < 0.5 else -1), CAMINHO_MIN_Y, CAMINHO_MAX_Y)
			if novo != y:
				y = novo
				_caminho[Vector2i(x, y)] = true  # degrau ligado na mesma coluna
	# lagoas: elipses pequenas longe da ponte e do caminho
	var agua := {}
	var feitas := 0
	var tentativas := 0
	while feitas < QTD_LAGOAS and tentativas < 200:
		tentativas += 1
		var c := Vector2i(_rng.randi_range(8, TAMANHO - 4), _rng.randi_range(3, TAMANHO - 4))
		var rx := _rng.randf_range(1.5, 3.0)
		var ry := _rng.randf_range(1.2, 2.5)
		var casas := []
		var ok := true
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if pow(dx / rx, 2) + pow(dy / ry, 2) > 1.0:
					continue
				var casa := c + Vector2i(dx, dy)
				if not dentro_do_mapa(casa) or _perto_do_caminho(casa, 2):
					ok = false
				casas.append(casa)
		if ok:
			for casa in casas:
				agua[casa] = true
			feitas += 1
	for yy in TAMANHO:
		for x in TAMANHO:
			var casa := Vector2i(x, yy)
			var n := nivel_em(casa)
			var fonte: int = CHAO[n]
			if no_fosso(casa) or agua.has(casa):
				fonte = AGUA[n]
			elif _caminho.has(casa):
				fonte = CAMINHO[n]
			chao.set_cell(casa, fonte, Vector2i.ZERO)


func _perto_do_caminho(casa: Vector2i, raio: int) -> bool:
	for dy in range(-raio, raio + 1):
		for dx in range(-raio, raio + 1):
			if _caminho.has(casa + Vector2i(dx, dy)):
				return true
	return false


## Espalha qtd objetos (textura pelo nivel da casa) no chao livre, fora do caminho,
## longe da chegada da ponte e sem encostar em outro objeto.
func _espalhar(texturas: Array[Texture2D], offset: Vector2, nome: String, qtd: int) -> void:
	var feitos := 0
	var tentativas := 0
	while feitos < qtd and tentativas < qtd * 60:
		tentativas += 1
		var casa := Vector2i(_rng.randi_range(LARGURA_FOSSO, TAMANHO - 1), _rng.randi_range(0, TAMANHO - 1))
		if not esta_livre(casa) or _caminho.has(casa) or _tem_vizinho(casa) \
				or Vector2(casa).distance_to(Vector2(CASA_CHEGADA_PONTE)) <= LIVRE_PERTO_DA_PONTE:
			continue
		feitos += 1
		_criar_objeto(texturas[nivel_em(casa)], offset, nome, casa, "%s%d" % [nome, feitos])
