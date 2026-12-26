extends RefCounted
## Trilha de terra da vila (lote M5g, mundo grande): do portao ate a casa de caminho do mundo
## mais perto, pela rota mais curta em terra (sem agua; lados, sem diagonal), sem entrar no
## 24x24 da vila. Sai pela regra (dados do mundo, centro e portao da vila), como a cruz de
## terra: nada vai para o save, e reabrir da sempre a mesma trilha.
## A busca anda aos poucos (avancar, com um limite de casas por chamada) para nao travar a
## tela; calcular() faz tudo de uma vez (atras do "Carregando..." e nos testes). O resultado
## nao depende de quantas casas cada chamada olha.
## Sem caminho do mundo fora da vila, ou sem rota em terra ate ele: trilha vazia.

const Dados := preload("res://mundo/dados_mundo.gd")
const Fundacao := preload("res://mundo/fundacao.gd")

## Ordem fixa dos vizinhos (a mesma trilha sempre): direita, baixo, esquerda, cima.
const LADOS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const NAO_VISTA := -1

var mundo: RefCounted
var pronta := false
var casas: Array[Vector2i] = []  ## a trilha pronta, do portao para fora (sem a cruz e sem o caminho do fim)
var fim := Vector2i(-1, -1)      ## casa de caminho do mundo onde a trilha chega ((-1, -1) = nenhuma)

var _base: Rect2i
var _cruz := {}
var _inicio := -1
var _veio := PackedInt32Array()  ## de onde a busca chegou em cada casa (NAO_VISTA = ainda nao)
var _fila := PackedInt32Array()
var _i := 0


func _init(m: RefCounted, centro: Vector2i, portao: Vector2i) -> void:
	mundo = m
	_base = Fundacao.area_base(centro)
	for c in Fundacao.cruz_de_terra(centro, portao):
		_cruz[c] = true
	if not m.dentro(portao) or not m.em_terra(portao) or _base.has_point(portao):
		pronta = true
		return
	if m.chao_em(portao) == Dados.CAMINHO:
		fim = portao  # o portao ja e do caminho do mundo: nada a abrir
		pronta = true
		return
	_veio.resize(m.tamanho * m.tamanho)
	_veio.fill(NAO_VISTA)
	_inicio = m.indice(portao)
	_veio[_inicio] = _inicio
	_fila.append(_inicio)


## Trilha inteira de uma vez.
static func calcular(m: RefCounted, centro: Vector2i, portao: Vector2i) -> Array[Vector2i]:
	var t = load("res://mundo/trilha.gd").new(m, centro, portao)
	t.avancar(1 << 30)
	return t.casas


## Olha ate "limite" casas da busca. true quando acabou (com ou sem trilha).
func avancar(limite: int) -> bool:
	var lado: int = mundo.tamanho
	var chao: PackedByteArray = mundo.chao
	while not pronta and limite > 0:
		if _i >= _fila.size():
			pronta = true  # sem rota ate o caminho do mundo
			break
		var k := _fila[_i]
		_i += 1
		limite -= 1
		var c := Vector2i(k % lado, k / lado)
		if k != _inicio and chao[k] == Dados.CAMINHO and not _cruz.has(c):
			_terminar(k)
			break
		for l in LADOS:
			var v: Vector2i = c + l
			if v.x < 0 or v.y < 0 or v.x >= lado or v.y >= lado or _base.has_point(v):
				continue
			var kv := v.y * lado + v.x
			if _veio[kv] != NAO_VISTA:
				continue
			var t := chao[kv]
			if t != Dados.TERRA and t != Dados.CAMINHO:
				continue  # agua (lagoa, mar) e fosso
			_veio[kv] = k
			_fila.append(kv)
	return pronta


## Achou o caminho do mundo em "k": monta a trilha voltando ate o portao.
func _terminar(k: int) -> void:
	var lado: int = mundo.tamanho
	fim = Vector2i(k % lado, k / lado)
	var volta: Array[Vector2i] = []
	var i := _veio[k]
	while i != _inicio:
		volta.append(Vector2i(i % lado, i / lado))
		i = _veio[i]
	volta.reverse()
	for c in volta:
		if not _cruz.has(c):
			casas.append(c)
	pronta = true
	_veio = PackedInt32Array()  # a busca acabou: solta a memoria
	_fila = PackedInt32Array()
