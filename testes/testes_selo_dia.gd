extends RefCounted
## Testes do lote D4 (o selo "Dia N" no HUD do mundo grande). Os numeros decididos estao escritos
## a mao (nao lidos do codigo testado). Cada regra tem copia quebrada que reprova:
## save) ao abrir um save ja de noite o selo nasce com "Dia N" e a lua;
## estilo) fonte 18, o fundo e a cor da letra do selo do topo;
## texto/desenho) nas 4 fases: "Dia N" sempre; sol amarelo, sol laranja, lua, lua;
## redesenho) conferir sem mudar o dia nem a fase nao refaz nada;
## virada) o relogio que passa da meia-noite do jogo vira "Dia N+1" com o sol, sem chamar o selo;
## toque) mouse_filter ignore em tudo, fora do hud_bloqueia; a loja e o painel do quartel por cima;
## lugar/vizinhos) 16 px da esquerda, 8 px abaixo da barra (tambem na torre, com a barra mais
##    baixa); em 1280x720 e 1600x720, com "Dia 100" e nome comprido, dentro da tela e sem
##    encostar na barra, nos avisos e nos botoes;
## torre) aparece no chao e na torre;
## antigas) some na base e na rua antigas.
## So confere se compila no lote; quem roda e o qa.

const SELO := "res://noite/selo_dia.gd"
const HUD := "res://ui/hud.gd"
const CENA_HUD := "res://ui/hud.tscn"
const CENA_MUNDO := "res://mundo/mundo.tscn"
const CENAS_ANTIGAS := ["res://base/base.tscn", "res://rua/rua.tscn"]

# numeros escritos a mao
const T0 := 1_800_000_000
const SEMENTE := 2027
const NASCIMENTO_2027 := Vector2i(106, 104)
const TELAS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 720)]
const DIA_SAVE := 3
const HORA_NOITE := 450.0
const HORA_ANTES_DA_VIRADA := 599.9
const PASSO_VIRADA := 0.2
const FONTE := 18
const MARGEM := 16.0
const ABAIXO := 8.0
const FOLGA := 2.0  ## px que o selo guarda dos vizinhos (nao encosta)
const DIA_GRANDE := 100
const NOME_COMPRIDO := "Bartolomeu Valente de Pedraforte"
## hora -> [desenho, cor]
const FASES := {
	100.0: ["sol", Color(1.0, 0.86, 0.22)],
	405.0: ["sol_entardecer", Color(0.95, 0.47, 0.13)],
	450.0: ["lua", Color(0.88, 0.9, 1.0)],
	585.0: ["lua", Color(0.88, 0.9, 1.0)],
}

var r
var jogo: Node
var save: Node


