extends "res://mundo/mapa_iso.gd"
## A rua: area de luta fora da base. Comeca na outra ponta da ponte, com o fosso atras
## (na borda de x menor). Voltar pela ponte leva para a base (autoload Telas).
## Lote M2 do mapa novo: a rua sai do gerador do mundo por semente (mundo/gerador_mundo.gd),
## com 3x3 pedacos de 16x16 casas. A semente e da partida (Jogo.semente_rua; save antigo:
## 2027). O Telas gera os dados em segundo plano durante o "Carregando..."; a rua so monta
## os pedacos (chao e objetos, com reserva de nos: desmontar e montar nao cria no novo).
## Lote M4: ficam montados os 3x3 pedacos em volta do heroi (perto da borda a janela anda
## para dentro: na rua 3x3 ficam sempre os 9). A janela so muda quando o heroi passa
## FOLGA_PEDACO casas da borda do pedaco; montar e desmontar vao uma linha de casas por vez,
## no maximo ORCAMENTO_US por quadro. Casa ainda nao montada nao deixa andar. No APK de
## teste (marca "medidor") a rua tem LADO_PEDACOS_TESTE pedacos de lado, para medir isso.
## Cada casa tem um nivel de corrupcao (rua/bioma.gd): perto da ponte terra seca,
## longe roxo. O nivel escolhe o chao, o caminho, a agua, a arvore e a pedra
## (tabela em assets/LISTA.md).

const Bioma := preload("res://rua/bioma.gd")
const Gerador := preload("res://mundo/gerador_mundo.gd")
const Dados := preload("res://mundo/dados_mundo.gd")
const Mira := preload("res://combate/mira.gd")

const NOME_CENA := "rua"
const LADO_PEDACOS := 3      ## pedacos de lado (provisorio; o mundo grande vem depois)
const TAMANHO := LADO_PEDACOS * Dados.LADO_PEDACO  ## casas de lado da rua normal (48)
## Rua maior, escondida, so no APK de teste (Allan, 22/12): mede montar e desmontar
## andando. A ponte fica na mesma linha da rua normal. Provisorio.
const LADO_PEDACOS_TESTE := 8
const MARCA_APK_TESTE := "medidor"
const JANELA := 1            ## pedacos montados de cada lado do pedaco do heroi (3x3)
const FOLGA_PEDACO := 2      ## casas alem da borda antes de trocar a janela (plano, 22/12)
const ORCAMENTO_US := 2000   ## microssegundos por quadro para montar/desmontar (meta: 2 ms)
## So para testes: > 0 troca o lado da rua (em pedacos).
static var lado_forcado := 0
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
const DIRECAO_CHEGADA_PONTE := "direita"
## A corrupcao e medida a partir da ponta da ponte do lado da rua.
const ORIGEM_CORRUPCAO := Vector2i(LARGURA_FOSSO - 1, LINHA_PONTE)
const LIVRE_PERTO_DA_PONTE := Gerador.LIVRE_PERTO_DA_PONTE  ## casas sem objeto em volta da chegada

# ids das fontes em rua/chao_rua.tres: [nivel 0, nivel 1, nivel 2]
const CHAO: Array[int] = [0, 1, 2]
const CAMINHO: Array[int] = [3, 4, 5]
const AGUA: Array[int] = [6, 7, 8]

# objetos
## Por nivel do terreno (0, 1, 2), as 2 variacoes (Mapa.variacao_objeto pela semente e a casa).
const TEX_ARVORE := [
	[preload("res://assets/natureza/topdown/arvore_seca/arvore_seca_1.png"), preload("res://assets/natureza/topdown/arvore_seca/arvore_seca_2.png")],
	[preload("res://assets/natureza/topdown/arvore_seca/arvore_seca_1.png"), preload("res://assets/natureza/topdown/arvore_seca/arvore_seca_2.png")],
	[preload("res://assets/natureza/topdown/arvore_roxa/arvore_roxa_1.png"), preload("res://assets/natureza/topdown/arvore_roxa/arvore_roxa_2.png")]]
