extends RefCounted
## Testes do lote M5h1 (mundo grande, atras da chave Jogo.mundo_grande): a vila antiga (save de
## base e rua) vai para o mundo. Cada regra tem uma copia quebrada que reprova:
## a) lugar (mundo/vila_antiga.gd): valido pela Fundacao, o mais perto do centro seco, sem
##    caminho do mundo no 24x24; se nao ha, o valido mais perto;
## b) removidas: as arvores e pedras do 14x14, da cruz, da trilha e debaixo de construcao, patio
##    e muro (num mundo feito a mao); a guardada e o resto ficam;
## c) muro que fecha a passagem ate o portao novo sai e devolve o custo (5 de pedra);
## d) levar de verdade (semente 2027, castelo 1 a 4, quartel 1 a 3, com muros, obra, guardada,
##    fila, exercito e saque; save na base e na rua): portao da regra, heroi ao lado da torre, nada
##    se perde, o disco fica igual; reabrir a cena da o mesmo;
## e) falhas: sem save "ok", sem a copia de antes ou sem gravar, tudo fica como era (fechar no
##    meio nao perde nada) e tenta de novo; pelo Telas, abre a base antiga; deu, abre o mundo;
## f) _validar_mundo: o 26x26 dentro do mundo e fora do mar, castelo em centro - (2, 2), portao
##    errado se recalcula;
## g) Novo jogo so apaga com a copia save.anterior.json inteira;
## h) Continuar com save na base ou na rua abre o mundo; chave desligada nao muda nada.
## Lote M5h2 (pedido do qa): salva no modo torre chega "chao"; sem lugar chega guardada; patio do
## nivel do quartel (4x4 no 3); muro que fecha so a torre, so o heroi ou so o patio; muro
## guardado nao conta; nada sobre arvore ou pedra depois de arrumar; a marca do aviso.
## So confere se compila no lote; quem roda e o qa.

const Fundacao := preload("res://mundo/fundacao.gd")
const Dados := preload("res://mundo/dados_mundo.gd")
const Trilha := preload("res://mundo/trilha.gd")
const VilaAntiga := preload("res://mundo/vila_antiga.gd")
const Mapa := preload("res://base/mapa_base.gd")
const MapaVila := preload("res://construcoes/mapa_vila.gd")
const Status := preload("res://personagem/status.gd")
const VILA_ANTIGA := "res://mundo/vila_antiga.gd"
const JOGO := "res://autoload/jogo.gd"
const SAVE := "res://autoload/save.gd"
const TELAS := "res://autoload/telas.gd"
const TELA_INICIAL := "res://inicio/tela_inicial.gd"
const TELA_NOME := "res://personagem/tela_nome.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"

# numeros escritos a mao
const SEMENTE := 2027
const LUGAR_2027 := Vector2i(89, 92)   ## medido: o centro seco (96, 105) e os validos perto dele tem caminho
const SEMENTES := [1, 7, 99, 12345, 2027]  ## 2027 por ultimo: fica guardada no Telas
const T0 := 1_800_000_000
const TELA := Vector2i(1280, 720)
const SAQUE := 40
const OURO := 777
const QUADROS_MAX := 1200
# a vila antiga, em casas da base (centro padrao (32, 32))
# (validas ja no castelo 1, area 14x14 de 25 a 38: a arrumacao da base nao muda nada)
const QUARTEL_BASE := Vector2i(25, 25)   ## 3x3; o patio (ate 4x4) fica embaixo, em (25, 28)
const SERRARIA_BASE := Vector2i(34, 25)  ## em obra
const FAZENDA_BASE := Vector2i(25, 35)   ## guardada
const MUROS_BASE: Array[Vector2i] = [Vector2i(38, 26), Vector2i(38, 27)]
# vila antiga que a base arrumaria ao abrir (castelo 1): a serraria em cima do quartel, a
# fazenda fora do 14x14 e o muro na cruz
const QUARTEL_TORTO := Vector2i(26, 26)
const SERRARIA_TORTA := Vector2i(27, 27)
const FAZENDA_TORTA := Vector2i(20, 36)
const MURO_TORTO := Vector2i(31, 37)
const REMOVIDO_BASE := [25, 40]          ## arvore limpa da base (natureza da base: nao vai)
const HEROI_RUA := [10, 12]
# mundo feito a mao: 80x80 de terra, caminho na coluna 5, centro seco em (40, 40)
const LADO_MAO := 80
const COLUNA_CAMINHO := 5
const CENTRO_MAO := Vector2i(40, 40)
const PORTAO_MAO := Vector2i(27, 39)     ## ponta esquerda da cruz (o caminho fica a esquerda)
const DIF_MAO := CENTRO_MAO - Mapa.CENTRO_PADRAO
# b) arvores do mundo feito a mao (centro (40, 40): 14x14 de 33 a 46, 24x24 de 28 a 51)
const SERRARIA_MAO := Vector2i(29, 29)
const QUARTEL_MAO := Vector2i(29, 44)    ## patio nivel 1 (3x3) em (29, 47)
const MURO_MAO := Vector2i(50, 30)
const GUARDADA_MAO := Vector2i(49, 33)
const ARVORE_LIMPA := Vector2i(36, 36)
const ARVORE_CRUZ := Vector2i(49, 40)
const ARVORE_CONSTRUCAO := Vector2i(30, 30)
const ARVORE_PATIO := Vector2i(30, 48)
const ARVORE_FICA := Vector2i(48, 48)
const ARVORE_ANEL := Vector2i(27, 30)
# c) muros que fecham o lado direito do castelo (torre, heroi e o quartel); so a ponta direita
# da cruz abre, e o anel em volta tem arvores (menos o braco do portao, a esquerda)
const QUARTEL_FECHADO := Vector2i(45, 34)  ## patio nivel 1 em (45, 37)
# M5h2, no mundo feito a mao (torre em (43, 40), heroi em (42, 41), castelo de 38 a 41)
const ARVORE_PATIO_4 := Vector2i(32, 50)   ## so no patio 4x4 (quartel nivel 3) do QUARTEL_MAO
const MUROS_TORRE: Array[Vector2i] = [Vector2i(44, 40), Vector2i(43, 41), Vector2i(42, 40), Vector2i(43, 39)]
const MUROS_HEROI: Array[Vector2i] = [Vector2i(43, 41), Vector2i(42, 42), Vector2i(42, 40)]
const MURO_HEROI_GUARDADO := Vector2i(42, 42)
const QUARTEL_GRUPO := Vector2i(46, 30)    ## patio nivel 1 (3x3) em (46, 33)
const MUROS_PATIO: Array[Vector2i] = [Vector2i(45, 33), Vector2i(45, 34), Vector2i(45, 35),
	Vector2i(49, 33), Vector2i(49, 34), Vector2i(49, 35),
	Vector2i(45, 36), Vector2i(46, 36), Vector2i(47, 36), Vector2i(48, 36), Vector2i(49, 36)]
# M5h2, na base (castelo 3, area 24x24 de 20 a 43): a serraria em cima do quartel muda para fora do 14x14
const QUARTEL_ALTO := Vector2i(21, 21)
const SERRARIA_ALTA := Vector2i(22, 22)

var r
var jogo: Node
var save: Node
var telas: Node


