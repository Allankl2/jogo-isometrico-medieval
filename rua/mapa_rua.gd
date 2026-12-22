extends "res://mundo/mapa_iso.gd"
## A rua: area de luta fora da base. Comeca na outra ponta da ponte, com o fosso atras
## (na borda de x menor). Voltar pela ponte leva para a base (autoload Telas).
## Lote M2 do mapa novo: a rua sai do gerador do mundo por semente (mundo/gerador_mundo.gd),
## com 3x3 pedacos de 16x16 casas. A semente e da partida (Jogo.semente_rua; save antigo:
## 2027). O Telas gera os dados em segundo plano durante o "Carregando..."; a rua so monta
## os pedacos (chao e objetos, com reserva de nos para o M4 montar e desmontar sem criar
## no novo). Cada casa tem um nivel de corrupcao (rua/bioma.gd): perto da ponte terra seca,
## longe roxo. O nivel escolhe o chao, o caminho, a agua, a arvore e a pedra
## (tabela em assets/LISTA.md).

const Bioma := preload("res://rua/bioma.gd")
const Gerador := preload("res://mundo/gerador_mundo.gd")
const Dados := preload("res://mundo/dados_mundo.gd")

const NOME_CENA := "rua"
const LADO_PEDACOS := 3      ## pedacos de lado (provisorio; o mundo grande vem depois)
const TAMANHO := LADO_PEDACOS * Dados.LADO_PEDACO  ## casas de lado (48)
const LARGURA_FOSSO := Gerador.LARGURA_FOSSO  ## o fosso fica nas colunas x = 0 e 1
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
const LIVRE_PERTO_DA_PONTE := Gerador.LIVRE_PERTO_DA_PONTE  ## casas sem objeto em volta da chegada

# ids das fontes em rua/chao_rua.tres: [nivel 0, nivel 1, nivel 2]
const CHAO: Array[int] = [0, 1, 2]
const CAMINHO: Array[int] = [3, 4, 5]
const AGUA: Array[int] = [6, 7, 8]

# objetos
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

var semente := 0             ## a da partida (Jogo.semente_rua)
var mundo: RefCounted        ## mundo/dados_mundo.gd: chao, nivel e objeto de cada casa
var bioma: RefCounted
var goblins: Node            ## inimigos/gerador_goblins.gd
var tela_desmaio: ColorRect
var seta_ponte: Control      ## ui/seta_borda.gd: aponta a ponte quando ela sai da tela
var montados := {}           ## Vector2i (pedaco) -> Array dos objetos dele
var nos_criados := 0         ## quantos Sprite2D de objeto ja foram criados (a reserva reaproveita)
var _reserva: Array[Sprite2D] = []  ## objetos de pedacos desmontados, prontos para reusar


func _ready() -> void:
	if Telas.abrir_cena_salva(NOME_CENA):
		return
	semente = Jogo.semente_rua
	mundo = Telas.mundo_da_rua(semente)
	bioma = Bioma.new(semente)
	for py in LADO_PEDACOS:
		for px in LADO_PEDACOS:
			montar_pedaco(Vector2i(px, py))
	_montar_ponte(CASAS_PONTE, CASAS_SAIDA_PONTE, "base")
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
	return mundo != null and mundo.dentro(casa) and mundo.chao_em(casa) == Dados.CAMINHO


## Nivel de corrupcao da casa (0, 1 ou 2); -1 fora do mapa.
func nivel_em(casa: Vector2i) -> int:
	if not dentro_do_mapa(casa) or mundo == null:
		return -1
	return mundo.nivel_em(casa)


func casa_inicial_heroi() -> Vector2i:
	return CASA_CHEGADA_PONTE


func direcao_inicial_heroi() -> String:
	return DIRECAO_CHEGADA_PONTE


func _chao_bloqueia_objeto(fonte: int) -> bool:
	return fonte in AGUA


# ---------------------------------------------------------------- pedacos

## Pinta o chao e poe as arvores e pedras de um pedaco (16x16 casas), lidos dos dados do
## mundo. Os objetos vem da reserva quando ha (sem criar no novo). Ja montado: nada.
func montar_pedaco(p: Vector2i) -> void:
	if montados.has(p) or mundo == null:
		return
	var canto := p * Dados.LADO_PEDACO
	var lista: Array[Sprite2D] = []
	for y in Dados.LADO_PEDACO:
		for x in Dados.LADO_PEDACO:
			var casa := canto + Vector2i(x, y)
			var n: int = mundo.nivel_em(casa)
			var tipo: int = mundo.chao_em(casa)
			var fonte: int = CHAO[n]
			if tipo == Dados.AGUA or tipo == Dados.FOSSO:
				fonte = AGUA[n]
			elif tipo == Dados.CAMINHO:
				fonte = CAMINHO[n]
			chao.set_cell(casa, fonte, Vector2i.ZERO)
			var o: int = mundo.objeto_em(casa)
			if o != Dados.NADA:
				lista.append(_por_objeto(o, casa, n))
	montados[p] = lista


## Tira o pedaco da tela: apaga o chao e guarda os objetos na reserva (fora da arvore de
## nos e da ocupacao). Os dados do mundo nao mudam.
func desmontar_pedaco(p: Vector2i) -> void:
	if not montados.has(p):
		return
	var canto := p * Dados.LADO_PEDACO
	for y in Dados.LADO_PEDACO:
		for x in Dados.LADO_PEDACO:
			chao.erase_cell(canto + Vector2i(x, y))
	for s: Sprite2D in montados[p]:
		ocupacao.erase(s.get_meta("casa"))
		_na_frente.erase(s)
		objetos.remove_child(s)
		_reserva.append(s)
	montados.erase(p)


## Quantos objetos esperam na reserva.
func tamanho_reserva() -> int:
	return _reserva.size()


func _por_objeto(tipo: int, casa: Vector2i, nivel: int) -> Sprite2D:
	var s: Sprite2D
	if _reserva.is_empty():
		s = Sprite2D.new()
		nos_criados += 1
	else:
		s = _reserva.pop_back()
	var arvore := tipo == Dados.ARVORE
	s.texture = TEX_ARVORE[nivel] if arvore else TEX_PEDRA[nivel]
	s.offset = OFFSET_ARVORE if arvore else OFFSET_PEDRA
	s.position = centro_da_casa(casa)
	s.modulate.a = 1.0
	s.name = "%s_%d_%d" % ["Arvore" if arvore else "Pedra", casa.x, casa.y]
	s.set_meta("nome", Dados.NOMES_OBJETO[tipo])
	s.set_meta("casa", casa)
	objetos.add_child(s)
	ocupacao[casa] = s
	return s


func _exit_tree() -> void:
	for s in _reserva:
		s.free()  # fora da arvore de nos: ninguem mais solta
	_reserva.clear()
