extends RefCounted
## Testes do lote R3: gesto, area de cada golpe, espada (quadros, luz, recarga,
## rastro, impacto), vida do heroi. A mira e a entrada de ataque ficam em testes_ataque.gd. Roda com a rua aberta.

const Golpes := preload("res://combate/golpes.gd")
const Espada := preload("res://heroi/espada.gd")
const Alvo := preload("res://testes/alvo_treino.gd")

var r
var rua: Node
var heroi: Node2D
var espada: Node
var jogo: Node
var _alvos: Array = []


func rodar(executor, j: Node, mapa_rua: Node) -> void:
	r = executor
	jogo = j
	rua = mapa_rua
	heroi = rua.heroi
	espada = heroi.espada
	_gesto()
	_areas()
	var guardado: Vector2 = heroi.pos_mapa
	var dir_guardada: String = heroi.direcao
	_colocar_heroi()
	await _espada()
	await _tremida()
	await _vida()
	_limpar()
	heroi.pos_mapa = guardado
	heroi.position = heroi.mundo_de(guardado)
	heroi.direcao = dir_guardada
	jogo.curar_heroi()


func _gesto() -> void:
	# lote A2: ficam 3 golpes (os 2 do arrasto na bolinha sairam) e o arco recarrega no dobro
	r.checar("ficam 3 golpes: estocada, horizontal (arco) e vertical (forte); sairam o invertido e o subindo",
		Golpes.GOLPES.keys() == [Golpes.ESTOCADA, Golpes.HORIZONTAL, Golpes.VERTICAL]
		and not (Golpes as Script).get_script_constant_map().has("HORIZONTAL_INVERTIDO")
		and not (Golpes as Script).get_script_constant_map().has("VERTICAL_SUBINDO"), str(Golpes.GOLPES.keys()))
	r.checar("recarga do arco = 2 x a da estocada (0,70 s; GDD: o arco nao pode ganhar sempre)",
		_arco_em_dobro(Golpes), str(Golpes.GOLPES.horizontal.recarga))
	var golpes_fonte := FileAccess.get_file_as_string("res://combate/golpes.gd")
	var antiga := GDScript.new()
	antiga.source_code = golpes_fonte.replace("const RECARGA_ARCO := RECARGA_ESTOCADA * 2.0", "const RECARGA_ARCO := 0.6")
	r.checar("copia quebrada (recarga do arco 0,6 s, a de antes): o teste REPROVA",
		antiga.source_code != golpes_fonte and antiga.reload() == OK and not _arco_em_dobro(antiga))
	var espada_fonte := FileAccess.get_file_as_string("res://heroi/espada.gd")
	r.checar("os 3 golpes nas 4 direcoes retas acham a animacao ataque_<direcao> do heroi de cima (e o rastro guardado)",
		_golpes_sem_arte(espada_fonte).is_empty(), str(_golpes_sem_arte(espada_fonte)))
	var velha := espada_fonte.replace('% [Golpes.GOLPES[nome].animacao, d]', '% [Golpes.GOLPES[nome].animacao, Direcoes.arte(d)]')
	r.checar("copia quebrada (espada pedindo a animacao pela arte isometrica, ataque_sudeste): o teste REPROVA",
		velha != espada_fonte and not _golpes_sem_arte(velha).is_empty())
	var tres := true
	for nome in Golpes.GOLPES:
		for q in Golpes.GOLPES[nome].quadros_dano:
			if q >= heroi.sprite.sprite_frames.get_frame_count(Espada.animacao_de(nome, "baixo")):
				tres = false
	r.checar("os quadros de dano de cada golpe existem na tira de ataque (3 quadros)", tres)


## true se a recarga do arco e o dobro da estocada (golpes = o script).
func _arco_em_dobro(golpes) -> bool:
	return is_equal_approx(golpes.GOLPES[golpes.HORIZONTAL].recarga, 2.0 * golpes.GOLPES[golpes.ESTOCADA].recarga)


## Golpes x direcoes sem animacao ou sem arquivo de rastro, com a espada da fonte dada.
func _golpes_sem_arte(fonte: String) -> Array:
	var s := GDScript.new()
	s.source_code = fonte
	if s.reload() != OK:
		return ["nao compila"]
	var faltando := []
	for nome in Golpes.GOLPES:
		var g: Dictionary = Golpes.GOLPES[nome]
		for d in Golpes.FRENTE:
			var anim: String = s.animacao_de(nome, d)
			if not heroi.sprite.sprite_frames.has_animation(anim):
				faltando.append("animacao " + anim)
			if g.rastro != "" and not ResourceLoader.exists(s.caminho_rastro(g.rastro, d)):
				faltando.append("rastro %s %s" % [g.rastro, d])
	return faltando


