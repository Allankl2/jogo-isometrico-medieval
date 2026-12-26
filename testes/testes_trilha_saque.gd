extends RefCounted
## Testes do lote M5g (mundo grande, atras da chave Jogo.mundo_grande): trilha, saque, desmaio e
## goblins com a vila fundada. Cada regra tem uma copia quebrada que reprova:
## a) trilha (mundo/trilha.gd): do portao ate a casa de caminho do mundo mais perto, continua,
##    so em terra (sem agua), fora do 24x24, igual em pedacos e de uma vez; em varias sementes e
##    vilas; num mundo feito a mao (agua no meio, sem caminho, sem rota);
## b) na cena: ao fundar a trilha aparece (terra no chao, sem arvore nem pedra, elas em
##    Jogo.removidos) sem travar a tela, e reabrir da a mesma trilha inteira; sem caminho do
##    mundo, funda igual e sem trilha;
## c) saque: vira ouro com o heroi no 24x24 (castelo 1 a 4), uma vez so, com "+N ouro", gravado;
##    sair e voltar nao da ouro em dobro; moeda pega dentro vira ouro na hora; antes de fundar
##    nada muda;
## d) desmaio: antes de fundar como hoje (mesmo lugar, com o saque); com a vila perde o saque
##    (o ouro ja guardado fica), acorda ao lado da torre com a vida cheia, o texto da rua, e o
##    save ja diz isso antes de trocar a cena (reabrir no meio nao devolve o saque);
## e) goblin nao nasce no 26x26 da vila (nem o bando de abertura), mas pode estar la dentro;
## f) chave desligada: save v10, sem a cena do mundo, a rua como antes.
## Lote M5h2 (pedido do qa): o portao ja no caminho do mundo (trilha vazia), caminho do mundo
## na cruz (nao conta), marcar_removidas sem repetir e sem render, moeda pega fora da vila
## (fica no saque, com 1 aviso) e o aviso nao dobra dentro da vila.
## So confere se compila no lote; quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const Fundacao := preload("res://mundo/fundacao.gd")
const Dados := preload("res://mundo/dados_mundo.gd")
const MundoGrande := preload("res://mundo/mundo_grande.gd")
const Trilha := preload("res://mundo/trilha.gd")
const MapaRua := preload("res://rua/mapa_rua.gd")
const MUNDO := "res://mundo/mapa_mundo.gd"
const RUA := "res://rua/mapa_rua.gd"
const TRILHA := "res://mundo/trilha.gd"
const JOGO := "res://autoload/jogo.gd"
const GERADOR := "res://inimigos/gerador_goblins.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"
const CENA_RUA := "res://rua/rua.tscn"

# numeros escritos a mao
const SEMENTE := 2027
const NASCIMENTO_2027 := Vector2i(106, 104)
const SEMENTES := [2027, 1, 7, 99, 12345]
const SALTOS := [Vector2i.ZERO, Vector2i(30, 0), Vector2i(-30, 0), Vector2i(0, 30), Vector2i(0, -30)]  ## de onde procurar vilas
const PROCURA := 50                    ## casas em volta do nascimento para achar a vila com arvore na trilha
const PASSO_PROCURA := 2
const TELA := Vector2i(1280, 720)
const T0 := 1_800_000_000
const QUADROS_MAX := 900
const LONGE := 60                      ## casas a direita do centro: fora da vila
const SAQUE := 30
const SAQUE_2 := 10
const LIMITE_PEDACINHO := 7            ## casas por chamada na busca em pedacos
# mundo feito a mao: 64x64 de terra, vila em (24, 32), caminho na coluna 60, agua na 48
const LADO_MAO := 64
const CENTRO_MAO := Vector2i(24, 32)
const COLUNA_CAMINHO := 60
const COLUNA_AGUA := 48
const FRESTA := 2                      ## linha (e a de baixo) onde a agua deixa passar

var r
var jogo: Node
var save: Node
var _vila_com_arvore := Vector2i(-2, -2)  ## achada uma vez (-2 = ainda nao procurou)


