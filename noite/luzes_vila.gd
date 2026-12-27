extends Node
## Lote D3 (dia e noite): as luzes da vila no escuro da noite (noite/escuro.gd pergunta a cada
## quadro, so de noite).
## - Dao luz, com o centro no meio da area: o castelo (RAIO_CASTELO_CASAS), a torre de comando e as
##   construcoes prontas (RAIO_CONSTRUCAO_CASAS). Em melhoria (nivel 2 ou mais) continua com luz.
## - Nao dao luz: o muro, a construcao ainda na primeira obra e a guardada. Sem vila, nenhuma.
## - Leve: a lista das construcoes com luz (fontes) so e refeita quando a vila muda (a "assinatura"
##   das construcoes, conferida so depois de um estado_mudou, ou quando uma primeira obra termina).
##   Por quadro, so a escolha: castelo e torre de comando primeiro, depois as mais perto do meio
##   da tela, so as que alcancam a tela, ate o maximo do shader.
## So muda a tela: nao mexe em goblin, save nem regra de jogo.
## Numeros provisorios (o GDD nao define): as constantes daqui.

const RAIO_CASTELO_CASAS := 7.0     ## raio da luz do castelo, em casas
const RAIO_CONSTRUCAO_CASAS := 4.0  ## torre de comando e as outras construcoes prontas
const TIPOS_PRIMEIRO := ["castelo", "torre_comando"]  ## entram antes das outras
const TIPO_MURO := "muro"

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


## true se a construcao "c" da luz agora: nem muro, nem guardada, nem na primeira obra.
static func tem_luz(c: Dictionary) -> bool:
	if Jogo.esta_guardada(c) or c.get("tipo", "") == TIPO_MURO:
		return false
	return Jogo.obra_pronta(c) or int(c.get("nivel", 1)) > 1


## Raio da luz, em casas, de uma construcao do tipo "tipo".
static func raio_casas(tipo: String) -> float:
	return RAIO_CASTELO_CASAS if tipo == "castelo" else RAIO_CONSTRUCAO_CASAS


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


## O que decide as luzes: vila fundada e, de cada construcao, id, canto e se da luz.
func assinatura() -> Array:
	var a: Array = [Jogo.vila_fundada()]
	for c in Jogo.construcoes:
		a.append([int(c.id_unico), int(c.casa[0]), int(c.casa[1]), tem_luz(c)])
	return a


## Refaz a lista das construcoes com luz (fontes).
func refazer() -> void:
	refeitas += 1
	fontes = []
	_proxima_obra = -1
	if not Jogo.vila_fundada() or mapa == null:
		return
	for c in Jogo.construcoes:
		var f: DadosConstrucao = Jogo.ficha(c.tipo)
		if f == null:
			continue
		if not tem_luz(c):
			var na_obra: bool = not Jogo.esta_guardada(c) and c.tipo != TIPO_MURO
			if na_obra and (_proxima_obra < 0 or int(c.fim_obra) < _proxima_obra):
				_proxima_obra = int(c.fim_obra)
			continue
		var centro: Vector2 = mapa.to_global(mapa.centro_da_area(Vector2i(c.casa[0], c.casa[1]), f.tamanho))
		fontes.append([centro, raio_casas(c.tipo), c.tipo in TIPOS_PRIMEIRO])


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
