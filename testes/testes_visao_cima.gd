extends RefCounted
## Lote T1 da visao de cima: cena de teste em grade quadrada (testes/cenas/teste_cima.tscn),
## com tiles de cor lisa provisorios que o jogo de verdade nao pode usar.

const CENA := "res://testes/cenas/teste_cima.tscn"
const SCRIPT_CENA := "res://testes/cenas/teste_cima.gd"
const PASTA_LISOS := "res://assets/tiles/lisos/"
## Pastas que podem usar os tiles lisos (o resto e o jogo de verdade).
const PASTAS_DE_TESTE := ["res://testes/", "res://tools/", "res://assets/_preview/"]
const EXTENSOES := ["gd", "tscn", "tres", "cfg", "godot"]

var r


func rodar(executor) -> void:
	r = executor
	var m := _abrir()
	r.checar("cena de teste da visao de cima abre com o mapa 24x24 todo pintado (casas de 32x32)",
		m.chao.get_used_cells().size() == m.LADO * m.LADO and m.chao.tile_set.tile_size == Vector2i(32, 32)
		and m.chao.tile_set.tile_shape == TileSet.TILE_SHAPE_SQUARE)
	var p := _grade(m)
	r.checar("grade quadrada: casa -> centro -> mesma casa nas 576 casas do mapa (e em pontos ate 15 px do centro); a casa (1,0) fica 32 px a direita e a (0,1) 32 px abaixo",
		p.is_empty(), str(p.slice(0, 3)))
	p = _chao_novo(m)
	r.checar("chao da cena de teste com os tiles novos de cima (grama 4, terra 5 e agua 3 variacoes, 32x32): cada casa com uma variacao do chao certo, e todas as variacoes de agua, grama e terra aparecem",
		p.is_empty(), str(p.slice(0, 3)))
	p = _agua(m)
	r.checar("na cena de teste a agua bloqueia o passo; grama e terra deixam; fora do mapa bloqueia",
		p.is_empty(), str(p))
	m.free()

	var q := _abrir()
	var iso: TileSet = q.chao.tile_set.duplicate()
	iso.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	iso.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	iso.tile_size = Vector2i(32, 16)
	q.chao.tile_set = iso
	r.checar("copia quebrada (tile ainda em losango): o teste da grade REPROVA", not _grade(q).is_empty())
	q.free()

	var fonte := FileAccess.get_file_as_string(SCRIPT_CENA)
	var s := GDScript.new()
	s.source_code = fonte.replace("not chao.get_cell_source_id(casa) in BLOQUEIA", "true")
	var quebrada: Node2D = null
	if s.source_code != fonte and s.reload() == OK:
		quebrada = _abrir()
		quebrada.set_script(s)
		quebrada.chao = quebrada.get_node("Chao")
	r.checar("copia quebrada (agua deixa andar): o teste da agua REPROVA",
		quebrada != null and not _agua(quebrada).is_empty())
	if quebrada != null:
		quebrada.free()

	var g := GDScript.new()
	g.source_code = fonte.replace('const FONTE := {"G": GRAMA, "T": TERRA, "A": AGUA}', 'const FONTE := {"G": GRAMA, "T": GRAMA, "A": AGUA}')
	var sem_terra: Node2D = null
	if g.source_code != fonte and g.reload() == OK:
		sem_terra = load(CENA).instantiate()
		sem_terra.set_script(g)
		sem_terra.chao = sem_terra.get_node("Chao")
		sem_terra._ready()
	r.checar("copia quebrada (caminho pintado com grama): o teste do chao novo REPROVA",
		sem_terra != null and not _chao_novo(sem_terra).is_empty())
	if sem_terra != null:
		sem_terra.free()

	var arquivos := _arquivos_do_jogo("res://")
	var usam := _usam_lisos(arquivos)
	r.checar("o jogo de verdade nao usa os tiles lisos provisorios (%d arquivos conferidos; so testes/ e tools/ podem)" % arquivos.size(),
		arquivos.size() > 50 and usam.is_empty(), str(usam))
	arquivos["res://base/chao.tres"] = FileAccess.get_file_as_string("res://base/chao.tres") \
		+ '\n[ext_resource type="Texture2D" path="res://assets/tiles/lisos/grama.png" id="9_x"]\n'
	r.checar("copia quebrada (chao da base usando um tile liso): o teste do jogo de verdade REPROVA",
		not _usam_lisos(arquivos).is_empty())


