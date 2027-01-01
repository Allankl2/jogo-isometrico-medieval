extends Node
## Lote D3 (dia e noite): as luzes da vila no escuro da noite (noite/escuro.gd pergunta a cada
## quadro, so de noite).
## - Lote F3: so a fogueira, o castelo e as tochas dao luz (TIPOS_COM_LUZ); a torre e as outras
##   construcoes ficam escuras. Raio RAIO_FOGO_CASAS na fogueira e no castelo, RAIO_TOCHA_CASAS na
##   tocha. O castelo ja ilumina na obra (o castelo 1 nos 30 s, as melhorias): virar castelo nao
##   apaga a vila. A guardada nao ilumina. Sem vila, nenhuma.
## - Lote L1b: a fogueira do acampamento do senhor da floresta (senhor/acampamento.gd) tambem
##   ilumina, com vila ou sem, enquanto esta no mapa: raio RAIO_ACAMPAMENTO_CASAS, na base do fogo.
##   Ela entra antes das tochas; com o castelo e 10 tochas sao 12, o maximo do shader.
## - O centro: no castelo, o meio da area; na fogueira e na tocha, a base do fogo do desenho
##   (FOGO_FOGUEIRA; FOGO_TOCHA_Y pelo estagio, que segue o nivel do castelo).
## - No maximo 1 + 10 (castelo ou fogueira e as 10 tochas do castelo 4) = 11, dentro das 12 do
##   shader.
## - Leve: a lista das construcoes com luz (fontes) so e refeita quando a vila muda (a "assinatura"
##   das construcoes, conferida so depois de um estado_mudou, ou quando uma primeira obra termina).
##   Por quadro, so a escolha: castelo e torre de comando primeiro, depois as mais perto do meio
##   da tela, so as que alcancam a tela, ate o maximo do shader.
## So muda a tela: nao mexe em goblin, save nem regra de jogo.
## Raios do plano do F3 (o GDD nao define); a base do fogo vem da arte (COMO_USAR.md).

const RAIO_FOGO_CASAS := 6.0        ## raio da luz da fogueira e do castelo, em casas
const RAIO_TOCHA_CASAS := 4.0       ## raio da luz da tocha
const RAIO_ACAMPAMENTO_CASAS := 4.0  ## lote L1b: a fogueira do acampamento do senhor (provisorio, "uns 4")
const TIPOS_COM_LUZ := ["fogueira", "castelo", "tocha"]
const TIPOS_PRIMEIRO := ["castelo", "fogueira"]  ## entram antes das tochas
const TIPO_TOCHA := "tocha"
const TIPO_FOGUEIRA := "fogueira"
const FOGO_FOGUEIRA := Vector2(80, 128)    ## base do fogo no quadro da fogueira (pe em (80, 152))
const FOGO_TOCHA_Y: Array[int] = [42, 40, 38, 38]  ## y da base do fogo no quadro da tocha, por estagio (x 32)

var mapa: Node2D                ## mundo/mapa_mundo.gd (centro_da_area)
var fontes: Array = []          ## [centro em px do mundo, raio em casas, primeiro (bool)]
var refeitas := 0               ## quantas vezes a lista foi refeita (os testes contam)
var _talvez_mudou := true       ## houve um estado_mudou desde a ultima conferida
var _assinatura: Array = []     ## [vila fundada, [id, x, y, com luz]...] da ultima lista
var _proxima_obra := -1         ## fim da primeira obra que termina antes (-1 = nenhuma)


func _ready() -> void:
	Jogo.estado_mudou.connect(_ao_mudar_estado)


func _ao_mudar_estado() -> void:
	_talvez_mudou = true  # so marca: a conta fica para a noite


## true se a construcao "c" da luz agora: fogueira, castelo (tambem na obra) ou tocha, nao guardada.
static func tem_luz(c: Dictionary) -> bool:
	return c.get("tipo", "") in TIPOS_COM_LUZ and not Jogo.esta_guardada(c)


## Raio da luz, em casas, de uma construcao do tipo "tipo".
static func raio_casas(tipo: String) -> float:
	return RAIO_TOCHA_CASAS if tipo == TIPO_TOCHA else RAIO_FOGO_CASAS


