extends RefCounted
## Regras de fundar a vila no mundo grande (lote M5b), sem cena: so le os dados do mundo
## (mundo/dados_mundo.gd). Ainda nao e usado pelo jogo (chave Jogo.MUNDO_GRANDE desligada).
##
## Da para fundar com o centro da vila numa casa quando toda a area de 26x26 em volta dela
## (a base de 24x24, como no mapa_base, mais o anel de 1 casa) esta:
## - dentro do mundo, sem encostar na borda (nem na primeira nem na ultima casa);
## - em terra seca: terra ou caminho, sem mar, lagoa ou fosso;
## - fora da corrupcao forte (nivel 2; a transicao, nivel 1, serve).
## Arvore e pedra nao impedem: ao fundar (lote M5e) saem as do 14x14 da vila nivel 1 e as que
## fecham a passagem dele ate o portao (casas_limpas). Isso sai pela regra (centro e portao da
## vila e os dados do mundo), sem ir para o save: reabrir da sempre as mesmas casas limpas.
## Lote M5e: tabelas de somas (preparar_tabelas) para a previa conferir a cada passo do heroi
## com poucas leituras (motivo_pela_tabela da o mesmo que motivo_nao_funda) e o portao.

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


# ---------------------------------------------------------------- lote M5e: fundar de verdade

## Lado da area da vila nivel 1 (o 14x14 limpo ao fundar): mapa_base.LADO_AREA_POR_NIVEL[1].
const LADO_LIMPO := 14
## Pontas da cruz de terra da vila, em ordem de desempate: direita, baixo, esquerda, cima. Cada
## uma e a casa do anel em volta do 24x24 no fim do braco (na linha centro - 1, como a chegada
## da ponte da vila de hoje).
const PONTAS := ["direita", "baixo", "esquerda", "cima"]


## Area de 14x14 da vila nivel 1 (a mesma do mapa_base.canto_area() com o castelo nivel 1).
static func area_limpa(centro: Vector2i) -> Rect2i:
	return Rect2i(centro - Vector2i.ONE * (LADO_LIMPO / 2), Vector2i.ONE * LADO_LIMPO)


## A base de 24x24 da vila (a area maior, castelo nivel 3 e 4).
static func area_base(centro: Vector2i) -> Rect2i:
	return Rect2i(centro - Vector2i.ONE * ATE_INICIO, Vector2i.ONE * MapaBase.TAMANHO_BASE)


## Prepara as 3 tabelas de somas do mundo (mar, agua de lagoa ou fosso, corrupcao forte em
## terra), uma vez: depois cada conferencia custa 12 leituras. Guarda em mundo.tabelas_fundar.
static func preparar_tabelas(mundo: RefCounted) -> void:
	var lado: int = mundo.tamanho
	var l := lado + 1
	var mar := PackedInt32Array()
	var agua := PackedInt32Array()
	var forte := PackedInt32Array()
	for t in [mar, agua, forte]:
		t.resize(l * l)
	var chao: PackedByteArray = mundo.chao  # direto nas listas: a tabela inteira sai rapido
	var nivel: PackedByteArray = mundo.nivel
	for y in lado:
		var lm := 0
		var la := 0
		var lf := 0
		for x in lado:
			var k := y * lado + x
			if chao[k] != Dados.TERRA and chao[k] != Dados.CAMINHO:
				if no_mar(mundo, Vector2i(x, y)):
					lm += 1
				else:
					la += 1
			elif nivel[k] >= NIVEL_FORTE:
				lf += 1
			var i := (y + 1) * l + x + 1
			var acima := y * l + x + 1
			mar[i] = mar[acima] + lm
			agua[i] = agua[acima] + la
			forte[i] = forte[acima] + lf
	mundo.tabelas_fundar = {"mar": mar, "agua": agua, "forte": forte}


