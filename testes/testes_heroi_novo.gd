extends RefCounted
## Testes do heroi no jogo. Lote P1: o garoto da abertura (24x24, isometrico). Desde o lote 4
## da etapa 2 o jogo usa o heroi de cima (heroi/heroi_cima.tres, quadros 64x64, pe em 32,55);
## a arte isometrica antiga continua guardada.
## Chamado por rodar_testes.gd: rodar(r, mapa).

const ANIM_CIMA := "res://heroi/heroi_cima.tres"
const ANIM_P1 := "res://tropas/animacoes/heroi_novo.tres"
const ANIM_ANTIGO := "res://tropas/animacoes/heroi.tres"
## animacao, quadros, repete (tiras recebidas prontas, assets/LISTA.md)
const ANIMACOES := [["parado", 4, true], ["correndo", 6, true], ["ataque", 3, false], ["morrer", 4, false]]
const PE := Vector2(32, 55)


func rodar(r, mapa: Node) -> void:
	var heroi: Node2D = mapa.heroi
	r.checar("o heroi usa as animacoes do heroi de cima", heroi.sprite.sprite_frames.resource_path == ANIM_CIMA)
	var sf: SpriteFrames = load(ANIM_CIMA)
	var p := _problemas(sf)
	r.checar("heroi de cima: parado 4, correndo 6, ataque 3 e morrer 4 nas 4 direcoes retas, quadros 64x64 das tiras recebidas",
		p.is_empty(), str(p.slice(0, 5)))
	var torto: SpriteFrames = sf.duplicate(true)
	torto.set_animation_loop("morrer_baixo", true)
	r.checar("copia quebrada (desmaio repetindo): o teste REPROVA", not _problemas(torto).is_empty())

	r.checar("heroi de cima: o pe em x 32, y 55 do quadro (offset do sprite)",
		heroi.sprite.offset == -PE and heroi.sprite.centered == false)
	r.checar("a area de acerto (pe de 0,25 casa) nao mudou", is_equal_approx(heroi.RAIO_PE, 0.25))
	var pe_ok := true
	for a in ANIMACOES:
		for d in ["direita", "baixo", "cima", "esquerda"]:
			var nome: String = "%s_%s" % [a[0], d]
			for i in sf.get_frame_count(nome):
				var fim: int = sf.get_frame_texture(nome, i).get_image().get_used_rect().end.y
				if fim < PE.y or fim > PE.y + 1:
					pe_ok = false
	r.checar("todos os quadros pisam na linha do pe (o desenho termina na linha 55)", pe_ok)

	# desmaio nas 4 direcoes (tiras do 1a0d144): um heroi solto, fora do mapa, so para ver a animacao
	var erros_d := []
	for d in ["direita", "baixo", "cima", "esquerda"]:
		var h: Node2D = load("res://heroi/heroi.tscn").instantiate()
		h.ativo = false
		h.direcao = d
		h.get_node("Camera").enabled = false
		r.root.add_child(h)
		h.desmaiar()
		if h.sprite.animation != "morrer_" + d or not h.sprite.is_playing() or not h.desmaiado:
			erros_d.append("%s: %s" % [d, h.sprite.animation])
		r.root.remove_child(h)
		h.free()
	r.checar("desmaio nas 4 direcoes: toca morrer_<direcao> (direita, baixo, cima, esquerda)", erros_d.is_empty(), str(erros_d))

	var retrato: TextureRect = mapa.hud.get_node("Raiz/Topo/Linha/Heroi/Retrato")
	r.checar("HUD: retrato do heroi de cima (heroi_topdown.png, 48x48, sem aumentar quebrado)", retrato.texture != null
		and retrato.texture.resource_path == "res://assets/ui/retratos/heroi_topdown.png"
		and retrato.texture.get_size() == Vector2(48, 48) and retrato.custom_minimum_size == Vector2(48, 48))
	r.checar("retrato antigo (heroi_novo.png) continua guardado", ResourceLoader.exists("res://assets/ui/retratos/heroi_novo.png"))
	r.checar("heroi antigo e o do P1 continuam guardados (so saem depois do ok do Allan)",
		ResourceLoader.exists(ANIM_ANTIGO) and ResourceLoader.exists(ANIM_P1)
		and ResourceLoader.exists("res://assets/tropas_mini/heroi/parado_sudeste.png"))


func _problemas(sf: SpriteFrames) -> Array:
	var erros := []
	if sf.get_animation_names().size() != ANIMACOES.size() * 4:
		erros.append("%d animacoes" % sf.get_animation_names().size())
	for a in ANIMACOES:
		for d in ["direita", "baixo", "cima", "esquerda"]:
			var nome: String = "%s_%s" % [a[0], d]
			if not sf.has_animation(nome):
				erros.append("falta " + nome)
				continue
			if sf.get_frame_count(nome) != a[1] or sf.get_animation_loop(nome) != a[2]:
				erros.append("diferente " + nome)
				continue
			for i in a[1]:
				var t: AtlasTexture = sf.get_frame_texture(nome, i) as AtlasTexture
				if t == null or t.region != Rect2(i * 64, 0, 64, 64) \
						or t.atlas.resource_path != "res://assets/tropas_mini/heroi_topdown/%s.png" % nome:
					erros.append("quadro %s %d" % [nome, i])
	return erros