func rodar(executor, j: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	var relogio: int = jogo.relogio_teste
	var modo: String = jogo.modo_camera
	jogo.relogio_teste = T0
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	var da_base := _desligar_base()
	for parte in [_trilha_nos_dados, _trilha_a_mao, _marcar_removidas, _chave_desligada]:
		parte.call()
		_sair()
	for parte in [_trilha_na_cena, _sem_caminho, _saque, _moeda_dentro, _saque_antes_de_fundar,
			_desmaio, _goblins_fora_da_vila]:
		await parte.call()
		_sair()
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	CopiaMapa.apagar()
	jogo.novo_jogo()
	if texto_save != "":
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(texto_save)
		f.close()
	save.carregar()
	jogo.modo_camera = modo
	jogo.relogio_teste = relogio
	_religar_base(da_base)


# ---------------------------------------------------------------- ajudantes (como no M5f2)

func _desligar_base() -> Array:
	var tiradas := []
	for l in jogo.modo_camera_mudou.get_connections():
		var c: Callable = l.callable
		if c.get_method() == "_aplicar_modo" and is_instance_valid(c.get_object()):
			jogo.modo_camera_mudou.disconnect(c)
			tiradas.append(l)
	return tiradas


func _religar_base(tiradas: Array) -> void:
	for l in tiradas:
		var c: Callable = l.callable
		if c.is_valid() and not jogo.modo_camera_mudou.is_connected(c):
			jogo.modo_camera_mudou.connect(c, l.flags)
			c.call(jogo.modo_camera)


func _sair() -> void:
	jogo.modo_camera = "chao"
	jogo.mundo_grande = false
	jogo.relogio_teste = T0


## Copia de um arquivo solto (fora da cadeia dos mapas). null se o trecho nao aparece uma vez
## ou se nao compila.
func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


func _partida_no_mundo() -> void:
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE


func _abrir(s: GDScript = null) -> Node:
	r.root.size = TELA
	r.root.content_scale_size = TELA
	var m: Node = load(CENA_MUNDO).instantiate()
	if s != null:
		m.set_script(s)
	r.root.add_child(m)
	return m


func _fechar(m: Node) -> void:
	if is_instance_valid(m):
		r.root.remove_child(m)
		m.free()


func _pisar(m: Node, casa: Vector2i) -> void:
	m.heroi.pos_mapa = Vector2(casa)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	m.atualizar_pedacos(casa, -1)


## Abre o mundo (ou a copia) e funda em "onde". null se nao fundou.
func _vila(s: GDScript = null, onde := NASCIMENTO_2027) -> Node:
	_partida_no_mundo()
	var m := _abrir(s)
	_pisar(m, onde)
	if not m.fundar_aqui():
		_fechar(m)
		return null
	await r.process_frame
	return m


func _centro() -> Vector2i:
	return Vector2i(int(jogo.vila.centro[0]), int(jogo.vila.centro[1]))


func _portao_da_vila() -> Vector2i:
	return Vector2i(int(jogo.vila.portao[0]), int(jogo.vila.portao[1]))


func _nivel_castelo(n: int) -> void:
	var c: Dictionary = jogo.castelo()
	c["nivel"] = n
	c.fim_obra = jogo.agora() - 1
	jogo.estado_mudou.emit()


## Espera a busca da trilha acabar (no maximo QUADROS_MAX quadros). false se nao acabou.
func _esperar_trilha(m: Node) -> bool:
	for i in QUADROS_MAX:
		if m.trilha_pronta():
			return true
		await r.process_frame
	return m.trilha_pronta()


## Trilha de uma vila pelo script "s" (a de verdade ou uma copia), de uma vez.
func _trilha_por(s: GDScript, mundo: RefCounted, centro: Vector2i, portao: Vector2i) -> Array[Vector2i]:
	var t = s.new(mundo, centro, portao)
	t.avancar(1 << 30)
	return t.casas


## Problemas da trilha "casas" (com a cruz e o fim): continua do portao ao caminho do mundo,
## so em terra, fora do 24x24.
func _erros_da_trilha(mundo: RefCounted, centro: Vector2i, portao: Vector2i, casas: Array, fim: Vector2i) -> Array:
	var p := []
	var base := Fundacao.area_base(centro)
	var cruz := {}
	for c in Fundacao.cruz_de_terra(centro, portao):
		cruz[c] = true
	var tudo := {}
	for c in casas:
		tudo[c] = true
		if not mundo.em_terra(c):
			p.append("agua na trilha em %s" % c)
		if base.has_point(c):
			p.append("trilha dentro do 24x24 em %s" % c)
	if fim.x < 0:
		return p
	if mundo.chao_em(fim) != Dados.CAMINHO or base.has_point(fim):
		p.append("o fim %s nao e caminho do mundo fora da vila" % fim)
	# continua: do portao, andando pela trilha e pela cruz de fora do 24x24, chega ao fim
	var vistas := {portao: true}
	var fila: Array[Vector2i] = [portao]
	var chegou := portao == fim
	while not fila.is_empty() and not chegou:
		var c: Vector2i = fila.pop_back()
		for l in Trilha.LADOS:
			var v: Vector2i = c + l
			if v == fim:
				chegou = true
			if not vistas.has(v) and (tudo.has(v) or (cruz.has(v) and not base.has_point(v))):
				vistas[v] = true
				fila.append(v)
	if not chegou:
		p.append("trilha cortada (nao liga o portao %s ao caminho %s)" % [portao, fim])
	for c in casas:
		if not vistas.has(c):
			p.append("casa solta na trilha em %s" % c)
			break
	return p


## Centros de vila de uma semente: o lugar mais perto de cada salto a partir do nascimento.
func _vilas_da_semente(mundo: RefCounted) -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for salto in SALTOS:
		var de: Vector2i = mundo.nascimento + salto
		if not mundo.dentro(de):
			continue
		var c: Vector2i = Fundacao.lugar_mais_perto(mundo, de)
		if c.x >= 0 and not c in lista:
			lista.append(c)
	return lista


# ---------------------------------------------------------------- a) trilha nos dados

func _trilha_nos_dados() -> void:
	var p := []
	var vilas := 0
	var com_trilha := 0
	for sem in SEMENTES:
		var m: RefCounted = MundoGrande.gerar(sem)
		for c in _vilas_da_semente(m):
			vilas += 1
			var portao: Vector2i = Fundacao.portao(m, c)
			var t: RefCounted = Trilha.new(m, c, portao)
			t.avancar(1 << 30)
			if t.fim.x < 0:
				continue
			if not t.casas.is_empty():
				com_trilha += 1
			for e in _erros_da_trilha(m, c, portao, t.casas, t.fim):
				p.append("semente %d vila %s: %s" % [sem, c, e])
			# em pedacos (poucas casas por chamada) da a mesma trilha
			var aos_poucos: RefCounted = Trilha.new(m, c, portao)
			while not aos_poucos.avancar(LIMITE_PEDACINHO):
				pass
			if aos_poucos.casas != t.casas or aos_poucos.fim != t.fim:
				p.append("semente %d vila %s: em pedacos deu outra trilha" % [sem, c])
			if Trilha.calcular(m, c, portao) != t.casas:
				p.append("semente %d vila %s: calcular deu outra trilha" % [sem, c])
	r.checar("M5g a: trilha em %d vilas de %d sementes: continua do portao ao caminho do mundo, so em terra, fora do 24x24, igual em pedacos"
		% [vilas, SEMENTES.size()], p.is_empty() and vilas >= SEMENTES.size(), str(p.slice(0, 4)))
	r.checar("M5g a: alguma vila das sementes tem trilha (portao longe do caminho)", com_trilha > 0, "com trilha: %d" % com_trilha)


## Mundo de LADO_MAO de lado, todo terra; caminho na coluna COLUNA_CAMINHO (se "caminho") e
## agua na COLUNA_AGUA (com a fresta nas linhas FRESTA e FRESTA + 1 se "fresta").
func _mundo_a_mao(caminho: bool, agua: bool, fresta: bool) -> RefCounted:
	var m: RefCounted = Dados.new(1, LADO_MAO)
	for y in LADO_MAO:
		if caminho:
			m.chao[m.indice(Vector2i(COLUNA_CAMINHO, y))] = Dados.CAMINHO
		if agua and not (fresta and (y == FRESTA or y == FRESTA + 1)):
			m.chao[m.indice(Vector2i(COLUNA_AGUA, y))] = Dados.AGUA
	return m


## Problemas da trilha "s" no mundo feito a mao (agua no meio com fresta; sem caminho; sem rota).
func _erros_a_mao(s: GDScript) -> Array:
	var p := []
	var m := _mundo_a_mao(true, true, true)
	var portao: Vector2i = Fundacao.portao(m, CENTRO_MAO)
	var t = s.new(m, CENTRO_MAO, portao)
	t.avancar(1 << 30)
	if t.fim.x != COLUNA_CAMINHO:
		p.append("com a fresta nao chegou ao caminho (fim %s)" % t.fim)
	p.append_array(_erros_da_trilha(m, CENTRO_MAO, portao, t.casas, t.fim))
	if not t.casas.any(func(c): return c.y <= FRESTA + 1 and c.x == COLUNA_AGUA):
		p.append("nao passou pela fresta")
	var sem := _mundo_a_mao(false, false, false)
	if not _trilha_por(s, sem, CENTRO_MAO, Fundacao.portao(sem, CENTRO_MAO)).is_empty():
		p.append("trilha sem caminho no mundo")
	var fechado := _mundo_a_mao(true, true, false)
	if not _trilha_por(s, fechado, CENTRO_MAO, Fundacao.portao(fechado, CENTRO_MAO)).is_empty():
		p.append("trilha sem rota em terra")
	var reto := _mundo_a_mao(true, false, false)
	var pr: Vector2i = Fundacao.portao(reto, CENTRO_MAO)
	var curta: Array[Vector2i] = _trilha_por(s, reto, CENTRO_MAO, pr)
	if curta.size() != COLUNA_CAMINHO - pr.x - 1:
		p.append("trilha nao e a mais curta (%d casas, a mais curta tem %d)" % [curta.size(), COLUNA_CAMINHO - pr.x - 1])
	# M5h2: o portao ja e caminho do mundo: nada a abrir (trilha vazia, o fim e o portao)
	var no_portao := _mundo_a_mao(true, false, false)
	no_portao.chao[no_portao.indice(pr)] = Dados.CAMINHO
	var tp = s.new(no_portao, CENTRO_MAO, pr)
	tp.avancar(1 << 30)
	if not tp.casas.is_empty() or tp.fim != pr:
		p.append("portao no caminho deu trilha (%d casas, fim %s)" % [tp.casas.size(), tp.fim])
	# M5h2: caminho do mundo na cruz (logo abaixo do portao) nao conta: a trilha vai ate a coluna
	var na_cruz := _mundo_a_mao(true, false, false)
	na_cruz.chao[na_cruz.indice(pr + Vector2i(0, 1))] = Dados.CAMINHO
	var tc = s.new(na_cruz, CENTRO_MAO, pr)
	tc.avancar(1 << 30)
	if tc.casas.size() != COLUNA_CAMINHO - pr.x - 1 or tc.fim.x != COLUNA_CAMINHO:
		p.append("caminho na cruz contou (%d casas, fim %s; eram %d ate a coluna %d)"
			% [tc.casas.size(), tc.fim, COLUNA_CAMINHO - pr.x - 1, COLUNA_CAMINHO])
	return p


func _trilha_a_mao() -> void:
	var p := _erros_a_mao(Trilha)
	r.checar("M5g a: mundo feito a mao: a trilha da a volta pela fresta da agua; sem caminho ou sem rota, nenhuma; M5h2: portao no caminho, trilha vazia; caminho na cruz nao conta",
		p.is_empty(), str(p))
	var copias := [
		[_copia(TRILHA, "\t\t\tif t != Dados.TERRA and t != Dados.CAMINHO:\n\t\t\t\tcontinue  # agua (lagoa, mar) e fosso\n", ""),
			"agua na trilha", "passa pela agua"],
		[_copia(TRILHA, "\t\ti = _veio[i]\n", "\t\ti = _veio[_veio[i]] if _veio[i] != _inicio else _inicio\n"),
			"trilha cortada", "pula casas"],
		[_copia(TRILHA, "\t\tvar k := _fila[_i]\n\t\t_i += 1\n", "\t\tvar k := _fila[-1]\n\t\t_fila.remove_at(_fila.size() - 1)\n"),
			"trilha nao e a mais curta", "tira do fim da fila"],
		[_copia(TRILHA, "\tif m.chao_em(portao) == Dados.CAMINHO:", "\tif false:"),
			"portao no caminho deu trilha", "M5h2: abre trilha com o portao ja no caminho"],
		[_copia(TRILHA, " and not _cruz.has(c)", ""),
			"caminho na cruz contou", "M5h2: o caminho do mundo na cruz conta como fim"],
	]
	for c in copias:
		var quebrou := false
		if c[0] != null:
			quebrou = _erros_a_mao(c[0]).any(func(x): return x.begins_with(c[1]))
		r.checar("M5g a: copia quebrada (a trilha %s): o teste REPROVA" % c[2], quebrou)


## Lote M5h2: marcar_removidas num Jogo novo do script "s" (o de verdade ou uma copia): a casa
## repetida entra uma vez e nada rende recurso. Problemas.
func _erros_marcar(s: GDScript) -> Array:
	var j: Node = s.new()
	j.relogio_teste = T0
	j.novo_jogo()
	var antes: Dictionary = j.recursos.duplicate()
	var n: int = j.marcar_removidas([Vector2i(5, 5), Vector2i(5, 5), Vector2i(6, 5)])
	var p := []
	if n != 2 or j.removidos.size() != 2:
		p.append("devolveu %d, removidos %d (eram 2)" % [n, j.removidos.size()])
	if j.recursos != antes:
		p.append("rendeu recurso %s (era %s)" % [j.recursos, antes])
	j.free()
	return p


func _marcar_removidas() -> void:
	var p := _erros_marcar(load(JOGO))
	r.checar("M5h2: marcar_removidas([(5,5), (5,5), (6,5)]) devolve 2, removidos fica com 2 e os recursos nao mudam",
		p.is_empty(), str(p))
	var s := _copia(JOGO, "\t\t\tnovas += 1\n", "\t\t\tnovas += 1\n\t\t\tadicionar(\"madeira\", 1)\n")
	r.checar("M5h2: copia quebrada (cada casa removida rende madeira): o teste REPROVA",
		s != null and _erros_marcar(s).any(func(x): return x.begins_with("rendeu recurso")))


# ---------------------------------------------------------------- b) trilha na cena

## Centro de vila em volta do nascimento de 2027 cuja trilha tem arvore ou pedra (procura uma
## vez). (-1, -1) se nenhum.
func _centro_com_arvore() -> Vector2i:
	if _vila_com_arvore.x != -2:
		return _vila_com_arvore
	_vila_com_arvore = Vector2i(-1, -1)
	var m: RefCounted = r.root.get_node("Telas").mundo_grande_de(SEMENTE)
	for dy in range(-PROCURA, PROCURA + 1, PASSO_PROCURA):
		for dx in range(-PROCURA, PROCURA + 1, PASSO_PROCURA):
			var c := NASCIMENTO_2027 + Vector2i(dx, dy)
			if Fundacao.motivo_pela_tabela(m, c) != "":
				continue
			var casas := Trilha.calcular(m, c, Fundacao.portao(m, c))
			if casas.any(func(k): return m.objeto_em(k) != Dados.NADA):
				_vila_com_arvore = c
				return c
	return _vila_com_arvore


## Problemas da trilha montada no mapa "m" (a esperada pela regra).
func _erros_na_cena(m: Node, esperada: Array[Vector2i]) -> Array:
	var p := []
	var tem: Array = m.trilha.keys()
	tem.sort()
	var quer := esperada.duplicate()
	quer.sort()
	if tem != quer:
		p.append("trilha diferente da regra (%d casas, a regra da %d)" % [tem.size(), quer.size()])
	if esperada.is_empty():
		return p
	_pisar(m, esperada[esperada.size() / 2])  # monta a parte da trilha
	var montadas := 0
	for k in esperada:
		var o = m.ocupacao.get(k)
		if m.natureza_na_casa(k) != "" or (o is Sprite2D and o.get_meta("nome", "") in m.NATUREZA):
			p.append("arvore ou pedra na trilha em %s" % k)
		if m.mundo.objeto_em(k) != Dados.NADA and not [k.x, k.y] in jogo.removidos:
			p.append("casa da trilha fora de removidos em %s" % k)
		var fonte: int = m.chao.get_cell_source_id(k)
		if fonte != -1:
			montadas += 1
			if fonte != m.CAMINHO[m.mundo.nivel_em(k)]:
				p.append("chao sem terra na trilha em %s" % k)
	if montadas == 0:
		p.append("nenhuma casa da trilha montada")
	return p


## Funda em "onde" pelo script "s", espera a trilha e reabre. Problemas.
func _trilha_no(s: GDScript, onde: Vector2i) -> Array:
	var m: Node = await _vila(s, onde)
	if m == null:
		return ["nao fundou em %s" % onde]
	var esperada := Trilha.calcular(m.mundo, _centro(), _portao_da_vila())
	var p := []
	if not await _esperar_trilha(m):
		p.append("a busca da trilha nao acabou")
	p.append_array(_erros_na_cena(m, esperada))
	save.salvar_agora()
	_fechar(m)
	save.carregar()
	m = _abrir(s)
	if not m.trilha_pronta():
		p.append("ao reabrir a trilha nao saiu inteira")
	for e in _erros_na_cena(m, esperada):
		p.append("reabrir: " + e)
	_fechar(m)
	return p


func _trilha_na_cena() -> void:
	var lugares: Array[Vector2i] = [NASCIMENTO_2027]
	var com_arvore := _centro_com_arvore()
	r.checar("M5g b: ha vila (em volta do nascimento de 2027) com arvore ou pedra na trilha", com_arvore.x >= 0)
	if com_arvore.x >= 0:
		lugares.append(com_arvore)
	for onde in lugares:
		var p: Array = await _trilha_no(null, onde)
		r.checar("M5g b: vila em %s: ao fundar a trilha aparece (terra, sem arvore nem pedra, em removidos) e reabrir da a mesma" % onde,
			p.is_empty(), str(p.slice(0, 4)))
	if com_arvore.x < 0:
		return
	var copias := [
		[CopiaMapa.copia(MUNDO, "\t\t\tsem_objeto[k] = true\n\t\t\t_guardar_natureza(k)\n", ""), "arvore ou pedra na trilha", "fica com arvore"],
		[CopiaMapa.copia(MUNDO, "\tif Jogo.marcar_removidas(com_objeto) > 0:", "\tif false:"), "casa da trilha fora de removidos", "nao vai para removidos"],
		[CopiaMapa.copia(MUNDO, "\tif trilha.has(casa):\n\t\treturn Dados.CAMINHO\n", ""), "reabrir: chao sem terra", "some ao reabrir"],
		[CopiaMapa.copia(MUNDO, "\tif trilha_toda:\n\t\tavancar_trilha(1 << 30)\n", ""), "ao reabrir a trilha nao saiu inteira", "sai aos poucos ao reabrir"],
	]
	for c in copias:
		var quebrou := false
		if c[0] != null:
			quebrou = (await _trilha_no(c[0], com_arvore)).any(func(x): return x.begins_with(c[1]))
		r.checar("M5g b: copia quebrada (a trilha %s): o teste REPROVA" % c[2], quebrou)


## Sem caminho do mundo (tirado dos dados so neste teste): funda igual, sem trilha, e a busca
## (que olha o mundo todo) anda aos poucos, sem acabar no quadro de fundar. Problemas.
func _sem_caminho_no(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(s)
	_pisar(m, NASCIMENTO_2027)
	var antes: PackedByteArray = m.mundo.chao.duplicate()
	for k in antes.size():
		if antes[k] == Dados.CAMINHO:
			m.mundo.chao[k] = Dados.TERRA
	var p := []
	if not m.fundar_aqui():
		p.append("sem caminho nao fundou")
	else:
		for i in 10:
			await r.process_frame
		if m.trilha_pronta():
			p.append("a busca travou a tela (acabou em 10 quadros)")
		if not await _esperar_trilha(m):
			p.append("a busca nao acabou")
		elif not m.trilha.is_empty():
			p.append("trilha sem caminho no mundo")
		if not jogo.vila_fundada():
			p.append("a vila sumiu")
	m.mundo.chao = antes  # os dados sao do Telas: voltam como estavam
	_fechar(m)
	return p


func _sem_caminho() -> void:
	var p: Array = await _sem_caminho_no(null)
	r.checar("M5g b: sem caminho do mundo funda igual, sem trilha, e a busca nao trava a tela", p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\tmontar_vila(false)  # a trilha sai aos poucos, sem travar a tela",
		"\tmontar_vila()  # a trilha sai aos poucos, sem travar a tela")
	var quebrou := false
	if s != null:
		quebrou = (await _sem_caminho_no(s)).any(func(x): return x.begins_with("a busca travou a tela"))
	r.checar("M5g b: copia quebrada (a busca inteira no quadro de fundar): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- c) saque

func _tem_texto(m: Node, texto: String) -> bool:
	for n in m.objetos.get_children():
		if n is Label and n.text == texto:
			return true
	return false


## Castelo no nivel n: o saque so vira ouro no 24x24 (mesmo fora da area do nivel), uma vez,
## com o aviso e gravando; sair e voltar nao da em dobro; a saida seguinte soma so a dela.
func _saque_no(s: GDScript, n: int) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	_nivel_castelo(n)
	var c := _centro()
	var longe := c + Vector2i(LONGE, 0)
	var dentro := Fundacao.area_base(c).position + Vector2i.ONE  # no 24x24, fora do 14x14
	var p := []
	_pisar(m, longe)
	jogo.saque_saida = SAQUE
	var ouro: int = jogo.recursos.ouro
	if m.conferir_saque() != 0 or jogo.saque_saida != SAQUE:
		p.append("virou ouro fora da vila")
	_pisar(m, Fundacao.area(c).position)  # no anel do 26x26, fora do 24x24
	if m.conferir_saque() != 0 or jogo.saque_saida != SAQUE:
		p.append("virou ouro no anel, fora do 24x24")
	_pisar(m, dentro)
	var g: int = save.gravacoes
	var q: int = m.conferir_saque()
	if q != SAQUE or jogo.recursos.ouro != ouro + SAQUE or jogo.saque_saida != 0:
		p.append("nao virou ouro ao entrar (veio %d, ouro %d -> %d)" % [q, ouro, jogo.recursos.ouro])
	if save.gravacoes == g:
		p.append("nao gravou na hora")
	if not _tem_texto(m, m.TEXTO_SAQUE % SAQUE):
		p.append("sem o aviso +%d ouro" % SAQUE)
	m.conferir_saque()
	await r.process_frame
	_pisar(m, longe)
	await r.process_frame
	_pisar(m, dentro)
	await r.process_frame
	if jogo.recursos.ouro != ouro + SAQUE:
		p.append("ouro em dobro ao sair e voltar (%d)" % jogo.recursos.ouro)
	_pisar(m, longe)
	jogo.saque_saida = SAQUE_2
	await r.process_frame
	if jogo.saque_saida != SAQUE_2:
		p.append("o saque novo virou ouro fora da vila")
	_pisar(m, dentro)
	await r.process_frame
	if jogo.recursos.ouro != ouro + SAQUE + SAQUE_2 or jogo.saque_saida != 0:
		p.append("a saida seguinte nao somou so a dela (%d)" % jogo.recursos.ouro)
	_fechar(m)
	return p


func _saque() -> void:
	for n in [1, 2, 3, 4]:
		var p: Array = await _saque_no(null, n)
		r.checar("M5g c: castelo %d: o saque vira ouro no 24x24 da vila, uma vez, com o aviso, gravado; sem ouro em dobro ao sair e voltar" % n,
			p.is_empty(), str(p))
	var copias := [
		[CopiaMapa.copia(MUNDO, "\tif not Fundacao.area_base(Jogo.centro_vila).has_point(heroi.casa_de(heroi.pos_mapa)):",
			"\tif not dentro_da_area(heroi.casa_de(heroi.pos_mapa)):"), "nao virou ouro ao entrar", "so na area do nivel"],
		[CopiaMapa.copia(MUNDO, "\tvar qtd := Jogo.depositar_saque()\n",
			"\tvar qtd: int = Jogo.saque_saida\n\tJogo.adicionar(\"ouro\", qtd)\n"), "ouro em dobro", "o saque nao zera"],
		[CopiaMapa.copia(MUNDO, "\t\tSave.salvar_agora()  # o saque virou ouro: grava na hora\n", "\t\tpass\n"), "nao gravou na hora", "nao grava"],
		[CopiaMapa.copia(MUNDO, "\t\t_mostrar_ganho(heroi.position + Vector2(0, ALTURA_TEXTO_SAQUE), TEXTO_SAQUE % qtd)\n", "\t\tpass\n"),
			"sem o aviso", "sem aviso"],
	]
	for c in copias:
		var quebrou := false
		if c[0] != null:
			quebrou = (await _saque_no(c[0], 1)).any(func(x): return x.begins_with(c[1]))
		r.checar("M5g c: copia quebrada (%s): o teste REPROVA" % c[2], quebrou)


## Heroi dentro da vila pega moedas (bando com o script "bando"): viram ouro ja, sem esperar
## o quadro. "fora" (M5h2): o heroi longe da vila, as moedas ficam no saque. Problemas.
func _moeda_no(bando: GDScript, fora := false) -> Array:
	var m: Node = await _vila()
	if m == null:
		return ["nao fundou"]
	_pisar(m, _centro() + Vector2i(LONGE, 0) if fora else m.casa_de_nascer_na_vila())
	jogo.saque_saida = 0
	var ouro: int = jogo.recursos.ouro
	var b := Node.new()
	b.set_script(bando)
	b.name = "BandoDoTeste"
	m.add_child(b)
	b.mapa = m
	b.heroi = m.heroi
	b.soltar_moedas(m.heroi.pos_mapa, 2)
	for moeda in b.moedas:
		moeda.pos_mapa = m.heroi.pos_mapa
	b._pegar_moedas()
	var p := []
	var quanto: int = 2 * b.OURO_POR_MOEDA
	if fora:
		if jogo.saque_saida != quanto or jogo.recursos.ouro != ouro:
			p.append("moeda pega fora da vila nao ficou no saque (saque %d, ouro %d -> %d)" % [jogo.saque_saida, ouro, jogo.recursos.ouro])
	elif jogo.saque_saida != 0 or jogo.recursos.ouro != ouro + quanto:
		p.append("moeda pega dentro da vila nao virou ouro na hora (saque %d)" % jogo.saque_saida)
	var texto := "+%d ouro" % quanto
	var avisos := m.find_children("*", "Label", true, false).filter(func(l): return l.text == texto)
	if avisos.size() != 1:
		p.append("%d avisos \"%s\" (tem que ser 1)" % [avisos.size(), texto])
	_fechar(m)
	return p


func _moeda_dentro() -> void:
	var p: Array = await _moeda_no(load(GERADOR))
	r.checar("M5g c: moeda pega dentro da vila vira ouro na hora", p.is_empty(), str(p))
	var s := _copia(GERADOR, "\t\tif mapa.has_method(\"conferir_saque\") and mapa.conferir_saque() > 0:\n\t\t\treturn",
		"\t\tif false:\n\t\t\treturn")
	r.checar("M5g c: copia quebrada (a moeda so vira ouro no quadro seguinte): o teste REPROVA",
		s != null and not (await _moeda_no(s)).is_empty())
	# M5h2: fora da vila a moeda fica no saque, com 1 aviso "+N ouro" (o do bando)
	p = await _moeda_no(load(GERADOR), true)
	r.checar("M5h2: moeda pega fora da vila fica no saque (o ouro nao muda), com 1 aviso \"+N ouro\"", p.is_empty(), str(p))
	s = _copia(GERADOR, "\t\tn.text = \"+%d ouro\" % pegou\n", "\t\tn.text = \"\"\n")
	r.checar("M5h2: copia quebrada (o aviso do bando sem texto): o teste REPROVA",
		s != null and (await _moeda_no(s, true)).any(func(x): return "avisos" in x))
	# M5h2: dentro da vila so o aviso do mapa (o do bando nao vem junto)
	s = _copia(GERADOR, "\t\t\treturn  # mundo grande: pegou dentro da vila", "\t\t\tpass  # mundo grande: pegou dentro da vila")
	r.checar("M5h2: copia quebrada (dentro da vila o bando mostra o aviso tambem: dobrado): o teste REPROVA",
		s != null and (await _moeda_no(s)).any(func(x): return "avisos" in x))


## Antes de fundar o saque fica guardado onde o heroi estiver (como hoje). Problemas.
func _saque_antes_no(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(s)
	jogo.centro_vila = NASCIMENTO_2027  # o heroi fica "no 24x24" de uma vila que nao existe
	_pisar(m, NASCIMENTO_2027)
	jogo.saque_saida = SAQUE
	var ouro: int = jogo.recursos.ouro
	m.conferir_saque()
	await r.process_frame
	var p := []
	if jogo.saque_saida != SAQUE or jogo.recursos.ouro != ouro:
		p.append("antes de fundar o saque virou ouro")
	_fechar(m)
	return p


func _saque_antes_de_fundar() -> void:
	var p: Array = await _saque_antes_no(null)
	r.checar("M5g c: antes de fundar o saque fica guardado (como hoje)", p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\tif not Jogo.vila_fundada() or Jogo.saque_saida <= 0 or heroi == null",
		"\tif Jogo.saque_saida <= 0 or heroi == null")
	r.checar("M5g c: copia quebrada (o saque vira ouro sem vila): o teste REPROVA",
		s != null and not (await _saque_antes_no(s)).is_empty())


# ---------------------------------------------------------------- d) desmaio

## Desmaio pelo script "s": "fundar" com a vila; "dentro" com o heroi no 24x24 (o saque ja
## virou ouro). Confere a memoria, o texto e o save gravado ja no desmaio, e reabre como se o
## app fechasse no meio. Problemas.
func _desmaio_no(s: GDScript, fundar: bool, dentro: bool) -> Array:
	var m: Node
	if fundar:
		m = await _vila(s)
		if m == null:
			return ["nao fundou"]
	else:
		_partida_no_mundo()
		m = _abrir(s)
	var onde := NASCIMENTO_2027 + Vector2i(3, 0)
	if fundar:
		onde = Fundacao.area_base(_centro()).position + Vector2i(2, 2) if dentro else _centro() + Vector2i(LONGE, 0)
	_pisar(m, onde)
	jogo.guardar_posicao_heroi("mundo", onde, "baixo")
	jogo.heroi["vida"] = jogo.vida_maxima_heroi()
	jogo.saque_saida = SAQUE
	var ouro: int = jogo.recursos.ouro
	if dentro:
		m.conferir_saque()
	save.salvar_agora()  # como ao pegar moeda: o saque esta gravado antes do desmaio
	var p := []
	m.heroi._invencivel = 0.0
	m.heroi.receber_dano(jogo.vida_maxima_heroi() + 1)
	if m.tela_desmaio == null:
		_fechar(m)
		return ["nao desmaiou"]
	var texto: String = m.tela_desmaio.get_child(0).text
	var nascer: Vector2i = m.casa_de_nascer_na_vila()
	var pos: Dictionary = jogo.heroi.posicoes.get("mundo", {})
	var casa_pos := Vector2i(-1, -1) if pos.is_empty() else Vector2i(int(pos.casa[0]), int(pos.casa[1]))
	if not fundar:
		if texto != m.TEXTO_DESMAIO_MUNDO:
			p.append("antes de fundar o texto mudou (%s)" % texto)
		if jogo.saque_saida != SAQUE or casa_pos != onde:
			p.append("antes de fundar perdeu o saque ou o lugar (saque %d, casa %s)" % [jogo.saque_saida, casa_pos])
		_fechar(m)
		return p
	if texto != MapaRua.TEXTO_DESMAIO:
		p.append("com a vila o texto nao e o da rua (%s)" % texto)
	if jogo.saque_saida != 0:
		p.append("o saque nao se perdeu no desmaio")
	if dentro and jogo.recursos.ouro != ouro + SAQUE:
		p.append("o ouro ja guardado se perdeu")
	if casa_pos != nascer or int(jogo.heroi.vida) != jogo.vida_maxima_heroi() or jogo.modo_camera != "chao":
		p.append("nao acorda ao lado da torre com a vida cheia (casa %s, vida %d)" % [casa_pos, int(jogo.heroi.vida)])
	var arq = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	if not (arq is Dictionary) or int(arq.saque_saida) != 0:
		p.append("o save do desmaio ainda tem o saque")
	elif Vector2i(int(arq.heroi.posicoes.mundo.casa[0]), int(arq.heroi.posicoes.mundo.casa[1])) != nascer:
		p.append("o save do desmaio nao poe o heroi ao lado da torre")
	_fechar(m)
	# o app fechou no meio do desmaio: reabre pelo save
	save.carregar()
	m = _abrir()
	if jogo.saque_saida != 0 or m.heroi.casa_de(m.heroi.pos_mapa) != nascer:
		p.append("reabrir no meio devolveu o saque ou o lugar (saque %d)" % jogo.saque_saida)
	if dentro and jogo.recursos.ouro != ouro + SAQUE:
		p.append("reabrir no meio perdeu o ouro guardado")
	_fechar(m)
	return p


func _desmaio() -> void:
	var casos := [[false, false, "antes de fundar: mesmo lugar, com o saque e o texto de hoje"],
		[true, false, "com a vila, longe: perde o saque, acorda ao lado da torre, vida cheia, texto da rua, gravado antes de trocar a cena"],
		[true, true, "com a vila, dentro do 24x24: o ouro guardado fica, acorda ao lado da torre"]]
	for c in casos:
		var p: Array = await _desmaio_no(null, c[0], c[1])
		r.checar("M5g d: desmaio %s" % c[2], p.is_empty(), str(p))
	var fonte_mundo := CopiaMapa.fonte_toda(MUNDO)
	var fonte_telas := FileAccess.get_file_as_string("res://autoload/telas.gd")
	r.checar("M5g d: o mundo pede \"desmaio_vila\" ao Telas com a vila, e o Telas acorda ao lado da torre e grava",
		"Telas.ir_para(NOME_MUNDO, \"desmaio_vila\" if Jogo.vila_fundada() else \"desmaio_mundo\")" in fonte_mundo
		and "\telif entrada == \"desmaio_vila\":\n\t\tJogo.acordar_na_vila()\n\t\tSave.salvar_agora()" in fonte_telas)
	var copias := [
		[CopiaMapa.copia(MUNDO, "\tif Jogo.vila_fundada():\n\t\tJogo.acordar_na_vila()  # antes de trocar a cena (o Telas faz de novo, igual)\n\t\tSave.salvar_agora()",
			"\tpass"), true, "o save do desmaio ainda tem o saque", "so o Telas grava, depois do desmaio"],
		[CopiaMapa.copia(MUNDO, "\treturn MapaRua.TEXTO_DESMAIO if Jogo.vila_fundada() else TEXTO_DESMAIO_MUNDO",
			"\treturn TEXTO_DESMAIO_MUNDO"), true, "com a vila o texto", "o texto de antes de fundar"],
		[CopiaMapa.copia(MUNDO, "\tif Jogo.vila_fundada():\n\t\tJogo.acordar_na_vila()", "\tif true:\n\t\tJogo.acordar_na_vila()"),
			false, "antes de fundar perdeu", "perde o saque tambem antes de fundar"],
	]
	for c in copias:
		var quebrou := false
		if c[0] != null:
			quebrou = (await _desmaio_no(c[0], c[1], false)).any(func(x): return x.begins_with(c[2]))
		r.checar("M5g d: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- e) goblins

## Com a corrupcao forte posta a mao no 26x26 da vila (so neste teste; fundar exige que nao
## haja), o bando "bando" e o mapa "s": nenhuma casa de nascer dentro, nem o bando de abertura
## ao reabrir; um goblin pode estar la dentro (seguindo o heroi). Problemas.
func _goblins_no(bando: GDScript, s: GDScript) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	var c := _centro()
	var area := Fundacao.area(c)
	var antes: PackedByteArray = m.mundo.nivel.duplicate()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			m.mundo.nivel[m.mundo.indice(Vector2i(x, y))] = 2
	_pisar(m, c + Vector2i(0, 4))
	var b := Node.new()
	b.set_script(bando)
	b.name = "BandoDoTeste"
	m.add_child(b)
	b.mapa = m
	b.heroi = m.heroi
	var p := []
	var achou := 0
	var dentro := 0
	for i in 200:
		var k: Vector2i = b._casa_para_nascer()
		if k.x >= 0:
			achou += 1
			if area.has_point(k):
				dentro += 1
	if dentro > 0:
		p.append("goblin nasce dentro da vila (%d de %d)" % [dentro, achou])
	m.goblins.limpar()
	var g: Node2D = m.goblins.nascer(c + Vector2i(3, 6))
	if g == null:
		p.append("goblin nao pode estar dentro da vila")
	jogo.guardar_posicao_heroi("mundo", c + Vector2i(0, 4), "baixo")
	save.salvar_agora()
	_fechar(m)
	save.carregar()
	m = _abrir(s)
	for v in m.goblins.vivos():
		if area.has_point(Vector2i(v.pos_mapa.round())):
			p.append("o bando de abertura nasceu dentro da vila")
			break
	m.mundo.nivel = antes  # os dados sao do Telas: voltam como estavam
	_fechar(m)
	return p


func _goblins_fora_da_vila() -> void:
	var p: Array = await _goblins_no(load(GERADOR), null)
	r.checar("M5g e: goblin nao nasce no 26x26 da vila (nem o bando de abertura), mas pode estar la dentro", p.is_empty(), str(p))
	var sem_regra := _copia(GERADOR, "\t\tif mapa.has_method(\"nascer_proibido\") and mapa.nascer_proibido(c):\n\t\t\tcontinue",
		"\t\tpass")
	r.checar("M5g e: copia quebrada (o bando nao pergunta ao mapa): o teste REPROVA",
		sem_regra != null and (await _goblins_no(sem_regra, null)).any(func(x): return x.begins_with("goblin nasce dentro")))
	var mapa_sem := CopiaMapa.copia(MUNDO, "\treturn Jogo.vila_fundada() and Fundacao.area(Jogo.centro_vila).has_point(casa)",
		"\treturn false")
	var quebrou := false
	if mapa_sem != null:
		var q: Array = await _goblins_no(load(GERADOR), mapa_sem)
		quebrou = q.any(func(x): return x.begins_with("goblin nasce dentro") or x.begins_with("o bando de abertura"))
	r.checar("M5g e: copia quebrada (o mapa deixa nascer na vila): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- f) chave desligada

## Rua pelo script "s" com a chave desligada: o bando nasce e o desmaio e o de hoje. Problemas.
func _rua_no(s: GDScript) -> Array:
	jogo.mundo_grande = false
	jogo.novo_jogo()
	var rua: Node = load(CENA_RUA).instantiate()
	if s != null:
		rua.set_script(s)
	r.root.add_child(rua)
	var p := []
	if rua.goblins.vivos().is_empty():
		p.append("rua sem goblins")
	if rua.texto_desmaio() != MapaRua.TEXTO_DESMAIO:
		p.append("o desmaio da rua mudou")
	_fechar(rua)
	return p


func _chave_desligada() -> void:
	jogo.mundo_grande = false
	jogo.novo_jogo()
	var p := _rua_no(null)
	if save.VERSAO != 10:
		p.append("save v%d" % save.VERSAO)
	if r.root.get_node("Telas").existe(jogo.CENA_MUNDO):
		p.append("a cena do mundo existe com a chave desligada")
	jogo.cena_atual = "rua"
	jogo.saque_saida = SAQUE_2
	var ouro: int = jogo.recursos.ouro
	jogo.entrar_pela_ponte("base")
	if jogo.recursos.ouro != ouro + SAQUE_2 or jogo.saque_saida != 0:
		p.append("a ponte nao levou o saque para o ouro")
	jogo.cena_atual = "rua"
	jogo.saque_saida = SAQUE_2
	jogo.voltar_desmaiado()
	if jogo.cena_atual != "base" or jogo.saque_saida != 0:
		p.append("o desmaio da rua nao volta para a base")
	r.checar("M5g f: chave desligada: save v10, sem a cena do mundo, a rua como antes (bando, desmaio, saque pela ponte)",
		p.is_empty(), str(p))
	var s := CopiaMapa.copia(RUA, "", "", [["func nome_cena() -> String:",
		"func nascer_proibido(_c: Vector2i) -> bool:\n\treturn true\n\n\nfunc nome_cena() -> String:"]])
	r.checar("M5g f: copia quebrada (a rua proibe nascer como a vila): o teste REPROVA",
		s != null and _rua_no(s).has("rua sem goblins"))
