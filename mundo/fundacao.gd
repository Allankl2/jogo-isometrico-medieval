extends RefCounted
## Regras de fundar a vila no mundo grande (lote M5b), sem cena: so le os dados do mundo
## (mundo/dados_mundo.gd). Ainda nao e usado pelo jogo (chave Jogo.MUNDO_GRANDE desligada).
##
## Da para fundar com o centro da vila numa casa quando toda a area de 26x26 em volta dela
## (a base de 24x24, como no mapa_base, mais o anel de 1 casa) esta:
## - dentro do mundo, sem encostar na borda (nem na primeira nem na ultima casa);
## - em terra seca: terra ou caminho, sem mar, lagoa ou fosso;
## - fora da corrupcao forte (nivel 2; a transicao, nivel 1, serve).
## Arvore e pedra nao impedem (saem ao fundar, nos lotes seguintes).

const Dados := preload("res://mundo/dados_mundo.gd")
const MapaBase := preload("res://base/mapa_base.gd")

const ANEL := 1  ## casas em volta da base que tambem precisam estar boas
## Da casa do centro ate a primeira casa da base (12), como em mapa_base.inicio_base().
const ATE_INICIO := MapaBase.CENTRO_BASE - MapaBase.INICIO_BASE
const LADO := MapaBase.TAMANHO_BASE + 2 * ANEL  ## 26
const NIVEL_FORTE := 2
const NENHUM := Vector2i(-1, -1)  ## lugar_mais_perto sem lugar

const MOTIVO_BORDA := "Muito perto da borda do mundo"
const MOTIVO_MAR := "Tem mar na área da vila"
const MOTIVO_AGUA := "Tem água na área da vila"
const MOTIVO_CORRUPCAO := "A corrupção é forte demais aqui"


## Area conferida (26x26) para a vila com o centro em "centro".
static func area(centro: Vector2i) -> Rect2i:
	return Rect2i(centro - Vector2i.ONE * (ATE_INICIO + ANEL), Vector2i.ONE * LADO)


## true se a area encosta na borda do mundo ou sai dele.
static func encosta_na_borda(mundo: RefCounted, centro: Vector2i) -> bool:
	var a := area(centro)
	return a.position.x < 1 or a.position.y < 1 or a.end.x > mundo.tamanho - 1 or a.end.y > mundo.tamanho - 1


## true se a casa e do mar da borda do mundo (as borda_mar casas de fora).
static func no_mar(mundo: RefCounted, casa: Vector2i) -> bool:
	var m: int = mundo.borda_mar
	var lado: int = mundo.tamanho
	return casa.x < m or casa.y < m or casa.x >= lado - m or casa.y >= lado - m


## Por que nao da para fundar com o centro em "centro" ("" = da). Conferido nesta ordem:
## borda, mar, agua (lagoa ou fosso), corrupcao forte.
static func motivo_nao_funda(mundo: RefCounted, centro: Vector2i) -> String:
	if encosta_na_borda(mundo, centro):
		return MOTIVO_BORDA
	var a := area(centro)
	var agua := false
	var forte := false
	for y in range(a.position.y, a.end.y):
		for x in range(a.position.x, a.end.x):
			var c := Vector2i(x, y)
			if not mundo.em_terra(c):
				if no_mar(mundo, c):
					return MOTIVO_MAR
				agua = true
			elif mundo.nivel_em(c) >= NIVEL_FORTE:
				forte = true
	if agua:
		return MOTIVO_AGUA
	if forte:
		return MOTIVO_CORRUPCAO
	return ""


static func pode_fundar(mundo: RefCounted, centro: Vector2i) -> bool:
	return motivo_nao_funda(mundo, centro) == ""


## Soma das casas ruins (fora da terra seca ou na corrupcao forte) de (0, 0) ate cada casa:
## com ela, conferir uma area inteira custa 4 leituras. Lado (tamanho + 1)^2.
static func tabela_ruins(mundo: RefCounted) -> PackedInt32Array:
	var lado: int = mundo.tamanho
	var t := PackedInt32Array()
	t.resize((lado + 1) * (lado + 1))
	for y in lado:
		var linha := 0
		for x in lado:
			var c := Vector2i(x, y)
			if not mundo.em_terra(c) or mundo.nivel_em(c) >= NIVEL_FORTE:
				linha += 1
			t[(y + 1) * (lado + 1) + x + 1] = t[y * (lado + 1) + x + 1] + linha
	return t


## O mesmo que pode_fundar(), mas pela tabela (rapido, para procurar).
static func pode_pela_tabela(mundo: RefCounted, t: PackedInt32Array, centro: Vector2i) -> bool:
	if encosta_na_borda(mundo, centro):
		return false
	var a := area(centro)
	var l: int = mundo.tamanho + 1
	var soma := t[a.end.y * l + a.end.x] - t[a.position.y * l + a.end.x] \
		- t[a.end.y * l + a.position.x] + t[a.position.y * l + a.position.x]
	return soma == 0


## Casa mais perto de "de", andando, onde da para fundar: o heroi chega nela andando (de
## lado, so por casas andaveis). NENHUM se nao ha.
static func lugar_mais_perto(mundo: RefCounted, de: Vector2i) -> Vector2i:
	if not mundo.andavel(de):
		return NENHUM
	var t := tabela_ruins(mundo)
	var lados: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var vistas := {de: true}
	var fila: Array[Vector2i] = [de]
	var i := 0
	while i < fila.size():
		var c: Vector2i = fila[i]
		i += 1
		if pode_pela_tabela(mundo, t, c):
			return c
		for l in lados:
			var v: Vector2i = c + l
			if not vistas.has(v) and mundo.andavel(v):
				vistas[v] = true
				fila.append(v)
	return NENHUM