func _areas() -> void:
	var o := Vector2.ZERO
	var f := Vector2(1, 0)
	var casos := [
		["estocada", Vector2(1, 0), true], ["estocada", Vector2(1.5, 0), false],
		["estocada", Vector2(0, 1), false], ["estocada", Vector2(-1, 0), false],
		["horizontal", Vector2(1.5, 0), true], ["horizontal", Vector2(0.2, 1.2), true],
		["horizontal", Vector2(-1, 0), false], ["horizontal", Vector2(2.2, 0), false],
		["vertical", Vector2(2, 0), true], ["vertical", Vector2(1.8, 0.5), true],
		["vertical", Vector2(1, 1), false], ["vertical", Vector2(2.5, 0), false],
		["vertical", Vector2(-1, 0), false],
	]
	var erros := []
	for c in casos:
		if Golpes.na_area(c[0], o, f, c[1]) != c[2]:
			erros.append(c)
	r.checar("area de cada golpe (dentro, fora, atras, longe)", erros.is_empty(), str(erros))
	var quatro := [Vector2(1.4, 0), Vector2(0.5, 0.5), Vector2(1, -0.8), Vector2(0.8, 0)]
	var esc: Array = Golpes.escolher_alvos("horizontal", o, f, quatro, 3)
	r.checar("horizontal acerta no maximo 3, os mais perto", esc.size() == 3 and not 0 in esc, str(esc))
	esc = Golpes.escolher_alvos("estocada", o, f, [Vector2(1, 0), Vector2(0.7, 0)], 1)
	r.checar("estocada acerta 1 alvo, o mais perto", esc == [1], str(esc))
	r.checar("golpes da tabela: dano 6/5/12, recarga 0,35/0,70/0,8",
		Golpes.GOLPES.estocada.dano == 6 and Golpes.GOLPES.horizontal.dano == 5
		and Golpes.GOLPES.vertical.dano == 12 and is_equal_approx(Golpes.GOLPES.estocada.recarga, 0.35)
		and is_equal_approx(Golpes.GOLPES.horizontal.recarga, 0.7)
		and is_equal_approx(Golpes.GOLPES.vertical.recarga, 0.8))


## Poe o heroi numa casa com espaco livre em volta, olhando para a direita (arte sudeste).
func _colocar_heroi() -> void:
	var achou := Vector2i(-1, -1)
	for y in range(4, rua.TAMANHO - 4):
		for x in range(6, rua.TAMANHO - 4):
			var ok := true
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					ok = ok and rua.pode_andar(Vector2i(x + dx, y + dy))
			if ok:
				achou = Vector2i(x, y)
				break
		if achou.x >= 0:
			break
	r.checar("achei area livre na rua para o combate (teste valido)", achou.x >= 0)
	heroi.pos_mapa = Vector2(achou)
	heroi.position = heroi.mundo_de(heroi.pos_mapa)
	heroi.direcao = "direita"
	heroi.andando = false


func _alvo(rel: Vector2) -> Node2D:
	var a: Node2D = Alvo.new()
	a.pos_mapa = heroi.pos_mapa + rel
	rua.objetos.add_child(a)
	a.position = heroi.mundo_de(a.pos_mapa)
	_alvos.append(a)
	return a


func _limpar() -> void:
	for a in _alvos:
		if is_instance_valid(a):
			a.remove_from_group("inimigos")  # ja sai agora (o queue_free so no fim do quadro)
			a.queue_free()
	_alvos.clear()


func _zerar_espada() -> void:
	espada.cancelar()
	espada.pronto_em = 0.0
	heroi.direcao = "direita"
	Engine.time_scale = 1.0


