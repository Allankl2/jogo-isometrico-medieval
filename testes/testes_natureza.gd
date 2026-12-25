extends RefCounted
## Arvores e pedras novas (lote 3): arte de cima de assets/natureza/topdown (arte recebida
## pronta), 2 variacoes de cada pela semente, os mesmos lugares de antes, a copa grande
## ficando meio transparente pela regra do C3, o toque achando a casa certa e o tempo de
## quadro da base em cada nivel do castelo.

const CopiaMapa := preload("res://testes/copia_mapa.gd")  ## M5f2: copias da base pela cadeia (camada da vila)
const T0 := 1_950_000_000
const PASTA := "res://assets/natureza/topdown/"
## Casas das 21 arvores e pedras da base (main 42d9357, antes da arte nova): sha256 da lista
## "x,y,nome" em ordem. A arte nova nao pode mudar nenhum lugar (Jogo.removidos guarda casas).
const DIGITAL_LUGARES := "ea88dbaef0a943444d4f8e22f9bfabbc1522b2a321764c8b69b74cdfdf98d7fd"
const QTD_LUGARES := 21
const TETO_QUADRO_MS := 16.6  ## 60 FPS
const TETO_FRENTE_MS := 1.0   ## atualizar_na_frente por quadro (no PC)
## sha256 dos 10 PNGs da arte recebida pronta (iguais aos do commit 274b1f8): so copiar,
## nunca gerar de novo nem mexer.
const SHA_PNGS := {
	"arvore/arvore_1.png": "b2dc276fa7ebcfe9ab07963ff972b310f2edd048f8a291413b506f7bad57c6ea",
	"arvore/arvore_2.png": "4549ce9893077e2f64f6aa14a72e920a0c3d224d06997a6a46cdca43d89ddd57",
	"arvore_roxa/arvore_roxa_1.png": "d74c95a9a3b3108d1c73282bb8858a74b964667ea9a835a8f4f16e8965a680a9",
	"arvore_roxa/arvore_roxa_2.png": "62656a7703ab0f1a684baff333246c94e0d4097de597955ea72f900578b9aa95",
	"arvore_seca/arvore_seca_1.png": "d6b85962a6d303009accabec9cacffe0d32b227bf656f066c5de2a68850bcad8",
	"arvore_seca/arvore_seca_2.png": "288df03384c29d1082b23aad5418df312c7b27d6bfdb17d9bb4ddaa71bf694f3",
	"cristal_roxo/cristal_roxo_1.png": "f7da52707f6e81a4f73fceb9bb4808041d360234cc63caa44438af73b6468ca4",
	"cristal_roxo/cristal_roxo_2.png": "9a0448ad624f2e7782f8ea2cb032ca343e5be13991f2379f9fcfcb86aaf8a78e",
	"pedra/pedra_1.png": "0b234258f577bc09a90fa12ffb370bea7ed91527966e538e4e78589abf4f54c5",
	"pedra/pedra_2.png": "d3ab8bf4b7b72a24ab504e6eebb92e81796c8ec2ba930c05e58ecf53fb486f62",
}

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
	_arquivos()
	await _arte_e_lugares()
	_variacao_da_rua()
	await _copa_cobre()
	await _memoria_limpa()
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
	if caminho == CopiaMapa.BASE:
		return CopiaMapa.copia_trocas(caminho, trocas)  # parte das regras mora na camada da vila (M5f2)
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

## Pedidos do qa: o sha256 dos 10 PNGs e o nome certo do arquivo de cada textura da base.
func _arquivos() -> void:
	var erros := []
	for nome in SHA_PNGS:
		var bytes := FileAccess.get_file_as_bytes(PASTA + nome)
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(bytes)
		var h := ctx.finish().hex_encode()
		if h != SHA_PNGS[nome]:
			erros.append([nome, h.substr(0, 12)])
	r.checar("lote 4: os 10 PNGs da natureza sao os recebidos (sha256 igual)", erros.is_empty(), str(erros))
	var MapaBase: GDScript = load("res://base/mapa_base.gd")
	var nomes: Array = (MapaBase.TEX_ARVORE + MapaBase.TEX_PEDRA).map(func(t): return t.resource_path)
	r.checar("lote 4: base: arvore_1, arvore_2, pedra_1 e pedra_2 (nome certo de cada arquivo)",
		nomes == [PASTA + "arvore/arvore_1.png", PASTA + "arvore/arvore_2.png", PASTA + "pedra/pedra_1.png", PASTA + "pedra/pedra_2.png"],
		str(nomes))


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