const TEX_PEDRA := [
	[preload("res://assets/natureza/topdown/pedra/pedra_1.png"), preload("res://assets/natureza/topdown/pedra/pedra_2.png")],
	[preload("res://assets/natureza/topdown/pedra/pedra_1.png"), preload("res://assets/natureza/topdown/pedra/pedra_2.png")],
	[preload("res://assets/natureza/topdown/cristal_roxo/cristal_roxo_1.png"), preload("res://assets/natureza/topdown/cristal_roxo/cristal_roxo_2.png")]]

## Desmaio (vida 0 na rua)
const TEXTO_DESMAIO := "Você desmaiou… o saque se perdeu"
const TEMPO_ESCURECER := 0.8   ## s
const TEMPO_DESMAIO := 2.5     ## s ate voltar para a base
const ESCURO := 0.75           ## opacidade da tela escura

var semente := 0             ## a da partida (Jogo.semente_rua)
var tamanho := TAMANHO       ## casas de lado desta rua (maior no APK de teste)
var centro := Vector2i(-99, -99)  ## pedaco do meio da janela montada
var pedaco_do_heroi := Vector2i(-99, -99)  ## com a folga: so muda FOLGA_PEDACO casas depois da borda
var trabalho_us := 0         ## tempo do ultimo atualizar_pedacos (o medidor mostra)
var _linhas := {}            ## Vector2i (pedaco) -> linhas de casas ja montadas (0 a 16)
var mundo: RefCounted        ## mundo/dados_mundo.gd: chao, nivel e objeto de cada casa
var bioma: RefCounted
var entrada_ataque: Control  ## ui/entrada_ataque.gd: toque ou clique no ponto pede o golpe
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
	usar_mundo(Telas.mundo_da_rua(semente, lado_pedacos()))
	bioma = Bioma.new(semente)
	var salva: Dictionary = Jogo.posicao_heroi(NOME_CENA)
	var onde := casa_inicial_heroi()
	if not salva.is_empty():
		onde = Vector2i(salva.casa[0], salva.casa[1])
	atualizar_pedacos(onde, -1)  # monta a janela inteira ja (atras do "Carregando...")
	trabalho_us = 0  # o medidor mede so a montagem durante o jogo
	_montar_ponte(CASAS_PONTE, CASAS_SAIDA_PONTE, "base")
	_criar_heroi()
	hud.configurar_cena(NOME_CENA)
	if Jogo.modo_camera != "chao":
		Jogo.mudar_modo_camera("chao")  # na rua nao ha torre
	heroi.camera.make_current()
	heroi.camera.reset_smoothing()
	entrada_ataque = preload("res://ui/entrada_ataque.gd").new()
	entrada_ataque.name = "EntradaAtaque"
	entrada_ataque.joystick = joystick
	hud.get_node("Raiz").add_child(entrada_ataque)
	entrada_ataque.golpe_pedido.connect(pedir_golpe)
	entrada_ataque.carga_mudou.connect(heroi.mostrar_carga)
	# sem ninguem andando, o toque rapido na metade esquerda (do joystick) e a estocada
	joystick.toque_rapido.connect(func(pos_tela: Vector2): pedir_golpe(Mira.ESTOCADA, pos_tela))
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
	entrada_ataque.definir_ativo(false)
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


## Golpe pedido num ponto da tela (entrada de ataque ou toque rapido do joystick).
func pedir_golpe(golpe: String, ponto_tela: Vector2) -> bool:
	return golpear_no_mundo(golpe, get_viewport().get_canvas_transform().affine_inverse() * ponto_tela)


## O heroi vira para o lado mais perto do ponto (mundo), medido do corpo, e golpeia. Nao
## anda ate la: longe demais, o golpe sai no vazio. false se o golpe nao saiu (recarga).
func golpear_no_mundo(golpe: String, ponto: Vector2) -> bool:
	var d := Mira.direcao_para(Mira.origem(heroi.global_position), ponto)
	return heroi.atacar_para(golpe, d)


func nome_cena() -> String:
	return NOME_CENA


