extends RefCounted
## Testes do lote R4: goblins (nascer, estados, vez de atacar, dano, morte, renascer),
## moedas e o desmaio do heroi. Roda com a rua aberta.

const Goblin := preload("res://inimigos/goblin.gd")

var r
var rua: Node
var heroi: Node2D
var jogo: Node
var bando: Node
var casa_livre := Vector2i(-1, -1)


## Primeira parte, logo ao abrir a rua: o bando inicial.
func nascimento(executor, j: Node, mapa_rua: Node) -> void:
	_ligar(executor, j, mapa_rua)
	var g: Array = bando.vivos()
	r.checar("ficha do goblin: vida 30, velocidade 1,35 casa/s (decisao do Allan na etapa 2; dano 6, intervalo 0,8)",
		Goblin.FICHA.vida == 30 and is_equal_approx(Goblin.FICHA.velocidade, 1.35)
		and Goblin.FICHA.dano == 6 and is_equal_approx(Goblin.FICHA.intervalo_ataque, 0.8))
	r.checar("a rua abre com 3 a 5 goblins", g.size() >= 3 and g.size() <= 5, str(g.size()))
	var erros := []
	for a in g:
		var c := Vector2i(roundi(a.pos_mapa.x), roundi(a.pos_mapa.y))
		if rua.nivel_em(c) != 2:
			erros.append([c, "nivel %d" % rua.nivel_em(c)])
		if a.pos_mapa.distance_to(heroi.pos_mapa) < bando.DISTANCIA_MINIMA_HEROI:
			erros.append([c, "perto do heroi"])
		if a.get_parent() != rua.objetos:
			erros.append([c, "fora de Objetos (y_sort)"])
	r.checar("goblins nascem na corrupcao (nivel 2), a 8 casas ou mais do heroi", erros.is_empty(), str(erros))
	var buscas := {}
	for a in g:
		buscas[snappedf(a._busca, 0.001)] = true
	r.checar("goblins procuram o heroi em horarios alternados", buscas.size() == g.size(), str(buscas.keys()))
	r.checar("goblins nao entram no save", not JSON.stringify(jogo.exportar_estado()).contains("oblin"))
	# QA (etapa 2): o andar acompanha o chao. Perseguindo a 1,35 casa/s (43,2 px/s) passa um
	# quadro a cada 4,5 px, como antes (36 px/s a 8 quadros/s): 9,6 quadros/s, escala 1,2;
	# vagando (metade da velocidade) vai na metade do ritmo
	var a0: Node = g[0]
	var antes_estado = a0.estado
	a0.estado = a0.Estado.PERSEGUIR
	a0._animar("andar")
	var perseguindo: float = a0.sprite.speed_scale
	a0.estado = a0.Estado.VAGANDO
	a0._animar("andar")
	var vagando: float = a0.sprite.speed_scale
	a0._animar("parado")
	var parado: float = a0.sprite.speed_scale
	a0.estado = antes_estado
	r.checar("goblin: o andar acompanha a velocidade (perseguindo x1,2, vagando x0,6, parado x1)",
		is_equal_approx(perseguindo, 1.2) and is_equal_approx(vagando, 0.6) and is_equal_approx(parado, 1.0),
		"%s %s %s" % [perseguindo, vagando, parado])
	bando.limpar()


func _ligar(executor, j: Node, mapa_rua: Node) -> void:
	r = executor
	jogo = j
	rua = mapa_rua
	heroi = rua.heroi
	bando = rua.goblins


## Segunda parte: comportamento, moedas e renascer (depois dos testes do combate).
func rodar(executor, j: Node, mapa_rua: Node) -> void:
	_ligar(executor, j, mapa_rua)
	bando.limpar()
	await r.process_frame
	_achar_area()
	if casa_livre.x < 0:
		return
	_estados()
	_vez_de_atacar()
	await _dano_no_heroi()
	await _golpe_e_morte()
	await _moedas()
	await _renascer()
	_status_na_luta()  # depois das moedas: ele limpa o bando
	bando.limpar()
	jogo.curar_heroi()
	heroi._invencivel = 0.0