func _abrir() -> Node2D:
	var m: Node2D = load(CENA).instantiate()
	m.chao = m.get_node("Chao")
	m._ready()
	return m


## Problemas na conversao casa <-> pixel da grade quadrada.
func _grade(m: Node2D) -> Array:
	var p := []
	var o: Vector2 = m.centro_da_casa(Vector2i.ZERO)
	if not (m.centro_da_casa(Vector2i(1, 0)) - o).is_equal_approx(Vector2(32, 0)):
		p.append("(1,0) - (0,0) = %s" % (m.centro_da_casa(Vector2i(1, 0)) - o))
	if not (m.centro_da_casa(Vector2i(0, 1)) - o).is_equal_approx(Vector2(0, 32)):
		p.append("(0,1) - (0,0) = %s" % (m.centro_da_casa(Vector2i(0, 1)) - o))
	for y in m.LADO:
		for x in m.LADO:
			var c := Vector2i(x, y)
			var centro: Vector2 = m.centro_da_casa(c)
			for d in [Vector2.ZERO, Vector2(15, 15), Vector2(-15, 15), Vector2(15, -15), Vector2(-15, -15)]:
				if m.casa_da_posicao(centro + d) != c:
					p.append("casa %s, ponto %s -> %s" % [c, d, m.casa_da_posicao(centro + d)])
					break
	return p


## Problemas no chao novo: tile de 32x32 da pasta topdown do chao que o MAPA pede.
func _chao_novo(m: Node2D) -> Array:
	var p := []
	var usadas := {}
	var pasta := {"G": "grama", "T": "terra", "A": "agua"}
	for y in m.LADO:
		for x in m.LADO:
			var c := Vector2i(x, y)
			var letra: String = m.MAPA[y][x]
			var f: int = m.chao.get_cell_source_id(c)
			usadas[f] = true
			var src := m.chao.tile_set.get_source(f) as TileSetAtlasSource if m.chao.tile_set.has_source(f) else null
			if not f in m.FONTE[letra] or src == null or not src.texture.resource_path.begins_with(
					"res://assets/tiles/topdown/%s/" % pasta[letra]) or src.texture.get_size() != Vector2(32, 32):
				p.append("casa %s (%s): fonte %d" % [c, letra, f])
	for f in m.AGUA + m.GRAMA + m.TERRA:
		if not usadas.has(f):
			p.append("variacao %d nao aparece" % f)
	return p


## Problemas no "pode andar" da cena (agua, grama, terra, fora do mapa).
func _agua(m: Node2D) -> Array:
	var p := []
	for c in [Vector2i(6, 5), Vector2i(9, 7), Vector2i(20, 14), Vector2i(0, 18)]:  # agua
		if m.pode_andar(c):
			p.append("agua anda %s" % c)
	for c in [Vector2i(0, 0), Vector2i(2, 2), Vector2i(13, 11), Vector2i(23, 23)]:  # grama e terra
		if not m.pode_andar(c):
			p.append("chao bloqueia %s" % c)
	for c in [Vector2i(-1, 0), Vector2i(24, 5), Vector2i(3, 24)]:
		if m.pode_andar(c):
			p.append("fora do mapa anda %s" % c)
	return p


## {caminho: texto} dos arquivos de texto do jogo de verdade (fora das pastas de teste).
func _arquivos_do_jogo(pasta: String) -> Dictionary:
	var d := {}
	for p in PASTAS_DE_TESTE:
		if pasta.begins_with(p):
			return d
	if pasta.begins_with("res://.") or pasta.begins_with("res://addons"):
		return d
	for f in DirAccess.get_files_at(pasta):
		if f.get_extension() in EXTENSOES:
			d[pasta + f] = FileAccess.get_file_as_string(pasta + f)
	for sub in DirAccess.get_directories_at(pasta):
		if not sub.begins_with("."):
			d.merge(_arquivos_do_jogo(pasta + sub + "/"))
	return d


