extends RefCounted
## Lote C4, muralha: muro 1x1 na loja (5 de pedra, pronto na hora), posto onde o jogador
## quiser dentro da area de construir. A peca sai dos muros vizinhos (COMO_USAR.md, secao
## Muralha) e o estagio segue o nivel do castelo. O muro barra heroi, tropas e inimigos, nao
## vai no caminho, nao fecha a vila, sai devolvendo os 5 de pedra e da para por varios em
## sequencia. Cada regra tem a sua copia quebrada, que precisa reprovar.

const T0 := 1_950_000_000
const Muro := preload("res://muralha/muro.gd")
const MapaBase := preload("res://base/mapa_base.gd")
const TETO_NA_FRENTE_MS := 1.0  ## transparencia por quadro com muitos muros (como no C3)
const TETO_PASSAGEM_MS := 5.0   ## conferir se o muro fecha a vila (cada toque na previa)
## A tabela da regra (cima, baixo, esquerda, direita) -> [peca, meia], escrita a mao a partir do
## COMO_USAR.md, e nao pela funcao testada.
const TABELA := [
	[false, false, false, false, "poste", ""],
	[true, false, false, false, "poste", ""],
	[false, true, false, false, "poste", ""],
	[true, true, false, false, "vertical", ""],
	[false, false, true, false, "poste", "meio_esquerda"],
	[true, false, true, false, "poste", "meio_esquerda"],
	[false, true, true, false, "poste", "meio_esquerda"],
	[true, true, true, false, "poste", "meio_esquerda"],
	[false, false, false, true, "poste", "meio_direita"],
	[true, false, false, true, "poste", "meio_direita"],
	[false, true, false, true, "poste", "meio_direita"],
	[true, true, false, true, "poste", "meio_direita"],
	[false, false, true, true, "horizontal", ""],
	[true, false, true, true, "poste", "horizontal"],
	[false, true, true, true, "poste", "horizontal"],
	[true, true, true, true, "poste", "horizontal"],
]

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
	var modo_antes: String = jogo.modo_camera
	jogo.relogio_teste = T0
	_ficha()
	_tabela_das_pecas()
	_desenhos()
	await _pecas_no_mapa()
	await _estagio_pelo_castelo()
	await _bloqueia_e_passagem()
	_regra_da_passagem()
	await _vila_nao_fecha()
	await _remover_na_torre()
	await _em_sequencia()
	await _salvar_e_abrir()
	await _muitos_muros()
	jogo.relogio_teste = _relogio_antes
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	jogo.mudar_modo_camera(modo_antes)
	mapa._aplicar_modo(jogo.modo_camera)
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

func _jogo(nivel := 1, extras: Array = []) -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var c: Dictionary = jogo.castelo()
	c["nivel"] = nivel
	c.fim_obra = T0 - 1
	for e in extras:
		jogo.construcoes.append(e)
	jogo.cena_atual = "base"
	jogo.modo_camera = "chao"
	jogo.recursos = {"ouro": 500, "madeira": 200, "pedra": 100, "comida": 50}


func _m(id: int, casa: Vector2i) -> Dictionary:
	return {"id_unico": id, "tipo": "muro", "casa": [casa.x, casa.y], "fim_obra": T0 - 10, "ultima_coleta": T0 - 10}


func _abrir(s: GDScript = null) -> Node:
	var b: Node = load("res://base/base.tscn").instantiate()
	if s != null:
		b.set_script(s)
	r.root.add_child(b)
	await r.process_frame
	return b


func _fechar(b: Node) -> void:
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


## Primeiro canto (y menor, depois x menor) em que todas as casas do desenho (deslocamentos)
## servem para um muro agora. Vector2i(-1, -1) se nenhum serve.
func _achar(b: Node, desenho: Array) -> Vector2i:
	for y in range(b.inicio_area(), b.fim_area() + 1):
		for x in range(b.inicio_area(), b.fim_area() + 1):
			var k := Vector2i(x, y)
			if desenho.all(func(d): return b.motivo_casa_nao_serve(k + d) == ""):
				return k
	return Vector2i(-1, -1)


func _peca(n: Node) -> Array:
	return [n.peca.get("base", ""), n.peca.get("meia", "")] if n != null else []


