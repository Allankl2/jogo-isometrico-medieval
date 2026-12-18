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
const CASAS_PONTE: Array[Vector2i] = [Vector2i(0, LINHA_PONTE), Vector2i(1, LINHA_PONTE)]
const CASA_SAIDA_PONTE := Vector2i(0, LINHA_PONTE)  ## fim da ponte: volta para a base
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

var bioma: RefCounted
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
	_montar_ponte(CASAS_PONTE, CASA_SAIDA_PONTE, "base")
	_espalhar(TEX_ARVORE, OFFSET_ARVORE, "Árvore", QTD_ARVORES)
	_espalhar(TEX_PEDRA, OFFSET_PEDRA, "Pedra", QTD_PEDRAS)
	_criar_heroi()
	hud.configurar_cena(NOME_CENA)
	if Jogo.modo_camera != "chao":
		Jogo.mudar_modo_camera("chao")  # na rua nao ha torre
	heroi.camera.make_current()
	heroi.camera.reset_smoothing()
	hud.bolinha_ataque.golpe_pedido.connect(heroi.atacar)
	seta_ponte = preload("res://ui/seta_borda.gd").new()
	seta_ponte.name = "SetaPonte"
	hud.get_node("Raiz").add_child(seta_ponte)
	seta_ponte.configurar(centro_da_casa(CASA_SAIDA_PONTE), "Ponte para a base")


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