## Confere se a vila mudou (so depois de um estado_mudou ou de uma primeira obra terminar) e,
## se mudou, refaz a lista.
func conferir() -> void:
	var obra_terminou := _proxima_obra >= 0 and Jogo.agora() >= _proxima_obra
	if not _talvez_mudou and not obra_terminou:
		return
	_talvez_mudou = false
	var a := assinatura()
	if a != _assinatura or obra_terminou:
		_assinatura = a
		refazer()


## O que decide as luzes: vila fundada, o estagio do desenho (a altura do fogo da tocha) e, de
## cada construcao, id, canto e se da luz.
func assinatura() -> Array:
	var a: Array = [Jogo.vila_fundada(), Jogo.estagio_desenho({}, TIPO_TOCHA), _acampamento() != null]
	for c in Jogo.construcoes:
		a.append([int(c.id_unico), int(c.casa[0]), int(c.casa[1]), tem_luz(c)])
	return a


## Refaz a lista das construcoes com luz (fontes).
func refazer() -> void:
	refeitas += 1
	fontes = []
	_proxima_obra = -1
	var acampamento := _acampamento()
	if acampamento != null:
		fontes.append([mapa.to_global(acampamento.centro_da_luz()), RAIO_ACAMPAMENTO_CASAS, true])
	if not Jogo.vila_fundada() or mapa == null:
		return
	for c in Jogo.construcoes:
		var f: DadosConstrucao = Jogo.ficha(c.tipo)
		if f == null:
			continue
		if c.tipo == "castelo" and not Jogo.obra_pronta(c):
			# a obra do castelo muda o estagio quando termina (a altura do fogo das tochas)
			if _proxima_obra < 0 or int(c.fim_obra) < _proxima_obra:
				_proxima_obra = int(c.fim_obra)
		if not tem_luz(c):
			continue
		fontes.append([mapa.to_global(centro_da_luz(c, f)), raio_casas(c.tipo), c.tipo in TIPOS_PRIMEIRO])


## Lote L1b: o acampamento do senhor com a fogueira no mapa (null se nao tem: sem senhor, ja foi,
## ou o mapa nao e o do mundo grande).
func _acampamento() -> Node:
	if mapa == null or not ("acampamento" in mapa):
		return null
	var a: Node = mapa.acampamento
	return a if a != null and a.tem_luz() else null


## Centro da luz de "c" (ficha "f"), no mapa: o meio da area do castelo; na fogueira e na tocha, a
## base do fogo do desenho (o no fica no pe, com offset = -ponto_apoio).
func centro_da_luz(c: Dictionary, f: DadosConstrucao) -> Vector2:
	var canto := Vector2i(c.casa[0], c.casa[1])
	if c.tipo == TIPO_FOGUEIRA:
		return mapa.pe_da_area(canto, f.tamanho) + FOGO_FOGUEIRA - f.ponto_apoio
	if c.tipo == TIPO_TOCHA:
		var e := clampi(Jogo.estagio_desenho(c), 1, FOGO_TOCHA_Y.size())
		return mapa.pe_da_area(canto, f.tamanho) + Vector2(f.ponto_apoio.x, FOGO_TOCHA_Y[e - 1]) - f.ponto_apoio
	return mapa.centro_da_area(canto, f.tamanho)


## As luzes deste quadro: [[centro em px da tela, raio em px], ...], ate "maximo". "ct" e a
## transformacao do mundo para a tela, "lado" o lado de uma casa em px da tela e "tela" o tamanho.
func escolher(ct: Transform2D, lado: float, tela: Vector2, maximo: int) -> Array:
	conferir()
	var area := Rect2(Vector2.ZERO, tela)
	var meio := tela / 2.0
	var primeiro: Array = []
	var resto: Array = []
	for fo in fontes:
		var p: Vector2 = ct * fo[0]
		var raio: float = fo[1] * lado
		if not alcanca(area, p, raio):
			continue
		if fo[2]:
			primeiro.append([p, raio])
		else:
			resto.append([p, raio])
	resto.sort_custom(func(a, b): return a[0].distance_squared_to(meio) < b[0].distance_squared_to(meio))
	return (primeiro + resto).slice(0, maximo)


## true se o circulo (centro "p", raio "raio") alcanca o retangulo da tela.
static func alcanca(area: Rect2, p: Vector2, raio: float) -> bool:
	return p.clamp(area.position, area.end).distance_to(p) <= raio
