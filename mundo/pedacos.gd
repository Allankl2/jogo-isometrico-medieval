extends "res://construcoes/mapa_vila.gd"
## Mapa feito de pedacos de 16x16 casas lidos dos dados do mundo (mundo/dados_mundo.gd), que a
## rua e o mundo grande usam (lote M5f1: saiu da rua, que ficou igual).
## Lote M4: ficam montados os pedacos em volta do heroi (janela de 3x3; perto da borda a janela
## anda para dentro: na rua 3x3 ficam sempre os 9). A janela so muda quando o heroi passa
## FOLGA_PEDACO casas da borda do pedaco; montar e desmontar vao uma linha de casas por vez,
## no maximo ORCAMENTO_US por quadro. Casa ainda nao montada nao deixa andar. Os objetos
## (arvore, pedra) vem de uma reserva de nos: desmontar e montar nao cria no novo.
## Cada casa tem um nivel de corrupcao (rua/bioma.gd): o nivel escolhe o chao, o caminho, a
## agua, a arvore e a pedra (tabela em assets/LISTA.md).
## Quem usa pode mudar o tamanho da janela (janela: pedacos de cada lado), a casa que ela segue
## (casa_do_foco) e o chao e o objeto de cada casa (chao_da_casa, objeto_da_casa).

const Dados := preload("res://mundo/dados_mundo.gd")

const JANELA := 1            ## pedacos montados de cada lado do pedaco do heroi (3x3)
const FOLGA_PEDACO := 2      ## casas alem da borda antes de trocar a janela (plano, 22/12)
const ORCAMENTO_US := 2000   ## microssegundos por quadro para montar/desmontar (meta: 2 ms)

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

var semente := 0             ## a da partida (variacao do desenho das arvores e pedras)
var tamanho := 0             ## casas de lado do mundo mostrado
var janela := JANELA         ## pedacos montados de cada lado do pedaco do foco
var centro := Vector2i(-99, -99)  ## pedaco do meio da janela montada
var pedaco_do_heroi := Vector2i(-99, -99)  ## com a folga: so muda FOLGA_PEDACO casas depois da borda
var trabalho_us := 0         ## tempo do ultimo atualizar_pedacos (o medidor mostra)
var _linhas := {}            ## Vector2i (pedaco) -> linhas de casas ja montadas (0 a 16)
var mundo: RefCounted        ## mundo/dados_mundo.gd: chao, nivel e objeto de cada casa
var montados := {}           ## Vector2i (pedaco) -> Array dos objetos dele
var nos_criados := 0         ## quantos Sprite2D de objeto ja foram criados (a reserva reaproveita)
var _reserva: Array[Sprite2D] = []  ## objetos de pedacos desmontados, prontos para reusar


func dentro_do_mapa(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < tamanho and casa.y < tamanho


## true se a casa e do caminho de terra (o da ponte na rua; no mundo, tambem a cruz da vila).
func no_caminho(casa: Vector2i) -> bool:
	return mundo != null and mundo.dentro(casa) and chao_da_casa(casa) == Dados.CAMINHO


## Nivel de corrupcao da casa (0, 1 ou 2); -1 fora do mapa.
func nivel_em(casa: Vector2i) -> int:
	if not dentro_do_mapa(casa) or mundo == null:
		return -1
	return mundo.nivel_em(casa)


## Agua e casa ainda nao montada (sem chao): nada se poe e ninguem pisa.
func _chao_bloqueia_objeto(fonte: int) -> bool:
	return fonte == -1 or fonte in AGUA


## O mundo todo (os limites da camera nao mudam ao montar e desmontar pedacos).
func _casas_do_mundo() -> Rect2i:
	return Rect2i(0, 0, tamanho, tamanho)


## Passa a mostrar os dados "d" (mundo/dados_mundo.gd).
func usar_mundo(d: RefCounted) -> void:
	mundo = d
	tamanho = d.tamanho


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
	var minimo := mini(janela, lado - 1)
	var maximo := maxi(lado - 1 - janela, minimo)
	centro = Vector2i(clampi(pedaco_do_heroi.x, minimo, maximo), clampi(pedaco_do_heroi.y, minimo, maximo))


## true se o pedaco faz parte da janela montada.
func na_janela(p: Vector2i) -> bool:
	var lado: int = tamanho / Dados.LADO_PEDACO
	return absi(p.x - centro.x) <= janela and absi(p.y - centro.y) <= janela \
		and p.x >= 0 and p.y >= 0 and p.x < lado and p.y < lado


## Casas da janela montada (onde os goblins podem nascer).
func area_montada() -> Rect2i:
	var canto := (centro - Vector2i.ONE * janela) * Dados.LADO_PEDACO
	return Rect2i(canto, Vector2i.ONE * (2 * janela + 1) * Dados.LADO_PEDACO).intersection(_casas_do_mundo())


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
	for dy in range(-janela, janela + 1):
		for dx in range(-janela, janela + 1):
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
		var tipo: int = chao_da_casa(casa)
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


## Tipo de chao da casa (Dados.TERRA, AGUA, CAMINHO...), lido dos dados do mundo (o mundo
## grande pinta a cruz de terra da vila por cima).
func chao_da_casa(casa: Vector2i) -> int:
	return mundo.chao_em(casa)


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


## Casa que a janela segue: a do heroi (o mundo grande, no modo torre, segue a camera).
func casa_do_foco() -> Vector2i:
	return heroi.casa_de(heroi.pos_mapa)


func _process(delta: float) -> void:
	super(delta)
	if heroi != null and mundo != null:
		atualizar_pedacos(casa_do_foco())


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