func _por_heroi(b: Node, casa: Vector2i) -> void:
	b.heroi.pos_mapa = Vector2(casa)
	b.heroi.position = b.heroi.mundo_de(b.heroi.pos_mapa)


# ---------------------------------------------------------------- ficha e regra das pecas

func _ficha() -> void:
	var f: DadosConstrucao = jogo.ficha("muro")
	r.checar("C4: ficha do muro (GDD linha 58): 5 de pedra, pronto na hora, 1x1, castelo nivel 1, sem limite",
		f != null and f.custo == {"pedra": 5} and f.tempo_obra == 0 and f.tamanho == Vector2i.ONE
		and f.nivel_castelo == 1 and f.maximo_por_base == 0 and f.construivel)
	r.checar("C4: o muro esta na loja, remove, vai em sequencia e nao se arrasta (sai e poe de novo)",
		f != null and "muro" in jogo.TIPOS_LOJA and f.removivel and f.em_sequencia and not f.movivel)
	var postes := true
	for e in 4:
		postes = postes and f.texturas_estagio.size() == 4 \
			and f.texturas_estagio[e].resource_path == "res://assets/construcoes/topdown/muralha/muro_poste_estagio%d.png" % (e + 1)
	r.checar("C4: cartao da loja e previa: o poste da muralha nos 4 estagios, pe (32, 88)",
		f != null and postes and f.ponto_apoio == Vector2(32, 88))
	var outras := ["castelo", "torre_comando", "quartel", "serraria", "fazenda", "pedreira", "mina_de_ouro", "torre_arqueiros"]
	r.checar("C4: nenhuma outra construcao remove nem vai em sequencia",
		outras.all(func(t): return not jogo.ficha(t).removivel and not jogo.ficha(t).em_sequencia))


func _tabela_das_pecas() -> void:
	var erros := []
	for l in TABELA:
		var p: Dictionary = Muro.peca_por_vizinhos(l[0], l[1], l[2], l[3])
		if p != {"base": l[4], "meia": l[5]}:
			erros.append("%s -> %s" % [l.slice(0, 4), p])
	r.checar("C4: a peca de cada uma das 16 combinacoes de vizinhos segue o COMO_USAR.md", erros.is_empty(), str(erros))
	var quebrada := _copia("res://muralha/muro.gd", [["if esquerda and direita and not cima and not baixo:", "if esquerda and direita:"]])
	var reprova := false
	if quebrada != null:
		for l in TABELA:
			if quebrada.peca_por_vizinhos(l[0], l[1], l[2], l[3]) != {"base": l[4], "meia": l[5]}:
				reprova = true
	r.checar("C4: copia quebrada (T e cruz viram muro horizontal, sem poste): o teste REPROVA", quebrada != null and reprova)
	var sem_meia := _copia("res://muralha/muro.gd", [["\telif direita:\n\t\tmeia = MEIO_DIREITA\n", ""]])
	var reprova2 := false
	if sem_meia != null:
		for l in TABELA:
			if sem_meia.peca_por_vizinhos(l[0], l[1], l[2], l[3]) != {"base": l[4], "meia": l[5]}:
				reprova2 = true
	r.checar("C4: copia quebrada (sem a meia peca da direita no poste): o teste REPROVA", sem_meia != null and reprova2)