func _usam_lisos(arquivos: Dictionary) -> Array:
	var usam := []
	for caminho in arquivos:
		if (arquivos[caminho] as String).contains(PASTA_LISOS) or (arquivos[caminho] as String).contains("chao_cima.tres"):
			usam.append(caminho)
	return usam


# ================================================================ lote T2: heroi novo

const SCRIPT_HEROI := "res://testes/cenas/heroi_cima.gd"
const FRAMES := "res://testes/cenas/heroi_cima_frames.tres"
const PASTA_HEROI := "res://assets/tropas_mini/heroi_topdown/"
const QUADROS := {"parado": 4, "correndo": 4, "ataque": 3}
const DT := 1.0 / 30.0
## Entrada (tela) de cada direcao e para onde o heroi tem que andar na tela.
const RETAS := {"direita": Vector2.RIGHT, "esquerda": Vector2.LEFT, "baixo": Vector2.DOWN, "cima": Vector2.UP}


## Cena de teste aberta de verdade (na arvore), com o heroi parado no meio e sem ler o
## teclado (o teste manda a entrada).
func _abrir_na_arvore() -> Node2D:
	var m: Node2D = load(CENA).instantiate()
	r.root.add_child(m)
	m.get_node("Heroi").set_process(false)
	return m


func rodar_heroi(executor) -> void:
	r = executor
	_quadros()
	var m := _abrir_na_arvore()
	var h: Node2D = m.get_node("Heroi")
	var s: AnimatedSprite2D = h.get_node("Sprite")
	r.checar("heroi na cena: pe em (32,55) do quadro (centered desligado, offset -32,-55), filtro Nearest, em pe na casa inicial olhando para baixo",
		not s.centered and s.offset == -h.PE and h.PE == Vector2(32, 55)
		and s.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and h.position.is_equal_approx(m.centro_da_casa(m.CASA_INICIAL_HEROI)) and s.animation == &"parado_baixo")
	var p := _retas(m, h.get_script())
	r.checar("as 4 direcoes: direita anda para a direita na tela com 'correndo_direita' (e baixo, cima, esquerda igual); ao soltar, 'parado' na mesma direcao",
		p.is_empty(), str(p))
	var oscila := _oscilando(h.get_script())
	r.checar("joystick oscilando em volta dos 45 graus (de 40 a 50, 120 quadros): a animacao nao troca nenhuma vez; passando de 60 graus troca uma vez so (%d trocas)" % oscila,
		oscila == 1)
	h.pos_mapa = Vector2(2, 16)
	for i in 120:
		h.passo(Vector2.DOWN, DT)  # lago nas casas x 0..3, y 18..19
	r.checar("o heroi novo nao entra na agua: descendo para o lago para na margem (y = %.2f)" % h.pos_mapa.y,
		h.pos_mapa.y > 17.0 and h.pos_mapa.y < 17.5)
	h.pos_mapa = Vector2(11, 16)
	h.direcao = "esquerda"
	h.passo(Vector2.ZERO, DT)
	h.atacar()
	var golpe := s.animation
	var voltou := false
	for i in 300:
		await r.process_frame
		if s.animation == &"parado_esquerda":
			voltou = true
			break
	r.checar("golpe: toca 'ataque_esquerda' (3 quadros, uma vez) e volta para 'parado_esquerda'",
		golpe == &"ataque_esquerda" and voltou)
	m.queue_free()
	await r.process_frame

	var fonte := FileAccess.get_file_as_string(SCRIPT_HEROI)
	var q := GDScript.new()
	q.source_code = fonte.replace('var horizontal := "direita" if v.x > 0.0 else "esquerda"',
		'var horizontal := "baixo" if v.x > 0.0 else "esquerda"')
	r.checar("copia quebrada (direita mostrando baixo): o teste das 4 direcoes REPROVA",
		q.source_code != fonte and q.reload() == OK and not _retas_com(q).is_empty())
	var f := GDScript.new()
	f.source_code = fonte.replace("const FOLGA_DIRECAO := 0.25", "const FOLGA_DIRECAO := 0.0")
	r.checar("copia quebrada (sem folga na diagonal): o teste do joystick oscilando REPROVA",
		f.source_code != fonte and f.reload() == OK and _oscilando(f) > 1)

	var arquivos := _arquivos_do_jogo("res://")
	var usam := []
	for c in arquivos:
		for marca in ["heroi_cima.gd", "heroi_cima_frames", "heroi_topdown/", "teste_cima.", "tiles/topdown/", "chao_cima"]:
			if (arquivos[c] as String).contains(marca):
				usam.append(c)
	r.checar("o jogo de verdade ainda nao usa o heroi novo, o chao novo de cima nem a cena de teste", usam.is_empty(), str(usam))