## Quantas casas marcadas na tabela "t" (lado l) caem na area "a".
static func _soma(t: PackedInt32Array, l: int, a: Rect2i) -> int:
	return t[a.end.y * l + a.end.x] - t[a.position.y * l + a.end.x] \
		- t[a.end.y * l + a.position.x] + t[a.position.y * l + a.position.x]


## O mesmo motivo de motivo_nao_funda(), pelas tabelas (prepara se ainda nao ha): a previa
## chama a cada casa nova do heroi sem pesar.
static func motivo_pela_tabela(mundo: RefCounted, centro: Vector2i) -> String:
	if encosta_na_borda(mundo, centro):
		return MOTIVO_BORDA
	if mundo.tabelas_fundar.is_empty():
		preparar_tabelas(mundo)
	var t: Dictionary = mundo.tabelas_fundar
	var l: int = mundo.tamanho + 1
	var a := area(centro)
	if _soma(t.mar, l, a) > 0:
		return MOTIVO_MAR
	if _soma(t.agua, l, a) > 0:
		return MOTIVO_AGUA
	if _soma(t.forte, l, a) > 0:
		return MOTIVO_CORRUPCAO
	return ""


## Casa do portao na ponta "ponta" (PONTAS) da cruz da vila com o centro em "centro".
static func ponta_da_cruz(centro: Vector2i, ponta: String) -> Vector2i:
	var ini := centro - Vector2i.ONE * (ATE_INICIO + ANEL)  # o anel, antes da base
	var fim := centro + Vector2i.ONE * (MapaBase.TAMANHO_BASE - ATE_INICIO)  # o anel, depois
	match ponta:
		"direita":
			return Vector2i(fim.x, centro.y - 1)
		"baixo":
			return Vector2i(centro.x - 1, fim.y)
		"esquerda":
			return Vector2i(ini.x, centro.y - 1)
	return Vector2i(centro.x - 1, ini.y)


## Casas da cruz de terra da vila (lote M5f1, como na base): os dois caminhos de 2 casas de
## largura (colunas centro.x - 1 e centro.x, linhas centro.y - 1 e centro.y) pelo 24x24 inteiro,
## e o braco do portao ate o portao (as 2 casas do anel na ponta dele).
static func cruz_de_terra(centro: Vector2i, casa_portao: Vector2i) -> Array[Vector2i]:
	var base := area_base(centro)
	var lista: Array[Vector2i] = []
	for y in range(base.position.y, base.end.y):
		for x in range(base.position.x, base.end.x):
			if x == centro.x - 1 or x == centro.x or y == centro.y - 1 or y == centro.y:
				lista.append(Vector2i(x, y))
	if casa_portao.x < base.position.x or casa_portao.x >= base.end.x:
		lista.append_array([Vector2i(casa_portao.x, centro.y - 1), Vector2i(casa_portao.x, centro.y)])
	else:
		lista.append_array([Vector2i(centro.x - 1, casa_portao.y), Vector2i(centro.x, casa_portao.y)])
	return lista


## Portao da vila: a ponta da cruz mais perto do caminho do mundo (casas de caminho fora da
## base 24x24; distancia em linha reta). Empate: direita, baixo, esquerda, cima. Mundo sem
## caminho fora da vila: direita.
static func portao(mundo: RefCounted, centro: Vector2i) -> Vector2i:
	var base := area_base(centro)
	var caminho: Array[Vector2i] = []
	var chao: PackedByteArray = mundo.chao
	var lado: int = mundo.tamanho
	for k in chao.size():
		if chao[k] == Dados.CAMINHO:
			var c := Vector2i(k % lado, k / lado)
			if not base.has_point(c):
				caminho.append(c)
	var melhor := ponta_da_cruz(centro, PONTAS[0])
	var melhor_d := -1
	for ponta in PONTAS:
		var p := ponta_da_cruz(centro, ponta)
		var d := -1
		for c in caminho:
			var dc := (c - p).length_squared()
			if d < 0 or dc < d:
				d = dc
		if d >= 0 and (melhor_d < 0 or d < melhor_d):
			melhor = p
			melhor_d = d
	return melhor