## Desenho de cada peca: o PNG certo; poste com meia peca = as duas numa imagem 64x96, a meia
## por baixo, com o pe dela (16, 56) no pe do poste (32, 88). A imagem e montada uma vez so.
func _desenhos() -> void:
	var erros := []
	for e in [1, 2, 3, 4]:
		for base in ["horizontal", "vertical", "poste"]:
			var t: Texture2D = Muro.textura_da_peca({"base": base, "meia": ""}, e)
			if t == null or t.resource_path != Muro.PASTA + "muro_%s_estagio%d.png" % [base, e]:
				erros.append("%s %d" % [base, e])
		for meia in ["meio_direita", "meio_esquerda", "horizontal"]:
			var p := {"base": "poste", "meia": meia}
			var t: Texture2D = Muro.textura_da_peca(p, e)
			if t == null or t.get_size() != Vector2(64, 96) or Muro.textura_da_peca(p, e) != t:
				erros.append("tamanho ou cache %s %d" % [meia, e])
				continue
			var img := t.get_image()
			var poste := Muro.arquivo("poste", e).get_image()
			var peca := Muro.arquivo(meia, e).get_image()
			var ruins := 0
			for y in 96:
				for x in 64:
					var cp := poste.get_pixel(x, y)
					var esperado := cp
					if cp.a < 0.5:
						var q := Vector2i(x, y) - Muro.CANTO_MEIA
						esperado = peca.get_pixelv(q) if q.x >= 0 and q.y >= 0 and q.x < 32 and q.y < 64 else Color(0, 0, 0, 0)
					var c := img.get_pixel(x, y)
					if (c.a < 0.5) != (esperado.a < 0.5) or (c.a >= 0.5 and not c.is_equal_approx(esperado)):
						ruins += 1
			if ruins > 0:
				erros.append("%s %d: %d pixels" % [meia, e, ruins])
	r.checar("C4: cada peca usa o PNG do estagio; poste com meia: o poste por cima e a meia por baixo, no mesmo pe (12 montagens)",
		erros.is_empty(), str(erros))
	r.checar("C4: o pe de cada peca (COMO_USAR.md): poste (32, 88), horizontal e meias (16, 56), vertical no meio de baixo da casa (16, 32)",
		Muro.PE == {"poste": Vector2(32, 88), "horizontal": Vector2(16, 56), "vertical": Vector2(16, 32)}
		and Muro.CANTO_MEIA == Vector2i(16, 32))


# ---------------------------------------------------------------- pecas no mapa

## Linha de 3 (E M D), depois um embaixo do meio (T), depois tirar o meio.
func _pecas_no_mapa() -> void:
	_jogo()
	var b := await _abrir()
	var k := _achar(b, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)])
	r.checar("C4: achei lugar livre para 4 muros (teste valido)", k.x >= 0, str(k))
	if k.x < 0:
		_fechar(b)
		return
	var e := k
	var m := k + Vector2i(1, 0)
	var d := k + Vector2i(2, 0)
	var baixo := k + Vector2i(1, 1)
	var ok: bool = b.construir("muro", e) and b.construir("muro", m) and b.construir("muro", d)
	r.checar("C4: construir 3 muros em linha: 15 de pedra, prontos na hora, um no por casa",
		ok and jogo.recursos.pedra == 85 and b.muros.size() == 3
		and jogo.construcoes.filter(func(c): return c.tipo == "muro").all(func(c): return jogo.obra_pronta(c)),
		"pedra %d, %d muros" % [jogo.recursos.pedra, b.muros.size()])
	r.checar("C4: linha de 3: ponta esquerda = poste + meia direita, meio = horizontal, ponta direita = poste + meia esquerda",
		_peca(b.muros.get(e)) == ["poste", "meio_direita"] and _peca(b.muros.get(m)) == ["horizontal", ""]
		and _peca(b.muros.get(d)) == ["poste", "meio_esquerda"],
		"%s %s %s" % [_peca(b.muros.get(e)), _peca(b.muros.get(m)), _peca(b.muros.get(d))])
	b.construir("muro", baixo)
	r.checar("C4: muro novo embaixo do meio: o meio vira T (poste + horizontal) e o de baixo, ponta (poste sozinho)",
		_peca(b.muros.get(m)) == ["poste", "horizontal"] and _peca(b.muros.get(baixo)) == ["poste", ""],
		"%s %s" % [_peca(b.muros.get(m)), _peca(b.muros.get(baixo))])
	var no_m: Node2D = b.muros.get(m)
	r.checar("C4: o muro fica no pe da casa, com o desenho pelo pe da peca (y_sort e toque iguais as outras)",
		no_m != null and no_m.position == b.pe_da_area(m, Vector2i.ONE) and no_m.offset == -Muro.PE["poste"]
		and no_m.get_meta("casa") == m and b.ocupacao.get(m) == no_m)
	var volta: int = b.remover_construcao(no_m)
	r.checar("C4: remover o meio devolve os 5 de pedra e as 3 pontas ficam postes sozinhos",
		volta == 5 and jogo.recursos.pedra == 85 and not b.muros.has(m) and not b.ocupacao.has(m)
		and [e, d, baixo].all(func(c): return _peca(b.muros.get(c)) == ["poste", ""]),
		"volta %d, pedra %d" % [volta, jogo.recursos.pedra])
	r.checar("C4: o muro removido sai do Jogo (nao volta ao abrir) e a casa serve para construir de novo",
		jogo.construcoes.filter(func(c): return c.tipo == "muro").size() == 3 and b.motivo_nao_cabe("muro", m) == "")
	_fechar(b)
	# copia quebrada: os vizinhos nao sao avisados quando um muro entra
	var s := _copia("res://base/mapa_base.gd", [["\t\tmuros[casas[0]] = n\n\t\t_atualizar_muros_perto(casas[0])",
		"\t\tmuros[casas[0]] = n\n\t\t_mostrar_muro_em(casas[0])"]])
	var reprova := false
	if s != null:
		_jogo()
		var b2 := await _abrir(s)
		b2.construir("muro", e)
		b2.construir("muro", m)
		reprova = _peca(b2.muros.get(e)) != ["poste", "meio_direita"]
		_fechar(b2)
	r.checar("C4: copia quebrada (o muro do lado nao troca de peca): o teste REPROVA", s != null and reprova)