func rodar(executor, j: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	telas = r.root.get_node("Telas")
	var relogio: int = jogo.relogio_teste
	var modo: String = jogo.modo_camera
	jogo.relogio_teste = T0
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	for parte in [_lugar, _removidas, _muros_a_mao, _validar_mundo, _novo_jogo_copia, _continuar, _chave_desligada]:
		parte.call()
		_sair()
	for parte in [_patio_do_nivel, _muro_por_grupo, _muro_guardado, _modo_torre, _sem_lugar, _marca_do_aviso,
			_arrumar_sem_natureza]:
		parte.call()
		_sair()
	for parte in [_muros_levar, _levar, _arrumar, _copias_levar, _reabrir, _falhas]:
		await parte.call()
		_sair()
	await _pelo_telas()
	_sair()
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	_apagar_copias()
	jogo.novo_jogo()
	if texto_save != "":
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(texto_save)
		f.close()
	save.bloqueado = false
	save.carregar()
	jogo.modo_camera = modo
	jogo.relogio_teste = relogio


# ---------------------------------------------------------------- ajudantes

func _sair() -> void:
	jogo.modo_camera = "chao"
	jogo.mundo_grande = false
	jogo.relogio_teste = T0
	save.bloqueado = false


func _apagar_copias() -> void:
	for c in [save.caminho_antes_do_mundo(), save.caminho_anterior()]:
		DirAccess.remove_absolute(c.get_basename() + ".tmp")
		DirAccess.remove_absolute(c)


## Copia de um arquivo com um trecho trocado. null se o trecho nao aparece uma vez ou se nao compila.
func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


func _abrir() -> Node:
	r.root.size = TELA
	r.root.content_scale_size = TELA
	var m: Node = load(CENA_MUNDO).instantiate()
	r.root.add_child(m)
	return m


func _fechar(m: Node) -> void:
	if is_instance_valid(m):
		r.root.remove_child(m)
		m.free()


func _mundo_2027() -> RefCounted:
	return telas.mundo_grande_de(SEMENTE)


## true se ha caminho do mundo no 24x24 da vila com o centro em "c" (conta casa a casa).
func _tem_caminho(d: RefCounted, c: Vector2i) -> bool:
	var a := Fundacao.area_base(c)
	for y in range(a.position.y, a.end.y):
		for x in range(a.position.x, a.end.x):
			if d.chao_em(Vector2i(x, y)) == Dados.CAMINHO:
				return true
	return false


## Construcao em casas do mundo (dados como os do Jogo).
func _cons(id: int, tipo: String, casa: Vector2i, extra := {}) -> Dictionary:
	var c := {"id_unico": id, "tipo": tipo, "casa": [casa.x, casa.y], "fim_obra": T0, "ultima_coleta": T0}
	c.merge(extra, true)
	return c


func _arvore(m: RefCounted, casa: Vector2i) -> void:
	m.objeto[m.indice(casa)] = Dados.ARVORE


## Mundo de LADO_MAO de lado, todo terra, caminho na coluna COLUNA_CAMINHO, centro seco no meio.
func _mundo_a_mao() -> RefCounted:
	var m: RefCounted = Dados.new(1, LADO_MAO)
	for y in LADO_MAO:
		m.chao[m.indice(Vector2i(COLUNA_CAMINHO, y))] = Dados.CAMINHO
	m.origem_corrupcao = CENTRO_MAO
	return m


## Casas do patio do quartel "c", pelas constantes do mapa_vila (conta do teste).
func _patio(c: Dictionary) -> Array[Vector2i]:
	var l: Array[Vector2i] = []
	if c.tipo != "quartel":
		return l
	var lado: int = MapaVila.LADO_PATIO_POR_NIVEL[int(c.get("nivel", 1))]
	var tam: Vector2i = jogo.ficha("quartel").tamanho
	var canto := Vector2i(int(c.casa[0]) - (lado - tam.x) / 2, int(c.casa[1]) + tam.y)
	for y in lado:
		for x in lado:
			l.append(canto + Vector2i(x, y))
	return l


func _casas(c: Dictionary) -> Array[Vector2i]:
	var l: Array[Vector2i] = []
	var tam: Vector2i = jogo.ficha(c.tipo).tamanho
	for y in tam.y:
		for x in tam.x:
			l.append(Vector2i(int(c.casa[0]) + x, int(c.casa[1]) + y))
	return l


func _ordenadas(lista: Array) -> Array:
	var l := []
	for k in lista:
		l.append(Vector2i(int(k[0]), int(k[1])) if k is Array else k)
	l.sort()
	return l


# ---------------------------------------------------------------- a) lugar

## Problemas do lugar "c" no mundo "d": valido, sem caminho no 24x24 e nenhum outro assim mais
## perto do centro seco (empate: o de menor y, depois menor x).
func _erros_lugar(d: RefCounted, c: Vector2i) -> Array:
	if c == VilaAntiga.NENHUM:
		return ["sem lugar"]
	var p := []
	if not Fundacao.pode_fundar(d, c):
		p.append("lugar %s nao funda (%s)" % [c, Fundacao.motivo_nao_funda(d, c)])
	if _tem_caminho(d, c):
		p.append("caminho no 24x24 de %s" % c)
	var o: Vector2i = d.origem_corrupcao
	var dc: int = (c - o).length_squared()
	var raio := int(ceil(sqrt(float(dc)))) + 1
	for y in range(o.y - raio, o.y + raio + 1):
		for x in range(o.x - raio, o.x + raio + 1):
			var k := Vector2i(x, y)
			var dk: int = (k - o).length_squared()
			if k == c or dk > dc or (dk == dc and (k.y > c.y or (k.y == c.y and k.x > c.x))):
				continue
			if Fundacao.motivo_pela_tabela(d, k) == "" and not _tem_caminho(d, k):
				p.append("%s e mais perto do centro seco que %s" % [k, c])
				return p
	return p


## 64x64 de terra com caminho nas linhas 0, 20, 40 e 60: todo 24x24 tem caminho.
func _mundo_com_caminho_em_tudo() -> RefCounted:
	var m: RefCounted = Dados.new(1, 64)
	for y in [0, 20, 40, 60]:
		for x in 64:
			m.chao[m.indice(Vector2i(x, y))] = Dados.CAMINHO
	m.origem_corrupcao = Vector2i(32, 32)
	return m


func _lugar() -> void:
	var p := []
	for sem in SEMENTES:
		var d: RefCounted = telas.mundo_grande_de(sem)
		for x in _erros_lugar(d, VilaAntiga.lugar(d)):
			p.append("semente %d: %s" % [sem, x])
	r.checar("M5h1 a: em %d sementes o lugar da vila antiga e valido pela Fundacao, sem caminho do mundo no 24x24 e o mais perto do centro seco"
		% SEMENTES.size(), p.is_empty(), str(p.slice(0, 4)))
	var d27 := _mundo_2027()
	var c27 := VilaAntiga.lugar(d27)
	r.checar("M5h1 a: semente 2027: o lugar e %s (perto do centro seco %s, que tem caminho)" % [LUGAR_2027, d27.origem_corrupcao],
		c27 == LUGAR_2027 and _tem_caminho(d27, d27.origem_corrupcao), str(c27))
	var tudo := _mundo_com_caminho_em_tudo()
	var c := VilaAntiga.lugar(tudo)
	r.checar("M5h1 a: todo lugar valido tem caminho no 24x24: fica o valido mais perto do centro seco",
		c == Vector2i(32, 32) and Fundacao.pode_fundar(tudo, c) and _tem_caminho(tudo, c), str(c))
	var s := _copia(VILA_ANTIGA, "\t\t\tif _soma(cam, lado + 1, Fundacao.area_base(c)) == 0:", "\t\t\tif true:")
	r.checar("M5h1 a: copia quebrada (o lugar ignora o caminho do mundo no 24x24): o teste REPROVA",
		s != null and _erros_lugar(d27, s.lugar(d27)).any(func(x): return x.begins_with("caminho")))
	s = _copia(VILA_ANTIGA, "\tvar origem: Vector2i = mundo.origem_corrupcao\n", "\tvar origem := Vector2i.ZERO\n")
	r.checar("M5h1 a: copia quebrada (o mais perto do canto do mundo, nao do centro seco): o teste REPROVA",
		s != null and _erros_lugar(d27, s.lugar(d27)).any(func(x): return "mais perto" in x))
	s = _copia(VILA_ANTIGA, "\treturn melhor if melhor_d >= 0 else reserva\n", "\treturn melhor\n")
	r.checar("M5h1 a: copia quebrada (sem lugar quando todo valido tem caminho): o teste REPROVA",
		s != null and s.lugar(_mundo_com_caminho_em_tudo()) == VilaAntiga.NENHUM)


# ---------------------------------------------------------------- b) removidas

## Mundo a mao com uma arvore em cada caso; devolve [mundo, construcoes, arvores que saem
## {nome: casa}, arvores que ficam {nome: casa}].
func _caso_removidas() -> Array:
	var m := _mundo_a_mao()
	var portao := Fundacao.portao(m, CENTRO_MAO)
	var trilha := Trilha.calcular(m, CENTRO_MAO, portao)
	var saem := {"14x14": ARVORE_LIMPA, "cruz": ARVORE_CRUZ, "construcao": ARVORE_CONSTRUCAO,
		"patio": ARVORE_PATIO, "muro": MURO_MAO}
	if not trilha.is_empty():
		saem["trilha"] = trilha[trilha.size() / 2]
	var ficam := {"fica": ARVORE_FICA, "guardada": GUARDADA_MAO, "anel": ARVORE_ANEL}
	for k in saem.values() + ficam.values():
		_arvore(m, k)
	var cs := [_cons(1, "castelo", Mapa.no_centro_em(Mapa.CANTO_CASTELO, CENTRO_MAO)),
		_cons(2, "torre_comando", Mapa.no_centro_em(Mapa.CASA_TORRE_COMANDO, CENTRO_MAO)),
		_cons(3, "serraria", SERRARIA_MAO), _cons(4, "quartel", QUARTEL_MAO, {"nivel": 1}),
		_cons(5, "muro", MURO_MAO), _cons(6, "fazenda", GUARDADA_MAO, {"guardada": true, "guardada_em": T0})]
	return [m, cs, saem, ficam]


## Problemas das casas que a vila antiga tira (script "s" de mundo/vila_antiga.gd).
func _erros_removidas(s: GDScript) -> Array:
	var caso := _caso_removidas()
	var m: RefCounted = caso[0]
	var portao := Fundacao.portao(m, CENTRO_MAO)
	var p := []
	if portao != PORTAO_MAO or not caso[2].has("trilha"):
		p.append("mundo a mao errado (portao %s)" % portao)
	var tiradas: Array = s.removidas(m, CENTRO_MAO, portao, caso[1])
	for nome in caso[2]:
		if not tiradas.has(caso[2][nome]):
			p.append("faltou %s" % nome)
	for nome in caso[3]:
		if tiradas.has(caso[3][nome]):
			p.append("tirou %s" % nome)
	if tiradas.size() != caso[2].size():
		p.append("tirou %d casas (eram %d)" % [tiradas.size(), caso[2].size()])
	return p


func _removidas() -> void:
	var p := _erros_removidas(VilaAntiga)
	r.checar("M5h1 b: saem as arvores do 14x14, da cruz, da trilha e debaixo de construcao, patio e muro; a guardada, o anel e o resto ficam",
		p.is_empty(), str(p))
	var copias := [
		["\tcasas.append_array(Trilha.calcular(mundo, centro, portao))\n", "", "faltou trilha", "sem a trilha"],
		["\t\tcasas.append_array(casas_de(c))\n", "", "faltou construcao", "sem o que fica debaixo das construcoes"],
		["\t\tcasas.append_array(casas_de(c))\n", "", "faltou muro", "sem o que fica debaixo dos muros"],
		["\t\tcasas.append_array(casas_patio(c))\n", "", "faltou patio", "sem o patio"],
		["\t\tif c.get(\"guardada\", false):\n\t\t\tcontinue  # guardada nao tem lugar\n", "", "tirou guardada", "a guardada tira o lugar dela"],
		["\tvar ja := {}\n\tvar lista: Array[Vector2i] = []\n",
			"\tfor y in mundo.tamanho:\n\t\tfor x in mundo.tamanho:\n\t\t\tcasas.append(Vector2i(x, y))\n\tvar ja := {}\n\tvar lista: Array[Vector2i] = []\n",
			"tirou fica", "tira a natureza toda"],
	]
	for c in copias:
		var s := _copia(VILA_ANTIGA, c[0], c[1])
		r.checar("M5h1 b: copia quebrada (%s): o teste REPROVA" % c[3],
			s != null and _erros_removidas(s).any(func(x): return x.begins_with(c[2])))


# ---------------------------------------------------------------- c) muros (feito a mao)

## Mundo a mao com o anel de 26x26 cheio de arvores, menos o braco do portao.
func _mundo_fechado() -> RefCounted:
	var m := _mundo_a_mao()
	var a := Fundacao.area(CENTRO_MAO)
	for y in range(a.position.y, a.end.y):
		for x in range(a.position.x, a.end.x):
			var k := Vector2i(x, y)
			var anel := x == a.position.x or y == a.position.y or x == a.end.x - 1 or y == a.end.y - 1
			if anel and k != PORTAO_MAO and k != PORTAO_MAO + Vector2i(0, 1):
				_arvore(m, k)
	return m


## Muros (casas do mundo) que fecham o lado direito do castelo: linhas 33 e 46 de x 42 a 51 e a
## coluna 42 (34 a 38 e 42 a 45). Ficam fora da cruz e da casa de nascer.
func _muros_fechando() -> Array[Vector2i]:
	var l: Array[Vector2i] = []
	for x in range(42, 52):
		l.append(Vector2i(x, 33))
		l.append(Vector2i(x, 46))
	for y in [34, 35, 36, 37, 38, 42, 43, 44, 45]:
		l.append(Vector2i(42, y))
	return l


## Casas aonde se chega do portao no 26x26 (terra, sem construcao de pe, sem arvore fora de rem).
func _alcance(m: RefCounted, cs: Array, rem: Array) -> Dictionary:
	var a := Fundacao.area(CENTRO_MAO)
	var fechada := {}
	for c in cs:
		if not c.get("guardada", false):
			for k in _casas(c):
				fechada[k] = true
	var vistos := {}
	var fila: Array[Vector2i] = [PORTAO_MAO]
	vistos[PORTAO_MAO] = true
	while not fila.is_empty():
		var c: Vector2i = fila.pop_back()
		for l in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			var v: Vector2i = c + l
			if vistos.has(v) or not a.has_point(v) or fechada.has(v) or not m.em_terra(v):
				continue
			if m.objeto_em(v) != Dados.NADA and not rem.has(v):
				continue
			vistos[v] = true
			fila.append(v)
	return vistos


## Os alvos que nao chegam ao portao: "torre", "heroi", "patio".
func _sem_passagem(m: RefCounted, cs: Array, rem: Array) -> Array:
	var vistos := _alcance(m, cs, rem)
	var torre: Vector2i = Mapa.no_centro_em(Mapa.CASA_TORRE_COMANDO, CENTRO_MAO)
	var p := []
	if not [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)].any(func(l): return vistos.has(torre + l)):
		p.append("torre")
	if not vistos.has(Mapa.no_centro_em(Mapa.CASA_INICIAL_HEROI, CENTRO_MAO)):
		p.append("heroi")
	for c in cs:
		if c.tipo == "quartel" and not _patio(c).any(func(k): return vistos.has(k)):
			p.append("patio")
	return p


