extends RefCounted
## Testes do lote T4: tropas lutando sozinhas na arena de teste (testes/cenas/arena_tropas.gd).
## A tropa vai ate o inimigo vivo mais perto que ve e para no alcance; o golpe sai uma vez por
## ataque, no quadro certo, respeitando o intervalo; o mago acerta a area (so ela); o
## arqueiro ataca de longe; a tropa morre com 0 de vida e para; alvo morto = procura o
## proximo; goblins nao atacam tropas; 10 tropas contra 5 goblins sem travar.
## Pedidos do QA, cada um com copia quebrada que reprova: a luta nao altera a ficha; duas
## tropas matando o mesmo inimigo no mesmo quadro nao dao dano duplo nem travam; Alt+Tab no
## meio do ataque nao da dano a mais. A arena fica parada e anda por passar(dt).
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save). Nao mexe na partida.

const Arena := preload("res://testes/cenas/arena_tropas.gd")
const Luta := preload("res://combate/luta_tropas.gd")
const DT := 1.0 / 30.0
## Teto do tempo de um passo da arena com 10 tropas e 5 goblins, no PC (provisorio).
const TETO_MS_QUADRO := 4.0
const TETO_MS_MEDIA := 1.0

var r
var jogo: Node
var arena: Node2D
var save: Node