func _achar_area() -> void:
	for y in range(6, rua.TAMANHO - 6):
		for x in range(6, rua.TAMANHO - 6):
			var ok := true
			for dy in range(-5, 6):
				for dx in range(-5, 6):
					ok = ok and rua.cabe(Vector2(x + dx, y + dy), 0.25, true)
			if ok:
				casa_livre = Vector2i(x, y)
				break
		if casa_livre.x >= 0:
			break
	r.checar("achei area livre de 11x11 para os goblins (teste valido)", casa_livre.x >= 0)
	_heroi_em(Vector2(casa_livre))


func _heroi_em(p: Vector2) -> void:
	heroi.pos_mapa = p
	heroi.position = heroi.mundo_de(p)
	heroi.camera.reset_smoothing()


## Goblin parado (sem _process: o teste anda passo a passo).
func _goblin(rel: Vector2) -> Node2D:
	var g: Node2D = bando.nascer(Vector2i(casa_livre) + Vector2i(rel))
	g.set_process(false)
	return g


func _agir(g: Node2D, vezes: int, dt := 0.1) -> void:
	for i in vezes:
		g.pensar()
		g._relogio += dt
		g._agir(dt)


func _estados() -> void:
	var longe := _goblin(Vector2(6, 0))
	longe.pensar()
	r.checar("heroi a 6 casas: goblin nao persegue", longe.estado in [Goblin.Estado.PARADO, Goblin.Estado.VAGANDO])
	var perto := _goblin(Vector2(4, 0))
	perto.pensar()
	r.checar("heroi a 4 casas: goblin persegue", perto.estado == Goblin.Estado.PERSEGUIR)
	var d0: float = perto.pos_mapa.distance_to(heroi.pos_mapa)
	_agir(perto, 3)
	r.checar("perseguindo, chega mais perto (velocidade 36 px/s = 2 casas/s)",
		perto.pos_mapa.distance_to(heroi.pos_mapa) < d0 - 0.4 and perto.sprite.animation.begins_with("andar"),
		"%s -> %s" % [d0, perto.pos_mapa.distance_to(heroi.pos_mapa)])
	_agir(perto, 20)
	r.checar("a 1 casa passa a atacar", perto.estado == Goblin.Estado.ATACAR and bando.tem_vez(perto)
		and perto.pos_mapa.distance_to(heroi.pos_mapa) <= 1.1,
		"estado %s dist %s" % [perto.estado, perto.pos_mapa.distance_to(heroi.pos_mapa)])
	_heroi_em(Vector2(casa_livre) + Vector2(-5, 0))
	perto.pensar()
	r.checar("heroi se afastou um pouco: volta a perseguir e solta a vez",
		perto.estado == Goblin.Estado.PERSEGUIR and not bando.tem_vez(perto))
	perto.pos_mapa = Vector2(casa_livre) + Vector2(5, 0)
	perto.pensar()
	r.checar("heroi a mais de 9 casas: volta para onde nasceu", perto.estado == Goblin.Estado.VOLTAR)
	_agir(perto, 40)
	r.checar("voltou e ficou parado perto de casa", perto.estado in [Goblin.Estado.PARADO, Goblin.Estado.VAGANDO]
		and perto.pos_mapa.distance_to(perto.origem) < 3.5, str(perto.pos_mapa.distance_to(perto.origem)))
	_heroi_em(Vector2(casa_livre))
	bando.limpar()