func _espada() -> void:
	_zerar_espada()
	var frente := _alvo(Vector2(1.2, 0))
	var lado := _alvo(Vector2(0.2, 1.3))
	var atras := _alvo(Vector2(-1.2, 0))
	var longe := _alvo(Vector2(3, 0))
	r.checar("horizontal comeca", heroi.atacar("horizontal") and espada.golpeando
		and heroi.sprite.animation == "ataque_direita")
	r.checar("durante o golpe nao comeca outro", not heroi.atacar("estocada"))
	r.checar("quadro 1: ainda sem dano e sem rastro", frente.golpes.is_empty() and not heroi.get_node("Rastro").visible)
	var antes: Vector2 = frente.pos_mapa
	espada.processar_quadro(1)
	r.checar("quadro 2: acerta quem esta na frente e do lado, dano 5", frente.golpes == [5] and lado.golpes == [5])
	r.checar("nao acerta atras nem longe", atras.golpes.is_empty() and longe.golpes.is_empty())
	r.checar("empurrao de 0,3 casa para longe do heroi",
		is_equal_approx(frente.pos_mapa.distance_to(antes), espada.EMPURRAO)
		and frente.pos_mapa.x > antes.x, "%s -> %s" % [antes, frente.pos_mapa])
	r.checar("pausa de impacto: tempo do jogo quase parado", Engine.time_scale < 1.0, str(Engine.time_scale))
	var numeros := rua.get_children().filter(func(n): return n is Label and n.text == "5")
	r.checar("numero de dano aparece", numeros.size() >= 2, str(numeros.size()))
	var rastro: Sprite2D = heroi.get_node("Rastro")
	r.checar("luz da espada escondida na visao de cima (sem arte ainda): o rastro nao aparece, o dano vem igual",
		not rastro.visible and not espada.RASTRO_LIGADO)
	espada.processar_quadro(1)
	r.checar("cada alvo leva o golpe uma vez so", frente.golpes == [5] and lado.golpes == [5])
	# luz da espada: quem entra na area nos quadros 2 a 4 tambem leva (ate 3 no total)
	var entrou := _alvo(Vector2(1.0, -0.6))
	var quarto := _alvo(Vector2(0.9, 0.3))
	espada.processar_quadro(2)
	r.checar("quem entra na luz da espada no quadro 3 leva o golpe", entrou.golpes == [5] or quarto.golpes == [5])
	r.checar("horizontal: no maximo 3 alvos no golpe inteiro",
		[frente, lado, entrou, quarto].filter(func(a): return not a.golpes.is_empty()).size() == 3)
	await r.create_timer(0.12, true, false, true).timeout
	r.checar("depois de 50 ms o tempo volta ao normal", is_equal_approx(Engine.time_scale, 1.0))
	espada.cancelar()
	r.checar("fim do golpe: rastro escondido e o heroi volta a ficar parado", not rastro.visible
		and not espada.golpeando and heroi.sprite.animation == "parado_direita")
	r.checar("recarga do horizontal (arco): 0,70 s contados do comeco do golpe",
		espada.pronto_em - espada.relogio > 0.0 and espada.pronto_em - espada.relogio <= 0.7 + 0.001,
		str(espada.pronto_em - espada.relogio))
	espada.relogio = espada.pronto_em - 0.01
	r.checar("antes da recarga nao ataca", not heroi.atacar("estocada"))
	espada.relogio = espada.pronto_em
	r.checar("depois da recarga ataca", heroi.atacar("estocada"))
	_limpar()

	# estocada: so no quadro 2, 6 de dano, sem rastro
	var e1 := _alvo(Vector2(0.9, 0))
	espada.processar_quadro(1)
	var e2 := _alvo(Vector2(0.8, 0.1))
	espada.processar_quadro(2)
	r.checar("estocada: 6 de dano no quadro 2, 1 alvo, sem rastro", e1.golpes == [6] and e2.golpes.is_empty()
		and not rastro.visible)
	_zerar_espada()
	_limpar()

	# andar devagar e sem virar durante o golpe
	heroi.atacar("vertical")
	var p0: Vector2 = heroi.pos_mapa
	heroi.passo(Vector2(-1, 0.5).normalized(), 0.1)
	r.checar("durante o golpe anda a 30% e nao vira", is_equal_approx(heroi.pos_mapa.distance_to(p0),
		heroi.velocidade * 0.1 * espada.FRACAO_VELOCIDADE) and heroi.direcao == "direita",
		"%s %s" % [heroi.pos_mapa.distance_to(p0), heroi.direcao])
	heroi.pos_mapa = p0
	heroi.position = heroi.mundo_de(p0)
	_zerar_espada()

	# vertical: 12 de dano, 1 alvo a ate 2 casas; atras do heroi nas costas
	var v1 := _alvo(Vector2(1.9, 0))
	var v2 := _alvo(Vector2(1.0, 0.1))
	var comecou: bool = heroi.atacar("vertical")
	r.checar("vertical: no quadro 1 (o comeco do golpe) ainda nao machuca", comecou and v1.golpes.is_empty()
		and v2.golpes.is_empty() and Golpes.GOLPES.vertical.quadros_dano == [1, 2],
		str(Golpes.GOLPES.vertical.quadros_dano))
	espada.processar_quadro(1)
	r.checar("vertical: 12 de dano, so 1 alvo (o mais perto)", comecou and v2.golpes == [12] and v1.golpes.is_empty(),
		"comecou %s, perto %s, longe %s" % [comecou, v2.golpes, v1.golpes])
	_zerar_espada()
	_limpar()
	heroi.direcao = "cima"
	heroi.atacar("vertical")
	espada.processar_quadro(1)
	r.checar("olhando para cima o golpe usa ataque_cima (e o rastro continua escondido)",
		heroi.sprite.animation == "ataque_cima" and not rastro.visible, str(heroi.sprite.animation))
	_zerar_espada()
	_limpar()
	await r.create_timer(0.1, true, false, true).timeout

	# animacao de verdade: o golpe acaba sozinho
	_zerar_espada()
	heroi.atacar("horizontal")
	var acabou := false
	for i in 120:
		await r.process_frame
		if not espada.golpeando:
			acabou = true
			break
	r.checar("golpe horizontal acaba sozinho no fim da animacao", acabou)
	_zerar_espada()
	heroi.atacar("estocada")
	acabou = false
	for i in 120:
		await r.process_frame
		if not espada.golpeando:
			acabou = true
			break
	r.checar("estocada (animacao que repete) acaba depois de uma volta", acabou
		and heroi.sprite.animation.begins_with("parado"))
	_zerar_espada()


