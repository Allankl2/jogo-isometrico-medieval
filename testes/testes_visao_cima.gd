extends RefCounted
## Lote T1 da visao de cima: cena de teste em grade quadrada (testes/cenas/teste_cima.tscn),
## com tiles de cor lisa provisorios que o jogo de verdade nao pode usar.

const CENA := "res://testes/cenas/teste_cima.tscn"
const SCRIPT_CENA := "res://testes/cenas/teste_cima.gd"
const PASTA_LISOS := "res://assets/tiles/lisos/"
## Pastas que podem usar os tiles lisos (o resto e o jogo de verdade).
## Pastas fora do jogo de verdade (medidor/ so vai no APK de teste: testes_medidor.gd confere).
const PASTAS_DE_TESTE := ["res://testes/", "res://tools/", "res://assets/_preview/", "res://medidor/"]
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
	r.checar("chao da cena de teste com os tiles novos de cima (grama 4, terra 5 e agua 3 variacoes, 32x32, numa fonte so): cada casa com uma variacao do chao certo, e todas as variacoes de agua, grama e terra aparecem",
		p.is_empty(), str(p.slice(0, 3)))
	var ts: TileSet = m.chao.tile_set
	var folha: Image = (ts.get_source(m.FONTE_CHAO) as TileSetAtlasSource).texture.get_image()
	p = _folha(m, folha.duplicate(), ts)
	r.checar("chao numa folha so (folha_chao.png, uma textura): cada um dos 12 tiles igual, pixel a pixel, ao PNG recebido; TileSet com folga entre os tiles",
		p.is_empty(), str(p))
	var mexida: Image = folha.duplicate()
	mexida.convert(Image.FORMAT_RGBA8)
	mexida.set_pixel(32 + 5, 32 + 7, Color(1, 0, 1))  # um pixel da terra_2
	r.checar("copia quebrada (um pixel da folha diferente do PNG): o teste da folha REPROVA",
		_folha(m, mexida, ts).size() == 1)
	var sem_folga: TileSet = ts.duplicate(true)
	(sem_folga.get_source(m.FONTE_CHAO) as TileSetAtlasSource).use_texture_padding = false
	r.checar("copia quebrada (TileSet sem folga entre os tiles): o teste da folha REPROVA",
		not _folha(m, folha.duplicate(), sem_folga).is_empty())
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
	s.source_code = fonte.replace("not chao.get_cell_atlas_coords(casa) in BLOQUEIA", "true")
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


## Problemas no chao novo: cada casa com um tile da folha do chao que o MAPA pede, tudo
## numa fonte so (uma textura) e todas as variacoes aparecendo.
func _chao_novo(m: Node2D) -> Array:
	var p := []
	var usadas := {}
	var ts: TileSet = m.chao.tile_set
	if ts.get_source_count() != 1 or not ts.has_source(m.FONTE_CHAO) \
			or (ts.get_source(m.FONTE_CHAO) as TileSetAtlasSource).texture.resource_path != FOLHA:
		p.append("o chao nao esta numa fonte so com a folha (%d fontes)" % ts.get_source_count())
	for y in m.LADO:
		for x in m.LADO:
			var c := Vector2i(x, y)
			var letra: String = m.MAPA[y][x]
			var t: Vector2i = m.chao.get_cell_atlas_coords(c)
			usadas[t] = true
			if m.chao.get_cell_source_id(c) != m.FONTE_CHAO or not t in m.FONTE[letra]:
				p.append("casa %s (%s): tile %s" % [c, letra, t])
	for t in m.AGUA + m.GRAMA + m.TERRA:
		if not usadas.has(t):
			p.append("variacao %s nao aparece" % t)
	return p


const FOLHA := "res://assets/tiles/topdown/folha_chao.png"