func _vez_de_atacar() -> void:
	var gs := [_goblin(Vector2(1, 0)), _goblin(Vector2(0, 1)), _goblin(Vector2(-1, 0))]
	for g in gs:
		g.pos_mapa = Vector2(casa_livre) + (g.pos_mapa - Vector2(casa_livre)) * 0.95
		g.estado = Goblin.Estado.PERSEGUIR
		g.pensar()
	var atacando := gs.filter(func(g): return g.estado == Goblin.Estado.ATACAR)
	r.checar("no maximo 2 goblins atacam ao mesmo tempo", atacando.size() == 2 and bando.atacantes.size() == 2,
		str(atacando.size()))
	var fora: Node2D = gs.filter(func(g): return g.estado != Goblin.Estado.ATACAR)[0]
	fora.pos_mapa = Vector2(casa_livre) + Vector2(-4, 0)
	_agir(fora, 30)
	var d: float = fora.pos_mapa.distance_to(heroi.pos_mapa)
	r.checar("o terceiro espera em volta (uns 1,8 casa), sem atacar", fora.estado == Goblin.Estado.PERSEGUIR
		and d > 1.5 and d < 2.2, "dist %s" % d)
	atacando[0].morrer()
	fora.pensar()
	fora.pos_mapa = heroi.pos_mapa + Vector2(-0.95, 0)
	fora.pensar()
	r.checar("quando um morre, o que esperava ganha a vez", fora.estado == Goblin.Estado.ATACAR)
	bando.limpar()


func _dano_no_heroi() -> void:
	jogo.curar_heroi()
	heroi._invencivel = 0.0
	var g := _goblin(Vector2(1, 0))
	g.pos_mapa = heroi.pos_mapa + Vector2(0.95, 0)
	g.estado = Goblin.Estado.PERSEGUIR
	g.pensar()
	g._relogio = 10.0
	g._agir(0.01)
	r.checar("atacando: toca a animacao atacar virado para o heroi", g._atacando
		and g.sprite.animation == "atacar_noroeste", g.sprite.animation)
	r.checar("quadro 1 do ataque nao machuca", jogo.heroi.vida == 100)
	g.sprite.frame = 1
	r.checar("quadro 2 do ataque: heroi perde 6", jogo.heroi.vida == 94, str(jogo.heroi.vida))
	r.checar("0,5 s sem levar dano: outro golpe logo depois nao pega", not g.golpear_heroi() and jogo.heroi.vida == 94)
	g._ao_repetir()
	g._agir(0.01)
	r.checar("intervalo de 0,8 s entre ataques", not g._atacando)
	g._relogio += 0.8
	g._agir(0.01)
	r.checar("depois do intervalo ataca de novo", g._atacando)
	heroi._invencivel = 0.0
	heroi.pos_mapa += Vector2(-1.5, 0)
	r.checar("heroi saiu do alcance: o golpe erra", not g.golpear_heroi() and jogo.heroi.vida == 94)
	_heroi_em(Vector2(casa_livre))
	jogo.curar_heroi()
	bando.limpar()
	await r.process_frame