## SpriteFrames: 12 animacoes (parado 4, correndo 4, ataque 3 sem repetir), quadros 64x64
## recortados em ordem das tiras recebidas.
func _quadros() -> void:
	var sf: SpriteFrames = load(FRAMES)
	var p := []
	for a in QUADROS:
		for d in RETAS:
			var nome := "%s_%s" % [a, d]
			if not sf.has_animation(nome):
				p.append("falta " + nome)
				continue
			var tira: Texture2D = load(PASTA_HEROI + nome + ".png")
			if sf.get_frame_count(nome) != QUADROS[a] or tira.get_width() != 64 * QUADROS[a] or tira.get_height() != 64:
				p.append("quadros de " + nome)
			if sf.get_animation_loop(nome) != (a != "ataque"):
				p.append("repetir de " + nome)
			for i in sf.get_frame_count(nome):
				var t: AtlasTexture = sf.get_frame_texture(nome, i)
				if t.atlas != tira or t.region != Rect2(i * 64, 0, 64, 64):
					p.append("%s quadro %d" % [nome, i])
	r.checar("SpriteFrames do heroi novo: parado, correndo e ataque nas 4 direcoes, quadros 64x64 das tiras recebidas (ataque roda uma vez)",
		p.is_empty() and sf.get_animation_names().size() == 12, str(p))


func _retas(m: Node2D, s: GDScript) -> Array:
	var p := []
	var h: Node2D = m.get_node("Heroi")
	var sp: AnimatedSprite2D = h.get_node("Sprite")
	for d in RETAS:
		h.pos_mapa = Vector2(m.CASA_INICIAL_HEROI)
		h.position = m.mundo_de(h.pos_mapa)
		var antes := h.position
		for i in 10:
			h.passo(RETAS[d], DT)
		var andou: Vector2 = h.position - antes
		if andou.normalized().distance_to(RETAS[d]) > 0.01 or sp.animation != StringName("correndo_" + d) or h.direcao != d:
			p.append("%s: andou %s, animacao %s" % [d, andou, sp.animation])
		h.passo(Vector2.ZERO, DT)
		if sp.animation != StringName("parado_" + d):
			p.append("%s parado: %s" % [d, sp.animation])
	return p


## _retas com uma copia do script do heroi.
func _retas_com(s: GDScript) -> Array:
	var m := _abrir_na_arvore()
	var h: Node2D = m.get_node("Heroi")
	h.set_script(s)
	h.configurar(m, m.CASA_INICIAL_HEROI)
	var p := _retas(m, s)
	m.free()
	return p


## Trocas de direcao com o joystick oscilando entre 40 e 50 graus (abaixo-direita),
## partindo de "direita", e depois indo para 60 graus.
func _oscilando(s: GDScript) -> int:
	var atual := "direita"
	var trocas := 0
	for i in 120:
		var ang := deg_to_rad(45.0 + (5.0 if i % 2 == 0 else -5.0))
		var novo: String = s.direcao_de(Vector2.from_angle(ang), atual)
		if novo != atual:
			trocas += 1
			atual = novo
	var fim: String = s.direcao_de(Vector2.from_angle(deg_to_rad(60.0)), atual)
	if fim != atual:
		trocas += 1
	return trocas