## A memoria de quem clareou e limpa: a arvore clareia com o heroi atras, ele sai do
## retangulo do desenho, volta so na borda sem cobrir pixel pintado, e ela fica normal.
## [validade, alfa depois de clarear, alfa ao sair, alfa na borda]
func _ida_e_volta(b: Node) -> Array:
	var arv := _arvore_com_espaco(b)
	if arv == null:
		return [false, 1.0, 1.0, 1.0]
	var k: Vector2i = arv.get_meta("casa")
	var h: Node2D = b.heroi
	var por := func(p: Vector2) -> void:
		h.pos_mapa = p
		h.position = h.mundo_de(p)
	por.call(Vector2(k - Vector2i(0, 2)))
	b.atualizar_na_frente()
	var a1: float = arv.modulate.a
	por.call(Vector2(k + Vector2i(0, 4)))
	b.atualizar_na_frente()
	var a2: float = arv.modulate.a
	# uma casa na borda: atras da arvore, dentro do retangulo, sem cobrir pixel pintado
	var borda := Vector2(-99, -99)
	for dy in [1.0, 1.5, 2.0, 2.5, 3.0]:
		for dx in [-1.75, 1.75, -1.5, 1.5, -1.25, 1.25, -1.0, 1.0]:
			if borda.x > -99:
				break
			por.call(Vector2(k) + Vector2(dx, -dy))
			var dentro := false
			for p in b.pontos_do_desenho(h.sprite, {}):
				if arv.get_rect().has_point(arv.to_local(p)):
					dentro = true
			var guardados: Dictionary = b._clareados.duplicate()
			b._clareados.clear()  # a procura olha so o pixel pintado, sem a memoria
			var cobre: bool = arv in b.objetos_cobrindo([h.sprite])
			b._clareados = guardados
			if dentro and h.global_position.y < arv.global_position.y and not cobre:
				borda = Vector2(k) + Vector2(dx, -dy)
	if borda.x <= -99:
		return [false, a1, a2, 1.0]
	por.call(borda)
	b.atualizar_na_frente()
	return [true, a1, a2, arv.modulate.a]


func _memoria_limpa() -> void:
	var resultados := []
	var sem_limpar := _copia("res://base/mapa_base.gd", [["## Meio da area do castelo: a camera da torre",
		"func atualizar_na_frente() -> void:\n\tvar antigos := _clareados.duplicate()\n\tsuper()\n\tfor n in antigos:\n\t\t_clareados[n] = true\n\n\n## Meio da area do castelo: a camera da torre"]])
	for s in [null, sem_limpar]:
		_jogo_novo()
		var b := await _abrir_base(s)
		resultados.append(_ida_e_volta(b))
		_fechar_base(b)
	var c: Array = resultados[0]
	r.checar("lote 4 (memoria): achei uma borda atras da arvore, dentro do desenho e sem cobrir pixel (teste valido)", c[0], str(c))
	r.checar("lote 4 (memoria): heroi atras clareia, sai do desenho e volta ao normal, volta so na borda sem cobrir: fica normal",
		is_equal_approx(c[1], mapa.ALFA_NA_FRENTE) and is_equal_approx(c[2], 1.0) and is_equal_approx(c[3], 1.0), str(c))
	var q: Array = resultados[1] if resultados.size() > 1 else [false, 1.0, 1.0, 1.0]
	r.checar("lote 4 (memoria): copia quebrada (a memoria nunca e limpa): a copa clarearia na borda, o teste REPROVA",
		sem_limpar != null and q[0] and not is_equal_approx(q[3], 1.0), str(q))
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


# ---------------------------------------------------------------- na rua de verdade (lote 4)