func _golpe_e_morte() -> void:
	var g := _goblin(Vector2(1, 0))
	var antes: Vector2 = g.pos_mapa
	g.receber_golpe(12, Vector2(0.3, 0))
	r.checar("goblin leva golpe: vida 30 -> 18, pisca em branco, empurrado 0,3 casa",
		g.vida == 18 and g.sprite.modulate.r > 1.5 and is_equal_approx(g.pos_mapa.x, antes.x + 0.3),
		"vida %d mod %s pos %s" % [g.vida, g.sprite.modulate, g.pos_mapa])
	var parede := _goblin(Vector2(3, 0))
	parede.pos_mapa = Vector2(rua.LARGURA_FOSSO, rua.LINHA_PONTE + 3) + Vector2(0.3, 0)
	parede.receber_golpe(1, Vector2(-0.3, 0))
	r.checar("empurrao respeita a colisao (nao cai no fosso)", rua.cabe(parede.pos_mapa, 0.25, true),
		str(parede.pos_mapa))
	r.checar("ficha continua com vida 30 (so leitura)", Goblin.FICHA.vida == 30)
	var moedas_antes: int = bando.moedas.size()
	var inicio := Time.get_ticks_msec()  # limite real da espera (para nao travar)
	g.receber_golpe(18, Vector2.ZERO)
	r.checar("vida 0: morre, sai dos inimigos e toca morrer", g.estado == Goblin.Estado.MORRER
		and not g.is_in_group("inimigos") and g.sprite.animation.begins_with("morrer"))
	var novas: int = bando.moedas.size() - moedas_antes
	r.checar("solta 3 a 5 moedas perto", novas >= 3 and novas <= 5
		and bando.moedas.all(func(m): return m.pos_mapa.distance_to(g.pos_mapa) <= 1.0), str(novas))
	r.checar("agenda o renascer para daqui a 120 s", bando.renascer_em.size() == 1
		and is_equal_approx(bando.renascer_em[0] - bando.relogio, 120.0))
	g.receber_golpe(5, Vector2.ZERO)
	r.checar("goblin morto nao leva mais golpe", g.vida == 0 and novas == bando.moedas.size() - moedas_antes)
	var ref: WeakRef = weakref(g)
	# o tempo de sumir conta a partir da morte, em tempo de jogo (a soma dos delta de cada quadro):
	# com o --fixed-fps da suite o relogio real anda mais depressa que o do jogo
	var t := 0.0
	while ref.get_ref() != null and t < 2.5 and Time.get_ticks_msec() - inicio < 2500:
		await r.process_frame
		t += r.root.get_process_delta_time()
	r.checar("goblin morto some depois de 1 s", ref.get_ref() == null and t >= 0.8, "%.2f s" % t)


func _moedas() -> void:
	jogo.saque_saida = 0
	var qtd: int = bando.moedas.size()
	var alvo: Vector2 = bando.moedas[0].pos_mapa
	heroi.pos_mapa = alvo
	await r.process_frame
	await r.process_frame
	var pegas: int = qtd - bando.moedas.size()
	r.checar("heroi passa por cima e pega as moedas (5 de ouro cada) para o saque",
		pegas >= 1 and jogo.saque_saida == pegas * bando.OURO_POR_MOEDA, "pegou %d, saque %d" % [pegas, jogo.saque_saida])
	var textos := rua.get_children().filter(func(n): return n is Label and n.text.begins_with("+") and n.text.ends_with("ouro"))
	r.checar("mostra \"+N ouro\"", not textos.is_empty())
	r.checar("selo do saque atualiza", rua.hud.saque.text == "Saque: %d" % jogo.saque_saida, rua.hud.saque.text)
	_heroi_em(Vector2(casa_livre))
	bando.soltar_moedas(Vector2(casa_livre) + Vector2(4, 4), 3)
	await r.process_frame
	var restantes: int = bando.moedas.size()
	bando.relogio += bando.TEMPO_MOEDA + 1.0
	await r.process_frame
	r.checar("moedas somem depois de 60 s", restantes > 0 and bando.moedas.is_empty(), str(bando.moedas.size()))
	r.checar("moedas nao entram no save (so o saque)", not JSON.stringify(jogo.exportar_estado()).contains("moeda"))
	jogo.saque_saida = 0


func _renascer() -> void:
	bando.limpar()
	await r.process_frame
	bando.renascer_em.append(bando.relogio + 5.0)
	await r.process_frame
	r.checar("antes dos 120 s nao renasce", bando.vivos().is_empty())
	bando.relogio += 5.0
	await r.process_frame
	var v: Array = bando.vivos()
	r.checar("na hora, renasce longe do heroi", v.size() == 1
		and v[0].pos_mapa.distance_to(heroi.pos_mapa) >= bando.DISTANCIA_MINIMA_HEROI and bando.renascer_em.is_empty())
	for i in 10:
		bando.nascer()
	r.checar("no maximo 5 goblins vivos", bando.vivos().size() == bando.MAXIMO_VIVOS, str(bando.vivos().size()))
	bando.limpar()
	await r.process_frame


