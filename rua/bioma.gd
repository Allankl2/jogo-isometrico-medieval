extends RefCounted
## Nivel de corrupcao de cada casa da rua: 0 = terra seca, 1 = transicao, 2 = corrupcao.
## Quanto mais longe da ponte, mais corrompido; um ruido suave deixa a borda irregular.
## A regra fica em nivel_corrupcao() (funcao pura) para os testes.

const DISTANCIA_LIMPA := 4.0     ## ate aqui da ponte e sempre nivel 0 (provisorio)
const DISTANCIA_TRANSICAO := 12.0  ## casas para ir de limpo a corrompido (provisorio)
const PESO_DISTANCIA := 1.3
const PESO_RUIDO := 0.6
const LIMITE_NIVEL_1 := 0.25
const LIMITE_NIVEL_2 := 0.5
const FREQUENCIA_RUIDO := 0.12   ## ruido suavizado: manchas de ~8 casas (provisorio)

var _ruido := FastNoiseLite.new()


func _init(semente: int) -> void:
	_ruido.seed = semente
	_ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ruido.frequency = FREQUENCIA_RUIDO


## Regra pura. distancia: casas ate a ponte; ruido: 0 a 1.
static func nivel_corrupcao(distancia: float, ruido: float) -> int:
	var t := clampf((distancia - DISTANCIA_LIMPA) / DISTANCIA_TRANSICAO, 0.0, 1.0)
	var v := t * PESO_DISTANCIA - ruido * PESO_RUIDO
	if v < LIMITE_NIVEL_1:
		return 0
	if v < LIMITE_NIVEL_2:
		return 1
	return 2


## Ruido suave da casa, de 0 a 1 (sempre igual para a mesma semente).
func ruido(casa: Vector2i) -> float:
	return clampf((_ruido.get_noise_2d(casa.x, casa.y) + 1.0) / 2.0, 0.0, 1.0)


## Nivel da casa, medindo a distancia ate "origem" (a ponta da ponte).
func nivel(casa: Vector2i, origem: Vector2i) -> int:
	return nivel_corrupcao(Vector2(casa).distance_to(Vector2(origem)), ruido(casa))