## Problemas na folha do chao: cada tile (32x32) igual, pixel a pixel, ao PNG recebido; o
## TileSet com a folga da Godot entre os tiles (sem risco na emenda).
func _folha(m: Node2D, folha: Image, ts: TileSet) -> Array:
	var p := []
	if not (ts.get_source(m.FONTE_CHAO) as TileSetAtlasSource).use_texture_padding:
		p.append("TileSet sem a folga entre os tiles")
	folha.convert(Image.FORMAT_RGBA8)
	for par in [[m.GRAMA, "grama"], [m.TERRA, "terra"], [m.AGUA, "agua"]]:
		for i in (par[0] as Array).size():
			var t: Vector2i = par[0][i]
			var original: Image = (load("res://assets/tiles/topdown/%s/%s_%d.png" % [par[1], par[1], i + 1]) as Texture2D).get_image()
			original.convert(Image.FORMAT_RGBA8)
			var diferentes := 0
			for y in 32:
				for x in 32:
					if folha.get_pixel(t.x * 32 + x, t.y * 32 + y) != original.get_pixel(x, y):
						diferentes += 1
			if original.get_size() != Vector2i(32, 32) or diferentes > 0:
				p.append("%s_%d: %d pixels diferentes" % [par[1], i + 1, diferentes])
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
const QUADROS := {"parado": 4, "correndo": 6, "ataque": 3}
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
	p = _contra_agua(m)
	r.checar("empurrando reto contra a agua nas 4 direcoes: nao sai do lugar e fica em 'parado_<direcao>' em todos os passos, sem piscar para correndo",
		p.is_empty(), str(p))
	p = _ritmo(m)
	r.checar("correndo na cena: 1,7 casa (54,4 px) em 1 s; 10 quadros por segundo; com meio joystick, meia velocidade e meio ritmo (5,44 px de chao por quadro); escorregando na parede, o ritmo do chao andado; ao virar correndo, o mesmo numero de quadro",
		p.is_empty(), str(p))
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
	q.source_code = fonte.replace('	return preload("res://heroi/direcoes.gd").reta_de(v, atual)',
		'	var d: String = preload("res://heroi/direcoes.gd").reta_de(v, atual)\n	return "baixo" if d == "direita" else d')
	r.checar("copia quebrada (direita mostrando baixo): o teste das 4 direcoes REPROVA",
		q.source_code != fonte and q.reload() == OK and not _retas_com(q).is_empty())
	var na_agua := GDScript.new()
	na_agua.source_code = fonte.replace("	_animar(andou_px > 0.0, andou_px)", "	_animar(entrada != Vector2.ZERO, andou_px)")
	r.checar("copia quebrada (correndo no lugar contra a agua): o teste da agua REPROVA",
		na_agua.source_code != fonte and na_agua.reload() == OK and not _contra_agua_com(na_agua).is_empty())
	for quebra in [["velocidade 1,5", "const VELOCIDADE := 1.7", "const VELOCIDADE := 1.5"],
			["ritmo antigo de 13,6 quadros por segundo", "const QUADROS_POR_S_CORRENDO := 10.0", "const QUADROS_POR_S_CORRENDO := 13.6"],
			["quadro pelo tempo, nao pelo chao", "	_resto_px += px\n", "	_resto_px += PX_POR_QUADRO\n"],
			["volta ao quadro 0 ao virar", 'var quadro := sprite.frame if String(sprite.animation).begins_with("correndo_") else 0',
				'var quadro := sprite.frame if sprite.animation == nome else 0']]:
		var g := GDScript.new()
		g.source_code = fonte.replace(quebra[1], quebra[2])
		r.checar("copia quebrada (%s): o teste da corrida REPROVA" % quebra[0],
			g.source_code != fonte and g.reload() == OK and not _ritmo_com(g).is_empty())
	# a folga mora em heroi/direcoes.gd desde o lote 3 da etapa 2 (heroi do jogo, goblin e tropas)
	var fonte_dir := FileAccess.get_file_as_string("res://heroi/direcoes.gd")
	var f := GDScript.new()
	f.source_code = fonte_dir.replace("const FOLGA := 0.25", "const FOLGA := 0.0")
	r.checar("copia quebrada (sem folga na diagonal): o teste do joystick oscilando REPROVA",
		f.source_code != fonte_dir and f.reload() == OK and _oscilando(f, "reta_de") > 1)

	var arquivos := _arquivos_do_jogo("res://")
	var usam := []
	for c in arquivos:
		for marca in ["heroi_cima.gd", "heroi_cima_frames", "teste_cima.", "chao_cima", "folha_chao.png"]:
			if (arquivos[c] as String).contains(marca):
				usam.append(c)
	r.checar("o jogo de verdade nao usa a cena de teste (o chao de cima ele usa desde o lote 3 da etapa 2, nas folhas proprias; o heroi de cima desde o lote 4, por heroi/heroi_cima.tres)", usam.is_empty(), str(usam))