func _cs_fechado() -> Array:
	var cs := [_cons(1, "castelo", Mapa.no_centro_em(Mapa.CANTO_CASTELO, CENTRO_MAO)),
		_cons(2, "torre_comando", Mapa.no_centro_em(Mapa.CASA_TORRE_COMANDO, CENTRO_MAO)),
		_cons(3, "quartel", QUARTEL_FECHADO, {"nivel": 1})]
	var id := 100
	for k in _muros_fechando():
		cs.append(_cons(id, "muro", k))
		id += 1
	return cs


## Problemas dos muros que saem (script "s"): antes nada passa; depois tudo passa, tirando so 1.
func _erros_muros(s: GDScript) -> Array:
	var m := _mundo_fechado()
	var cs := _cs_fechado()
	var portao := Fundacao.portao(m, CENTRO_MAO)
	var rem: Array = VilaAntiga.removidas(m, CENTRO_MAO, portao, cs)
	var p := []
	if portao != PORTAO_MAO or _sem_passagem(m, cs, rem).is_empty():
		p.append("mundo fechado errado (portao %s)" % portao)
	var ids: Array = s.muros_a_tirar(m, CENTRO_MAO, portao, cs, rem)
	var ficam := cs.filter(func(c): return not ids.has(int(c.id_unico)))
	var falta := _sem_passagem(m, ficam, rem)
	if not falta.is_empty():
		p.append("sem passagem %s" % [falta])
	if ids.size() > 1:
		p.append("tirou muros a mais (%d)" % ids.size())
	if not ids.all(func(i): return cs.any(func(c): return int(c.id_unico) == int(i) and c.tipo == "muro")):
		p.append("tirou o que nao e muro %s" % [ids])
	return p


func _muros_a_mao() -> void:
	var p := _erros_muros(VilaAntiga)
	r.checar("M5h1 c: muros fecham a torre, o heroi e o patio do portao novo: sai 1 muro (o do trajeto com menos muros) e tudo passa",
		p.is_empty(), str(p))
	var s := _copia(VILA_ANTIGA, "\t\tfor k in _muros_do_trajeto(portao, g, livre, muro_em, tirados):\n", "\t\tfor k in []:\n")
	r.checar("M5h1 c: copia quebrada (nenhum muro sai): o teste REPROVA",
		s != null and _erros_muros(s).any(func(x): return x.begins_with("sem passagem")))
	s = _copia(VILA_ANTIGA, "\tfor k in tirados:\n\t\tif not ids.has(muro_em[k]):", "\tfor k in muro_em:\n\t\tif not ids.has(muro_em[k]):")
	r.checar("M5h1 c: copia quebrada (saem todos os muros): o teste REPROVA",
		s != null and _erros_muros(s).any(func(x): return x.begins_with("tirou muros a mais")))


# ---------------------------------------------------------------- d) levar de verdade

## Save antigo (v10, chave desligada) com a vila padrao: castelo no nivel "castelo", quartel no
## nivel "quartel", serraria em obra, 2 muros, fazenda guardada, fila, exercito, saque e uma
## arvore limpa da base; salvo na cena "cena". Depois abre com a chave ligada (vira v11 com a
## marca e guarda a copia de antes). Devolve [a foto aberta, os bytes do v10].
## simples: so castelo e torre (a base antiga abre sem reorganizar nada).
func _save_antigo(castelo: int, quartel: int, cena: String, simples := false) -> Array:
	jogo.mundo_grande = false
	jogo.relogio_teste = T0
	jogo.novo_jogo()
	jogo.semente_rua = SEMENTE
	jogo.semente_mundo = SEMENTE
	jogo.recursos["ouro"] = OURO
	var c: Dictionary = jogo.castelo()
	c["nivel"] = castelo
	c["fim_obra"] = T0 - 1
	if not simples:
		var q: Dictionary = jogo.adicionar_construcao("quartel", QUARTEL_BASE, true)
		q["nivel"] = quartel
		jogo.adicionar_construcao("serraria", SERRARIA_BASE)
		for k in MUROS_BASE:
			jogo.adicionar_construcao("muro", k, true)
		var g: Dictionary = jogo.adicionar_construcao("fazenda", FAZENDA_BASE, true)
		g["guardada"] = true
		g["guardada_em"] = T0 - 5
	jogo.fila = [{"id": 1, "tipo": "soldado", "inicio": T0 - 10, "fim": T0 + 50}]
	jogo.exercito = {"soldado": 2}
	jogo.saque_saida = SAQUE
	jogo.removidos = [REMOVIDO_BASE.duplicate()]
	jogo.cena_atual = cena
	jogo.heroi.posicoes["rua"] = {"casa": HEROI_RUA.duplicate(), "direcao": "baixo"}
	_apagar_copias()
	save.salvar()
	var v10 := FileAccess.get_file_as_bytes(save.caminho)
	jogo.mundo_grande = true
	save.carregar()
	return [jogo.exportar_estado(), v10]


## Casas que devem ir para removidos (conta do teste): arvores e pedras do 14x14, da passagem,
## da cruz, da trilha, debaixo das construcoes (a guardada nao) e dos patios.
func _esperadas(d: RefCounted, c: Vector2i, portao: Vector2i, cs: Array) -> Array:
	var casas := []
	var limpa := Fundacao.area_limpa(c)
	for y in range(limpa.position.y, limpa.end.y):
		for x in range(limpa.position.x, limpa.end.x):
			casas.append(Vector2i(x, y))
	casas.append_array(Fundacao.passagem(d, c, portao))
	casas.append_array(Fundacao.cruz_de_terra(c, portao))
	casas.append_array(Trilha.calcular(d, c, portao))
	for k in cs:
		if not k.get("guardada", false):
			casas.append_array(_casas(k))
			casas.append_array(_patio(k))
	var ja := {}
	for k in casas:
		if d.dentro(k) and d.objeto_em(k) != Dados.NADA:
			ja[k] = true
	var l := ja.keys()
	l.sort()
	return l