func dentro_do_mapa(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < tamanho and casa.y < tamanho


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


## Agua e casa ainda nao montada (sem chao): nada se poe e ninguem pisa.
func _chao_bloqueia_objeto(fonte: int) -> bool:
	return fonte == -1 or fonte in AGUA


## O mundo todo (os limites da camera nao mudam ao montar e desmontar pedacos).
func _casas_do_mundo() -> Rect2i:
	return Rect2i(0, 0, tamanho, tamanho)


## Pedacos de lado da rua: 3; no APK de teste, LADO_PEDACOS_TESTE.
static func lado_pedacos() -> int:
	if lado_forcado > 0:
		return lado_forcado
	return LADO_PEDACOS_TESTE if OS.has_feature(MARCA_APK_TESTE) else LADO_PEDACOS


## Passa a mostrar os dados "d" (mundo/dados_mundo.gd).
func usar_mundo(d: RefCounted) -> void:
	mundo = d
	tamanho = d.tamanho


# ---------------------------------------------------------------- pedacos

# ---------------------------------------------------------------- janela que segue o heroi

## Chamado a cada quadro com a casa do heroi: acha a janela (3x3 pedacos) e monta ou
## desmonta uma linha de casas por vez ate gastar orcamento_us (pelo menos uma linha;
## -1 = sem limite). Devolve quantas linhas mexeu.
func atualizar_pedacos(casa_heroi: Vector2i, orcamento_us := ORCAMENTO_US) -> int:
	var t0 := Time.get_ticks_usec()
	_seguir(casa_heroi)
	var passos := 0
	while true:
		var tarefa := _proxima_tarefa()
		if tarefa.is_empty():
			break
		if tarefa[1]:
			_montar_linha(tarefa[0])
		else:
			_desmontar_linha(tarefa[0])
		passos += 1
		if orcamento_us >= 0 and Time.get_ticks_usec() - t0 >= orcamento_us:
			break
	trabalho_us = Time.get_ticks_usec() - t0
	return passos


## Pedaco onde a casa esta (pode ser fora do mundo).
static func pedaco_da_casa(casa: Vector2i) -> Vector2i:
	return Vector2i(floori(casa.x / float(Dados.LADO_PEDACO)), floori(casa.y / float(Dados.LADO_PEDACO)))


## Troca o pedaco do heroi so quando ele sai FOLGA_PEDACO casas do pedaco atual; o centro da
## janela e esse pedaco, puxado para dentro do mundo.
func _seguir(casa: Vector2i) -> void:
	var r := Rect2i(pedaco_do_heroi * Dados.LADO_PEDACO, Vector2i.ONE * Dados.LADO_PEDACO).grow(FOLGA_PEDACO)
	if not r.has_point(casa):
		pedaco_do_heroi = pedaco_da_casa(casa)
	var lado: int = tamanho / Dados.LADO_PEDACO
	var minimo := mini(JANELA, lado - 1)
	var maximo := maxi(lado - 1 - JANELA, minimo)
	centro = Vector2i(clampi(pedaco_do_heroi.x, minimo, maximo), clampi(pedaco_do_heroi.y, minimo, maximo))


## true se o pedaco faz parte da janela montada.
func na_janela(p: Vector2i) -> bool:
	var lado: int = tamanho / Dados.LADO_PEDACO
	return absi(p.x - centro.x) <= JANELA and absi(p.y - centro.y) <= JANELA \
		and p.x >= 0 and p.y >= 0 and p.x < lado and p.y < lado


## Casas da janela montada (onde os goblins podem nascer).
func area_montada() -> Rect2i:
	var canto := (centro - Vector2i.ONE * JANELA) * Dados.LADO_PEDACO
	return Rect2i(canto, Vector2i.ONE * (2 * JANELA + 1) * Dados.LADO_PEDACO).intersection(_casas_do_mundo())


## true se o pedaco esta inteiro na tela.
func pedaco_pronto(p: Vector2i) -> bool:
	return _linhas.get(p, 0) == Dados.LADO_PEDACO


## true se ainda falta montar ou desmontar alguma linha.
func ha_trabalho() -> bool:
	return not _proxima_tarefa().is_empty()


## [pedaco, montar?] da proxima linha a mexer, ou [] se a janela esta pronta. Primeiro
## desmonta o que saiu da janela (devolve os nos para a reserva); depois monta, do pedaco
## mais perto do heroi para o mais longe.
func _proxima_tarefa() -> Array:
	for p in _linhas:
		if not na_janela(p):
			return [p, false]
	var melhor := Vector2i(-1, -1)
	var melhor_d := 1 << 30
	for dy in range(-JANELA, JANELA + 1):
		for dx in range(-JANELA, JANELA + 1):
			var p := centro + Vector2i(dx, dy)
			if na_janela(p) and not pedaco_pronto(p):
				var d := (p - pedaco_do_heroi).length_squared()
				if d < melhor_d:
					melhor = p
					melhor_d = d
	return [] if melhor.x < 0 else [melhor, true]


## Monta o pedaco inteiro agora (sem orcamento). Ja montado: nada.
func montar_pedaco(p: Vector2i) -> void:
	if mundo == null:
		return
	while not pedaco_pronto(p):
		_montar_linha(p)


## Desmonta o pedaco inteiro agora: apaga o chao e guarda os objetos na reserva.
func desmontar_pedaco(p: Vector2i) -> void:
	while _linhas.has(p):
		_desmontar_linha(p)


## Pinta a proxima linha (16 casas) do pedaco e poe as arvores e pedras dela, lidas dos
## dados do mundo. Os objetos vem da reserva quando ha (sem criar no novo).
func _montar_linha(p: Vector2i) -> void:
	var y: int = _linhas.get(p, 0)
	var lista: Array = montados.get(p, [])
	var canto := p * Dados.LADO_PEDACO
	for x in Dados.LADO_PEDACO:
		var casa := canto + Vector2i(x, y)
		var n: int = mundo.nivel_em(casa)
		var tipo: int = mundo.chao_em(casa)
		var fonte: int = CHAO[n]
		if tipo == Dados.AGUA or tipo == Dados.FOSSO:
			fonte = AGUA[n]
		elif tipo == Dados.CAMINHO:
			fonte = CAMINHO[n]
		pintar_chao(casa, fonte)
		var o: int = objeto_da_casa(casa)
		if o != Dados.NADA:
			lista.append(_por_objeto(o, casa, n))
	montados[p] = lista
	_linhas[p] = y + 1


## Arvore, pedra ou nada nessa casa, lido dos dados do mundo (o mundo grande tira as da vila).
func objeto_da_casa(casa: Vector2i) -> int:
	return mundo.objeto_em(casa)


## Tira a ultima linha montada do pedaco: apaga o chao e guarda os objetos dela na reserva
## (fora da arvore de nos e da ocupacao). Os dados do mundo nao mudam.
func _desmontar_linha(p: Vector2i) -> void:
	var y: int = _linhas[p] - 1
	var canto := p * Dados.LADO_PEDACO
	for x in Dados.LADO_PEDACO:
		chao.erase_cell(canto + Vector2i(x, y))
	var ficam: Array = []
	for s: Sprite2D in montados[p]:
		var c: Vector2i = s.get_meta("casa")
		if c.y != canto.y + y:
			ficam.append(s)
			continue
		ocupacao.erase(c)
		_na_frente.erase(s)
		_clareados.erase(s)
		objetos.remove_child(s)
		_reserva.append(s)
	if y == 0:
		_linhas.erase(p)
		montados.erase(p)
	else:
		_linhas[p] = y
		montados[p] = ficam


func _process(delta: float) -> void:
	super(delta)
	if heroi != null and mundo != null:
		atualizar_pedacos(heroi.casa_de(heroi.pos_mapa))


## Alem do heroi: os goblins vivos. A copa ou a pedra na frente de um goblin fica meio
## transparente, para o jogador ver quem vem atacar; morto (ou fora da rua), volta ao normal.
func desenhos_cobertos() -> Array:
	var lista := super.desenhos_cobertos()
	if goblins != null:
		for g in goblins.vivos():
			if g.is_visible_in_tree():
				lista.append(g.sprite)
	return lista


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
	var lista: Array = TEX_ARVORE[nivel] if arvore else TEX_PEDRA[nivel]
	s.texture = lista[variacao_objeto(semente, casa, lista.size())]
	s.centered = false
	s.offset = -PE_ARVORE if arvore else -PE_PEDRA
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