## Casas cujas arvores e pedras saem ao fundar, em ordem: as do 14x14 (area_limpa) e as do
## trajeto do portao ate ele que tira menos objetos (busca so dentro da area de 26x26, pela
## terra; empate pela ordem direita, baixo, esquerda, cima). Sem cena e sem sorteio: a mesma
## vila no mesmo mundo da sempre as mesmas casas (por isso nao vai para o save).
static func casas_limpas(mundo: RefCounted, centro: Vector2i, casa_portao: Vector2i) -> Array[Vector2i]:
	var limpa := area_limpa(centro)
	var lista: Array[Vector2i] = []
	for y in range(limpa.position.y, limpa.end.y):
		for x in range(limpa.position.x, limpa.end.x):
			var c := Vector2i(x, y)
			if mundo.objeto_em(c) != Dados.NADA:
				lista.append(c)
	for c in passagem(mundo, centro, casa_portao):
		if mundo.objeto_em(c) != Dados.NADA and not limpa.has_point(c):
			lista.append(c)
	return lista


## Casas que fundar limpa (lote M5f2): as de casas_limpas (o 14x14 e a passagem ate o portao)
## e as da cruz de terra ate o portao que tem arvore ou pedra (a cruz e caminho: fica limpa).
static func casas_da_vila(mundo: RefCounted, centro: Vector2i, casa_portao: Vector2i) -> Array[Vector2i]:
	var lista := casas_limpas(mundo, centro, casa_portao)
	var ja := {}
	for c in lista:
		ja[c] = true
	for c in cruz_de_terra(centro, casa_portao):
		if not ja.has(c) and mundo.dentro(c) and mundo.objeto_em(c) != Dados.NADA:
			ja[c] = true
			lista.append(c)
	return lista


## Trajeto do portao ate a primeira casa do 14x14 que passa por menos arvores e pedras (casa
## com objeto custa 1, sem objeto 0; com o mesmo custo, o mais curto, em ondas: cada onda e um
## numero de objetos), so por terra e dentro dos 26x26. [] se o portao nao e terra ou nao chega.
static func passagem(mundo: RefCounted, centro: Vector2i, casa_portao: Vector2i) -> Array[Vector2i]:
	var limite := area(centro)
	var limpa := area_limpa(centro)
	var lados: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
	if not mundo.em_terra(casa_portao) or not limite.has_point(casa_portao):
		return []
	var k := 1 if mundo.objeto_em(casa_portao) != Dados.NADA else 0
	var custo := {casa_portao: k}
	var veio := {}
	var onda: Array[Vector2i] = [casa_portao]
	var proxima: Array[Vector2i] = []
	var chegou := Vector2i(-1, -1)
	while chegou.x < 0 and not onda.is_empty():
		var i := 0
		while i < onda.size():
			var c: Vector2i = onda[i]
			i += 1
			if custo[c] != k:
				continue  # ja foi achada por menos
			if limpa.has_point(c):
				chegou = c
				break
			for l in lados:
				var v: Vector2i = c + l
				if not limite.has_point(v) or not mundo.em_terra(v):
					continue
				var passo := 0 if limpa.has_point(v) or mundo.objeto_em(v) == Dados.NADA else 1
				var novo := k + passo
				if custo.has(v) and custo[v] <= novo:
					continue
				custo[v] = novo
				veio[v] = c
				if passo == 0:
					onda.append(v)
				else:
					proxima.append(v)
		onda = proxima
		proxima = []
		k += 1
	if chegou.x < 0:
		return []
	var trajeto: Array[Vector2i] = [chegou]
	while trajeto[0] != casa_portao:
		trajeto.push_front(veio[trajeto[0]])
	return trajeto