## SpriteFrames: 12 animacoes (parado 4, andando 6, ataque 3 sem repetir), quadros 64x64
## recortados em ordem das tiras recebidas.
func _quadros() -> void:
	var sf: SpriteFrames = load(FRAMES)
	var p := _problemas_quadros(sf)
	r.checar("SpriteFrames do heroi novo: parado (4), correndo (6, tiras 384x64) e ataque (3) nas 4 direcoes, quadros 64x64 das tiras recebidas (ataque roda uma vez); sem andando",
		p.is_empty(), str(p))
	var curto: SpriteFrames = sf.duplicate(true)
	curto.remove_frame("correndo_cima", 5)
	r.checar("copia quebrada (correndo_cima com 5 quadros): o teste dos quadros REPROVA",
		not _problemas_quadros(curto).is_empty())


func _problemas_quadros(sf: SpriteFrames) -> Array:
	var p := []
	if sf.get_animation_names().size() != 12:
		p.append("%d animacoes" % sf.get_animation_names().size())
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
	return p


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


## Problemas no andar e no ritmo do andando (heroi da cena m, sem ler o teclado).
func _ritmo(m: Node2D) -> Array:
	var p := []
	var h: Node2D = m.get_node("Heroi")
	var sp: AnimatedSprite2D = h.get_node("Sprite")
	# velocidade cheia, 1 s: 1,7 casa e 10 quadros
	h.pos_mapa = Vector2(5, 16)
	h.passo(Vector2.ZERO, DT)
	var quadros := 0
	var ultimo := -1
	for i in 30:
		h.passo(Vector2.RIGHT, DT)
		if sp.frame != ultimo:
			quadros += 1
			ultimo = sp.frame
	if absf(h.pos_mapa.x - 6.7) > 0.01:
		p.append("em 1 s andou %.3f casa" % (h.pos_mapa.x - 5.0))
	if absi(quadros - 10) > 1 or sp.animation != &"correndo_direita" or sp.is_playing():
		p.append("velocidade cheia: %d quadros em 1 s (%s)" % [quadros, sp.animation])
	# meio joystick: meia velocidade, 5 quadros em 1 s
	h.pos_mapa = Vector2(5, 16)
	h.passo(Vector2.ZERO, DT)
	quadros = 0
	ultimo = -1
	for i in 30:
		h.passo(Vector2(0.5, 0.0), DT)
		if sp.frame != ultimo:
			quadros += 1
			ultimo = sp.frame
	if absf(h.pos_mapa.x - 5.85) > 0.01 or absi(quadros - 5) > 1:
		p.append("meio joystick: %.3f casa, %d quadros" % [h.pos_mapa.x - 5.0, quadros])
	# escorregando na agua (lago x 6..9, y 5..7): encostado na margem (o corpo vai ate y 7,8),
	# na diagonal so anda em x, no ritmo do chao andado
	h.pos_mapa = Vector2(6.5, 7.81)
	h.passo(Vector2.ZERO, DT)
	var px := 0.0
	quadros = 0
	ultimo = -1
	for i in 30:
		var antes: Vector2 = h.pos_mapa
		h.passo(Vector2(1, -1).normalized(), DT)
		px += (h.pos_mapa - antes).length() * 32.0
		if sp.frame != ultimo:
			quadros += 1
			ultimo = sp.frame
	if absf(h.pos_mapa.y - 7.81) > 0.001 or px < 20.0 or absi(quadros - roundi(px / 5.44)) > 1:
		p.append("parede: %.1f px, %d quadros, y %.2f" % [px, quadros, h.pos_mapa.y])
	# virar correndo: mesmo quadro
	h.pos_mapa = Vector2(5, 16)
	h.passo(Vector2.ZERO, DT)
	for i in 10:  # 18,1 px: quadro 3 e sobra 1,8 px (o passinho da virada nao completa os 5,44 px)
		h.passo(Vector2.RIGHT, DT)
	var q: int = sp.frame
	h.passo(Vector2.DOWN, 0.001)
	if sp.animation != &"correndo_baixo" or sp.frame != q or q == 0:
		p.append("virou: %s quadro %d (antes %d)" % [sp.animation, sp.frame, q])
	return p