## Estagio do desenho = nivel do castelo, ao abrir e quando a melhoria termina com a base aberta.
func _estagio_pelo_castelo() -> void:
	var casa := Vector2i(26, 26)
	var erros := []
	for nivel in [1, 2, 3, 4]:
		_jogo(nivel, [_m(60, casa)])
		var b := await _abrir()
		var n: Node = b.muros.get(casa)
		if n == null or n.estagio != nivel or n.texture.resource_path != Muro.PASTA + "muro_poste_estagio%d.png" % nivel:
			erros.append("nivel %d: %s" % [nivel, "sem muro" if n == null else str(n.estagio)])
		_fechar(b)
	r.checar("C4: ao abrir, o muro mostra o estagio do nivel do castelo (1 a 4)", erros.is_empty(), str(erros))
	var trocou := [false, false]
	var copiou := false
	for i in 2:
		var s: GDScript = null if i == 0 else _copia("res://base/mapa_base.gd",
			[["\tvar e := Jogo.estagio_desenho({}, TIPO_MURO)\n\tif e == _estagio_muros:", "\tvar e := 1\n\tif e == _estagio_muros:"]])
		if i == 1 and s == null:
			break
		copiou = i == 1
		_jogo(1, [_m(60, casa)])
		var b := await _abrir(s)
		var c: Dictionary = jogo.castelo()
		c["nivel"] = 2
		c.fim_obra = T0 + 30  # melhoria em andamento
		b.conferir_estagio_muros()
		var antes: int = b.muros[casa].estagio
		jogo.relogio_teste = T0 + 31  # terminou
		b.conferir_estagio_muros()
		trocou[i] = antes == 1 and b.muros[casa].estagio == 2
		jogo.relogio_teste = T0
		_fechar(b)
	r.checar("C4: a melhoria do castelo em andamento mantem o estagio 1; quando termina, o muro troca para o 2 no tique",
		trocou[0])
	r.checar("C4: copia quebrada (o muro nao segue o castelo): o teste REPROVA", copiou and not trocou[1])


# ---------------------------------------------------------------- bloqueio e passagem