## Roda com a rua aberta (depois dos testes da rua): o pe da arte, a arvore do nivel 1 e a
## copa que clareia com um goblin vivo atras dela.
func rua(executor, j: Node, rua_aberta: Node) -> void:
	r = executor
	jogo = j
	_pe_na_rua(rua_aberta)
	await _goblin_atras_da_copa(rua_aberta)
	_sem_piscar(rua_aberta)


func _pe_na_rua(m: Node) -> void:
	var erros := []
	var por_nivel := {0: 0, 1: 0, 2: 0}
	var nivel_1_ok := true
	for n in m.objetos.get_children():
		if not (n is Sprite2D and n.has_meta("casa")):
			continue
		var casa: Vector2i = n.get_meta("casa")
		var arvore: bool = n.name.begins_with("Arvore")
		var nivel: int = m.nivel_em(casa)
		var lista: Array = m.TEX_ARVORE[nivel] if arvore else m.TEX_PEDRA[nivel]
		var pe: Vector2 = m.PE_ARVORE if arvore else m.PE_PEDRA
		if n.texture != lista[m.variacao_objeto(m.semente, casa, 2)] or n.centered or n.offset != -pe \
				or n.global_position != m.centro_da_casa(casa):
			erros.append([casa, n.texture.resource_path.get_file(), n.offset])
		if arvore:
			por_nivel[nivel] += 1
			if nivel == 1 and not n.texture.resource_path.get_file().begins_with("arvore_seca_"):
				nivel_1_ok = false
	r.checar("lote 4: rua: cada arvore e pedra com o pe no meio da casa (centered false, offset = -pe) e o desenho do nivel e da semente",
		erros.is_empty(), str(erros.slice(0, 3)))
	r.checar("lote 4: rua: ha arvore do nivel 1 montada e ela e a arvore seca (%d no nivel 0, %d no 1, %d no 2)" % [por_nivel[0], por_nivel[1], por_nivel[2]],
		por_nivel[1] > 0 and nivel_1_ok)


## Uma arvore da rua com a casa de cima livre para um goblin e longe do heroi.
func _arvore_para_goblin(m: Node) -> Sprite2D:
	for n in m.objetos.get_children():
		if not (n is Sprite2D and n.name.begins_with("Arvore") and n.has_meta("casa")):
			continue
		var k: Vector2i = n.get_meta("casa")
		if m.pode_andar(k - Vector2i(0, 1)) and m.pode_andar(k + Vector2i(0, 3)) \
				and Vector2(k).distance_to(m.heroi.pos_mapa) > 8.0 and not n in m.objetos_na_frente_do_heroi():
			return n
	return null


func _goblin_atras_da_copa(m: Node) -> void:
	var arv := _arvore_para_goblin(m)
	r.checar("lote 4: achei uma arvore da rua longe do heroi com a casa de tras livre (teste valido)", arv != null)
	if arv == null:
		return
	var k: Vector2i = arv.get_meta("casa")
	var g: Node2D = load("res://inimigos/goblin.tscn").instantiate()
	g.name = "GoblinTesteCopa"
	m.objetos.add_child(g)
	g.configurar(m, m.heroi, m.goblins, k - Vector2i(0, 1), 0.0)
	g.set_process(false)  # parado atras da arvore (a IA nao entra no teste)
	m.atualizar_na_frente()
	r.checar("lote 4: goblin 1 casa atras da arvore, heroi longe: a copa fica meio transparente",
		g in m.goblins.vivos() and is_equal_approx(arv.modulate.a, m.ALFA_NA_FRENTE), str(arv.modulate.a))
	# copia quebrada: a rua sem a lista dela (so o heroi)
	# M5f1: a lista dos goblins mora em combate/luta_no_mapa.gd (a rua herda)
	var copia := preload("res://testes/copia_mapa.gd").copia("res://rua/mapa_rua.gd",
		"	var lista := super.desenhos_cobertos()\n	if goblins != null:", "	var lista := super.desenhos_cobertos()\n	if false:")
	var clareia := true
	if copia != null:
		var falsa: Node2D = copia.new()
		falsa.heroi = m.heroi
		falsa.goblins = m.goblins
		falsa.objetos = m.objetos
		clareia = arv in falsa.objetos_cobrindo(falsa.desenhos_cobertos())
		falsa.free()
	r.checar("lote 4: copia quebrada (a rua so olha o heroi): a copa nao clarearia, o teste REPROVA", copia != null and not clareia)
	# sai de tras: volta ao normal
	g.pos_mapa = Vector2(k + Vector2i(0, 3))
	g.position = m.mundo_de(g.pos_mapa)
	m.atualizar_na_frente()
	r.checar("lote 4: o goblin sai de tras da arvore: a copa volta ao normal", is_equal_approx(arv.modulate.a, 1.0), str(arv.modulate.a))
	g.pos_mapa = Vector2(k - Vector2i(0, 1))
	g.position = m.mundo_de(g.pos_mapa)
	m.atualizar_na_frente()
	var de_novo: bool = is_equal_approx(arv.modulate.a, m.ALFA_NA_FRENTE)
	g.morrer()
	m.atualizar_na_frente()
	r.checar("lote 4: o goblin volta para tras e morre ali: a copa clareia e, com ele morto, volta ao normal",
		de_novo and is_equal_approx(arv.modulate.a, 1.0), str(arv.modulate.a))
	m.objetos.remove_child(g)
	g.free()
	m.atualizar_na_frente()