## Problemas empurrando reto contra a agua nas 4 direcoes: encosta e empurra mais 30 passos.
## Para baixo no lago x 0..3, y 18..19; para a direita, para cima e para a esquerda no lago
## x 6..9, y 5..7.
func _contra_agua(m: Node2D) -> Array:
	var p := []
	var h: Node2D = m.get_node("Heroi")
	var sp: AnimatedSprite2D = h.get_node("Sprite")
	for caso in [[Vector2(2, 16), Vector2.DOWN, "baixo"], [Vector2(4, 6), Vector2.RIGHT, "direita"],
			[Vector2(7, 10), Vector2.UP, "cima"], [Vector2(12, 6), Vector2.LEFT, "esquerda"]]:
		h.pos_mapa = caso[0]
		h.passo(Vector2.ZERO, DT)
		for i in 120:
			h.passo(caso[1], DT)
		var encostado: Vector2 = h.pos_mapa
		var erros := 0
		for i in 30:
			h.passo(caso[1], DT)
			if h.pos_mapa != encostado or sp.animation != StringName("parado_" + caso[2]) or not sp.is_playing():
				erros += 1
		if encostado.distance_to(caso[0]) < 0.5 or erros > 0:
			p.append("%s: encostou em %s, %d passos errados (%s)" % [caso[2], encostado, erros, sp.animation])
	return p


func _contra_agua_com(s: GDScript) -> Array:
	var m := _abrir_na_arvore()
	var h: Node2D = m.get_node("Heroi")
	h.set_script(s)
	h.configurar(m, m.CASA_INICIAL_HEROI)
	var p := _contra_agua(m)
	m.free()
	return p


## _ritmo com uma copia do script do heroi.
func _ritmo_com(s: GDScript) -> Array:
	var m := _abrir_na_arvore()
	var h: Node2D = m.get_node("Heroi")
	h.set_script(s)
	h.configurar(m, m.CASA_INICIAL_HEROI)
	var p := _ritmo(m)
	m.free()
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
func _oscilando(s: GDScript, metodo := "direcao_de") -> int:
	var atual := "direita"
	var trocas := 0
	for i in 120:
		var ang := deg_to_rad(45.0 + (5.0 if i % 2 == 0 else -5.0))
		var novo: String = s.call(metodo, Vector2.from_angle(ang), atual)
		if novo != atual:
			trocas += 1
			atual = novo
	var fim: String = s.call(metodo, Vector2.from_angle(deg_to_rad(60.0)), atual)
	if fim != atual:
		trocas += 1
	return trocas


# ================================================================ lote T3: APK medidor

const PRESETS := "res://export_presets.cfg"
## Arquivos de testes/ que o APK medidor leva (a cena de cima e o que ela usa); nenhum outro.
const LEVA_NO_MEDIDOR := ["testes/cenas/chao_cima.tres", "testes/cenas/heroi_cima.gd",
	"testes/cenas/heroi_cima.gd.uid", "testes/cenas/heroi_cima_frames.tres",
	"testes/cenas/teste_cima.gd", "testes/cenas/teste_cima.gd.uid", "testes/cenas/teste_cima.tscn"]
const Medidor := preload("res://medidor/medidor.gd")