func _bloqueia_e_passagem() -> void:
	_jogo()
	var b := await _abrir()
	var k := _achar(b, [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(-2, 0), Vector2i(-3, 0)])
	r.checar("C4: achei 4 casas livres em linha (teste valido)", k.x >= 0, str(k))
	if k.x < 0:
		_fechar(b)
		return
	b.construir("muro", k)
	b.tropas_patio.caminho.atualizar()
	r.checar("C4: o muro barra o passo do heroi e dos inimigos (pode_andar, cabe) e e solido na grade das tropas",
		not b.pode_andar(k) and not b.cabe(Vector2(k), 0.3) and not b.cabe(Vector2(k), 0.3, true)
		and not b.tropas_patio.caminho.livre(k))
	# o heroi anda para a direita, em direcao ao muro, e para encostado
	_por_heroi(b, k - Vector2i(3, 0))
	var tela: Vector2 = b.heroi._eixos.basis_xform(Vector2(1, 0)).normalized()
	for i in 90:
		b.heroi.passo(tela, 1.0 / 30.0)
	var x: float = b.heroi.pos_mapa.x
	r.checar("C4: o heroi andando contra o muro para antes dele (x %.2f, muro em %d)" % [x, k.x],
		x < k.x - 0.5 and x > k.x - 1.5)
	# caminho, fora da area, divisa e ponte: o muro nao vai
	var caminho := Vector2i(b.CENTRO_BASE - 1, b.inicio_area() + 1)
	r.checar("C4: no caminho de terra o muro nao vai (ali fica a passagem)",
		b.no_caminho(caminho) and b.motivo_nao_cabe("muro", caminho) == b.MOTIVO_CAMINHO)
	r.checar("C4: fora da area, na divisa e na ponte o muro nao vai",
		b.motivo_nao_cabe("muro", Vector2i(b.inicio_area() - 1, b.inicio_area())) == b.MOTIVO_FORA
		and b.motivo_nao_cabe("muro", b.CASA_CHEGADA_PONTE) == b.MOTIVO_FORA
		and b.motivo_nao_cabe("muro", b.CASAS_PONTE[0]) == b.MOTIVO_FORA)
	r.checar("C4: nem na casa do heroi, nem em cima de outro muro",
		b.motivo_nao_cabe("muro", b.heroi.casa_de(b.heroi.pos_mapa)) != ""
		and b.motivo_nao_cabe("muro", k) == b.MOTIVO_OCUPADA)
	_fechar(b)
	# patio do quartel: o muro nao vai, e muro no patio do nivel 3 bloqueia a melhoria (aviso que ja existe)
	_jogo(3)
	var b3 := await _abrir()
	var q := _achar_quartel(b3)
	r.checar("C4: achei lugar para um quartel com patio 4x4 (teste valido)", q.x >= 0, str(q))
	if q.x >= 0:
		jogo.construcoes.append({"id_unico": 70, "tipo": "quartel", "nivel": 2, "casa": [q.x, q.y], "fim_obra": T0 - 10, "ultima_coleta": T0 - 10})
		b3.colocar_construcao(jogo.construcoes[-1])
		var patio3: Array = b3.casas_patio("quartel", q, 1)
		r.checar("C4: no patio do quartel o muro nao vai",
			patio3.all(func(c): return b3.motivo_nao_cabe("muro", c) != ""))
		var p4: Array = b3.casas_patio("quartel", q, 3)
		var so_no_4: Array = p4.filter(func(c): return not c in patio3 and b3.motivo_nao_cabe("muro", c) == "")
		r.checar("C4: achei casa do patio 4x4 fora do 3x3 (teste valido)", not so_no_4.is_empty())
		if not so_no_4.is_empty():
			jogo.recursos = {"ouro": 99999, "madeira": 99999, "pedra": 99999, "comida": 0}
			b3.construir("muro", so_no_4[0])
			r.checar("C4: muro onde o patio 4x4 do nivel 3 vai ficar: a melhoria do quartel bloqueia com \"mova o quartel\"",
				b3.motivo_patio_melhoria_quartel() == b3.MOTIVO_MOVER_QUARTEL and not b3.melhorar_quartel())
	_fechar(b3)


## Canto de um quartel 3x3 com o patio 4x4 (nivel 3) inteiro livre para muro, sem tocar no caminho.
func _achar_quartel(b: Node) -> Vector2i:
	for y in range(b.inicio_area(), b.fim_area() + 1):
		for x in range(b.inicio_area(), b.fim_area() + 1):
			var k := Vector2i(x, y)
			if b.motivo_nao_cabe("quartel", k, null, 3) != "":
				continue
			if b.casas_patio("quartel", k, 3).all(func(c): return b.motivo_casa_nao_serve(c) == ""):
				return k
	return Vector2i(-1, -1)


## A regra sem cena: so reprova quem chegava na entrada e deixa de chegar.
func _regra_da_passagem() -> void:
	var a := Vector2i(1, 1)
	var bb := Vector2i(2, 2)
	var antes := {a: true, bb: true}
	var casos := [
		[antes, {bb: true}, [[a]], true, "o heroi deixa de chegar"],
		[antes, {a: true, bb: true}, [[a]], false, "nada muda"],
		[antes, {bb: true}, [[a, bb]], false, "o patio ainda chega por outra casa"],
		[{bb: true}, {bb: true}, [[a]], false, "ja estava sem caminho antes (o muro nao tirou nada)"],
		[antes, {}, [[a], [bb]], true, "os dois deixam de chegar"],
	]
	var erros := []
	for c in casos:
		if MapaBase.perde_passagem(c[0], c[1], c[2]) != c[3]:
			erros.append(c[4])
	r.checar("C4: a regra de nao fechar a vila (5 casos)", erros.is_empty(), str(erros))