func rodar(executor, j: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	var relogio: int = jogo.relogio_teste
	var modo: String = jogo.modo_camera
	var hora: float = jogo.hora_do_dia
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	var da_base := _desligar_base()
	await _antigas()
	_sair()
	await _mundo()
	_sair()
	await _por_cima_copia()
	_sair()
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	jogo.novo_jogo()
	if texto_save != "":
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(texto_save)
		f.close()
	save.bloqueado = false
	save.carregar()
	jogo.hora_do_dia = hora
	jogo.modo_camera = modo
	jogo.relogio_teste = relogio
	_religar_base(da_base)


# ---------------------------------------------------------------- ajudantes

## O HUD da base do executor ouve a troca de modo: desliga enquanto o mundo esta aberto.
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
	jogo.relogio_do_dia_no_process = false
	save.bloqueado = false


## Copia de um arquivo com um trecho trocado. null se o trecho nao aparece uma vez ou nao compila.
func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


func _tela(t: Vector2i) -> void:
	r.root.size = t
	r.root.content_scale_size = t


## Poe no HUD "h" um selo do script "s" no lugar do de agora (mesma posicao na Raiz). Devolve o
## velho (fora da arvore) para _voltar_selo.
func _trocar_selo(h: Node, s: GDScript) -> Label:
	var velho: Label = h.selo_dia
	var raiz: Control = velho.get_parent()
	var i := velho.get_index()
	raiz.remove_child(velho)
	var novo: Label = s.new()
	raiz.add_child(novo)
	raiz.move_child(novo, i)
	novo.configurar(h.selo, h.get_node("Raiz/Topo"))
	h.selo_dia = novo
	h._aplicar_modo(jogo.modo_camera)
	return velho


func _voltar_selo(h: Node, velho: Label) -> void:
	var novo: Label = h.selo_dia
	var raiz: Control = novo.get_parent()
	var i := novo.get_index()
	raiz.remove_child(novo)
	novo.free()
	raiz.add_child(velho)
	raiz.move_child(velho, i)
	h.selo_dia = velho
	h._aplicar_modo(jogo.modo_camera)


func _todos_controles(n: Node) -> Array:
	var l := [n] if n is Control else []
	for f in n.get_children():
		l.append_array(_todos_controles(f))
	return l


# ---------------------------------------------------------------- a base e a rua antigas

func _erros_antigas(s: GDScript) -> Array:
	var p := []
	jogo.mundo_grande = false
	for cena in CENAS_ANTIGAS:
		var c: Node = load(cena).instantiate()
		r.root.add_child(c)
		await r.process_frame
		var velho: Label = _trocar_selo(c.hud, s) if s != null else null
		if c.hud.selo_dia == null or c.hud.selo_dia.is_visible_in_tree():
			p.append("antigas: o selo do dia aparece em %s" % cena.get_file())
		if velho != null:
			_voltar_selo(c.hud, velho)
		r.root.remove_child(c)
		c.free()
	return p


func _antigas() -> void:
	var p: Array = await _erros_antigas(null)
	r.checar("D4: o selo do dia some na base e na rua antigas", p.is_empty(), str(p))
	var s := _copia(SELO, "\tvisible = cena == Jogo.CENA_MUNDO", "\tvisible = true")
	r.checar("D4 copia quebrada (o selo em toda cena): o teste REPROVA",
		s != null and (await _erros_antigas(s)).any(func(x): return x.begins_with("antigas")))


# ---------------------------------------------------------------- no mundo

## Tudo do selo de agora do HUD do mundo "m" (aberto, com a vila fundada). Ao entrar: o selo
## acabou de nascer, no dia DIA_SAVE de noite.
func _erros_selo(m: Node) -> Array:
	var h: Node = m.hud
	var s: Label = h.selo_dia
	var p := []
	# save: nasceu certo, sem nada chamar
	if s.text != "Dia %d" % DIA_SAVE or s.desenho_atual() != "lua":
		p.append("save: de noite no dia %d o selo nasceu \"%s\" com %s" % [DIA_SAVE, s.text, s.desenho_atual()])
	# estilo
	var fundo: StyleBox = s.get_theme_stylebox("normal")
	var modelo: StyleBox = h.selo.get_theme_stylebox("normal")
	if s.get_theme_font_size("font_size") != FONTE or not fundo is StyleBoxFlat \
			or (fundo as StyleBoxFlat).bg_color != (modelo as StyleBoxFlat).bg_color \
			or s.get_theme_color("font_color") != h.selo.get_theme_color("font_color"):
		p.append("estilo: fonte %d, fundo ou cor da letra diferente do selo do topo" % s.get_theme_font_size("font_size"))
	# as 4 fases
	for hora in FASES:
		jogo.hora_do_dia = hora
		s.conferir()
		if s.text != "Dia %d" % DIA_SAVE:
			p.append("texto: na hora %d o selo diz \"%s\"" % [hora, s.text])
		if s.desenho_atual() != FASES[hora][0] or not s.cor_da_fase(jogo.fase()).is_equal_approx(FASES[hora][1]):
			p.append("desenho: na hora %d %s %s (era %s)" % [hora, s.desenho_atual(), s.cor_da_fase(jogo.fase()), FASES[hora]])
	await r.process_frame  # o _draw roda (um erro nele conta como falha)
	# a troca de fase redesenha; o desenho tem 4 px livres em cima e embaixo e nao cobre o texto
	var pintou := [0]
	var conta := func(): pintou[0] += 1
	s.desenho.draw.connect(conta)
	jogo.hora_do_dia = HORA_NOITE
	s.conferir()
	await r.process_frame
	s.desenho.draw.disconnect(conta)
	var area: Rect2 = s.desenho.get_rect()
	if pintou[0] == 0:
		p.append("pintar: mudou a fase e o desenho nao foi refeito")
	if area.position.y < 4.0 or area.end.y > s.size.y - 4.0 or fundo.content_margin_left < area.end.x:
		p.append("borda: o desenho %s encosta na borda ou no texto (selo %s)" % [area, s.size])
	# so refaz quando muda
	var n0: int = s.redesenhos
	s.conferir()
	s.conferir()
	jogo.segundo_passou.emit()
	if s.redesenhos != n0:
		p.append("redesenho: sem mudar o dia nem a fase refez %d vezes" % (s.redesenhos - n0))
	# a virada do dia, pelo relogio (o selo ouve sozinho)
	jogo.hora_do_dia = HORA_ANTES_DA_VIRADA
	s.conferir()
	jogo.avancar_relogio(PASSO_VIRADA)
	if jogo.dia != DIA_SAVE + 1 or s.text != "Dia %d" % (DIA_SAVE + 1) or s.desenho_atual() != "sol":
		p.append("virada: o dia virou para %d e o selo diz \"%s\" com %s" % [jogo.dia, s.text, s.desenho_atual()])
	jogo.dia = DIA_SAVE
	# o toque
	for c in _todos_controles(s):
		if c.mouse_filter != Control.MOUSE_FILTER_IGNORE or c.is_in_group("hud_bloqueia"):
			p.append("toque: %s pega o toque" % c.name)
	for painel in [h.loja, h.painel_quartel]:
		if painel.get_parent() != s.get_parent() or painel.get_index() < s.get_index():
			p.append("por cima: %s fica embaixo do selo" % painel.name)
	# no chao e na torre, no lugar
	for modo in ["chao", "torre"]:
		jogo.mudar_modo_camera(modo)
		await r.process_frame
		var topo: Control = h.get_node("Raiz/Topo")
		if not s.is_visible_in_tree():
			p.append("torre: o selo nao aparece no modo %s" % modo)
		var certo := Vector2(MARGEM, topo.position.y + topo.size.y + ABAIXO)
		if not s.position.is_equal_approx(certo):
			p.append("lugar: no modo %s em %s (era %s)" % [modo, s.position, certo])
	jogo.mudar_modo_camera("chao")
	# vizinhos, nas duas telas, com "Dia 100" e nome comprido
	jogo.dia = DIA_GRANDE
	jogo.personagem["nome"] = NOME_COMPRIDO
	h._atualizar_heroi()
	s.conferir()
	var avisos := [h.aviso, m.aviso_patio]
	for a in avisos:
		a.show()
	for t in TELAS:
		_tela(t)
		await r.process_frame
		await r.process_frame
		var raiz: Rect2 = h.get_node("Raiz").get_global_rect()
		var meu: Rect2 = s.get_global_rect()
		if not raiz.encloses(meu):
			p.append("vizinhos: em %s o selo %s sai da tela %s" % [t, meu, raiz])
		var vizinhos := [h.get_node("Raiz/Topo"), h.subir, h.descer, h.get_node("Raiz/Botoes"), h.fundar,
			h.em_breve, h.get_node("Desempenho")] + avisos
		for v in vizinhos:
			if meu.grow(FOLGA).intersects(v.get_global_rect()):
				p.append("vizinhos: em %s o selo %s encosta em %s %s" % [t, meu, v.name, v.get_global_rect()])
	for a in avisos:
		a.hide()
	_tela(TELAS[0])
	jogo.dia = DIA_SAVE
	jogo.hora_do_dia = HORA_NOITE
	return p


func _mundo() -> void:
	# o save ja de noite
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	jogo.dia = DIA_SAVE
	jogo.hora_do_dia = HORA_NOITE
	save.bloqueado = false
	save.salvar_agora()
	jogo.novo_jogo()
	save.carregar()
	_tela(TELAS[0])
	var m: Node = load(CENA_MUNDO).instantiate()
	r.root.add_child(m)
	m.heroi.pos_mapa = Vector2(NASCIMENTO_2027)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	m.atualizar_pedacos(NASCIMENTO_2027, -1)
	await r.process_frame
	if jogo.dia != DIA_SAVE or jogo.fase() != "noite" or not m.fundar_aqui():
		r.checar("D4: abrir o save de noite e fundar a vila", false, "dia %d fase %s" % [jogo.dia, jogo.fase()])
		r.root.remove_child(m)
		m.free()
		return
	var p: Array = await _erros_selo(m)
	r.checar("D4: o selo \"Dia N\" (save de noite, estilo, 4 fases, so refaz ao mudar, virada, sem toque, loja por cima, chao e torre, lugar e vizinhos em 1280 e 1600)",
		p.is_empty(), str(p))
	var copias := [
		["\ttext = TEXTO % d", "\ttext = TEXTO % Jogo.numero_da_noite()", "texto", "de dia o texto muda"],
		["\t\tJogo.FASE_ENTARDECER:\n\t\t\treturn SOL_ENTARDECER", "\t\tJogo.FASE_ENTARDECER:\n\t\t\treturn SOL", "desenho", "o entardecer com o sol do dia"],
		["\treturn LUA\n", "\treturn SOL if f == Jogo.FASE_AMANHECER else LUA\n", "desenho", "o amanhecer com o sol"],
		["const COR_SOL_ENTARDECER := Color(0.95, 0.47, 0.13)", "const COR_SOL_ENTARDECER := Color(1.0, 0.86, 0.22)", "desenho", "o sol do entardecer amarelo"],
		["\tif d == dia_mostrado and f == fase_mostrada:\n\t\treturn\n", "", "redesenho", "refaz sempre"],
		["\tJogo.relogio_marcou.connect(conferir)\n", "", "virada", "nao ouve o relogio"],
		["\tJogo.segundo_passou.connect(conferir)\n\tconferir()\n", "\tJogo.segundo_passou.connect(conferir)\n", "save", "nao confere ao nascer"],
		["const TAMANHO_FONTE := 18", "const TAMANHO_FONTE := 14", "estilo", "fonte 14"],
		["\tmouse_filter = Control.MOUSE_FILTER_IGNORE\n", "\tmouse_filter = Control.MOUSE_FILTER_STOP\n", "toque", "o selo pega o toque"],
		["\td.mouse_filter = Control.MOUSE_FILTER_IGNORE\n", "\td.mouse_filter = Control.MOUSE_FILTER_STOP\n", "toque", "o desenho pega o toque"],
		["const ABAIXO_DA_BARRA := 8.0", "const ABAIXO_DA_BARRA := -20.0", "lugar", "o selo em cima da barra"],
		["const MARGEM_ESQUERDA := 16.0", "const MARGEM_ESQUERDA := 0.0", "lugar", "o selo colado na borda"],
		["\tvisible = cena == Jogo.CENA_MUNDO", "\tvisible = cena == Jogo.CENA_MUNDO and Jogo.modo_camera == \"chao\"", "torre", "some na torre"],
		["\tdesenho.queue_redraw()\n", "", "pintar", "nao redesenha"],
		["LADO_DESENHO + 8.0", "LADO_DESENHO + 4.0", "borda", "o desenho na borda"],
		["\testilo.content_margin_left += LADO_DESENHO + ESPACO_DESENHO\n", "", "borda", "o texto em cima do desenho"],
	]
	for c in copias:
		var s := _copia(SELO, c[0], c[1])
		var quebrou := false
		if s != null:
			jogo.dia = DIA_SAVE
			jogo.hora_do_dia = HORA_NOITE
			var velho := _trocar_selo(m.hud, s)
			quebrou = (await _erros_selo(m)).any(func(x): return x.begins_with(c[2]))
			_voltar_selo(m.hud, velho)
		r.checar("D4 copia quebrada (%s): o teste REPROVA" % c[3], quebrou)
	r.root.remove_child(m)
	m.free()


# ---------------------------------------------------------------- loja por cima (copia do HUD)

## Um HUD sozinho (do script "s"; null = o de verdade) no mundo: a loja e o painel do quartel
## depois do selo na Raiz.
func _erros_por_cima(s: GDScript) -> Array:
	var h: Node = load(CENA_HUD).instantiate()
	if s != null:
		h.set_script(s)
	r.root.add_child(h)
	h.configurar_cena("mundo")
	var p := []
	for painel in [h.loja, h.painel_quartel]:
		if painel.get_index() < h.selo_dia.get_index():
			p.append("por cima: %s embaixo do selo" % painel.name)
	r.root.remove_child(h)
	h.free()
	return p


func _por_cima_copia() -> void:
	jogo.mundo_grande = true
	var p := _erros_por_cima(null)
	r.checar("D4: no HUD a loja e o painel do quartel vem depois do selo (abrem por cima)", p.is_empty(), str(p))
	var s := _copia(HUD, "\t_raiz.add_child(loja)\n", "\t_raiz.add_child(loja)\n\t_raiz.move_child(selo_dia, -1)\n")
	r.checar("D4 copia quebrada (o selo depois da loja): o teste REPROVA",
		s != null and _erros_por_cima(s).any(func(x): return x.begins_with("por cima")))
