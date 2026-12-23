extends RefCounted
## Regras do combate do heroi, em funcoes puras (testaveis sem cena):
## qual golpe um gesto pede, e quem a area de cada golpe acerta.
## Valores provisorios (o GDD nao define): constantes nomeadas aqui.
## Distancias em casas, medidas no mapa (pos_mapa).

const ESTOCADA := "estocada"
const HORIZONTAL := "horizontal"                      ## espada passa da esquerda para a direita da tela
const HORIZONTAL_INVERTIDO := "horizontal_invertido"  ## ...e da direita para a esquerda
const VERTICAL := "vertical"                          ## espada desce
const VERTICAL_SUBINDO := "vertical_subindo"          ## espada sobe


## Gesto na bolinha de ataque
const GESTO_TOQUE_PX := 20.0     ## arrasto menor que isso...
const GESTO_TOQUE_MS := 250      ## ...e mais curto que isso = estocada

## Tamanho do corpo do alvo: conta como dentro se a borda dele entra na area.
const RAIO_ALVO := 0.3

## Cada golpe: animacao (prefixo), dano, alcance (casas), meio angulo da area (graus,
## a partir da frente), maximo de alvos no golpe inteiro, recarga (s), se tem rastro
## (a luz da espada) e os quadros (indice 0..) em que a area machuca.
## Visao de cima (lote 4 da etapa 2): os 5 golpes usam a tira "ataque" (3 quadros) ate ter
## a arte de cada um (decisao do Allan); por isso a area machuca nos quadros 1 e 2 (antes
## 1, 2 e 3 nos golpes de 4 quadros). Provisorio.
const GOLPES := {
	ESTOCADA: {"animacao": "ataque", "dano": 6, "alcance": 1.0, "meio_angulo": 45.0,
		"max_alvos": 1, "recarga": 0.35, "rastro": "", "quadros_dano": [1]},
	HORIZONTAL: {"animacao": "ataque", "dano": 5, "alcance": 1.6, "meio_angulo": 90.0,
		"max_alvos": 3, "recarga": 0.6, "rastro": "horizontal", "quadros_dano": [1, 2]},
	HORIZONTAL_INVERTIDO: {"animacao": "ataque", "dano": 5, "alcance": 1.6,
		"meio_angulo": 90.0, "max_alvos": 3, "recarga": 0.6, "rastro": "horizontal_invertido",
		"quadros_dano": [1, 2]},
	VERTICAL: {"animacao": "ataque", "dano": 12, "alcance": 2.0, "meio_angulo": 25.0,
		"max_alvos": 1, "recarga": 0.8, "rastro": "vertical", "quadros_dano": [1, 2]},
	VERTICAL_SUBINDO: {"animacao": "ataque", "dano": 12, "alcance": 2.0,
		"meio_angulo": 25.0, "max_alvos": 1, "recarga": 0.8, "rastro": "vertical_subindo",
		"quadros_dano": [1, 2]},
}

## Frente de cada direcao da arte, no mapa (casas).
const FRENTE := {
	"direita": Vector2(1, 0), "baixo": Vector2(0, 1),
	"esquerda": Vector2(-1, 0), "cima": Vector2(0, -1),
}


## Que golpe o gesto pede. arrasto: do toque ate soltar (px de tela); duracao em ms;
## direcao: para onde o heroi olha (na visao de cima nao muda o gesto: sem direcoes
## espelhadas desde o lote 4 da etapa 2). O golpe sai para o lado em que o dedo foi na
## tela: para a direita = horizontal, para a esquerda = horizontal_invertido, para baixo =
## vertical, para cima = vertical_subindo.
static func classificar_gesto(arrasto: Vector2, duracao_ms: int, _direcao := "direita") -> String:
	if arrasto.length() < GESTO_TOQUE_PX and duracao_ms < GESTO_TOQUE_MS:
		return ESTOCADA
	if absf(arrasto.x) > absf(arrasto.y):
		return HORIZONTAL if arrasto.x > 0.0 else HORIZONTAL_INVERTIDO
	return VERTICAL if arrasto.y > 0.0 else VERTICAL_SUBINDO


## true se um alvo em "alvo" esta na area do golpe dado de "origem" olhando para "frente".
static func na_area(golpe: String, origem: Vector2, frente: Vector2, alvo: Vector2) -> bool:
	var g: Dictionary = GOLPES[golpe]
	var d := alvo - origem
	var dist := d.length()
	if dist - RAIO_ALVO > g.alcance:
		return false
	if dist <= RAIO_ALVO:
		return true  # colado no heroi: acerta
	# o corpo do alvo alarga um pouco o angulo
	var folga := rad_to_deg(asin(clampf(RAIO_ALVO / dist, 0.0, 1.0)))
	return absf(rad_to_deg(frente.angle_to(d))) <= g.meio_angulo + folga


## Indices de "posicoes" que o golpe acerta, do mais perto ao mais longe, ate "vagas".
static func escolher_alvos(golpe: String, origem: Vector2, frente: Vector2, posicoes: Array,
		vagas: int) -> Array:
	var dentro := []
	for i in posicoes.size():
		if na_area(golpe, origem, frente, posicoes[i]):
			dentro.append(i)
	dentro.sort_custom(func(a, b): return origem.distance_to(posicoes[a]) < origem.distance_to(posicoes[b]))
	return dentro.slice(0, maxi(vagas, 0))