## Quanto a camera mexe (px) nos 0,15 s depois de chamar "bater" (hora real).
func _mexida_da_camera(cam: Camera2D, bater: Callable) -> float:
	cam.offset = Vector2.ZERO
	bater.call()
	var maior := 0.0
	var fim := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < fim:
		await r.process_frame
		maior = maxf(maior, cam.offset.length())
	Engine.time_scale = 1.0
	cam.offset = Vector2.ZERO
	return maior


## Cada golpe acertando um alvo na frente: quanto a camera mexeu, por golpe.
func _tremidas(e: Node, cam: Camera2D) -> Dictionary:
	var res := {}
	for nome in [Golpes.ESTOCADA, Golpes.HORIZONTAL, Golpes.VERTICAL]:
		_limpar()
		_alvo(Vector2(1.2, 0))
		e.golpe = nome
		e.golpeando = true
		e._frente = Vector2.RIGHT
		e._atingidos.clear()
		res[nome] = await _mexida_da_camera(cam, func(): e._acertar())
		e.golpeando = false
		e.golpe = ""
	_limpar()
	return res


func _tremida() -> void:
	_zerar_espada()
	var cam: Camera2D = espada.camera
	var t: Dictionary = await _tremidas(espada, cam)
	r.checar("arco e estocada acertando nao tremem a tela; o forte (vertical) treme",
		t[Golpes.ESTOCADA] == 0.0 and t[Golpes.HORIZONTAL] == 0.0 and t[Golpes.VERTICAL] > 0.0, str(t))
	# copia quebrada: tremida em todos os golpes (como a copia do qa)
	var fonte := FileAccess.get_file_as_string("res://heroi/espada.gd")
	var quebrada := fonte.replace("\t\tif golpe == Golpes.VERTICAL:\n\t\t\t_tremer_camera()", "\t\tif true:\n\t\t\t_tremer_camera()")
	var s := GDScript.new()
	s.source_code = quebrada
	var reprova := false
	if quebrada != fonte and s.reload() == OK:
		var copia: Node = s.new()  # fora da arvore: so as contas do acerto
		copia.heroi = heroi
		copia.camera = cam
		var tq: Dictionary = await _tremidas(copia, cam)
		reprova = tq[Golpes.ESTOCADA] > 0.0 and tq[Golpes.HORIZONTAL] > 0.0
		copia.free()
	r.checar("copia quebrada (tremida em todos os golpes): arco e estocada tremeriam, o teste REPROVA", reprova)
	_zerar_espada()


func _vida() -> void:
	jogo.curar_heroi()
	heroi._invencivel = 0.0
	r.checar("heroi leva dano: vida 100 -> 90", heroi.receber_dano(10) and jogo.heroi.vida == 90)
	r.checar("pisca em vermelho ao apanhar", heroi.sprite.modulate.g < 0.9, str(heroi.sprite.modulate))
	r.checar("0,5 s sem levar dano depois de apanhar", not heroi.receber_dano(10) and jogo.heroi.vida == 90
		and heroi.invencivel())
	heroi._invencivel = 0.0
	r.checar("depois da invencibilidade leva dano de novo", heroi.receber_dano(10) and jogo.heroi.vida == 80)
	r.checar("barra de vida mostra 80", is_equal_approx(rua.hud.vida.value, 80.0))
	heroi._invencivel = 0.0
	jogo.ferir_heroi(1000)
	r.checar("vida nunca fica negativa", jogo.heroi.vida == 0)
	jogo.curar_heroi()
	heroi._invencivel = 0.0
	await r.create_timer(0.2).timeout