## O heroi numa casa cercada de 3 muros: o 4o fecharia a vila e nao constroi.
func _vila_nao_fecha() -> void:
	var resultado := []
	for i in 2:
		var s: GDScript = null if i == 0 else _copia("res://base/mapa_base.gd",
			[["\tif tipo == TIPO_MURO and fecharia_passagem(canto):", "\tif false:"]])
		if i == 1 and s == null:
			resultado.append(null)
			break
		_jogo()
		var b := await _abrir(s)
		var vizinhos: Array = [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
		var h := _achar(b, [Vector2i(0, 0)] + vizinhos)
		if h.x < 0:
			resultado.append(null)
			_fechar(b)
			continue
		_por_heroi(b, h)
		var alvos: Array = b.alvos_da_passagem()
		var tem_heroi_e_torre: bool = alvos.size() >= 2 and alvos[0] == [h] \
			and b.CASA_TORRE_COMANDO + Vector2i.LEFT in alvos[1]
		var tres: bool = b.construir("muro", h + vizinhos[0]) and b.construir("muro", h + vizinhos[1]) \
			and b.construir("muro", h + vizinhos[2])
		var pedra: int = jogo.recursos.pedra
		var motivo: String = b.motivo_nao_cabe("muro", h + vizinhos[3])
		b.posicionador.comecar("muro")
		b.posicionador.mover_para(h + vizinhos[3])
		var aviso: bool = b.posicionador.aviso.visible and b.posicionador.aviso.text == b.MOTIVO_FECHA_PASSAGEM \
			and b.posicionador.confirmar.disabled and b.posicionador.cores().values().all(func(v): return v == false)
		b.posicionador.cancelar()
		var quarto: bool = b.construir("muro", h + vizinhos[3])
		resultado.append({"tres": tres, "alvos": tem_heroi_e_torre, "motivo": motivo, "aviso": aviso,
			"quarto": quarto, "pedra": jogo.recursos.pedra == pedra, "muros": b.muros.size()})
		_fechar(b)
	var ok = resultado[0]
	r.checar("C4: achei uma casa com os 4 vizinhos livres para o heroi (teste valido)", ok != null)
	if ok != null:
		r.checar("C4: os alvos da passagem tem o heroi e a torre de comando", ok.alvos)
		r.checar("C4: 3 muros em volta do heroi constroem; o 4o fecharia a vila: nao constroi, nao cobra, motivo certo",
			ok.tres and ok.motivo == MapaBase.MOTIVO_FECHA_PASSAGEM and not ok.quarto and ok.pedra and ok.muros == 3, str(ok))
		r.checar("C4: na previa a casa do 4o fica vermelha, Construir desligado e o aviso curto aparece", ok.aviso)
	var quebrada = resultado[1] if resultado.size() > 1 else null
	r.checar("C4: copia quebrada (sem conferir a passagem): o 4o muro fecharia o heroi, o teste REPROVA",
		quebrada != null and quebrada.quarto)


# ---------------------------------------------------------------- remover (modo torre)

func _remover_na_torre() -> void:
	_jogo()
	var b := await _abrir()
	var k := _achar(b, [Vector2i(0, 0)])
	b.construir("muro", k)
	var pedra: int = jogo.recursos.pedra
	b.balao_acao.esconder()
	b._ao_tocar(b.centro_da_casa(k))
	r.checar("C4: no chao, tocar no muro nao abre o balao de remover", not b.balao_acao.visible)
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	b._ao_tocar(b.centro_da_casa(k))
	var texto: String = b.balao_acao.botao.text
	r.checar("C4: na torre, tocar no muro abre o balao \"Muro\" com \"Remover (+5 pedra)\" ligado",
		b.balao_acao.visible and b.balao_acao.titulo.text == "Muro" and texto == "Remover (+5 pedra)"
		and not b.balao_acao.botao.disabled, texto)
	b.balao_acao.botao.pressed.emit()
	r.checar("C4: apertar Remover tira o muro e devolve os 5 de pedra (uma vez so)",
		not b.muros.has(k) and not b.ocupacao.has(k) and jogo.recursos.pedra == pedra + 5)
	b.balao_acao.botao.pressed.emit()
	r.checar("C4: um segundo toque rapido em Remover nao devolve de novo", jogo.recursos.pedra == pedra + 5)
	r.checar("C4: so o que e removivel sai (o castelo nao)", b.remover_construcao(b.castelo) == 0 and is_instance_valid(b.castelo))
	jogo.mudar_modo_camera("chao")
	await r.process_frame
	_fechar(b)


# ---------------------------------------------------------------- varios em sequencia

func _em_sequencia() -> void:
	var r1 := await _sequencia(null)
	r.checar("C4: achei 3 casas livres em linha para a sequencia (teste valido)", not r1.is_empty())
	if not r1.is_empty():
		r.checar("C4: depois de construir um muro a previa continua (botao \"Pronto\"), sem reabrir a loja", r1.continua and r1.pronto)
		r.checar("C4: um segundo toque rapido em Construir na mesma casa nao constroi outro (casa ja vermelha)", r1.um_so)
		r.checar("C4: tocar em outra casa e construir de novo: 2 muros, 10 de pedra", r1.dois)
		r.checar("C4: com a pedra acabando, a sequencia termina sozinha no ultimo muro", r1.acabou)
		r.checar("C4: a serraria (sem sequencia) continua parando depois de construir", r1.serraria_para)
	var s := _copia("res://construir/posicionador.gd", [["\tif _em_sequencia():\n\t\tconfirmou.emit(t, c)", "\tif false:\n\t\tconfirmou.emit(t, c)"]])
	var r2: Dictionary = {} if s == null else await _sequencia(s)
	r.checar("C4: copia quebrada (sem sequencia: a previa para a cada muro): o teste REPROVA",
		not r2.is_empty() and not r2.continua)


func _sequencia(script_posicionador: GDScript) -> Dictionary:
	_jogo()
	var b := await _abrir()
	if script_posicionador != null:
		var antigo: Node = b.posicionador
		var novo: Node2D = script_posicionador.new()
		novo.name = "PosicionadorQuebrado"
		b.add_child(novo)
		novo.configurar(b)
		novo.confirmou.connect(b.construir)
		b.posicionador = novo
		antigo.queue_free()
	var k := _achar(b, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)])
	if k.x < 0:
		_fechar(b)
		return {}
	var p: Node = b.posicionador
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	p = b.posicionador
	var d := {}
	p.comecar("muro")
	p.mover_para(k)
	p._ao_confirmar()
	d.continua = p.ativo and b.muros.has(k)
	d.pronto = p.cancelar_botao.text == p.TEXTO_PRONTO
	p._ao_confirmar()
	d.um_so = b.muros.size() == 1 and jogo.recursos.pedra == 95
	if p.ativo:
		p.mover_para(k + Vector2i(1, 0))
		p._ao_confirmar()
	d.dois = b.muros.size() == 2 and jogo.recursos.pedra == 90
	jogo.recursos.pedra = 5
	if p.ativo:
		p.mover_para(k + Vector2i(2, 0))
		p._ao_confirmar()
	d.acabou = b.muros.size() == 3 and jogo.recursos.pedra == 0 and not p.ativo
	p.cancelar()
	jogo.recursos = {"ouro": 99999, "madeira": 99999, "pedra": 99999, "comida": 0}
	var livre := Vector2i(-1, -1)
	for y in range(b.inicio_area(), b.fim_area() + 1):
		for x in range(b.inicio_area(), b.fim_area() + 1):
			if livre.x < 0 and b.motivo_nao_cabe("serraria", Vector2i(x, y)) == "":
				livre = Vector2i(x, y)
	d.serraria_para = false
	if livre.x >= 0:
		p.comecar("serraria")
		p.mover_para(livre)
		p._ao_confirmar()
		d.serraria_para = not p.ativo and p.cancelar_botao.text == p.TEXTO_CANCELAR
	jogo.mudar_modo_camera("chao")
	await r.process_frame
	_fechar(b)
	return d