## Problemas do Jogo depois de levar a vila antiga "antes" (a foto aberta) para o mundo "d".
func _erros_levou(antes: Dictionary, d: RefCounted) -> Array:
	var p := []
	var c := VilaAntiga.lugar(d)
	var dif := c - Mapa.CENTRO_PADRAO
	var portao := Fundacao.portao(d, c)
	if jogo.vila.get("centro") != [c.x, c.y] or jogo.centro_vila != c:
		p.append("centro %s (lugar %s)" % [jogo.vila.get("centro"), c])
	if jogo.vila.get("portao") != [portao.x, portao.y]:
		p.append("portao %s (o da regra e %s)" % [jogo.vila.get("portao"), portao])
	if int(jogo.vila.get("fundada_em", -1)) != int(antes.vila.fundada_em):
		p.append("hora da vila %s" % jogo.vila.get("fundada_em"))
	var andadas := []
	var tirados := 0
	for k in antes.construcoes:
		var n: Dictionary = k.duplicate(true)
		n["casa"] = [int(k.casa[0]) + dif.x, int(k.casa[1]) + dif.y]
		andadas.append(n)
		var achou: Dictionary = {}
		for x in jogo.construcoes:
			if int(x.id_unico) == int(k.id_unico):
				achou = x
		if achou.is_empty():
			if k.tipo == "muro":
				tirados += 1
			else:
				p.append("sumiu %s#%d" % [k.tipo, int(k.id_unico)])
			continue
		if achou.casa != n.casa or achou.fim_obra != k.fim_obra or achou.ultima_coleta != k.ultima_coleta \
				or achou.get("nivel") != k.get("nivel") or achou.get("guardada") != k.get("guardada") \
				or achou.get("guardada_em") != k.get("guardada_em"):
			p.append("%s#%d %s" % [k.tipo, int(k.id_unico), achou])
	if jogo.construcoes.size() != antes.construcoes.size() - tirados:
		p.append("construcoes %d" % jogo.construcoes.size())
	var pedra: int = int(jogo.ficha("muro").custo.get("pedra", 0)) * tirados
	for tipo in antes.recursos:
		var esperado: int = int(antes.recursos[tipo]) + (pedra if tipo == "pedra" else 0)
		if int(jogo.recursos[tipo]) != esperado:
			p.append("%s %d (era %d)" % [tipo, jogo.recursos[tipo], esperado])
	if jogo.fila != antes.fila or jogo.exercito != antes.exercito:
		p.append("tropas %s %s" % [jogo.fila, jogo.exercito])
	if jogo.saque_saida != antes.saque_saida or jogo.personagem != antes.personagem or jogo.heroi.vida != antes.heroi.vida:
		p.append("saque %d, personagem ou vida mudou" % jogo.saque_saida)
	var torre: Vector2i = Mapa.no_centro_em(Mapa.CASA_INICIAL_HEROI, c)
	if jogo.posicao_heroi("mundo").get("casa") != [torre.x, torre.y] or jogo.cena_atual != "mundo" or jogo.modo_camera != "chao":
		p.append("heroi %s na cena %s" % [jogo.posicao_heroi("mundo"), jogo.cena_atual])
	if jogo.posicao_heroi("rua").get("casa") != HEROI_RUA:
		p.append("heroi na rua %s" % [jogo.posicao_heroi("rua")])
	if jogo.mudar_para_mundo:
		p.append("a marca ficou")
	var esperadas := _esperadas(d, c, portao, andadas)
	if _ordenadas(jogo.removidos) != esperadas:
		p.append("removidos: %d (esperava %d) %s" % [jogo.removidos.size(), esperadas.size(), jogo.removidos.slice(0, 3)])
	return p


## Problemas do disco depois de levar: o save tem a vila nova (le igual) e a copia de antes e o v10.
func _erros_disco(v10: PackedByteArray) -> Array:
	var p := []
	var depois: Dictionary = jogo.exportar_estado()
	jogo.novo_jogo()
	if not save.carregar() or jogo.exportar_estado() != depois:
		p.append("o save nao le igual (%s)" % save.estado_carga)
	if FileAccess.get_file_as_bytes(save.caminho_antes_do_mundo()) != v10:
		p.append("a copia de antes do mundo nao e o save v10")
	return p


func _levar() -> void:
	var casos := [[1, 1, "base"], [2, 1, "rua"], [3, 1, "base"], [4, 1, "rua"], [3, 2, "base"], [3, 3, "rua"]]
	for caso in casos:
		var a := _save_antigo(caso[0], caso[1], caso[2])
		var foi: bool = VilaAntiga.levar(_mundo_2027())
		var p := [] if foi else ["nao gravou"]
		p.append_array(_erros_levou(a[0], _mundo_2027()))
		p.append_array(_erros_disco(a[1]))
		r.checar("M5h1 d: castelo %d, quartel %d, save na %s: a vila vai para %s com o portao da regra, o heroi ao lado da torre, sem perder recursos, obras, tropas, guardadas e saque; o disco le igual"
			% [caso[0], caso[1], caso[2], LUGAR_2027], p.is_empty(), str(p.slice(0, 4)))


## Save antigo (v10, castelo 1) que a base arrumaria ao abrir; aberto com a chave ligada.
func _save_torto() -> void:
	jogo.mundo_grande = false
	jogo.relogio_teste = T0
	jogo.novo_jogo()
	jogo.semente_mundo = SEMENTE
	var q: Dictionary = jogo.adicionar_construcao("quartel", QUARTEL_TORTO, true)
	q["nivel"] = 1
	jogo.adicionar_construcao("serraria", SERRARIA_TORTA, true)
	jogo.adicionar_construcao("fazenda", FAZENDA_TORTA, true)
	jogo.adicionar_construcao("muro", MURO_TORTO, true)
	jogo.cena_atual = "base"
	_apagar_copias()
	save.salvar()
	jogo.mundo_grande = true
	save.carregar()


## Problemas da vila no mundo depois de levar o save torto: sobreposta (patio conta), fora do
## 14x14, muro na cruz ou construcao que sumiu (ids de "ids").
func _erros_arrumada(ids: Array) -> Array:
	var p := []
	var c: Vector2i = jogo.centro_vila
	var limpa := Fundacao.area_limpa(c)
	var ocupada := {}
	var agora := []
	for k in jogo.construcoes:
		agora.append(int(k.id_unico))
		if k.get("guardada", false):
			continue
		for casa in _casas(k) + _patio(k):
			if ocupada.has(casa):
				p.append("%s sobre %s em %s" % [k.tipo, ocupada[casa], casa])
			ocupada[casa] = k.tipo
		for casa in _casas(k):
			if not limpa.has_point(casa):
				p.append("%s fora do 14x14 em %s" % [k.tipo, casa])
				break
		if k.tipo == "muro":
			var m := Vector2i(int(k.casa[0]), int(k.casa[1]))
			if m.x in [c.x - 1, c.x] or m.y in [c.y - 1, c.y]:
				p.append("muro na cruz em %s" % m)
	agora.sort()
	if agora != ids:
		p.append("ids %s (eram %s)" % [agora, ids])
	return p


func _arrumar() -> void:
	_save_torto()
	var ids := []
	for k in jogo.construcoes:
		ids.append(int(k.id_unico))
	ids.sort()
	var antes: Array = jogo.construcoes.duplicate(true)
	save.bloqueado = true
	var sem_gravar: bool = VilaAntiga.levar(_mundo_2027())
	save.bloqueado = false
	r.checar("M5h1 d: vila torta, sem gravar: as construcoes ficam como eram (nem a arrumacao fica)",
		not sem_gravar and jogo.construcoes == antes)
	var foi: bool = VilaAntiga.levar(_mundo_2027())
	var p := _erros_arrumada(ids)
	r.checar("M5h1 d: vila torta no castelo 1 (serraria em cima do quartel, fazenda fora da area, muro na cruz): no mundo nada fica sobreposto, fora do 14x14 ou na cruz, e nada some",
		foi and jogo.centro_vila == LUGAR_2027 and p.is_empty(), "gravou %s %s" % [foi, p.slice(0, 4)])
	var nat := _sobre_natureza(_mundo_2027())
	r.checar("M5h2 f: vila torta arrumada no mundo 2027: nenhuma construcao nem patio fica sobre arvore ou pedra",
		foi and nat.is_empty(), str(nat.slice(0, 4)))
	# copia quebrada: levar sem a arrumacao da base
	var s := _copia(VILA_ANTIGA, "\tvar plano := arrumar()\n", "\tvar plano := {}\n")
	var quebrou := false
	if s != null:
		_save_torto()
		quebrou = s.levar(_mundo_2027()) and not _erros_arrumada(ids).is_empty()
	r.checar("M5h1 d: copia quebrada (leva sem a arrumacao da base): o teste REPROVA", quebrou)


## A vila antiga numa copia de mundo/vila_antiga.gd ("de" -> "para"): problemas.
func _erros_copia_levar(de: String, para: String) -> Array:
	var s := _copia(VILA_ANTIGA, de, para)
	if s == null:
		return []
	var a := _save_antigo(2, 2, "base")
	if not s.levar(_mundo_2027()):
		return ["nao gravou"]
	return _erros_levou(a[0], _mundo_2027())


func _copias_levar() -> void:
	var linha := "{\"portao\": portao, \"removidos\": rem, \"tirar\": tirar, \"no_mundo\": true}"
	var copias := [
		[linha, "{\"removidos\": rem, \"tirar\": tirar, \"no_mundo\": true}", "portao", "o portao deslocado"],
		[linha, "{\"portao\": portao, \"tirar\": tirar, \"no_mundo\": true}", "removidos", "os removidos da base andam junto"],
		[linha, "{\"portao\": portao, \"removidos\": rem, \"tirar\": tirar}", "heroi", "o heroi nao vai para a torre do mundo"],
	]
	for c in copias:
		var p := _erros_copia_levar(c[0], c[1])
		r.checar("M5h1 d: copia quebrada (%s): o teste REPROVA" % c[3], p.any(func(x): return x.begins_with(c[2])), str(p))