## Ultima parte (troca de cena): o heroi desmaia e volta para a base sem o saque.
func desmaio(executor, j: Node, mapa_rua: Node) -> void:
	_ligar(executor, j, mapa_rua)
	bando.limpar()
	jogo.saque_saida = 20
	jogo.curar_heroi()
	heroi._invencivel = 0.0
	var ouro: int = jogo.recursos.ouro
	r.checar("dano maior que a vida: heroi desmaia", heroi.receber_dano(500) and heroi.desmaiado
		and jogo.heroi.vida == 0 and heroi.sprite.animation.begins_with("morrer"))
	r.checar("desmaiado nao ataca nem leva mais dano", not heroi.atacar("estocada") and not heroi.receber_dano(1))
	await r.process_frame
	r.checar("tela escurece com o aviso do desmaio", rua.tela_desmaio != null
		and rua.tela_desmaio.get_child(0).text == rua.TEXTO_DESMAIO)
	var inicio := Time.get_ticks_msec()
	while r.current_scene == rua and Time.get_ticks_msec() - inicio < 6000:
		await r.process_frame
	while r.root.get_node("Telas").trocando and Time.get_ticks_msec() - inicio < 9000:
		await r.process_frame
	await r.process_frame
	var base: Node = r.current_scene
	r.checar("depois do desmaio volta para a base", base != rua and base.nome_cena() == "base")
	if base.nome_cena() != "base":
		return
	r.checar("saque perdido, vida cheia, ouro igual", jogo.saque_saida == 0
		and jogo.heroi.vida == jogo.vida_maxima_heroi() and jogo.recursos.ouro == ouro)
	r.checar("heroi acorda ao lado da torre, de pe", base.heroi.casa_de(base.heroi.pos_mapa)
		== base.CASA_INICIAL_HEROI and not base.heroi.desmaiado)
	var dados = JSON.parse_string(FileAccess.get_file_as_string(r.root.get_node("Save").caminho))
	r.checar("gravou: o save ja esta na base, sem saque", dados is Dictionary and dados.cena_atual == "base"
		and int(dados.saque_saida) == 0)



## QA P3: os status valem na luta de verdade (nao so nas contas). Forca 6: a estocada tira
## 8 do goblin. Agilidade 6: o proximo golpe libera em 0,28 s.
func _status_na_luta() -> void:
	var Status = load("res://personagem/status.gd")
	var guardado: Dictionary = jogo.personagem.duplicate(true)
	var espada: Node = heroi.espada
	bando.limpar()
	heroi.pos_mapa = Vector2(casa_livre)
	heroi.position = heroi.mundo_de(heroi.pos_mapa)
	heroi.direcao = "direita"   # frente = x maior no mapa
	var st: Dictionary = Status.iniciais()
	st.forca = 6
	st.vigor = 6
	st.agilidade = 3
	jogo.definir_status(st)
	var g := _goblin(Vector2(1, 0))
	espada.cancelar()
	espada.relogio = espada.pronto_em
	var atacou: bool = heroi.atacar("estocada")
	espada.processar_quadro(1)  # a estocada machuca no quadro 2
	r.checar("QA: Forca 6, a estocada de verdade tira 8 do goblin (30 -> 22)", atacou and g.vida == 22,
		"vida %d" % g.vida)
	espada.cancelar()
	bando.limpar()

	st = Status.iniciais()
	st.agilidade = 6
	st.forca = 6
	st.vigor = 3
	jogo.definir_status(st)
	espada.relogio = espada.pronto_em
	atacou = heroi.atacar("estocada")
	var recarga: float = espada.pronto_em - espada.relogio
	espada.cancelar()
	espada.relogio += 0.27
	var cedo: bool = heroi.atacar("estocada")
	espada.relogio += 0.02
	var na_hora: bool = heroi.atacar("estocada")
	espada.cancelar()
	r.checar("QA: Agilidade 6, o proximo golpe libera em 0,28 s (nao em 0,27; sim em 0,29)", atacou
		and is_equal_approx(recarga, 0.28) and not cedo and na_hora, "recarga %s cedo %s" % [recarga, cedo])
	jogo.personagem = guardado
	jogo.marcar_mudanca()
