extends RefCounted
## Testes do lote P1: o heroi novo (garoto da abertura) no jogo. A arte nova tem as mesmas
## animacoes, quadros, pe e area de acerto do heroi antigo: a luta nao muda.
## Chamado por rodar_testes.gd: rodar(r, mapa).

const ANIM_NOVO := "res://tropas/animacoes/heroi_novo.tres"
const ANIM_ANTIGO := "res://tropas/animacoes/heroi.tres"


func rodar(r, mapa: Node) -> void:
	var heroi: Node2D = mapa.heroi
	var novo: SpriteFrames = load(ANIM_NOVO)
	var antigo: SpriteFrames = load(ANIM_ANTIGO)
	r.checar("o heroi usa as animacoes do heroi novo", heroi.sprite.sprite_frames.resource_path == ANIM_NOVO)

	var erros := []
	for nome in antigo.get_animation_names():
		if not novo.has_animation(nome):
			erros.append("falta " + nome)
		elif novo.get_frame_count(nome) != antigo.get_frame_count(nome) \
				or novo.get_animation_speed(nome) != antigo.get_animation_speed(nome) \
				or novo.get_animation_loop(nome) != antigo.get_animation_loop(nome):
			erros.append("diferente " + nome)
		else:
			for i in novo.get_frame_count(nome):
				var t: Texture2D = novo.get_frame_texture(nome, i)
				if t == null or t.get_size() != Vector2(24, 24) or not t.atlas.resource_path.contains("heroi_novo"):
					erros.append("quadro %s %d" % [nome, i])
	r.checar("heroi novo: as 32 animacoes do antigo, com os mesmos quadros, velocidade e repeticao (24x24)",
		novo.get_animation_names().size() == 32 and erros.is_empty(), str(erros.slice(0, 5)))

	# pe e area de acerto: os mesmos numeros, para a luta nao mudar
	r.checar("heroi novo: o pe continua em x 11, y 21 (offset do sprite) e o rastro no mesmo lugar",
		heroi.sprite.offset == Vector2(-11, -21) and heroi.get_node("Rastro").offset == Vector2(-24, -40)
		and heroi.sprite.centered == false)
	r.checar("heroi novo: a area de acerto (pe de 0,25 casa) nao mudou", is_equal_approx(heroi.RAIO_PE, 0.25))
	var pe_igual := true
	for nome in ["parado_sudeste", "andar_noroeste", "golpe_vertical_nordeste", "morrer_sudoeste"]:
		for i in novo.get_frame_count(nome):
			var a: Image = novo.get_frame_texture(nome, i).get_image()
			var b: Image = antigo.get_frame_texture(nome, i).get_image()
			if a.get_used_rect().end.y != b.get_used_rect().end.y:
				pe_igual = false
	r.checar("heroi novo: os quadros pisam na mesma linha do antigo (pe na mesma altura)", pe_igual)

	var retrato: TextureRect = mapa.hud.get_node("Raiz/Topo/Linha/Heroi/Retrato")
	r.checar("HUD: retrato do heroi novo (48x48, sem aumentar quebrado)", retrato.texture != null
		and retrato.texture.resource_path == "res://assets/ui/retratos/heroi_novo.png"
		and retrato.custom_minimum_size == Vector2(48, 48))
	r.checar("heroi antigo continua guardado (so sai depois do ok do Allan no celular)",
		ResourceLoader.exists(ANIM_ANTIGO) and ResourceLoader.exists("res://assets/tropas_mini/heroi/parado_sudeste.png"))