## Muros pelo levar de verdade (no mundo fechado feito a mao): 1 muro sai e devolve o custo.
func _muros_levar() -> void:
	jogo.mundo_grande = true
	jogo.relogio_teste = T0
	jogo.novo_jogo()
	var castelo: Dictionary = jogo.castelo()
	castelo["nivel"] = 3  # area 24x24: os muros (de 34 a 43 na base) ficam dentro
	castelo["fim_obra"] = T0 - 1
	for k in _muros_fechando():
		jogo.adicionar_construcao("muro", k - DIF_MAO, true)
	var q: Dictionary = jogo.adicionar_construcao("quartel", QUARTEL_FECHADO - DIF_MAO, true)
	q["nivel"] = 1
	jogo.mudar_para_mundo = true
	_apagar_copias()
	save.salvar()
	save.carregar()
	var antes: Dictionary = jogo.exportar_estado()
	var m := _mundo_fechado()
	# sem gravar: nada muda, nem a pedra do muro fica
	save.bloqueado = true
	var sem_gravar: bool = VilaAntiga.levar(m)
	save.bloqueado = false
	r.checar("M5h1 c: sem gravar, o muro nao sai e a pedra dele nao fica (o Jogo todo como antes)",
		not sem_gravar and jogo.exportar_estado() == antes)
	var foi: bool = VilaAntiga.levar(m)
	var muros: int = jogo.construcoes.filter(func(c): return c.tipo == "muro").size()
	var custo: int = int(jogo.ficha("muro").custo.get("pedra", 0))
	var falta := _sem_passagem(m, jogo.construcoes, _ordenadas(jogo.removidos))
	r.checar("M5h1 c: levando a vila de verdade, o muro que fecha a passagem sai, devolve %d de pedra e tudo chega ao portao novo %s" % [custo, PORTAO_MAO],
		foi and jogo.vila.get("portao") == [PORTAO_MAO.x, PORTAO_MAO.y] and muros == _muros_fechando().size() - 1
		and jogo.recursos.pedra == int(antes.recursos.pedra) + custo and falta.is_empty(),
		"gravou %s, %d muros, pedra %d, sem passagem %s" % [foi, muros, jogo.recursos.pedra, falta])
	# copia do Jogo que tira o muro sem devolver
	var s := _copia(JOGO, "\t\t\t\tremover_construcao(c)  # devolve o custo do muro (5 de pedra)\n", "\t\t\t\tconstrucoes.erase(c)\n")
	var quebrou := false
	if s != null:
		var j: Node = s.new()
		j.mundo_grande = true
		j.aplicar_estado(antes.duplicate(true))
		var portao := Fundacao.portao(m, CENTRO_MAO)
		var cs: Array = j.deslocar_vila(j.exportar_estado(), DIF_MAO).construcoes
		var rem := VilaAntiga.removidas(m, CENTRO_MAO, portao, cs)
		j.mudar_vila_para(CENTRO_MAO, {"portao": portao, "removidos": rem,
			"tirar": VilaAntiga.muros_a_tirar(m, CENTRO_MAO, portao, cs, rem), "no_mundo": true})
		quebrou = j.recursos.pedra == int(antes.recursos.pedra)
		j.free()
	r.checar("M5h1 c: copia quebrada (o muro sai sem devolver a pedra): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- M5h2 (pedido do qa)

func _castelo_e_torre_mao() -> Array:
	return [_cons(1, "castelo", Mapa.no_centro_em(Mapa.CANTO_CASTELO, CENTRO_MAO)),
		_cons(2, "torre_comando", Mapa.no_centro_em(Mapa.CASA_TORRE_COMANDO, CENTRO_MAO))]


## Arvore em cada casa do patio de um quartel nivel 1, 2 e 3 (e na casa so do 4x4): as do patio
## do nivel saem; a do 4x4 so sai no nivel 3 (no 1 e no 2 o patio e 3x3). Problemas.
func _erros_patio_nivel(s: GDScript) -> Array:
	var p := []
	for n in [1, 2, 3]:
		var m := _mundo_a_mao()
		var q := _cons(4, "quartel", QUARTEL_MAO, {"nivel": n})
		for k in _patio(q):
			_arvore(m, k)
		_arvore(m, ARVORE_PATIO_4)
		var cs := _castelo_e_torre_mao() + [q]
		var tiradas: Array = s.removidas(m, CENTRO_MAO, Fundacao.portao(m, CENTRO_MAO), cs)
		var ficou := _patio(q).filter(func(k): return not tiradas.has(k))
		if not ficou.is_empty():
			p.append("quartel %d: ficou arvore no patio %s" % [n, ficou.slice(0, 3)])
		if n < 3 and tiradas.has(ARVORE_PATIO_4):
			p.append("quartel %d: tirou a arvore fora do patio 3x3" % n)
	return p


func _patio_do_nivel() -> void:
	var p := _erros_patio_nivel(VilaAntiga)
	r.checar("M5h2 2c: quartel 2 e 3: as arvores do patio do nivel saem (3x3 no 2, 4x4 no 3); a do 4x4 fica no 1 e no 2",
		p.is_empty(), str(p))
	var s := _copia(VILA_ANTIGA, "\tvar nivel: int = mv.nivel_do_patio(c)\n", "\tvar nivel: int = 1\n")
	r.checar("M5h2 2c: copia quebrada (o patio sempre do nivel 1): o teste REPROVA",
		s != null and _erros_patio_nivel(s).any(func(x): return x.begins_with("quartel 3")))


## Castelo e torre do mundo a mao, o quartel (se "quartel") e os muros (o "guardado" fica guardado).
func _cs_grupo(muros: Array, quartel: bool, guardado := Vector2i(-1, -1)) -> Array:
	var cs := _castelo_e_torre_mao()
	if quartel:
		cs.append(_cons(3, "quartel", QUARTEL_GRUPO, {"nivel": 1}))
	var id := 100
	for k in muros:
		cs.append(_cons(id, "muro", k, {"guardada": true, "guardada_em": T0} if k == guardado else {}))
		id += 1
	return cs


## Muros "cs" no mundo a mao sem arvores: antes fecham so "fecha"; depois (script "s") tudo passa,
## tirando um muro por alvo fechado. Problemas.
func _erros_grupo(s: GDScript, cs: Array, fecha: Array) -> Array:
	var m := _mundo_a_mao()
	var portao := Fundacao.portao(m, CENTRO_MAO)
	var rem: Array = VilaAntiga.removidas(m, CENTRO_MAO, portao, cs)
	var p := []
	var antes := _sem_passagem(m, cs, rem)
	if portao != PORTAO_MAO or antes != fecha:
		p.append("cenario errado (portao %s, fecha %s)" % [portao, antes])
	var ids: Array = s.muros_a_tirar(m, CENTRO_MAO, portao, cs, rem)
	var ficam := cs.filter(func(c): return not ids.has(int(c.id_unico)))
	var falta := _sem_passagem(m, ficam, rem)
	if not falta.is_empty():
		p.append("sem passagem %s" % [falta])
	if ids.size() != fecha.size():
		p.append("tirou %d muros (eram %d)" % [ids.size(), fecha.size()])
	return p


func _muro_por_grupo() -> void:
	var casos := [
		["torre", MUROS_TORRE, false, "\tgrupos.append(LADOS.map(func(v): return torre + v))\n", "\tgrupos.append([torre])\n"],
		["heroi", MUROS_HEROI, false, "\tgrupos.append([Mapa.no_centro_em(Mapa.CASA_INICIAL_HEROI, centro)])\n", ""],
		["patio", MUROS_PATIO, true, "\t\tgrupos.append(casas_patio(q))\n", "\t\tpass\n"],
	]
	for c in casos:
		var cs := _cs_grupo(c[1], c[2])
		var p := _erros_grupo(VilaAntiga, cs, [c[0]])
		r.checar("M5h2 2d: muros fecham so %s: sai 1 muro e tudo chega ao portao" % c[0], p.is_empty(), str(p))
		var s := _copia(VILA_ANTIGA, c[3], c[4])
		r.checar("M5h2 2d: copia quebrada (nao abre passagem para %s): o teste REPROVA" % c[0],
			s != null and _erros_grupo(s, cs, [c[0]]).any(func(x): return x.begins_with("sem passagem")))


func _muro_guardado() -> void:
	var cs := _cs_grupo(MUROS_HEROI, false, MURO_HEROI_GUARDADO)
	var p := _erros_grupo(VilaAntiga, cs, [])
	r.checar("M5h2 2e: muro guardado nao conta (nao fecha a passagem e nao sai): nenhum muro sai", p.is_empty(), str(p))
	var s := _copia(VILA_ANTIGA, "\t\t\tcontinue\n\t\tfor k in casas_de(c):\n\t\t\tif c.tipo == TIPO_MURO:",
		"\t\t\tpass\n\t\tfor k in casas_de(c):\n\t\t\tif c.tipo == TIPO_MURO:")
	r.checar("M5h2 2e: copia quebrada (o muro guardado conta): o teste REPROVA",
		s != null and _erros_grupo(s, cs, []).any(func(x): return x.begins_with("tirou")))


## Copia do Jogo "s" com a foto "antes" (e a marca): muda para o mundo 2027 com o plano do levar
## e a arrumacao "arrumar" ("torre": no modo torre). Devolve a copia (quem chama libera).
func _mudar_na_copia(s: GDScript, antes: Dictionary, torre := false, arrumar := {}) -> Node:
	var j: Node = s.new()
	j.mundo_grande = true
	j.aplicar_estado(antes.duplicate(true))
	j.mudar_para_mundo = true
	if torre:
		j.modo_camera = "torre"
	var plano := _plano(j)
	j.mudar_vila_para(plano[0], plano[1].merged({"arrumar": arrumar}))
	return j


func _modo_torre() -> void:
	var a := _save_antigo(1, 1, "base", true)
	var s := _copia(JOGO, "\t\tcena_atual = CENA_MUNDO\n\t\tmodo_camera = \"chao\"\n", "\t\tcena_atual = CENA_MUNDO\n")
	var quebrou := false
	if s != null:
		var j := _mudar_na_copia(s, a[0], true)
		quebrou = j.modo_camera == "torre"
		j.free()
	jogo.modo_camera = "torre"
	var foi: bool = VilaAntiga.levar(_mundo_2027())
	r.checar("M5h2 2a: vila antiga no modo torre: chega no mundo no modo \"chao\"",
		foi and jogo.modo_camera == "chao" and jogo.cena_atual == "mundo", "gravou %s, modo %s" % [foi, jogo.modo_camera])
	r.checar("M5h2 2a: copia quebrada (chega no modo torre): o teste REPROVA", quebrou)


## Save antigo (castelo 1) com muros em todo o 14x14 que serve (fora da cruz, do castelo, da
## torre e da casa de nascer) e uma fazenda fora da area: sem lugar para ela. Devolve o id dela.
func _save_cheio() -> int:
	jogo.mundo_grande = false
	jogo.relogio_teste = T0
	jogo.novo_jogo()
	jogo.semente_mundo = SEMENTE
	var c := Mapa.CENTRO_PADRAO
	var limpa := Fundacao.area_limpa(c)
	var castelo := Rect2i(Mapa.CANTO_CASTELO, jogo.ficha("castelo").tamanho)
	for y in range(limpa.position.y, limpa.end.y):
		for x in range(limpa.position.x, limpa.end.x):
			var k := Vector2i(x, y)
			if x in [c.x - 1, c.x] or y in [c.y - 1, c.y] or castelo.has_point(k) \
					or k == Mapa.CASA_TORRE_COMANDO or k == Mapa.CASA_INICIAL_HEROI:
				continue
			jogo.adicionar_construcao("muro", k, true)
	var f: Dictionary = jogo.adicionar_construcao("fazenda", FAZENDA_TORTA, true)
	jogo.cena_atual = "base"
	_apagar_copias()
	save.salvar()
	jogo.mundo_grande = true
	save.carregar()
	return int(f.id_unico)


func _sem_lugar() -> void:
	var fid := _save_cheio()
	var plano := VilaAntiga.arrumar()
	var antes: Dictionary = jogo.exportar_estado()
	var s := _copia(JOGO, "\t\tif arrumar[id].has(\"guardada\"):\n\t\t\tguardar_construcao(c)\n",
		"\t\tif arrumar[id].has(\"guardada\"):\n\t\t\tpass\n")
	var quebrou := false
	if s != null:
		var j := _mudar_na_copia(s, antes, false, plano)
		quebrou = not bool(j.construcao_por_id(fid).get("guardada", false))
		j.free()
	var foi: bool = VilaAntiga.levar(_mundo_2027())
	var f: Dictionary = jogo.construcao_por_id(fid)
	r.checar("M5h2 2b: vila antiga sem lugar para a fazenda (o 14x14 cheio de muros): ela chega guardada no mundo",
		plano.get(fid, {}).has("guardada") and foi and bool(f.get("guardada", false)),
		"plano %s, gravou %s, fazenda %s" % [plano.get(fid), foi, f])
	r.checar("M5h2 2b: copia quebrada (a sem lugar nao fica guardada): o teste REPROVA", quebrou)


func _marca_do_aviso() -> void:
	# sem nada a arrumar: a marca nao liga
	_save_antigo(1, 1, "base", true)
	jogo.avisar_reorganizada = false
	var nada: bool = VilaAntiga.arrumar().is_empty()
	var foi: bool = VilaAntiga.levar(_mundo_2027())
	r.checar("M5h2 3b: levar() sem nada a arrumar nao liga a marca do aviso",
		nada and foi and not jogo.avisar_reorganizada)
	# a vila torta: sem gravar a marca volta a false; gravando, liga (e fica no disco)
	_save_torto()
	jogo.avisar_reorganizada = false
	var plano := VilaAntiga.arrumar()
	var antes: Dictionary = jogo.exportar_estado()
	var s1 := _copia(JOGO, "\t\tavisar_reorganizada = true  # M5h2", "\t\tpass  # M5h2")
	var s2 := _copia(JOGO, "\tavisar_reorganizada = f.avisar_reorganizada\n", "")
	var sem_ligar := false
	var sem_voltar := false
	if s1 != null:
		var j := _mudar_na_copia(s1, antes, false, plano)
		sem_ligar = not j.avisar_reorganizada
		j.free()
	save.bloqueado = true
	if s2 != null:
		var j := _mudar_na_copia(s2, antes, false, plano)
		sem_voltar = j.avisar_reorganizada
		j.free()
	var sem_gravar: bool = VilaAntiga.levar(_mundo_2027())
	save.bloqueado = false
	r.checar("M5h2 3b: levar() que arruma, sem gravar (save.bloqueado): a marca do aviso volta a false",
		not plano.is_empty() and not sem_gravar and not jogo.avisar_reorganizada)
	foi = VilaAntiga.levar(_mundo_2027())
	var disco = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	r.checar("M5h2 3b: levar() que arruma liga a marca do aviso e grava com ela",
		foi and jogo.avisar_reorganizada and disco is Dictionary and disco.get("avisar_reorganizada") == true)
	r.checar("M5h2 3b: copia quebrada (arruma sem ligar a marca): o teste REPROVA", sem_ligar)
	r.checar("M5h2 3b: copia quebrada (sem gravar, a marca fica ligada): o teste REPROVA", sem_voltar)


## Construcoes de pe (e patios) sobre arvore ou pedra do mundo "d" que nao saiu (Jogo.removidos).
func _sobre_natureza(d: RefCounted) -> Array:
	var rem := {}
	for k in jogo.removidos:
		rem[Vector2i(int(k[0]), int(k[1]))] = true
	var p := []
	for c in jogo.construcoes:
		if c.get("guardada", false):
			continue
		for k in _casas(c) + _patio(c):
			if d.dentro(k) and d.objeto_em(k) != Dados.NADA and not rem.has(k):
				p.append("%s#%d sobre arvore ou pedra em %s" % [c.tipo, int(c.id_unico), k])
				break
	return p


## Mundo a mao com arvore em todo o 26x26 da vila.
func _mundo_de_arvores() -> RefCounted:
	var m := _mundo_a_mao()
	var a := Fundacao.area(CENTRO_MAO)
	for y in range(a.position.y, a.end.y):
		for x in range(a.position.x, a.end.x):
			_arvore(m, Vector2i(x, y))
	return m


## Save antigo (castelo 3) com a serraria em cima do quartel, os dois fora do 14x14.
func _save_torto_alto() -> void:
	jogo.mundo_grande = false
	jogo.relogio_teste = T0
	jogo.novo_jogo()
	var c: Dictionary = jogo.castelo()
	c["nivel"] = 3
	c["fim_obra"] = T0 - 1
	var q: Dictionary = jogo.adicionar_construcao("quartel", QUARTEL_ALTO, true)
	q["nivel"] = 1
	jogo.adicionar_construcao("serraria", SERRARIA_ALTA, true)
	jogo.cena_atual = "base"
	_apagar_copias()
	save.salvar()
	jogo.mundo_grande = true
	save.carregar()


func _arrumar_sem_natureza() -> void:
	_save_torto_alto()
	var plano := VilaAntiga.arrumar()
	var fora := false  # a serraria muda para fora do 14x14 (onde so a arrumacao tira as arvores)
	for k in jogo.construcoes:
		if k.tipo == "serraria" and plano.get(int(k.id_unico), {}).has("casa"):
			var nova := _cons(0, "serraria", Vector2i(int(plano[int(k.id_unico)].casa[0]), int(plano[int(k.id_unico)].casa[1])) + DIF_MAO)
			fora = _casas(nova).any(func(x): return not Fundacao.area_limpa(CENTRO_MAO).has_point(x))
	var foi: bool = VilaAntiga.levar(_mundo_de_arvores())
	var p := _sobre_natureza(_mundo_de_arvores())
	r.checar("M5h2 f: vila torta no castelo 3 (a serraria sai de cima do quartel para fora do 14x14), no mundo cheio de arvores: nada fica sobre arvore ou pedra",
		fora and foi and jogo.centro_vila == CENTRO_MAO and p.is_empty(),
		"fora %s, gravou %s, centro %s %s" % [fora, foi, jogo.centro_vila, p.slice(0, 3)])
	var s := _copia(VILA_ANTIGA, "\t\tc.merge(plano.get(int(c.id_unico), {}), true)  # a vila ja arrumada, como a base abriria\n", "\t\tpass\n")
	var quebrou := false
	if s != null:
		_save_torto_alto()
		quebrou = s.levar(_mundo_de_arvores()) and not _sobre_natureza(_mundo_de_arvores()).is_empty()
	r.checar("M5h2 f: copia quebrada (levar() tira as arvores das casas de antes da arrumacao): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- d) reabrir

func _estado_vila() -> Dictionary:
	var d: Dictionary = jogo.exportar_estado()
	return {"construcoes": d.construcoes, "removidos": _ordenadas(d.removidos), "vila": d.vila,
		"recursos": d.recursos, "fila": d.fila, "exercito": d.exercito, "marca": d.get("mudar_para_mundo"),
		"cena": d.cena_atual, "saque": d.saque_saida}


func _reabrir() -> void:
	var a := _save_antigo(2, 2, "base")
	var foi: bool = VilaAntiga.levar(_mundo_2027())
	var m := _abrir()
	await r.process_frame
	await r.process_frame
	var p := [] if foi else ["nao gravou"]
	var torre: Vector2i = Mapa.no_centro_em(Mapa.CASA_INICIAL_HEROI, LUGAR_2027)
	if m.heroi.casa_de(m.heroi.pos_mapa) != torre:
		p.append("heroi em %s" % m.heroi.casa_de(m.heroi.pos_mapa))
	var de_pe: int = jogo.construcoes.filter(func(c): return not c.get("guardada", false)).size()
	if m.construcoes_nos.size() != de_pe:
		p.append("%d construcoes no mapa (eram %d)" % [m.construcoes_nos.size(), de_pe])
	var com_arvore: Array = jogo.removidos.filter(func(k): return m.natureza_na_casa(Vector2i(int(k[0]), int(k[1]))) != "")
	if not com_arvore.is_empty():
		p.append("arvore nas casas removidas %s" % [com_arvore.slice(0, 3)])
	if jogo.saque_saida != 0 or int(jogo.recursos.ouro) != OURO + SAQUE:
		p.append("o saque nao virou ouro na vila (saque %d, ouro %d)" % [jogo.saque_saida, jogo.recursos.ouro])
	if not m.trilha_pronta():
		p.append("trilha nao saiu")
	var primeira := _estado_vila()
	_fechar(m)
	save.salvar()
	save.carregar()
	m = _abrir()
	await r.process_frame
	await r.process_frame
	var segunda := _estado_vila()
	_fechar(m)
	if segunda != primeira:
		p.append("reabrir mudou %s" % [primeira.keys().filter(func(k): return primeira[k] != segunda[k])])
	r.checar("M5h1 d: a vila levada abre no mundo (heroi ao lado da torre, as construcoes de pe, sem arvore nas removidas, o saque vira ouro) e reabrir da o mesmo",
		p.is_empty() and a[0].mudar_para_mundo, str(p))


# ---------------------------------------------------------------- e) falhas

## Problemas de uma vila que nao mudou: o Jogo e o disco como antes, a marca ainda la.
func _erros_ficou(antes: Dictionary, bytes: PackedByteArray) -> Array:
	var p := []
	if jogo.exportar_estado() != antes:
		p.append("o Jogo mudou")
	if not jogo.mudar_para_mundo:
		p.append("a marca saiu")
	if bytes.is_empty():
		if FileAccess.file_exists(save.caminho):
			p.append("o disco mudou (gravou)")
	elif not FileAccess.file_exists(save.caminho) or FileAccess.get_file_as_bytes(save.caminho) != bytes:
		p.append("o disco mudou")
	return p


## Plano da vila antiga (o mesmo do levar) para o mundo 2027, com o Jogo "j".
func _plano(j: Node) -> Array:
	var d := _mundo_2027()
	var c := VilaAntiga.lugar(d)
	var portao := Fundacao.portao(d, c)
	var cs: Array = j.deslocar_vila(j.exportar_estado(), c - j.centro_vila).construcoes
	var rem := VilaAntiga.removidas(d, c, portao, cs)
	return [c, {"portao": portao, "removidos": rem, "tirar": VilaAntiga.muros_a_tirar(d, c, portao, cs, rem), "no_mundo": true}]


## Copia do Jogo com a foto "antes": tenta mudar e devolve [gravou, mudou a foto].
func _jogo_copia(s: GDScript, antes: Dictionary) -> Array:
	var j: Node = s.new()
	j.mundo_grande = true
	j.aplicar_estado(antes.duplicate(true))
	j.mudar_para_mundo = true
	var plano := _plano(j)
	var foi: bool = j.mudar_vila_para(plano[0], plano[1])
	var mudou: bool = j.exportar_estado() != antes
	j.free()
	return [foi, mudou]


func _falhas() -> void:
	# 1) save que nao foi lido "ok"
	var a := _save_antigo(1, 1, "base")
	var bytes := FileAccess.get_file_as_bytes(save.caminho)
	save.estado_carga = "recusado"
	var foi: bool = VilaAntiga.levar(_mundo_2027())
	var p := _erros_ficou(a[0], bytes)
	r.checar("M5h1 e: com o save lido sem ser \"ok\" a vila nao muda (nada no Jogo nem no disco)", not foi and p.is_empty(), str(p))
	var s := _copia(VILA_ANTIGA, "\tif Save.estado_carga != \"ok\":\n\t\treturn false  # so um save lido inteiro muda de lugar\n", "")
	r.checar("M5h1 e: copia quebrada (muda sem o save \"ok\"): o teste REPROVA", s != null and s.levar(_mundo_2027()))
	save.estado_carga = "ok"
	# 2) sem a copia de antes do mundo (o save.json sumiu do disco: a copia nao sai, sem erro)
	a = _save_antigo(1, 1, "base")
	DirAccess.remove_absolute(save.caminho_antes_do_mundo())
	DirAccess.remove_absolute(save.caminho)
	foi = VilaAntiga.levar(_mundo_2027())
	p = _erros_ficou(a[0], PackedByteArray())
	r.checar("M5h1 e: sem a copia de antes do mundo a vila nao muda (nada no Jogo, nada gravado)", not foi and p.is_empty()
		and not FileAccess.file_exists(save.caminho_antes_do_mundo()) and not FileAccess.file_exists(save.caminho), str(p))
	s = _copia(JOGO, "\tif not Save.copiar_antes_do_mundo():\n\t\treturn false  # sem a copia de antes inteira, nada muda\n",
		"\tSave.copiar_antes_do_mundo()\n")
	r.checar("M5h1 e: copia quebrada (muda sem a copia de antes): o teste REPROVA", s != null and _jogo_copia(s, a[0])[0])
	# 3) nao grava (o app fecha antes de gravar): tudo volta; reabrir da o save antigo; tenta de novo
	a = _save_antigo(3, 2, "rua")
	bytes = FileAccess.get_file_as_bytes(save.caminho)
	save.bloqueado = true
	foi = VilaAntiga.levar(_mundo_2027())
	p = _erros_ficou(a[0], bytes)
	var copia_ok: bool = FileAccess.get_file_as_bytes(save.caminho_antes_do_mundo()) == a[1]
	s = _copia(JOGO, "\t_voltar_foto(foto)  # nao gravou: tudo volta como era\n", "")
	var sem_volta: Array = _jogo_copia(s, a[0]) if s != null else [true, false]
	save.bloqueado = false
	jogo.novo_jogo()
	var leu: bool = save.carregar()
	if not leu or jogo.exportar_estado() != a[0] or not jogo.mudar_para_mundo:
		p.append("reabrir nao deu o save antigo")
	var de_novo: bool = VilaAntiga.levar(_mundo_2027())
	r.checar("M5h1 e: sem gravar, tudo volta como era; fechar no meio deixa o save antigo, a copia de antes inteira e a marca; na proxima a vila muda",
		not foi and p.is_empty() and copia_ok and de_novo and not jogo.mudar_para_mundo, str(p))
	r.checar("M5h1 e: copia quebrada (sem gravar, o Jogo fica mudado): o teste REPROVA", not sem_volta[0] and sem_volta[1])


# ---------------------------------------------------------------- e) pelo Telas, de verdade

## Espera a troca de cena do Telas "t" terminar. true se terminou.
func _esperar_troca(t: Node) -> bool:
	for i in QUADROS_MAX:
		if not t.trocando:
			await r.process_frame
			return true
		await r.process_frame
	return false


func _nome_da_cena() -> String:
	var c: Node = r.current_scene
	return c.nome_cena() if is_instance_valid(c) and c.has_method("nome_cena") else ""


## Vai para o mundo pelo Telas "t" com o save antigo; devolve o nome da cena que abriu.
func _ir_pelo(t: Node) -> String:
	if not t.ir_para("mundo", "salvo"):
		return "nao pediu"
	await _esperar_troca(t)
	return _nome_da_cena()


## Problemas do mundo aberto pelo Telas com a vila antiga (o saque ja pode ter virado ouro).
func _erros_telas_levou() -> Array:
	var p := []
	var portao := Fundacao.portao(_mundo_2027(), LUGAR_2027)
	if jogo.mudar_para_mundo or jogo.vila.get("centro") != [LUGAR_2027.x, LUGAR_2027.y] \
			or jogo.vila.get("portao") != [portao.x, portao.y]:
		p.append("vila %s, marca %s" % [jogo.vila, jogo.mudar_para_mundo])
	var m: Node = r.current_scene
	var torre: Vector2i = Mapa.no_centro_em(Mapa.CASA_INICIAL_HEROI, LUGAR_2027)
	if not is_instance_valid(m) or not ("heroi" in m) or m.heroi == null or m.heroi.casa_de(m.heroi.pos_mapa) != torre:
		p.append("heroi fora da torre")
	if int(jogo.recursos.ouro) + jogo.saque_saida != OURO + SAQUE \
			or jogo.construcoes.filter(func(c): return c.tipo != "muro").size() != 5:
		p.append("recursos ou construcoes (ouro %d, %d construcoes)" % [jogo.recursos.ouro, jogo.construcoes.size()])
	return p


func _pelo_telas() -> void:
	# nao grava: abre a base antiga e nada muda
	var a := _save_antigo(2, 1, "base", true)
	var bytes := FileAccess.get_file_as_bytes(save.caminho)
	save.bloqueado = true
	var abriu: String = await _ir_pelo(telas)
	save.bloqueado = false
	var p := _erros_ficou(a[0], bytes)
	r.checar("M5h1 e: pelo Telas, sem gravar, abre a base antiga como era (a marca fica para a proxima)",
		abriu == "base" and p.is_empty(), "%s %s" % [abriu, p])
	# deu: abre o mundo com a vila no lugar novo
	a = _save_antigo(2, 1, "rua")
	abriu = await _ir_pelo(telas)
	p = _erros_telas_levou()
	r.checar("M5h1 e: pelo Telas, o save antigo abre no mundo com a vila em %s e o heroi ao lado da torre" % LUGAR_2027,
		abriu == "mundo" and p.is_empty(), "%s %s" % [abriu, p.slice(0, 3)])
	# copias do Telas (um segundo no, so para o teste)
	var copias := [
		["\t\t_nome = \"base\"\n\t\t_caminho = CENAS[\"base\"]\n\t\tcena = load(_caminho)\n", "\t\tcena = load(_caminho)\n", true, "base",
			"sem gravar, abre o mundo mesmo assim"],
		["and Jogo.mudar_para_mundo and not levar_vila_antiga():", "and Jogo.mudar_para_mundo and false:", false, "mundo",
			"abre o mundo sem levar a vila"],
	]
	for c in copias:
		var s := _copia(TELAS, c[0], c[1])
		var quebrou := false
		if s != null:
			var t: Node = s.new()
			r.root.add_child(t)
			a = _save_antigo(2, 1, "base", true)
			save.bloqueado = c[2]
			abriu = await _ir_pelo(t)
			save.bloqueado = false
			if c[3] == "base":
				quebrou = abriu != "base"
			else:
				quebrou = abriu == "mundo" and not _erros_telas_levou().is_empty()
			r.root.remove_child(t)
			t.free()
		r.checar("M5h1 e: copia quebrada do Telas (%s): o teste REPROVA" % c[4], quebrou)
	# volta para a base com a chave desligada (como o jogo de hoje)
	jogo.mundo_grande = false
	jogo.novo_jogo()
	save.salvar()
	if telas.ir_para("base", "salvo"):
		await _esperar_troca(telas)
	r.checar("M5h1 e: depois volta para a base com a chave desligada", _nome_da_cena() == "base")


# ---------------------------------------------------------------- f) _validar_mundo

## Foto v11 com a vila em "centro" (castelo e torre nos lugares dela) e o portao "portao"
## ((-1, -1): o da chegada da ponte).
func _foto_v11(centro: Vector2i, portao := Vector2i(-1, -1)) -> Dictionary:
	jogo.mundo_grande = true
	jogo.novo_jogo(centro)
	jogo.semente_mundo = SEMENTE
	var d: Dictionary = jogo.exportar_estado()
	d["versao"] = 11
	if portao.x >= 0:
		d.vila["portao"] = [portao.x, portao.y]
	return d


## Problemas do _validar do Save "s" (um no do autoload/save.gd).
func _erros_validar(s: Node) -> Array:
	var p := []
	var recusar := {"no mar a esquerda": _foto_v11(Vector2i(15, 96)), "fora do mundo a direita": _foto_v11(Vector2i(180, 96)),
		"no mar embaixo": _foto_v11(Vector2i(96, 177))}
	var torto := _foto_v11(Vector2i(90, 70))
	for c in torto.construcoes:
		if c.tipo == "castelo":
			c["casa"] = [87, 68]
	recusar["castelo fora do centro"] = torto
	var sem := _foto_v11(Vector2i(90, 70))
	sem["construcoes"] = sem.construcoes.filter(func(c): return c.tipo != "castelo")
	recusar["sem castelo"] = sem
	for nome in recusar:
		if s._validar(recusar[nome]) != null:
			p.append("aceitou %s" % nome)
	for centro in [Vector2i(16, 96), Vector2i(176, 96), Vector2i(90, 70)]:
		if s._validar(_foto_v11(centro)) == null:
			p.append("recusou a vila em %s (cabe)" % centro)
	var errado = s._validar(_foto_v11(Vector2i(90, 70), Vector2i(95, 60)))
	var regra := Fundacao.portao(_mundo_2027(), Vector2i(90, 70))
	if errado == null:
		p.append("recusou o portao errado")
	elif errado.vila.portao != [regra.x, regra.y]:
		p.append("portao errado ficou %s (a regra da %s)" % [errado.vila.portao, regra])
	var cima := Fundacao.ponta_da_cruz(Vector2i(90, 70), "cima")
	var ponta = s._validar(_foto_v11(Vector2i(90, 70), cima))
	if ponta == null or ponta.vila.portao != [cima.x, cima.y]:
		p.append("o portao numa ponta da cruz mudou")
	return p


func _validar_mundo() -> void:
	var p := _erros_validar(save)
	r.checar("M5h1 f: o save recusa a vila fora do mundo, no mar ou sem o castelo em centro - (2, 2); o portao errado se recalcula pela regra, sem recusar",
		p.is_empty(), str(p))
	var copias := [
		["\t\tif not vila_cabe_no_mundo(centro) or not _castelo_no_centro(d.get(\"construcoes\"), centro):",
			"\t\tif not _castelo_no_centro(d.get(\"construcoes\"), centro):", "aceitou no mar", "aceita a vila no mar"],
		["\t\tif not vila_cabe_no_mundo(centro) or not _castelo_no_centro(d.get(\"construcoes\"), centro):",
			"\t\tif not vila_cabe_no_mundo(centro):", "aceitou castelo", "aceita o castelo fora do centro"],
		["\t\tif not portao in portoes_da_vila(centro):", "\t\tif false:", "portao errado", "o portao errado fica"],
	]
	for c in copias:
		var s := _copia(SAVE, c[0], c[1])
		var quebrou := false
		if s != null:
			var n: Node = s.new()
			quebrou = _erros_validar(n).any(func(x): return x.begins_with(c[2]))
			n.free()
		r.checar("M5h1 f: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- g) Novo jogo e a copia anterior

func _status_validos() -> Dictionary:
	var st := Status.iniciais()
	st.vigor = 6
	st.forca = 6
	st.agilidade = 3
	return st


## Copia do Save cuja copia de arquivo sai cortada (aparelho sem espaco, como em
## testes_save_v11), com a troca "de" -> "para" a mais. null se nao montou.
func _save_que_corta(de := "", para := "") -> GDScript:
	var fonte := FileAccess.get_file_as_string(SAVE)
	var copia := "\tvar err := pasta.copy(caminho, tmp)\n"
	if fonte.count(copia) != 1 or (de != "" and fonte.count(de) != 1):
		return null
	fonte = fonte.replace(copia, copia + "\tvar corte := FileAccess.open(tmp, FileAccess.WRITE)\n\tcorte.store_string(\"{\")\n\tcorte.close()\n")
	if de != "":
		fonte = fonte.replace(de, para)
	var s := GDScript.new()
	s.source_code = fonte
	return s if s.reload() == OK else null


## Copia do Telas que confere a copia save.anterior.json num Save "corte" (o que corta).
func _telas_com_corte(de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(TELAS)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para) + "\n\nvar corte: Node\n"
	return s if s.reload() == OK else null


## Um save no disco; devolve [foto, bytes].
func _preparar_save() -> Array:
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.recursos["ouro"] = OURO
	_apagar_copias()
	save.salvar()
	return [jogo.exportar_estado(), FileAccess.get_file_as_bytes(save.caminho)]


## Comecar de um Novo jogo no Telas "t" (com "corte" se tiver). Devolve o destino.
func _comecar(t: Node, corte: Node) -> String:
	if corte != null:
		t.corte = corte
	t.novo_pendente = true
	t.criando = true
	t.status_escolhido = _status_validos()
	return t.concluir_nome("Ana")


func _novo_jogo_copia() -> void:
	var checa := "\tsem_copia_anterior = novo_pendente and not Save.copiar_anterior()\n"
	var a := _preparar_save()
	var sc := _save_que_corta()
	var corte: Node = sc.new() if sc != null else null
	var foi := true
	if corte != null:
		corte.caminho = save.caminho
		foi = corte.apagar_e_recomecar()
	var ficou: bool = FileAccess.get_file_as_bytes(save.caminho) == a[1] and jogo.exportar_estado() == a[0] \
		and not FileAccess.file_exists(save.caminho_anterior())
	var ts := _telas_com_corte(checa, "\tsem_copia_anterior = novo_pendente and not corte.copiar_anterior()\n")
	var avisou := false
	if ts != null and corte != null:
		var t: Node = ts.new()
		avisou = _comecar(t, corte) == "" and t.sem_copia_anterior and t.novo_pendente \
			and FileAccess.get_file_as_bytes(save.caminho) == a[1] and int(jogo.recursos.ouro) == OURO
		t.free()
	var aviso_na_tela: bool = "if Telas.sem_copia_anterior:" in FileAccess.get_file_as_string(TELA_NOME)
	r.checar("M5h1 g: sem a copia save.anterior.json inteira o Novo jogo nao apaga nem comeca; o Comecar para e a tela de nome avisa",
		corte != null and not foi and ficou and avisou and aviso_na_tela, "%s %s %s" % [foi, ficou, avisou])
	if corte != null:
		corte.free()
	# uma copia anterior velha (de outro jogo) no lugar: a nova tem que entrar no lugar dela
	var velha := FileAccess.open(save.caminho_anterior(), FileAccess.WRITE)
	velha.store_string("{}")
	velha.close()
	var destino := _comecar(telas, null)
	r.checar("M5h1 g: com espaco, o Comecar guarda a copia inteira, apaga e comeca do zero",
		destino != "" and not telas.sem_copia_anterior and FileAccess.get_file_as_bytes(save.caminho_anterior()) == a[1]
		and int(jogo.recursos.ouro) == jogo.RECURSOS_INICIAIS_MUNDO.ouro)
	telas.desistir_criacao()
	# copias quebradas: o Save apagando sem a copia inteira; o Telas sem conferir a copia
	a = _preparar_save()
	var s := _save_que_corta("\tif not copiar_anterior():\n\t\tpush_warning", "\tif false:\n\t\tpush_warning")
	var quebrou := false
	if s != null:
		var n: Node = s.new()
		n.caminho = save.caminho
		n.apagar_e_recomecar()
		n.free()
		quebrou = not FileAccess.file_exists(save.caminho)
	r.checar("M5h1 g: copia quebrada (o Novo jogo apaga sem a copia inteira): o teste REPROVA", quebrou)
	a = _preparar_save()
	ts = _telas_com_corte(checa, "\tsem_copia_anterior = false\n")
	sc = _save_que_corta()
	quebrou = false
	if ts != null and sc != null:
		var t: Node = ts.new()
		var c2: Node = sc.new()
		c2.caminho = save.caminho
		var d := _comecar(t, c2)
		quebrou = d != "" or not FileAccess.file_exists(save.caminho) or FileAccess.get_file_as_bytes(save.caminho) != a[1]
		t.free()
		c2.free()
	r.checar("M5h1 g: copia quebrada (o Comecar segue sem conferir a copia): o teste REPROVA", quebrou)
	telas.desistir_criacao()


# ---------------------------------------------------------------- h) Continuar e chave desligada

func _continuar() -> void:
	jogo.mundo_grande = true
	var ok: bool = telas.destino_do_continuar("base") == "mundo" and telas.destino_do_continuar("rua") == "mundo" \
		and telas.destino_do_continuar("mundo") == "mundo"
	var fonte := FileAccess.get_file_as_string(TELA_INICIAL)
	r.checar("M5h1 h: com a chave ligada, o Continuar de um save na base ou na rua abre o mundo",
		ok and "destino = Telas.destino_do_continuar(destino)" in fonte)
	var s := _copia(TELAS, "\tif Jogo.mundo_grande and destino in Jogo.CENAS:\n\t\treturn Jogo.CENA_MUNDO\n", "")
	var quebrou := false
	if s != null:
		var t: Node = s.new()
		quebrou = t.destino_do_continuar("base") != "mundo"
		t.free()
	r.checar("M5h1 h: copia quebrada (o Continuar abre a base): o teste REPROVA", quebrou)


func _chave_desligada() -> void:
	jogo.mundo_grande = false
	jogo.relogio_teste = T0
	jogo.novo_jogo()
	_apagar_copias()
	save.salvar()
	var leu: bool = save.carregar()
	var arq = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	var antes: Dictionary = jogo.exportar_estado()
	r.checar("M5h1 h: chave desligada: save v10 sem vila e sem a marca; o Continuar vai para a base ou a rua; nada vai para o mundo",
		leu and arq is Dictionary and int(arq.versao) == 10 and not arq.has("vila") and not jogo.mudar_para_mundo
		and telas.destino_do_continuar("base") == "base" and telas.destino_do_continuar("rua") == "rua"
		and not telas.existe("mundo") and not FileAccess.file_exists(save.caminho_antes_do_mundo())
		and jogo.centro_vila == Mapa.CENTRO_PADRAO and jogo.exportar_estado() == antes)
	var bytes := FileAccess.get_file_as_bytes(save.caminho)
	var foi: bool = save.apagar_e_recomecar()
	r.checar("M5h1 h: chave desligada: o Novo jogo guarda a copia inteira, apaga e comeca na base (castelo e torre), como hoje",
		foi and FileAccess.get_file_as_bytes(save.caminho_anterior()) == bytes and not FileAccess.file_exists(save.caminho)
		and jogo.cena_atual == "base" and jogo.contar("castelo") == 1 and jogo.contar("torre_comando") == 1)