# ---------------------------------------------------------------- salvar e abrir

func _salvar_e_abrir() -> void:
	_jogo()
	var b := await _abrir()
	var k := _achar(b, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)])
	if k.x < 0:
		r.checar("C4: achei lugar para 3 muros (teste valido)", false)
		_fechar(b)
		return
	for c in [k, k + Vector2i(1, 0), k + Vector2i(1, 1)]:
		b.construir("muro", c)
	var pecas := {}
	for c in b.muros:
		pecas[c] = _peca(b.muros[c])
	_fechar(b)
	var dados: Dictionary = jogo.exportar_estado()
	dados["versao"] = save.VERSAO
	var lido = JSON.parse_string(JSON.stringify(dados))
	var limpo = save._validar(lido)
	r.checar("C4: o save com muros passa na conferencia do Save (mesma versao %d, sem converter)" % save.VERSAO,
		limpo != null and save.VERSAO == 10
		and limpo.construcoes.filter(func(c): return c.tipo == "muro").size() == 3)
	if limpo == null:
		return
	jogo.novo_jogo()
	jogo.aplicar_estado(limpo)
	jogo.relogio_teste = T0
	var b2 := await _abrir()
	var iguais: bool = b2.muros.size() == 3
	for c in pecas:
		iguais = iguais and _peca(b2.muros.get(c)) == pecas[c] and not b2.pode_andar(c)
	r.checar("C4: salvar e abrir: os 3 muros voltam nas mesmas casas, com as mesmas pecas e barrando o passo",
		iguais, str(pecas))
	_fechar(b2)
	# save atual sem muros: abre igual, nada se perde
	_jogo(1, [{"id_unico": 50, "tipo": "serraria", "casa": [25, 25], "fim_obra": T0 - 10, "ultima_coleta": T0 - 10}])
	var sem: Dictionary = jogo.exportar_estado()
	sem["versao"] = save.VERSAO
	var limpo2 = save._validar(JSON.parse_string(JSON.stringify(sem)))
	r.checar("C4: um save de hoje, sem muros, continua abrindo com as mesmas construcoes",
		limpo2 != null and limpo2.construcoes.size() == sem.construcoes.size())


