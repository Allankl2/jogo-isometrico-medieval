extends RefCounted
## Dados do mundo gerado por semente (lote M1 do mapa novo): o mundo INTEIRO em listas
## simples, sem nenhum no da cena. O gerador (mundo/gerador_mundo.gd) preenche; a cena so
## mostra (M2: a rua le daqui; M4: so os pedacos perto do heroi viram nos).
## Casas de (0, 0) a (tamanho - 1, tamanho - 1), indice = y * tamanho + x.

# tipo do chao de cada casa
const TERRA := 0
const CAMINHO := 1
const AGUA := 2      ## lagoa ou mar
const FOSSO := 3     ## agua do fosso (a ponte passa por cima)
# objeto em cima da casa
const NADA := 0
const ARVORE := 1
const PEDRA := 2
const NOMES_OBJETO := ["", "Árvore", "Pedra"]  ## mesmos nomes dos objetos da rua de hoje

const LADO_PEDACO := 16  ## casas de lado de um pedaco (plano do mapa, 22/12)

var semente := 0
var tamanho := 0                     ## casas de lado
var chao := PackedByteArray()        ## TERRA, CAMINHO, AGUA ou FOSSO
var nivel := PackedByteArray()       ## corrupcao 0 (terra seca), 1 (transicao), 2 (roxo)
var objeto := PackedByteArray()      ## NADA, ARVORE ou PEDRA
var casas_ponte: Array[Vector2i] = []
var chegada := Vector2i.ZERO         ## onde o heroi pisa ao atravessar a ponte
var origem_corrupcao := Vector2i.ZERO
var consertos := 0                   ## casas de area fechada que viraram agua (conferencia)
## Mundo grande (lote M5b, mundo/mundo_grande.gd): casas de mar na borda (0 = sem) e onde o
## heroi nasce (-1, -1 = nao sorteado, como na rua).
var borda_mar := 0
var nascimento := Vector2i(-1, -1)
## Area da base dentro do mundo (vem depois do M2; vazia na rua): a conferencia do
## "redondo" nunca mexe nela (a base tem o proprio fosso e a propria ponte).
var protegida := Rect2i()
## Tabelas de somas para conferir o lugar da vila rapido (lote M5e, mundo/fundacao.gd:
## preparar_tabelas). Vazio ate alguem preparar; o Telas prepara junto com o mundo grande.
var tabelas_fundar := {}


func _init(s := 0, lado := 0) -> void:
	semente = s
	tamanho = lado
	chao.resize(lado * lado)
	nivel.resize(lado * lado)
	objeto.resize(lado * lado)


func dentro(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < tamanho and casa.y < tamanho


func indice(casa: Vector2i) -> int:
	return casa.y * tamanho + casa.x


func chao_em(casa: Vector2i) -> int:
	return chao[indice(casa)] if dentro(casa) else AGUA


func nivel_em(casa: Vector2i) -> int:
	return nivel[indice(casa)] if dentro(casa) else 0


func objeto_em(casa: Vector2i) -> int:
	return objeto[indice(casa)] if dentro(casa) else NADA


## Casa de chao firme (terra ou caminho), com ou sem objeto.
func em_terra(casa: Vector2i) -> bool:
	return dentro(casa) and chao[indice(casa)] in [TERRA, CAMINHO]


## Da para pisar: chao firme sem objeto.
func andavel(casa: Vector2i) -> bool:
	return em_terra(casa) and objeto[indice(casa)] == NADA


## Quantos pedacos de lado.
func pedacos_de_lado() -> int:
	return tamanho / LADO_PEDACO


## Dados de um pedaco (16x16 casas), para a cena montar so ele:
## {canto, chao, nivel, objeto} com as listas na ordem das casas do pedaco.
func pedaco(p: Vector2i) -> Dictionary:
	var canto := p * LADO_PEDACO
	var c := PackedByteArray()
	var n := PackedByteArray()
	var o := PackedByteArray()
	for y in LADO_PEDACO:
		var i := indice(canto + Vector2i(0, y))
		c.append_array(chao.slice(i, i + LADO_PEDACO))
		n.append_array(nivel.slice(i, i + LADO_PEDACO))
		o.append_array(objeto.slice(i, i + LADO_PEDACO))
	return {"canto": canto, "chao": c, "nivel": n, "objeto": o}


## Impressao digital (16 letras) do mundo: mesma semente e mesmo tamanho = mesmo resumo,
## no PC e no celular (o medidor grava o do celular; o teste confere o do PC).
func resumo() -> String:
	var tudo := PackedByteArray()
	tudo.append_array(("%d|%d|" % [semente, tamanho]).to_utf8_buffer())
	tudo.append_array(chao)
	tudo.append_array(nivel)
	tudo.append_array(objeto)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(tudo)
	return h.finish().hex_encode().substr(0, 16)