## Correcao do piscar (qa): um corpo que atravessa atras da arvore em passos de 1/30 s faz a
## copa trocar no maximo 2 vezes (clareia ao entrar, volta ao sair). Devolve as trocas.
func _atravessar(m: Node, arv: Sprite2D, mover: Callable, sem_memoria := false) -> int:
	var k: Vector2i = arv.get_meta("casa")
	var trocas := 0
	m.atualizar_na_frente()
	var antes: float = arv.modulate.a
	var passos := 180  # 6 s a 1 casa por segundo, 1/30 s por passo
	for i in passos + 1:
		var x: float = k.x - 3.0 + 6.0 * i / passos
		mover.call(Vector2(x, k.y - 1))
		if sem_memoria:
			m._clareados.clear()  # o jeito de antes: sem lembrar quem clareou
		m.atualizar_na_frente()
		if not is_equal_approx(arv.modulate.a, antes):
			trocas += 1
			antes = arv.modulate.a
	return trocas


func _sem_piscar(m: Node) -> void:
	var arv := _arvore_para_goblin(m)
	if arv == null:
		r.checar("lote 4 (piscar): achei arvore para atravessar atras (teste valido)", false)
		return
	var k: Vector2i = arv.get_meta("casa")
	var g: Node2D = load("res://inimigos/goblin.tscn").instantiate()
	g.name = "GoblinTestePiscar"
	m.objetos.add_child(g)
	g.configurar(m, m.heroi, m.goblins, k + Vector2i(0, 4), 0.0)
	g.set_process(false)
	var anda_goblin := func(p: Vector2) -> void:
		g.pos_mapa = p
		g.position = m.mundo_de(p)
	var t_goblin := _atravessar(m, arv, anda_goblin)
	var t_goblin_antes := _atravessar(m, arv, anda_goblin, true)
	anda_goblin.call(Vector2(k + Vector2i(0, 4)))
	m.objetos.remove_child(g)
	g.free()
	var h: Node2D = m.heroi
	var pos_antes: Vector2 = h.pos_mapa
	var anda_heroi := func(p: Vector2) -> void:
		h.pos_mapa = p
		h.position = h.mundo_de(p)
	var t_heroi := _atravessar(m, arv, anda_heroi)
	var t_heroi_antes := _atravessar(m, arv, anda_heroi, true)
	anda_heroi.call(pos_antes)
	m.atualizar_na_frente()
	r.checar("lote 4 (piscar): goblin atravessa atras da arvore em passos de 1/30 s: a copa troca no maximo 2 vezes (%d)" % t_goblin,
		t_goblin >= 1 and t_goblin <= 2)
	r.checar("lote 4 (piscar): heroi atravessa atras da arvore: a copa troca no maximo 2 vezes (%d)" % t_heroi,
		t_heroi >= 1 and t_heroi <= 2)
	r.checar("lote 4 (piscar): copia quebrada (sem lembrar quem clareou, o jeito de antes): a copa piscaria (%d e %d trocas), o teste REPROVA" % [t_goblin_antes, t_heroi_antes],
		t_goblin_antes > 2 or t_heroi_antes > 2)