# ---------------------------------------------------------------- muitos muros (celular)

func _muitos_muros() -> void:
	_jogo(3)
	var b := await _abrir()
	var casas := []
	for y in range(b.inicio_area(), b.fim_area() + 1, 2):
		for x in range(b.inicio_area(), b.fim_area() + 1):
			if casas.size() < 120 and b.motivo_casa_nao_serve(Vector2i(x, y)) == "":
				casas.append(Vector2i(x, y))
	_fechar(b)
	var extras := []
	for i in casas.size():
		extras.append(_m(100 + i, casas[i]))
	_jogo(3, extras)
	var b2 := await _abrir()
	var n: int = b2.muros.size()
	var t := Time.get_ticks_usec()
	for i in 200:
		b2.atualizar_na_frente()
	var na_frente := (Time.get_ticks_usec() - t) / 200000.0
	var alvo := Vector2i(-1, -1)
	for y in range(b2.inicio_area() + 1, b2.fim_area() + 1, 2):
		for x in range(b2.inicio_area(), b2.fim_area() + 1):
			if alvo.x < 0 and b2.motivo_casa_nao_serve(Vector2i(x, y)) == "":
				alvo = Vector2i(x, y)
	t = Time.get_ticks_usec()
	for i in 20:
		b2.fecharia_passagem(alvo)
	var passagem := (Time.get_ticks_usec() - t) / 20000.0
	_fechar(b2)
	r.checar("C4: %d muros na base: transparencia %.3f ms por quadro (teto %.1f) e conferir a passagem %.2f ms por toque (teto %.1f)"
		% [n, na_frente, TETO_NA_FRENTE_MS, passagem, TETO_PASSAGEM_MS],
		n >= 60 and na_frente < TETO_NA_FRENTE_MS and passagem < TETO_PASSAGEM_MS)
	r.checar("C4: o muro e um Sprite2D so (sem filhos, sem Timer, sem ligar no tique de 1 s)",
		_muro_leve())


func _muro_leve() -> bool:
	_jogo(1, [_m(60, Vector2i(26, 26))])
	var segundos_antes: int = jogo.segundo_passou.get_connections().size()
	var m: Sprite2D = Muro.new()
	m.configurar(jogo.construcoes[-1], jogo.ficha("muro"), mapa)
	mapa.add_child(m)
	var leve: bool = m.get_child_count() == 0 and jogo.segundo_passou.get_connections().size() == segundos_antes
	mapa.remove_child(m)
	m.free()
	return leve
