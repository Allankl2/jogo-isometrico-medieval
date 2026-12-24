extends RefCounted
## Arvores e pedras novas (lote 3): arte de cima de assets/natureza/topdown (arte recebida
## pronta), 2 variacoes de cada pela semente, os mesmos lugares de antes, a copa grande
## ficando meio transparente pela regra do C3, o toque achando a casa certa e o tempo de
## quadro da base em cada nivel do castelo.

const T0 := 1_950_000_000
const PASTA := "res://assets/natureza/topdown/"
## Casas das 21 arvores e pedras da base (main 42d9357, antes da arte nova): sha256 da lista
## "x,y,nome" em ordem. A arte nova nao pode mudar nenhum lugar (Jogo.removidos guarda casas).
const DIGITAL_LUGARES := "ea88dbaef0a943444d4f8e22f9bfabbc1522b2a321764c8b69b74cdfdf98d7fd"
const QTD_LUGARES := 21
const TETO_QUADRO_MS := 16.6  ## 60 FPS
const TETO_FRENTE_MS := 1.0   ## atualizar_na_frente por quadro (no PC)

var r
var jogo: Node
var mapa: Node2D
var save: Node
var _guardado: Dictionary
var _originais: Array
var _relogio_antes := -1


func rodar(executor, j: Node, m: Node2D, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	_guardado = jogo.exportar_estado()
	_originais = jogo.construcoes
	_relogio_antes = jogo.relogio_teste
	jogo.relogio_teste = T0
	await _arte_e_lugares()
	_variacao_da_rua()
	await _copa_cobre()
	await _toque_na_copa()
	await _tempo_por_nivel()
	jogo.relogio_teste = _relogio_antes
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

func _abrir_base(s: GDScript = null) -> Node:
	var b: Node = load("res://base/base.tscn").instantiate()
	if s != null:
		b.set_script(s)
	r.root.add_child(b)
	await r.process_frame
	return b


func _fechar_base(b: Node) -> void:
	r.root.remove_child(b)
	b.free()


func _copia(caminho: String, trocas: Array) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	for t in trocas:
		if fonte.count(t[0]) != 1:
			return null
		fonte = fonte.replace(t[0], t[1])
	var s := GDScript.new()
	s.source_code = fonte
	return s if s.reload() == OK else null


func _jogo_novo(nivel := 1) -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var c: Dictionary = jogo.castelo()
	c["nivel"] = nivel
	c.fim_obra = T0 - 1
	jogo.cena_atual = "base"
	jogo.modo_camera = "chao"


## [quantos, sha256 de "x,y,nome" em ordem] da natureza da base b.
func _lugares(b: Node) -> Array:
	var l := []
	for k in b.ocupacao:
		var o = b.ocupacao[k]
		if o.get_meta("nome", "") in b.NATUREZA:
			l.append("%d,%d,%s" % [k.x, k.y, o.get_meta("nome")])
	l.sort()
	return [l.size(), ";".join(l).sha256_text()]


func _natureza(b: Node) -> Array:
	return b.objetos.get_children().filter(func(n): return n is Sprite2D and n.get_meta("nome", "") in b.NATUREZA)


# ---------------------------------------------------------------- arte, lugares e variacao

func _arte_e_lugares() -> void:
	_jogo_novo()
	var b := await _abrir_base()
	var erros := []
	var usadas := {}
	for n in _natureza(b):
		var arvore: bool = n.get_meta("nome") == "Árvore"
		var lista: Array = b.TEX_ARVORE if arvore else b.TEX_PEDRA
		var casa: Vector2i = n.get_meta("casa")
		var esperada: Texture2D = lista[b.variacao_objeto(b.SEMENTE_BASE, casa, lista.size())]
		var pe: Vector2 = b.PE_ARVORE if arvore else b.PE_PEDRA
		usadas[n.texture.resource_path] = true
		if n.texture != esperada or not n.texture.resource_path.begins_with(PASTA) or n.centered or n.offset != -pe \
				or n.global_position != b.centro_da_casa(casa):
			erros.append([casa, n.texture.resource_path, n.offset])
	r.checar("lote 3: cada arvore e pedra da base usa a arte nova (pasta topdown), a variacao da semente e o pe no meio da casa",
		erros.is_empty(), str(erros.slice(0, 3)))
	r.checar("lote 3: na base aparecem as 2 variacoes da arvore e as 2 da pedra", usadas.size() == 4, str(usadas.keys()))
	var tam := {}
	for t in b.TEX_ARVORE + b.TEX_PEDRA:
		tam[t.resource_path] = t.get_size()
	r.checar("lote 3: tamanhos da arte: arvore 128x128 (pe 64,120), pedra 64x64 (pe 32,56)",
		b.TEX_ARVORE.all(func(t): return t.get_size() == Vector2(128, 128)) and b.TEX_PEDRA.all(func(t): return t.get_size() == Vector2(64, 64))
		and b.PE_ARVORE == Vector2(64, 120) and b.PE_PEDRA == Vector2(32, 56), str(tam))
	var l := _lugares(b)
	r.checar("lote 3: as arvores e pedras nascem nas mesmas %d casas de antes da arte nova (os saves e os removidos continuam valendo)" % QTD_LUGARES,
		l[0] == QTD_LUGARES and l[1] == DIGITAL_LUGARES, str(l))
	var antes := {}
	for n in _natureza(b):
		antes[n.get_meta("casa")] = n.texture
	_fechar_base(b)
	b = await _abrir_base()
	var igual := true
	for n in _natureza(b):
		igual = igual and antes.get(n.get_meta("casa")) == n.texture
	r.checar("lote 3: abrir de novo: cada casa com a mesma variacao", igual)
	_fechar_base(b)
	# copia quebrada: a variacao pelo sorteio da base (muda os lugares de todas)
	var s := _copia("res://base/mapa_base.gd", [["texs[variacao_objeto(SEMENTE_BASE, casa, texs.size())]", "texs[_rng.randi() % texs.size()]"]])
	var lq := [0, ""]
	if s != null:
		var b2 := await _abrir_base(s)
		lq = _lugares(b2)
		_fechar_base(b2)
	r.checar("lote 3: copia quebrada (variacao pelo sorteio): os lugares mudariam, o teste REPROVA", s != null and lq[1] != DIGITAL_LUGARES)
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais


func _variacao_da_rua() -> void:
	var MapaRua: GDScript = load("res://rua/mapa_rua.gd")
	var casas := []
	for i in 40:
		casas.append(Vector2i(i * 3, i * 7 % 50))
	var a := casas.map(func(k): return MapaRua.variacao_objeto(777, k, 2))
	var b := casas.map(func(k): return MapaRua.variacao_objeto(778, k, 2))
	var c := casas.map(func(k): return MapaRua.variacao_objeto(777, k, 2))
	r.checar("lote 3: na rua a variacao sai da semente: a mesma semente da o mesmo desenho, outra semente muda",
		a == c and a != b and 0 in a and 1 in a)
	var erros := []
	for nivel in 3:
		for t in MapaRua.TEX_ARVORE[nivel]:
			if t.get_size() != Vector2(128, 128) or not t.resource_path.begins_with(PASTA):
				erros.append(t.resource_path)
		for t in MapaRua.TEX_PEDRA[nivel]:
			if t.get_size() != Vector2(64, 64) or not t.resource_path.begins_with(PASTA):
				erros.append(t.resource_path)
	r.checar("lote 3: rua: arvore seca nos niveis 0 e 1, roxa no 2; pedra nos 0 e 1, cristal roxo no 2 (2 variacoes, arte nova)",
		erros.is_empty() and "arvore_roxa" in MapaRua.TEX_ARVORE[2][0].resource_path
		and "cristal_roxo" in MapaRua.TEX_PEDRA[2][1].resource_path and "arvore_seca" in MapaRua.TEX_ARVORE[0][1].resource_path,
		str(erros))


# ---------------------------------------------------------------- copa grande

## Uma arvore da base b com as 2 casas de cima livres (para por um desenho atras da copa).
func _arvore_com_espaco(b: Node) -> Sprite2D:
	for n in _natureza(b):
		if n.get_meta("nome") != "Árvore":
			continue
		var k: Vector2i = n.get_meta("casa")
		if not b.ocupacao.has(k - Vector2i(0, 1)) and not b.ocupacao.has(k - Vector2i(0, 2)):
			return n
	return null


func _copa_cobre() -> void:
	_jogo_novo()
	var b := await _abrir_base()
	var arv := _arvore_com_espaco(b)
	var k: Vector2i = arv.get_meta("casa") if arv else Vector2i.ZERO
	# um desenho pequeno (a pedra) duas casas acima do pe da arvore: so a copa chega la
	var d := Sprite2D.new()
	d.texture = b.TEX_PEDRA[0]
	d.centered = false
	d.offset = -b.PE_PEDRA
	d.scale = Vector2(0.5, 0.5)
	d.position = b.centro_da_casa(k - Vector2i(0, 2))
	b.objetos.add_child(d)
	var cobre: bool = arv != null and arv in b.objetos_cobrindo([d])
	r.checar("lote 3: algo duas casas atras da arvore (a copa tem ~92 px): a arvore cobre e fica meio transparente pela regra do C3",
		cobre, str(k))
	d.position = b.centro_da_casa(k + Vector2i(0, 1))
	r.checar("lote 3: na frente da arvore (uma casa abaixo): a arvore nao cobre", arv != null and not arv in b.objetos_cobrindo([d]))
	b.objetos.remove_child(d)
	d.free()
	_fechar_base(b)
	# copia quebrada: o pe da arte antiga (desenho pequeno, -24 px)
	var s := _copia("res://base/mapa_base.gd", [["_espalhar(TEX_ARVORE, -PE_ARVORE,", "_espalhar(TEX_ARVORE, Vector2(-32, -24),"]])
	var cobre_q := true
	if s != null:
		var b2 := await _abrir_base(s)
		var a2: Sprite2D = null
		for n in _natureza(b2):
			if n.get_meta("casa") == k:
				a2 = n
		var d2 := Sprite2D.new()
		d2.texture = b2.TEX_PEDRA[0]
		d2.centered = false
		d2.offset = -b2.PE_PEDRA
		d2.scale = Vector2(0.5, 0.5)
		d2.position = b2.centro_da_casa(k - Vector2i(0, 2))
		b2.objetos.add_child(d2)
		cobre_q = a2 != null and a2 in b2.objetos_cobrindo([d2])
		_fechar_base(b2)
	r.checar("lote 3: copia quebrada (a arvore com o pe errado, descida 96 px): nao cobriria, o teste REPROVA", s != null and not cobre_q)
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais


# ---------------------------------------------------------------- toque na copa

## Um ponto pintado da copa da arvore dentro da casa alvo (Vector2.ZERO se nao achou).
func _ponto_da_copa(b: Node, arv: Sprite2D, alvo: Vector2i) -> Vector2:
	var c: Vector2 = b.centro_da_casa(alvo)
	for oy in range(-14, 15, 2):
		for ox in range(-14, 15, 2):
			var p := c + Vector2(ox, oy)
			var l := arv.to_local(p)
			if b.casa_da_posicao(p) == alvo and arv.get_rect().has_point(l) and arv.is_pixel_opaque(l):
				return p
	return Vector2.ZERO


func _toque_na_copa() -> void:
	_jogo_novo()
	var b := await _abrir_base()
	var arv := _arvore_com_espaco(b)
	var k: Vector2i = arv.get_meta("casa")
	var de_cima := k - Vector2i(0, 1)
	var p1 := _ponto_da_copa(b, arv, de_cima)
	r.checar("lote 3: tocar na copa em cima de uma casa vazia: seleciona a casa da arvore",
		p1 != Vector2.ZERO and b.casa_tocada(p1) == k, "%s %s" % [p1, b.casa_tocada(p1)])
	# uma pedra na casa de cima, escondida atras da copa: o toque acha a pedra, nao a arvore
	var pedra: Sprite2D = b._criar_objeto(b.TEX_PEDRA[0], -b.PE_PEDRA, "Pedra", de_cima, "PedraTesteCopa")
	var p2 := _ponto_da_copa(b, arv, de_cima)
	r.checar("lote 3: pedra na casa atras da copa: tocar na copa em cima dela acha a pedra (a casa de tras)",
		p2 != Vector2.ZERO and b.casa_tocada(p2) == de_cima and b.ocupacao.get(b.casa_tocada(p2)) == pedra)
	# copia quebrada: o desenho ganha da dona da casa
	var s := _copia("res://mundo/mapa_iso.gd", [["	if dono != null:\n		return chao_casa\n	if desenhado == null:", "	if desenhado == null:"]])
	var errou := false
	if s != null:
		errou = s.casa_do_toque(de_cima, pedra, arv) != de_cima
	_fechar_base(b)
	r.checar("lote 3: copia quebrada (o desenho ganha da dona): tocaria na arvore, o teste REPROVA", s != null and errou)
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais


# ---------------------------------------------------------------- tempo de quadro

func _tempo_por_nivel() -> void:
	for nivel in [1, 2, 3, 4]:
		_jogo_novo(nivel)
		var b := await _abrir_base()
		await r.process_frame
		var quadros := []
		var frente := 0.0
		var t := Time.get_ticks_usec()
		for i in 120:
			await r.process_frame
			var agora := Time.get_ticks_usec()
			quadros.append((agora - t) / 1000.0)
			var f0 := Time.get_ticks_usec()
			b.atualizar_na_frente()
			frente += (Time.get_ticks_usec() - f0) / 1000.0
			t = Time.get_ticks_usec()
		quadros.sort()
		var media := 0.0
		for q in quadros:
			media += q
		media /= quadros.size()
		var mediana: float = quadros[quadros.size() / 2]
		r.checar("lote 3: base do castelo %d com a arte nova: quadro medio %.2f ms (mediana %.2f; 60 FPS = %.1f), transparencia %.3f ms por quadro" % [nivel, media, mediana, TETO_QUADRO_MS, frente / 120.0],
			mediana < TETO_QUADRO_MS and frente / 120.0 < TETO_FRENTE_MS)
		_fechar_base(b)
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