func rodar_apk(executor) -> void:
	r = executor
	var presets := FileAccess.get_file_as_string(PRESETS)
	var arquivos := _arquivos_em("res://testes/")
	var normal := _levados(presets, "Android", arquivos)
	var medidor := _levados(presets, "Android medidor", arquivos)
	r.checar("APK do jogo de verdade (export \"Android\"): nao leva nenhum arquivo de testes/ (%d conferidos), nem a cena de cima" % arquivos.size(),
		arquivos.size() > 40 and normal.is_empty(), str(normal))
	r.checar("APK medidor: de testes/ leva so a cena de cima e o que ela usa (%d arquivos), nenhum teste" % medidor.size(),
		medidor == LEVA_NO_MEDIDOR, str(medidor))
	var normal_quebrado := presets.replace('exclude_filter="builds/*, testes/*,', 'exclude_filter="builds/*,')
	r.checar("copia quebrada (export normal sem tirar testes/): o teste do APK do jogo REPROVA",
		normal_quebrado != presets and not _levados(normal_quebrado, "Android", arquivos).is_empty())
	var medidor_quebrado := presets.replace("testes/testes_*, ", "")
	r.checar("copia quebrada (APK medidor levando os testes): o teste do APK medidor REPROVA",
		medidor_quebrado != presets and _levados(medidor_quebrado, "Android medidor", arquivos) != LEVA_NO_MEDIDOR)
	var sem_cena := presets.replace("testes/testes_*,", "testes/*,")
	r.checar("copia quebrada (APK medidor sem a cena de cima): o teste do APK medidor REPROVA",
		sem_cena != presets and _levados(sem_cena, "Android medidor", arquivos) != LEVA_NO_MEDIDOR)

	# o jogo de verdade nao abre a cena de cima: so o medidor registra, e sai ao fechar
	var telas: Node = r.root.get_node("Telas")
	var sem_registro: bool = not telas.cenas_extras.has("cima") and not telas.CENAS.has("cima")
	var med: CanvasLayer = Medidor.new()
	med.pasta = "user://teste_t3_medidor"
	med.gerar_mundos = false
	r.root.add_child(med)
	var registrou: bool = telas.cenas_extras.get("cima", "") == CENA
	var m := _abrir_na_arvore()
	med.cena_de_teste = m
	med._ver_cena_e_pedaco()
	var na_cima: bool = med.botao_cima.visible and med.botao_cima.text == "Sair" \
		and med.botao_cima.custom_minimum_size.y >= 80.0
	var inicio := Control.new()
	inicio.name = "TelaInicial"
	med.cena_de_teste = inicio
	med._ver_cena_e_pedaco()
	var no_inicio: bool = med.botao_cima.visible and med.botao_cima.text == "Cena de cima"
	var outra := Node2D.new()
	outra.name = "Base"
	med.cena_de_teste = outra
	med._ver_cena_e_pedaco()
	var some: bool = not med.botao_cima.visible
	med.cena_de_teste = null
	med.queue_free()
	await r.process_frame
	r.checar("so o medidor registra a cena de cima no Telas (o jogo nao tem); o botao (80 px) aparece na tela inicial, vira \"Sair\" na cena de cima, some nas outras; ao fechar o medidor o registro sai",
		sem_registro and registrou and na_cima and no_inicio and some and not telas.cenas_extras.has("cima"),
		"%s %s %s %s %s" % [sem_registro, registrou, na_cima, no_inicio, some])
	inicio.free()
	outra.free()
	for f in DirAccess.get_files_at("user://teste_t3_medidor"):
		DirAccess.remove_absolute("user://teste_t3_medidor/" + f)
	DirAccess.remove_absolute("user://teste_t3_medidor")

	# andar com o dedo: o joystick da tela leva o heroi; toque fora dele e o golpe
	var h: Node2D = m.get_node("Heroi")
	h.set_process(true)
	var p := _dedo(m)
	r.checar("cena de cima com o dedo: joystick para a direita anda para a direita com 'correndo_direita'; soltar para; toque fora do joystick da o golpe",
		p.is_empty(), str(p))
	m.free()
	var fonte := FileAccess.get_file_as_string(SCRIPT_HEROI)
	var g := GDScript.new()
	g.source_code = fonte.replace("		entrada = joystick.vetor\n", "		pass\n")
	var m2 := _abrir_na_arvore()
	var ok_copia := g.source_code != fonte and g.reload() == OK
	if ok_copia:
		var h2: Node2D = m2.get_node("Heroi")
		h2.set_script(g)
		h2.configurar(m2, m2.CASA_INICIAL_HEROI)
		h2.joystick = m2.get_node("Toque/Joystick")
	r.checar("copia quebrada (heroi ignorando o joystick): o teste do dedo REPROVA",
		ok_copia and not _dedo(m2).is_empty())
	m2.free()


## O botao de verdade: tela inicial -> "Cena de cima" -> cena de cima -> "Sair" -> tela
## inicial, trocando de cena pelo Telas. Chamado com a base aberta (no fim da rodada, com os
## outros testes que trocam de cena); volta para a base.
func botao_cima(executor) -> void:
	r = executor
	var pb := await _botao_de_verdade(Medidor)
	r.checar("botao do medidor de verdade: na tela inicial, \"Cena de cima\" abre a cena de cima pelo Telas; nela \"Sair\" volta para a tela inicial",
		pb.is_empty(), str(pb))
	var fonte_med := FileAccess.get_file_as_string("res://medidor/medidor.gd")
	var gm := GDScript.new()
	gm.source_code = fonte_med.replace('		telas.ir_para(NOME_CIMA, "salvo")\n', '		pass\n')
	var ok_med := gm.source_code != fonte_med and gm.reload() == OK
	r.checar("copia quebrada (botao \"Cena de cima\" sem abrir a cena): o teste do botao REPROVA",
		ok_med and not (await _botao_de_verdade(gm)).is_empty())


