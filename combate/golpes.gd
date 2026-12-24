extends RefCounted
## Regras do combate do heroi, em funcoes puras (testaveis sem cena):
## quem a area de cada golpe acerta (o golpe que o toque pede fica em combate/mira.gd).
## Valores provisorios (o GDD nao define): constantes nomeadas aqui.
## Distancias em casas, medidas no mapa (pos_mapa).

const ESTOCADA := "estocada"
const HORIZONTAL := "horizontal"  ## o arco: ate 3 alvos, dano menor
const VERTICAL := "vertical"      ## o golpe forte: 1 alvo, mais dano e alcance
## Lote A2 (decisao do Allan, 23/12/2026): sairam o horizontal_invertido e o
## vertical_subindo, que so existiam para o lado do arrasto na bolinha.

## Recargas (s). O arco precisa de recarga maior que a estocada (GDD, 23/12/2026: o dobro);
## com 5 de dano em ate 3 alvos ele ganharia sempre da estocada de 6. Provisorio (Redmi).
const RECARGA_ESTOCADA := 0.35
const RECARGA_ARCO := RECARGA_ESTOCADA * 2.0
const RECARGA_FORTE := 0.8


## Tamanho do corpo do alvo: conta como dentro se a borda dele entra na area.
const RAIO_ALVO := 0.3

## Cada golpe: animacao (prefixo), dano, alcance (casas), meio angulo da area (graus,
## a partir da frente), maximo de alvos no golpe inteiro, recarga (s), se tem rastro
## (a luz da espada) e os quadros (indice 0..) em que a area machuca.
## Visao de cima (lote 4 da etapa 2): os golpes usam a tira "ataque" (3 quadros) ate ter
## a arte de cada um (decisao do Allan); por isso a area machuca nos quadros 1 e 2 (antes
## 1, 2 e 3 nos golpes de 4 quadros). Provisorio.
const GOLPES := {
	ESTOCADA: {"animacao": "ataque", "dano": 6, "alcance": 1.0, "meio_angulo": 45.0,
		"max_alvos": 1, "recarga": RECARGA_ESTOCADA, "rastro": "", "quadros_dano": [1]},
	HORIZONTAL: {"animacao": "ataque", "dano": 5, "alcance": 1.6, "meio_angulo": 90.0,
		"max_alvos": 3, "recarga": RECARGA_ARCO, "rastro": "horizontal", "quadros_dano": [1, 2]},
	VERTICAL: {"animacao": "ataque", "dano": 12, "alcance": 2.0, "meio_angulo": 25.0,
		"max_alvos": 1, "recarga": RECARGA_FORTE, "rastro": "vertical", "quadros_dano": [1, 2]},
}

## Frente de cada direcao da arte, no mapa (casas).
const FRENTE := {
	"direita": Vector2(1, 0), "baixo": Vector2(0, 1),
	"esquerda": Vector2(-1, 0), "cima": Vector2(0, -1),
}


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