func rodar(executor, j: Node, _m: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	_vai_ao_mais_perto()
	_um_golpe_por_ataque()
	_mago_em_area()
	_arqueiro_de_longe()
	_morre_e_para()
	_procura_o_proximo()
	_ficha_nao_muda()
	_mesmo_inimigo_mesmo_quadro()
	_alt_tab_no_ataque()
	_goblins_nao_atacam()
	_dez_contra_cinco()
	_mago_so_inimigos()
	_arena_nao_grava()
	_arena_nao_abre_no_jogo()
	_testes_fora_do_apk()
	_tirar_arena()
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

## Arena nova (script de verdade, ou uma copia quando "s" vem).
func _nova_arena(s: GDScript = null) -> Node2D:
	_tirar_arena()
	arena = Arena.new() if s == null else s.new()
	arena.name = "ArenaTropas"
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	r.root.add_child(arena)
	return arena


func _tirar_arena() -> void:
	if arena and is_instance_valid(arena):
		r.root.remove_child(arena)
		arena.free()
	arena = null


## Anda a arena ate cond() ficar true (no maximo "segundos"). true se ficou.
func _ate(cond: Callable, segundos: float) -> bool:
	for i in int(segundos / DT):
		if cond.call():
			return true
		arena.passar(DT)
	return cond.call()


func _andar(segundos: float) -> void:
	for i in int(segundos / DT):
		arena.passar(DT)


func _copia(de: String, para: String, de2 := "", para2 := "") -> GDScript:
	var fonte := FileAccess.get_file_as_string("res://tropas/tropa_luta.gd")
	if not de in fonte or (de2 != "" and not de2 in fonte):
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	if de2 != "":
		s.source_code = s.source_code.replace(de2, para2)
	return s if s.reload() == OK else null


## Tropa na arena, do script de verdade (s = null) ou de uma copia.
func _tropa(tipo: String, casa: Vector2, s: GDScript = null) -> Node2D:
	if s == null:
		return arena.criar_tropa(tipo, casa)
	var t: Node2D = s.new()
	t.name = "Copia%d" % arena.get_child_count()
	arena.add_child(t)
	t.configurar(arena, jogo.ficha_tropa(tipo), casa)
	return t


# ---------------------------------------------------------------- comportamento

func _vai_ao_mais_perto() -> void:
	_nova_arena()
	var s := _tropa("soldado", Vector2(2, 8))
	var longe: Node2D = arena.criar_alvo(Vector2(2, 15), 9999)   # 7 casas: fora da vista
	r.checar("inimigo fora da vista (7 casas, visao 6): a tropa fica parada", not _ate(
		func(): return s.alvo != null, 2.0) and s.estado == s.Estado.PARADO and s.pos_mapa == Vector2(2, 8))
	var a: Node2D = arena.criar_alvo(Vector2(7, 8), 9999)
	var b: Node2D = arena.criar_alvo(Vector2(8, 10), 9999)
	var chegou := _ate(func(): return s.estado == s.Estado.ATACAR, 10.0)
	var d: float = s.pos_mapa.distance_to(a.pos_mapa)
	r.checar("a tropa anda ate o inimigo mais perto e para no alcance (sem encostar em cima)", chegou
		and s.alvo == a and d <= 1.0 and d >= 1.0 * Luta.PARAR_NO_ALCANCE - 0.05, "d %.2f" % d)
	_andar(4.0)
	r.checar("e ataca so ele (o outro e o de longe nao apanham)", a.golpes.size() >= 2 and b.golpes.is_empty()
		and longe.golpes.is_empty())


## Um golpe por ataque, no quadro do golpe, com o dano da ficha e respeitando o intervalo.
func _cenario_golpes(s_script: GDScript) -> Dictionary:
	_nova_arena()
	var s := _tropa("soldado", Vector2(5, 8), s_script)
	var a: Node2D = arena.criar_alvo(Vector2(6, 8), 99999)
	var tempos := []
	var quadros := []
	for i in int(10.0 / DT):
		var antes: int = a.golpes.size()
		arena.passar(DT)
		if a.golpes.size() > antes:
			tempos.append(s._relogio)
			quadros.append(s.sprite.frame)
	var ataques := 0
	var sf: SpriteFrames = s.sprite.sprite_frames
	var periodo := maxf(s.ficha.intervalo_ataque, sf.get_frame_count("atacar_sudeste") / sf.get_animation_speed("atacar_sudeste"))
	var intervalo_ok := true
	for i in range(1, tempos.size()):
		if tempos[i] - tempos[i - 1] < s.ficha.intervalo_ataque - 0.01:
			intervalo_ok = false
	ataques = int(10.0 / periodo)
	return {"golpes": a.golpes.size(), "ataques": ataques, "quadros": quadros, "intervalo_ok": intervalo_ok,
		"dano_ok": a.golpes.all(func(x): return x == s.ficha.dano), "contados": s.golpes_dados}


func _um_golpe_por_ataque() -> void:
	var c := _cenario_golpes(null)
	r.checar("um golpe por ataque, todos no quadro do golpe (%d), com o dano da ficha (10)" % Luta.QUADRO_DANO,
		c.golpes >= c.ataques - 1 and c.golpes <= c.ataques + 1 and c.quadros.all(func(q): return q == Luta.QUADRO_DANO)
		and c.dano_ok and c.contados == c.golpes, str(c))
	r.checar("entre um golpe e outro passa pelo menos o intervalo da ficha", c.intervalo_ok and c.golpes >= 5, str(c))
	var s := _copia("	if _atacando and _golpe_pendente and sprite.frame == Luta.QUADRO_DANO:",
		"	if _atacando and sprite.frame >= Luta.QUADRO_DANO:")
	var q: Dictionary = _cenario_golpes(s) if s else {}
	r.checar("copia quebrada (golpe em todo quadro a partir do do golpe): o teste do um golpe por ataque REPROVA",
		s != null and q.golpes > q.ataques + 1, str(q))


func _mago_em_area() -> void:
	_nova_arena()
	var m := _tropa("mago", Vector2(2, 8))
	var alvo: Node2D = arena.criar_alvo(Vector2(5, 8), 9999)
	var junto: Node2D = arena.criar_alvo(Vector2(5.4, 8.8), 9999)    # 0,9 casa do alvo
	var fora: Node2D = arena.criar_alvo(Vector2(5.0, 9.6), 9999)     # 1,6 casa do alvo
	var ok := _ate(func(): return m.golpes_dados >= 1, 10.0)
	r.checar("o mago acerta o alvo e quem esta a ate 1 casa dele, e so eles", ok and m.alvo == alvo
		and alvo.golpes.size() == 1 and junto.golpes.size() == 1 and fora.golpes.is_empty()
		and alvo.golpes[0] == m.ficha.dano, "alvo %s junto %s fora %s" % [alvo.golpes, junto.golpes, fora.golpes])


func _arqueiro_de_longe() -> void:
	_nova_arena()
	var a := _tropa("arqueiro", Vector2(2, 8))
	var alvo: Node2D = arena.criar_alvo(Vector2(8, 8), 9999)  # 6 casas: no limite da visao
	var menor := INF
	for i in int(12.0 / DT):
		arena.passar(DT)
		menor = minf(menor, a.pos_mapa.distance_to(alvo.pos_mapa))
	r.checar("o arqueiro ataca de longe (alcance 4) e nunca encosta no alvo", alvo.golpes.size() >= 2
		and menor >= 4.0 * Luta.PARAR_NO_ALCANCE - 0.05 and menor <= 4.0, "mais perto %.2f, golpes %d" % [menor, alvo.golpes.size()])


func _morre_e_para() -> void:
	_nova_arena()
	var s := _tropa("soldado", Vector2(5, 8))
	var a: Node2D = arena.criar_alvo(Vector2(6, 8), 9999)
	_ate(func(): return a.golpes.size() >= 1, 5.0)
	var antes: int = a.golpes.size()
	r.checar("levar menos que a vida nao mata", s.receber_dano(40) and s.vida == 60 and s.esta_viva())
	s.receber_dano(60)
	_andar(5.0)
	r.checar("com 0 de vida a tropa morre (animacao morrer) e para de atacar", not s.esta_viva()
		and s.vida == 0 and a.golpes.size() == antes and not s.is_in_group("tropas")
		and String(s.sprite.animation).begins_with("morrer") and not s.receber_dano(10))


func _procura_o_proximo() -> void:
	_nova_arena()
	var s := _tropa("soldado", Vector2(5, 8))
	var a: Node2D = arena.criar_alvo(Vector2(6, 8), 10)
	var b: Node2D = arena.criar_alvo(Vector2(5, 11), 9999)
	var ok := _ate(func(): return not a.esta_vivo(), 5.0)
	var depois := _ate(func(): return b.golpes.size() >= 1, 8.0)
	r.checar("alvo morto: a tropa procura o proximo e ataca", ok and depois and s.alvo == b)


# ---------------------------------------------------------------- pedidos do QA

## A luta nao altera a ficha: duas tropas do mesmo tipo apanham diferente, lutam, e a
## ficha continua igual a do disco.
func _cenario_ficha(s_script: GDScript) -> bool:
	_nova_arena()
	var f: DadosTropa = jogo.ficha_tropa("soldado")
	var disco: DadosTropa = ResourceLoader.load("res://tropas/fichas/soldado.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	var s1 := _tropa("soldado", Vector2(5, 8), s_script)
	var s2 := _tropa("soldado", Vector2(5, 10), s_script)
	arena.criar_alvo(Vector2(6, 9), 9999)
	_andar(3.0)
	s1.receber_dano(30)
	s2.receber_dano(55)
	_andar(3.0)
	return s1.vida == 70 and s2.vida == 45 and f.vida == disco.vida and f.dano == disco.dano \
		and f.alcance == disco.alcance and f.velocidade == disco.velocidade \
		and f.intervalo_ataque == disco.intervalo_ataque and f.custo == disco.custo


func _ficha_nao_muda() -> void:
	r.checar("QA T4: duas tropas apanham (30 e 55) e lutam: cada uma tem a sua vida e a ficha continua igual a do disco",
		_cenario_ficha(null))
	var f: DadosTropa = jogo.ficha_tropa("soldado")
	var vida_ficha := f.vida
	var s := _copia("	vida = maxi(vida - dano, 0)\n", "	ficha.vida = maxi(ficha.vida - dano, 0)\n	vida = ficha.vida\n")
	var passou: bool = _cenario_ficha(s) if s else true
	f.vida = vida_ficha  # a copia mexeu na ficha da memoria: volta (o disco nunca muda)
	r.checar("copia quebrada (tira a vida da ficha): o teste da ficha REPROVA", s != null and not passou)
	r.checar("e a ficha da memoria voltou ao valor do disco", f.vida == 100)


## Duas tropas no mesmo quadro matando um alvo de 10 de vida (um golpe mata): so um golpe
## chega, nenhum depois de morto, e as duas vao para o proximo alvo.
func _cenario_mesmo_quadro(s_script: GDScript) -> Dictionary:
	_nova_arena()
	var s1 := _tropa("soldado", Vector2(7, 8), s_script)
	var s2 := _tropa("soldado", Vector2(9, 8), s_script)
	var a: Node2D = arena.criar_alvo(Vector2(8, 8), 10)
	var b: Node2D = arena.criar_alvo(Vector2(8, 12), 9999)
	var golpe_junto := false
	for i in int(5.0 / DT):
		var antes: int = s1.sprite.frame
		arena.passar(DT)
		if not a.esta_vivo():
			golpe_junto = s1.sprite.frame == Luta.QUADRO_DANO and s2.sprite.frame == Luta.QUADRO_DANO and antes != s1.sprite.frame
			break
	var seguiram := _ate(func(): return s1.alvo == b and s2.alvo == b and b.golpes.size() >= 2, 10.0)
	return {"golpes": a.golpes.size(), "depois_de_morto": a.depois_de_morto, "mortes": a.mortes,
		"junto": golpe_junto, "seguiram": seguiram}


func _mesmo_inimigo_mesmo_quadro() -> void:
	var c := _cenario_mesmo_quadro(null)
	r.checar("QA T4: duas tropas golpeiam o mesmo inimigo no mesmo quadro (teste valido)", c.junto, str(c))
	r.checar("QA T4: so um golpe chega, nenhum depois de morto, morre uma vez e as duas seguem para o proximo",
		c.golpes == 1 and c.depois_de_morto == 0 and c.mortes == 1 and c.seguiram, str(c))
	var s := _copia("	if alvo == null or not is_instance_valid(alvo) or not alvo.esta_vivo():\n		return\n	if pos_mapa",
		"	if alvo == null or not is_instance_valid(alvo):\n		return\n	if pos_mapa",
		"is_instance_valid(alvo) and alvo.esta_vivo() \\\n", "is_instance_valid(alvo) \\\n")
	var q: Dictionary = _cenario_mesmo_quadro(s) if s else {}
	r.checar("copia quebrada (nao confere se o alvo ainda esta vivo, nem ao golpear nem ao escolher): o teste do dano duplo REPROVA",
		s != null and q.depois_de_morto > 0, str(q))


## Alt+Tab logo depois de um golpe: o quadro de quem volta chega com 5 s. Nenhum golpe a
## mais nesse quadro (o proximo so sairia o intervalo da ficha, 1 s, depois do anterior).
func _cenario_alt_tab(s_script: GDScript) -> Dictionary:
	_nova_arena()
	var s := _tropa("soldado", Vector2(5, 8), s_script)
	var a: Node2D = arena.criar_alvo(Vector2(6, 8), 99999)
	_ate(func(): return a.golpes.size() == 1, 5.0)
	var antes: int = a.golpes.size()
	arena.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	arena.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	arena.passar(5.0)
	var no_quadro: int = a.golpes.size() - antes
	_andar(1.6)
	return {"no_quadro": no_quadro, "depois": a.golpes.size() - antes}


func _alt_tab_no_ataque() -> void:
	var c := _cenario_alt_tab(null)
	r.checar("QA T4: Alt+Tab no meio do ataque (quadro de 5 s): nenhum golpe a mais, e depois segue normal (1 golpe em 1,6 s)",
		c.no_quadro == 0 and c.depois == 1, str(c))
	var s := _copia("	var passo := minf(dt, Luta.PASSO_MAXIMO)\n", "	var passo := dt\n")
	var q: Dictionary = _cenario_alt_tab(s) if s else {}
	r.checar("copia quebrada (anda o tempo todo do quadro): o teste do Alt+Tab REPROVA", s != null and q.no_quadro > 0, str(q))


func _goblins_nao_atacam() -> void:
	_nova_arena()
	var s := _tropa("soldado", Vector2(5, 8))
	var g: Node2D = arena.criar_goblin(Vector2i(6, 8))
	var atacou := false
	for i in int(10.0 / DT):
		arena.passar(DT)
		if is_instance_valid(g) and g.estado == g.Estado.ATACAR:
			atacou = true
		if not g.esta_vivo():
			break
	r.checar("goblin perto da tropa nao ataca (a tropa nao perde vida) e a tropa mata o goblin",
		not atacou and s.vida == s.ficha.vida and not g.esta_vivo(), "vida %d goblin vivo %s" % [s.vida, g.esta_vivo()])


func _parada_sem_alvo(t: Node2D) -> bool:
	return t.alvo == null and t.estado == t.Estado.PARADO


func _dez_contra_cinco() -> void:
	_nova_arena()
	var tipos := ["soldado", "soldado", "soldado", "soldado", "arqueiro", "arqueiro", "arqueiro", "mago", "mago", "mago"]
	var tropas := []
	for i in tipos.size():
		tropas.append(_tropa(tipos[i], Vector2(2 + i % 2, 3 + i)))
	var goblins := []
	for i in 5:
		goblins.append(arena.criar_goblin(Vector2i(8, 4 + i * 2)))
	var maior := 0.0
	var total := 0.0
	var passos := 0
	while passos < int(90.0 / DT) and goblins.any(func(g): return g.esta_vivo()):
		var t0 := Time.get_ticks_usec()
		arena.passar(DT)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		maior = maxf(maior, ms)
		total += ms
		passos += 1
	_andar(2.0)
	var media := total / maxi(1, passos)
	r.checar("10 tropas contra 5 goblins: os 5 morrem e as tropas ficam paradas sem alvo (nao travam)",
		goblins.all(func(g): return not g.esta_vivo()) and tropas.all(_parada_sem_alvo), "%d passos" % passos)
	r.checar("10 tropas contra 5 goblins: cada passo da arena leva menos de %.1f ms (media < %.1f ms)" % [TETO_MS_QUADRO, TETO_MS_MEDIA],
		maior < TETO_MS_QUADRO and media < TETO_MS_MEDIA, "maior %.3f ms, media %.3f ms" % [maior, media])
	print("    (10 contra 5: %.1f s de luta, maior %.3f ms, media %.3f ms)" % [passos * DT, maior, media])


# ---------------------------------------------------------------- pedidos do QA (antes do push)

## O mago acerta so inimigos: um soldado aliado e um "heroi" (nao esta no grupo inimigos)
## parados dentro da area do golpe nao apanham.
func _cenario_mago_aliados(s_script: GDScript) -> Dictionary:
	_nova_arena()
	var m := _tropa("mago", Vector2(2, 8), s_script)
	var alvo: Node2D = arena.criar_alvo(Vector2(5, 8), 9999)
	var aliado: Node2D = _tropa("soldado", Vector2(5, 8.6))      # 0,6 casa do alvo
	var heroi: Node2D = arena.criar_alvo(Vector2(5.6, 8), 9999)  # 0,6 casa do alvo
	heroi.name = "HeroiNaArea"
	heroi.remove_from_group("inimigos")
	var ok := _ate(func(): return m.golpes_dados >= 2, 12.0)
	return {"mago_golpeou": ok, "alvo": alvo.golpes.size(), "vida_aliado": aliado.vida,
		"vida_cheia": aliado.ficha.vida, "heroi": heroi.golpes.size()}


func _mago_so_inimigos() -> void:
	var c := _cenario_mago_aliados(null)
	r.checar("QA T4: o mago acerta so inimigos: tropa aliada e heroi dentro da area nao apanham",
		c.mago_golpeou and c.alvo >= 2 and c.vida_aliado == c.vida_cheia and c.heroi == 0, str(c))
	var s := _copia("		for e in Luta.alvos_da_area(centro, mapa.inimigos()):\n			e.receber_golpe(ficha.dano, Vector2.ZERO)\n",
		"		for e in mapa.get_children():\n			if e != self and \"pos_mapa\" in e and centro.distance_to(e.pos_mapa) <= Luta.RAIO_AREA_MAGO + 0.001:\n				if e.has_method(\"receber_golpe\"):\n					e.receber_golpe(ficha.dano, Vector2.ZERO)\n				elif e.has_method(\"receber_dano\"):\n					e.receber_dano(ficha.dano)\n")
	var q: Dictionary = _cenario_mago_aliados(s) if s else {}
	r.checar("copia quebrada (o mago acerta todo mundo na area): o teste do mago REPROVA",
		s != null and (q.vida_aliado < q.vida_cheia or q.heroi > 0), str(q))


## A arena nao grava o save: abrir a arena e uma luta inteira, com goblin e tropa
## morrendo, nao emitem estado_mudou, nao gravam e deixam o estado do Jogo e o arquivo do
## save iguais. A contagem comeca ANTES de criar a arena (pega gravacao no _ready dela).
func _cenario_save(s_script: GDScript, arena_script: GDScript = null) -> Dictionary:
	var mudancas := [0]
	var contar := func(): mudancas[0] += 1
	jogo.estado_mudou.connect(contar)
	var gravacoes_antes: int = save.gravacoes
	var arquivo_antes := FileAccess.get_file_as_string(save.caminho)
	var estado_antes := JSON.stringify(jogo.exportar_estado())
	_nova_arena(arena_script)
	var s := _tropa("soldado", Vector2(5, 8), s_script)
	var m := _tropa("mago", Vector2(4, 9), s_script)
	var g: Node2D = arena.criar_goblin(Vector2i(6, 8))
	_ate(func(): return not g.esta_vivo(), 10.0)
	s.receber_dano(9999)
	_andar(3.0)
	jogo.estado_mudou.disconnect(contar)
	return {"goblin_morreu": not g.esta_vivo(), "tropa_morreu": not s.esta_viva(), "mago_vivo": m.esta_viva(),
		"estado_mudou": mudancas[0], "gravacoes": save.gravacoes - gravacoes_antes,
		"arquivo_igual": FileAccess.get_file_as_string(save.caminho) == arquivo_antes,
		"estado_igual": JSON.stringify(jogo.exportar_estado()) == estado_antes}


func _arena_nao_grava() -> void:
	var c := _cenario_save(null)
	r.checar("QA T4: luta na arena com goblin e tropa morrendo: nada avisa mudanca, nada grava, save e estado do Jogo iguais",
		c.goblin_morreu and c.tropa_morreu and c.estado_mudou == 0 and c.gravacoes == 0
		and c.arquivo_igual and c.estado_igual, str(c))
	var s := _copia("	morreu.emit(self)\n", "	morreu.emit(self)\n	Jogo.marcar_mudanca()\n	Save.salvar_agora()\n")
	var q: Dictionary = _cenario_save(s) if s else {}
	r.checar("copia quebrada (tropa que morre avisa e grava o save): o teste do save REPROVA",
		s != null and q.tropa_morreu and (q.estado_mudou > 0 or q.gravacoes > 0), str(q))
	var fonte := FileAccess.get_file_as_string("res://testes/cenas/arena_tropas.gd")
	var a := GDScript.new()
	a.source_code = fonte.replace("	queue_redraw()\n", "	queue_redraw()\n	Jogo.marcar_mudanca()\n	Save.salvar_agora()\n")
	var a_ok: bool = a.source_code != fonte and a.reload() == OK
	var qa: Dictionary = _cenario_save(null, a) if a_ok else {}
	r.checar("copia quebrada (a arena grava o save no _ready, ao abrir): o teste do save REPROVA",
		a_ok and qa.gravacoes > 0 and qa.estado_mudou > 0, str(qa))


## Quem, fora dos testes, chega na arena (nome do arquivo numa linha que nao e comentario)
## ou a lista como tela.
func _quem_abre_arena(arquivos: Dictionary, cenas: Dictionary) -> Array:
	var achados := []
	for caminho in arquivos:
		for linha in String(arquivos[caminho]).split("\n"):
			if linha.strip_edges().begins_with("#"):
				continue  # comentario que cita a arena nao abre nada
			if caminho == "res://export_presets.cfg" and linha.begins_with("exclude_filter="):
				continue  # o filtro do export que TIRA a arena do APK medidor nao abre nada
			if "arena_tropas" in linha or "alvo_treino" in linha:
				achados.append(caminho)
				break
	for nome in cenas:
		if "testes/" in String(cenas[nome]):
			achados.append("Telas.CENAS[%s]" % nome)
	return achados


func _arquivos_do_jogo(pasta: String, saida: Dictionary) -> void:
	for sub in DirAccess.get_directories_at(pasta):
		var caminho := pasta.path_join(sub)
		# medidor/ so vai no APK de teste (testes_medidor.gd confere): pode abrir a cena de cima
		if caminho in ["res://testes", "res://medidor", "res://assets/_preview", "res://.godot", "res://builds"]:
			continue
		_arquivos_do_jogo(caminho, saida)
	for arq in DirAccess.get_files_at(pasta):
		if arq.get_extension() in ["gd", "tscn", "tres", "godot", "cfg"]:
			saida[pasta.path_join(arq)] = FileAccess.get_file_as_string(pasta.path_join(arq))


## A arena e so de teste: nenhum script, cena, recurso ou configuracao do jogo fala dela,
## nenhuma tela do Telas e ela, e a cena inicial do projeto nao e ela.
func _arena_nao_abre_no_jogo() -> void:
	var arquivos := {}
	_arquivos_do_jogo("res://", arquivos)
	var telas: Node = r.root.get_node("Telas")
	var achados := _quem_abre_arena(arquivos, telas.CENAS)
	var inicial := String(ProjectSettings.get_setting("application/run/main_scene"))
	r.checar("QA T4: a arena nao abre de nenhum lugar do jogo (%d arquivos fora de testes/, telas e cena inicial)" % arquivos.size(),
		arquivos.size() > 50 and "res://autoload/telas.gd" in arquivos and achados.is_empty()
		and not "testes/" in inicial, str(achados))
	# copias quebradas: o Telas ganha a arena como tela; um botao da base abre a arena
	var telas_quebrado := arquivos.duplicate()
	var de := "\"nome\": \"res://personagem/tela_nome.tscn\"}"
	telas_quebrado["res://autoload/telas.gd"] = String(arquivos["res://autoload/telas.gd"]).replace(de,
		"\"nome\": \"res://personagem/tela_nome.tscn\", \"arena\": \"res://testes/cenas/arena_tropas.gd\"}")
	var cenas_quebradas: Dictionary = telas.CENAS.duplicate()
	cenas_quebradas["arena"] = "res://testes/cenas/arena_tropas.gd"
	r.checar("copia quebrada (a arena vira uma tela do Telas): o teste da arena REPROVA",
		de in String(arquivos["res://autoload/telas.gd"]) and _quem_abre_arena(telas_quebrado, cenas_quebradas).size() == 2)
	var base_quebrada := arquivos.duplicate()
	base_quebrada["res://base/mapa_base.gd"] = String(arquivos["res://base/mapa_base.gd"]) \
		+ "\nfunc _abrir_arena() -> void:\n\tadd_child(preload(\"res://testes/cenas/arena_tropas.gd\").new())\n"
	r.checar("copia quebrada (a base abre a arena): o teste da arena REPROVA",
		_quem_abre_arena(base_quebrada, telas.CENAS) == ["res://base/mapa_base.gd"])


## Pastas fora do APK: testes/ e assets/_preview/ no exclude_filter do export do Android.
## So e seguro porque nada do jogo carrega um arquivo de res://testes/.
func _filtro_tira_do_apk(presets: String, arquivos: Dictionary) -> Array:
	var problemas := []
	var filtros := 0
	for linha in presets.split("\n"):
		if not linha.begins_with("exclude_filter="):
			continue
		filtros += 1  # cada export tira as tres pastas; o do medidor (T3) leva so a cena de
		# teste da visao de cima de testes/ (testes_visao_cima.gd confere arquivo por arquivo)
		var medidor := "testes/testes_*" in linha and not "testes/*" in linha
		for pasta in ["builds/*", "assets/_preview/*"] + ([] if medidor else ["testes/*"]):
			if not pasta in linha:
				problemas.append("filtro %d sem %s" % [filtros, pasta])
	if filtros == 0:
		problemas.append("nenhum filtro")
	for caminho in arquivos:
		if caminho == "res://export_presets.cfg":
			continue
		for linha in String(arquivos[caminho]).split("\n"):
			if not linha.strip_edges().begins_with("#") and "res://testes/" in linha:
				problemas.append(caminho + " usa res://testes/")
				break
	return problemas


func _testes_fora_do_apk() -> void:
	var arquivos := {}
	_arquivos_do_jogo("res://", arquivos)
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	var achados := _filtro_tira_do_apk(presets, arquivos)
	r.checar("APK: o export do Android tira testes/ e assets/_preview/, e nada do jogo carrega res://testes/",
		presets != "" and achados.is_empty(), str(achados))
	var sem := presets.replace("builds/*, testes/*, assets/_preview/*", "builds/*")
	r.checar("copia quebrada (filtro so com builds/): o teste do APK REPROVA",
		sem != presets and _filtro_tira_do_apk(sem, arquivos).size() >= 2)
	var quebrado := arquivos.duplicate()
	quebrado["res://base/mapa_base.gd"] = String(arquivos["res://base/mapa_base.gd"]) \
		+ "\nconst Alvo := preload(\"res://testes/cenas/alvo_treino.gd\")\n"
	r.checar("copia quebrada (a base carrega um arquivo de testes/, que faltaria no APK): o teste do APK REPROVA",
		_filtro_tira_do_apk(presets, quebrado) == ["res://base/mapa_base.gd usa res://testes/"])