## Toca no botao do medidor (script s) pelo sinal do botao, como o dedo: da tela inicial
## para a cena de cima e de volta. Comeca e termina na cena que estava aberta (a base).
func _botao_de_verdade(s: GDScript) -> Array:
	var p := []
	var telas: Node = r.root.get_node("Telas")
	var antes: Node = r.current_scene
	var nome_antes: String = antes.nome_cena() if antes.has_method("nome_cena") else ""
	if not (telas.ir_para("inicio", "salvo") and await r._esperar_troca(antes)):
		return ["nao abriu a tela inicial"]
	var med: CanvasLayer = s.new()
	med.pasta = "user://teste_t3_botao"
	med.gerar_mundos = false
	r.root.add_child(med)
	await r.process_frame
	med._ver_cena_e_pedaco()
	if not (med.botao_cima.visible and med.botao_cima.text == "Cena de cima"):
		p.append("sem o botao na tela inicial")
	var inicio: Node = r.current_scene
	med.botao_cima.pressed.emit()
	if not await r._esperar_troca(inicio) or not r.current_scene.has_method("nome_cena") \
			or r.current_scene.nome_cena() != "cima":
		p.append("o botao nao abriu a cena de cima (%s)" % r.current_scene.name)
	else:
		med._ver_cena_e_pedaco()
		if not (med.botao_cima.visible and med.botao_cima.text == "Sair"):
			p.append("sem o Sair na cena de cima")
		var cima: Node = r.current_scene
		med.botao_cima.pressed.emit()
		if not await r._esperar_troca(cima) or r.current_scene.name != Medidor.NOME_INICIO:
			p.append("o Sair nao voltou para a tela inicial (%s)" % r.current_scene.name)
	med.queue_free()
	await r.process_frame
	for f in DirAccess.get_files_at("user://teste_t3_botao"):
		DirAccess.remove_absolute("user://teste_t3_botao/" + f)
	DirAccess.remove_absolute("user://teste_t3_botao")
	var agora: Node = r.current_scene
	if nome_antes != "" and not (telas.ir_para(nome_antes, "salvo") and await r._esperar_troca(agora)):
		p.append("nao voltou para %s" % nome_antes)
	return p


## Problemas ao andar com o joystick e tocar fora dele na cena m (aberta na arvore).
func _dedo(m: Node2D) -> Array:
	var p := []
	var h: Node2D = m.get_node("Heroi")
	var s: AnimatedSprite2D = h.get_node("Sprite")
	var joy: Control = m.get_node("Toque/Joystick")
	var antes: Vector2 = h.pos_mapa
	joy.vetor = Vector2.RIGHT
	for i in 15:
		h._process(DT)
	if not (h.pos_mapa.x > antes.x + 0.5 and is_equal_approx(h.pos_mapa.y, antes.y)):
		p.append("andou de %s para %s" % [antes, h.pos_mapa])
	if s.animation != "correndo_direita":
		p.append("animacao " + s.animation)
	joy.vetor = Vector2.ZERO
	var parou: Vector2 = h.pos_mapa
	h._process(DT)
	if h.pos_mapa != parou or s.animation != "parado_direita":
		p.append("nao parou (%s)" % s.animation)
	var toque := InputEventScreenTouch.new()
	toque.pressed = true
	toque.position = Vector2(1000, 300)
	m._unhandled_input(toque)
	if s.animation != "ataque_direita":
		p.append("toque sem golpe (%s)" % s.animation)
	return p


## Arquivos (caminho sem res://) dentro da pasta, de todas as subpastas.
func _arquivos_em(pasta: String) -> Array:
	var lista := []
	for f in DirAccess.get_files_at(pasta):
		lista.append(pasta.trim_prefix("res://") + f)
	for sub in DirAccess.get_directories_at(pasta):
		lista.append_array(_arquivos_em(pasta + sub + "/"))
	return lista


## Quais desses arquivos o export "nome" leva, pelo exclude_filter dele (a Godot compara
## cada filtro com o caminho, com e sem res://, e "*" pega qualquer coisa, barras tambem).
func _levados(presets: String, nome: String, arquivos: Array) -> Array:
	var filtros := []
	var atual := ""
	for linha in presets.split("\n"):
		if linha.begins_with("[preset.") and not "options" in linha:
			atual = ""
		elif linha.begins_with("name="):
			atual = linha.trim_prefix("name=").trim_prefix("\"").trim_suffix("\"")
		elif atual == nome and linha.begins_with("exclude_filter="):
			for f in linha.trim_prefix("exclude_filter=").trim_prefix("\"").trim_suffix("\"").split(","):
				if f.strip_edges() != "":
					filtros.append(f.strip_edges())
	var levados := []
	for a in arquivos:
		var tirado := false
		for f in filtros:
			if (a as String).matchn(f) or ("res://" + a).matchn(f):
				tirado = true
		if not tirado:
			levados.append(a)
	levados.sort()
	return levados
