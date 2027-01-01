extends RefCounted
## Testes do lote M5d (mundo grande, atras da chave Jogo.mundo_grande): a cena do mundo
## 192x192 ainda sem vila (mundo/mundo.tscn). Os numeros da semente 2027 estao escritos a mao
## (retrato do M5b), e cada regra tem uma copia quebrada que reprova:
## - chave desligada: o mundo nao existe para o Telas, o save recusa a cena "mundo" e o Novo
##   jogo e o de hoje (com castelo, na base);
## - chave ligada: o Novo jogo nasce no mundo, sem castelo, sem torre e sem vila;
## - o heroi nasce no lugar sorteado da faixa seca; com save, volta onde estava;
## - os 3x3 pedacos montados seguem o heroi pelo mundo;
## - o mar da borda e agua (ninguem pisa) e a camera nao mostra fora do mundo;
## - sair da cena no meio da montagem nao deixa no solto;
## - o mundo e gerado numa thread (a tela continua desenhando), fechar no meio nao grava;
## - de verdade, pelo Telas: "Carregando..." segurando os toques, mundo sem vila (so andar,
##   bater e pegar moedas), saque guardado no save e o desmaio (mesmo lugar, vida cheia,
##   saque guardado, goblins a 8 casas ou mais).
## Correcao do qa (lote M5d): o bando segue o heroi pelo mundo (sai quem fica fora da parte
## montada, nasce o que falta a 14 casas ou mais, o vencido nao renasce no lugar); o saque
## grava na hora; casa salva fora do mundo e modo torre; os 3 jeitos de golpear e o sinal do
## golpe forte; o desmaio desliga o joystick e a entrada de ataque; os dois mundos do Telas;
## o mundo salvo e aberto por outra cena; proximo_id do jogo novo.
## Cada parte desliga a chave no fim (rodar), para uma parte que parou nao deixar as seguintes
## com ela ligada. Roda por ultimo, com a base aberta, e volta para a base no fim.

const Mira := preload("res://combate/mira.gd")
const RUA := "res://rua/mapa_rua.gd"
const MUNDO := "res://mundo/mapa_mundo.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"
const GERADOR := "res://inimigos/gerador_goblins.gd"

# numeros escritos a mao (semente 2027 do mundo grande: retrato do M5b)
const SEMENTE := 2027
const CENTRO_2027 := Vector2i(96, 105)       ## centro seco da semente 2027
const NASCIMENTO_2027 := Vector2i(106, 104)  ## onde o heroi nasce nela
const RAIO_NASCIMENTO := 14                  ## o heroi nasce ate 14 casas do centro
const LADO := 192                            ## casas de lado do mundo grande
const BORDA_MAR := 3                         ## casas de mar em cada lado
const LIMITE_CAMERA := Rect2(0, 0, 6144, 6144)  ## 192 casas x 32 px, sem margem
const RAIO_PE := 0.25                        ## meia largura do pe do heroi (casas)
const DISTANCIA_GOBLIN := 8.0                ## goblins nascem a 8 casas ou mais do heroi
const OURO_3_MOEDAS := 15                    ## 3 moedas x 5 de ouro
const SAQUE_DESMAIO := 23
const TETO_MS_PEDIR := 30.0                  ## pedir o mundo nao pode travar a tela (PC)
const SEMENTE_PEDIR := 4096                  ## mundos ainda nao gerados: o Telas gera na thread
const SEMENTE_PEDIR_COPIA := 4097
const SEMENTE_FECHAR := 4243
const SEMENTE_CARREGAR := 31337
const T0 := 1_800_000_000
const LUGARES_BANDO := [Vector2i(20, 30), Vector2i(160, 30)]  ## nivel 2 da semente 2027
const DISTANCIA_SEGUINDO := 14.0             ## andando, o bando nasce a 14 casas ou mais
const CASA_FORA := Vector2i(500, -3)         ## casa salva fora do mundo
const LADO_RUA := 48                         ## mundo da rua com 3x3 pedacos de 16
const ESPERA_BANDO := 3.0                    ## mais que os 2 s da conferida do bando

var r
var jogo: Node
var save: Node
var telas: Node
var _copias := 0          ## numero da proxima copia da rua gravada em user://
var _arquivos: Array = [] ## arquivos que o teste criou em user:// (apagados no fim)


func rodar(executor, j: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	telas = r.root.get_node("Telas")
	var relogio: int = jogo.relogio_teste
	jogo.relogio_teste = T0  # hora parada: gravar e abrir nao mexem na hora_maxima
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	for parte in [_chave_desligada, _novo_jogo_no_mundo, _dois_mundos, _cena_salva_no_mundo]:
		parte.call()
		jogo.mundo_grande = false
	for parte in [_nascimento, _casa_fora_e_torre, _bando, _pedacos, _mar_e_camera, _sair_montando, _sem_travar,
			_fechar_no_meio]:
		await parte.call()
		jogo.mundo_grande = false
	await _de_verdade()
	jogo.mundo_grande = false
	_acordar()
	jogo.mundo_grande = false
	for arq in _arquivos:
		DirAccess.remove_absolute(arq)
	preload("res://testes/copia_mapa.gd").apagar()  # copias das camadas (M5f1)
	DirAccess.remove_absolute(save.caminho_anterior())
	if texto_save != "":
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(texto_save)
		f.close()
	jogo.relogio_teste = relogio


# ---------------------------------------------------------------- ajudantes

func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


## Copia do mundo em cima de uma copia quebrada da rua (os pedacos, o chao e a reserva sao
## da rua): a rua quebrada vai para um arquivo em user:// e o mundo passa a herdar dele.
func _mundo_com_rua(de: String, para: String) -> GDScript:
	# M5f1: o que era da rua (pedacos, luta) mora em camadas que a rua e o mundo herdam
	return preload("res://testes/copia_mapa.gd").copia(MUNDO, de, para)


## Partida nova do mundo (chave ligada, sem vila) na semente 2027. posicao: casa salva no
## mundo, virado para a esquerda (x < 0: nenhuma).
func _partida_no_mundo(posicao := Vector2i(-1, -1)) -> void:
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	if posicao.x >= 0:
		jogo.guardar_posicao_heroi("mundo", posicao, "esquerda")


## Abre a cena do mundo (ou a copia "s") fora do Telas, com a partida que estiver no Jogo.
func _abrir(s: GDScript = null) -> Node:
	var m: Node = load(CENA_MUNDO).instantiate()
	if s != null:
		m.set_script(s)
	r.root.add_child(m)
	return m


func _fechar(m: Node) -> void:
	if is_instance_valid(m):
		r.root.remove_child(m)
		m.free()


func _pisar(m: Node, casa: Vector2i) -> void:
	m.heroi.pos_mapa = Vector2(casa)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)


## Pedacos inteiros montados agora, em ordem.
func _montados(m: Node) -> Array:
	var l: Array = m._linhas.keys().filter(func(p): return m.pedaco_pronto(p))
	l.sort()
	return l


## Pedacos de "de" ate "ate" (os dois inclusive), em ordem.
func _quadrado(de: Vector2i, ate: Vector2i) -> Array:
	var l := []
	for y in range(de.y, ate.y + 1):
		for x in range(de.x, ate.x + 1):
			l.append(Vector2i(x, y))
	l.sort()
	return l


# ---------------------------------------------------------------- chave desligada

func _chave_desligada() -> void:
	jogo.mundo_grande = false
	jogo.novo_jogo()
	var d: Dictionary = jogo.exportar_estado()
	d["versao"] = 10
	var no_mundo := d.duplicate(true)
	no_mundo["cena_atual"] = "mundo"
	var posicao := d.duplicate(true)
	posicao.heroi.posicoes["mundo"] = {"casa": [5, 5], "direcao": "baixo"}
	var recusa_save: bool = save._validar(d.duplicate(true)) != null and save._validar(no_mundo) == null \
		and save._validar(posicao) == null
	var recusa_telas: bool = not telas.existe("mundo") and not telas.ir_para("mundo", "salvo") \
		and not telas.trocando and telas.caminho_da_cena("mundo") == ""
	r.checar("chave desligada: o Telas nao conhece o mundo, o save recusa a cena \"mundo\" e as cenas sao so base e rua",
		recusa_telas and recusa_save and jogo.cenas() == ["base", "rua"] and not d.has("vila"))
	save.apagar_e_recomecar()
	r.checar("chave desligada: o Novo jogo e o de hoje (castelo e torre, vila padrao, na base) e a criacao termina na base",
		jogo.contar("castelo") == 1 and jogo.contar("torre_comando") == 1 and jogo.cena_atual == "base"
		and not jogo.posicao_heroi("base").is_empty() and telas.destino_da_criacao("base", true) == "base",
		"%s %s" % [jogo.cena_atual, jogo.construcoes.size()])
	var s := _copia("res://autoload/telas.gd", "(nome == Jogo.CENA_MUNDO and Jogo.mundo_grande)", "nome == Jogo.CENA_MUNDO")
	var quebrou := false
	if s:
		var c: Node = s.new()
		quebrou = c.existe("mundo")
		c.free()
	r.checar("copia quebrada (o Telas abre o mundo sem a chave): o teste da chave desligada REPROVA", quebrou)


# ---------------------------------------------------------------- novo jogo no mundo

func _novo_jogo_no_mundo() -> void:
	jogo.mundo_grande = true
	save.apagar_e_recomecar()
	var sem_vila: bool = jogo.construcoes.is_empty() and jogo.castelo().is_empty() and jogo.vila == {} \
		and not jogo.vila_fundada() and jogo.cena_atual == "mundo" and jogo.heroi.posicoes.is_empty() \
		and jogo.modo_camera == "chao" and jogo.recursos == jogo.RECURSOS_INICIAIS_MUNDO \
		and jogo.semente_mundo == jogo.semente_rua and jogo.proximo_id == 1
	var antes: Dictionary = jogo.exportar_estado()
	var gravou: bool = save.salvar()
	var arq = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	jogo.novo_jogo()
	var abriu: bool = save.carregar()
	r.checar("chave ligada: o Novo jogo nasce no mundo sem castelo, sem torre e sem vila, so com a comida (F2); grava na v14 (L1) e volta igual",
		sem_vila and gravou and abriu and jogo.exportar_estado() == antes and arq is Dictionary
		and int(arq.versao) == 14 and arq.cena_atual == "mundo" and arq.vila == {},
		"%s %s %s proximo_id %d" % [jogo.cena_atual, jogo.construcoes.size(), jogo.vila, jogo.proximo_id])
	r.checar("chave ligada: o Novo jogo termina a criacao no mundo; o Continuar de um save antigo segue para onde ia",
		telas.destino_da_criacao("base", true) == "mundo" and telas.destino_da_criacao("base", false) == "base"
		and telas.destino_da_criacao("rua", false) == "rua")
	var s := _copia("res://autoload/save.gd", "	if Jogo.mundo_grande:\n		Jogo.comecar_no_mundo()",
		"	if false:\n		Jogo.comecar_no_mundo()")
	var quebrou := false
	if s:
		var c: Node = s.new()
		c.caminho = save.caminho
		c.apagar_e_recomecar()
		c.free()
		quebrou = not jogo.construcoes.is_empty() or jogo.cena_atual != "mundo"
	r.checar("copia quebrada (o Novo jogo com a chave ainda faz castelo e torre): o teste do jogo novo no mundo REPROVA", quebrou)


# ---------------------------------------------------------------- os dois mundos do Telas

func _dois_mundos() -> void:
	var rua: RefCounted = telas.mundo_da_rua(SEMENTE, 3)
	var grande: RefCounted = telas.mundo_grande_de(SEMENTE)
	r.checar("o Telas da o mundo da rua (3x3 pedacos: 48 casas) e depois o mundo grande da mesma semente (192 casas), sem trocar um pelo outro",
		rua != null and grande != null and rua != grande and rua.tamanho == LADO_RUA and grande.tamanho == LADO,
		"%s %s" % [rua.tamanho if rua else -1, grande.tamanho if grande else -1])


# ---------------------------------------------------------------- mundo salvo, outra cena abrindo

func _cena_salva_no_mundo() -> void:
	_partida_no_mundo()
	var s := GDScript.new()
	s.source_code = 'extends "res://autoload/telas.gd"\nvar pedida := ""\n\nfunc ir_para(nome: String, _entrada := "ponte") -> bool:\n\tpedida = nome\n\treturn true\n'
	var pediu := false
	var pedida := ""
	if s.reload() == OK:
		var c: Node = s.new()
		pediu = c.abrir_cena_salva("base")
		pedida = c.pedida
		c.free()
	var fonte := FileAccess.get_file_as_string("res://inicio/tela_inicial.gd")
	r.checar("save no mundo e a base abrindo primeiro: o Telas pede o mundo; o Continuar usa Telas.existe (que conhece o mundo com a chave)",
		pediu and pedida == "mundo" and telas.existe("mundo")
		and fonte.contains("var destino: String = Jogo.cena_atual if Telas.existe(Jogo.cena_atual) else \"base\""),
		"%s %s" % [pediu, pedida])


# ---------------------------------------------------------------- nascimento

func _nascimento() -> void:
	_partida_no_mundo()
	var m := _abrir()
	var casa: Vector2i = m.heroi.casa_de(m.heroi.pos_mapa)
	r.checar("jogo novo no mundo: o heroi nasce no lugar sorteado da faixa seca, (106, 104) na semente 2027, a ate 14 casas do centro (96, 105), em terra limpa e livre",
		casa == NASCIMENTO_2027 and m.nivel_em(casa) == 0 and m.pode_andar(casa)
		and Vector2(casa).distance_to(Vector2(CENTRO_2027)) <= RAIO_NASCIMENTO and m.heroi.direcao == "baixo",
		"%s nivel %d %s" % [casa, m.nivel_em(casa), m.heroi.direcao])
	_fechar(m)
	# com save: volta onde estava (casa andavel longe do nascimento, achada nos dados)
	var d: RefCounted = telas.mundo_grande_de(SEMENTE)
	var salva := Vector2i(-1, -1)
	for x in range(124, 150):
		if salva.x < 0 and d.andavel(Vector2i(x, 120)):
			salva = Vector2i(x, 120)
	_partida_no_mundo(salva)
	save.salvar()
	jogo.novo_jogo()
	save.carregar()
	m = _abrir()
	var onde: Vector2i = m.heroi.casa_de(m.heroi.pos_mapa)
	r.checar("mundo com save: o heroi volta onde estava (%s), virado para o mesmo lado" % salva,
		salva.x > 0 and onde == salva and m.heroi.direcao == "esquerda", "%s %s" % [onde, m.heroi.direcao])
	_fechar(m)
	var s := _copia(MUNDO, "	return mundo.nascimento\n", "	return mundo.nascimento + Vector2i(0, 60)\n")
	var quebrou := false
	if s:
		_partida_no_mundo()
		m = _abrir(s)
		var c: Vector2i = m.heroi.casa_de(m.heroi.pos_mapa)
		quebrou = c != NASCIMENTO_2027 or m.nivel_em(c) != 0
		_fechar(m)
	r.checar("copia quebrada (nascimento fora da faixa seca): o teste do nascimento REPROVA", quebrou)


# ---------------------------------------------------------------- casa salva fora e modo torre

func _casa_fora_e_torre() -> void:
	_partida_no_mundo(CASA_FORA)
	jogo.modo_camera = "torre"
	var m := _abrir()
	var casa: Vector2i = m.heroi.casa_de(m.heroi.pos_mapa)
	r.checar("mundo com casa salva fora do mundo %s e modo torre: o heroi nasce no sorteado %s, em modo chao, com a camera dele" % [CASA_FORA, NASCIMENTO_2027],
		casa == NASCIMENTO_2027 and jogo.modo_camera == "chao" and m.heroi.camera.is_current() and m.heroi.ativo
		and jogo.posicao_heroi("mundo").get("casa", []) != [CASA_FORA.x, CASA_FORA.y],
		"%s %s" % [casa, jogo.modo_camera])
	_fechar(m)


# ---------------------------------------------------------------- bando seguindo o heroi

## Abre o mundo (ou a copia "s") e leva o heroi pelos lugares de nivel 2 e de volta ao seco.
## Devolve o que deu errado.
func _bando_andando(s: GDScript, gerador: GDScript = null) -> Array:
	_partida_no_mundo()
	var m := _abrir(s)
	var bando: Node = m.goblins
	if gerador != null:  # copia do gerador: troca o script e liga de novo (sem vivos no nascimento)
		bando.set_script(gerador)
		bando.seguir_heroi = true
		bando.configurar(m, m.heroi)
	var p := []
	if bando.vivos().size() != 0:
		p.append("nascimento: %d vivos" % bando.vivos().size())
	for casa in LUGARES_BANDO:
		_pisar(m, casa)
		m.atualizar_pedacos(casa, -1)
		bando._process(ESPERA_BANDO)
		var area: Rect2i = m.area_montada()
		var v: Array = bando.vivos()
		var errados := v.filter(func(g):
			var c := Vector2i(roundi(g.pos_mapa.x), roundi(g.pos_mapa.y))
			return not area.has_point(c) or m.nivel_em(c) != 2 \
				or g.pos_mapa.distance_to(m.heroi.pos_mapa) < DISTANCIA_SEGUINDO)
		if v.size() < 3 or v.size() > 5 or v.size() != bando.tamanho_bando or not errados.is_empty():
			p.append("%s: %d vivos (bando %d), %d fora da regra" % [casa, v.size(), bando.tamanho_bando, errados.size()])
	var vencer: Array = bando.vivos()
	if vencer.size() >= 3:
		vencer[0].morrer()
		vencer[1].morrer()
		# M5f1: os 2 vencidos nao renascem antes dos 120 s (nem a vaga e preenchida)
		bando._process(bando.TEMPO_RENASCER - 1.0)
		if bando.vivos().size() != vencer.size() - 2 or bando.renascer_em.size() != 2:
			p.append("antes dos %d s: %d vivos (eram %d - 2), %d na lista" % [int(bando.TEMPO_RENASCER), bando.vivos().size(),
				vencer.size(), bando.renascer_em.size()])
		# M5f1: quem sai do bando (fora da parte montada) com a vez de atacar a devolve
		bando.pedir_vez(vencer[2])
	else:
		p.append("sem 3 goblins para vencer")
	_pisar(m, NASCIMENTO_2027)
	m.atualizar_pedacos(NASCIMENTO_2027, -1)
	bando._process(bando.TEMPO_RENASCER + 1.0)
	if bando.vivos().size() != 0 or not bando.renascer_em.is_empty():
		p.append("de volta ao seco: %d vivos, %d na lista" % [bando.vivos().size(), bando.renascer_em.size()])
	if not bando.atacantes.is_empty():
		p.append("de volta ao seco: %d com a vez de atacar" % bando.atacantes.size())
	_fechar(m)
	return p


func _bando() -> void:
	var p := _bando_andando(null)
	r.checar("o bando segue o heroi: 0 no nascimento; em (20, 30) e (160, 30) nascem 3 a 5, na parte montada, no nivel 2, a 14 casas ou mais; de volta ao seco com 2 vencidos, 0 vivos e lista vazia (M5f1: os vencidos nao renascem antes dos 120 s e quem sai do bando devolve a vez de atacar)",
		p.is_empty(), str(p))
	var s := _copia(MUNDO, "_ligar_luta(true)", "_ligar_luta(false)")  # M5f1: seguir_heroi vai pelo _ligar_luta
	var quebrou := false
	if s:
		quebrou = not _bando_andando(s).is_empty()
	r.checar("copia quebrada (o bando do mundo nao segue o heroi): o teste do bando REPROVA", quebrou)
	# M5f1: 2 vencidos nao renascem antes dos 120 s; quem sai do bando devolve a vez de atacar
	for q in [["\tvar falta := tamanho_bando - vivos().size() - renascer_em.size()", "\tvar falta := tamanho_bando - vivos().size()",
			"antes dos", "a vaga do vencido e preenchida na hora"],
			["\t\t\tsoltar_vez(g)\n\t\t\tg.remove_from_group(\"inimigos\")", "\t\t\tg.remove_from_group(\"inimigos\")",
			"de volta ao seco: 1 com a vez", "quem sai do bando fica com a vez de atacar"]]:
		var g := _copia(GERADOR, q[0], q[1])
		quebrou = g != null and _bando_andando(null, g).any(func(x): return x.begins_with(q[2]))
		r.checar("copia quebrada do gerador (%s): o teste do bando REPROVA" % q[3], quebrou)


# ---------------------------------------------------------------- pedacos ao andar

## Anda o heroi do mundo "m" pelos lugares do teste; devolve o que deu errado.
func _andar_pelos_pedacos(m: Node) -> Array:
	var p := []
	if _montados(m) != _quadrado(Vector2i(5, 5), Vector2i(7, 7)):
		p.append("nascimento: %s" % [_montados(m)])
	# [casa, primeiro pedaco, ultimo pedaco]: no meio, num canto e no canto oposto do mundo
	for passo in [[Vector2i(150, 40), Vector2i(8, 1), Vector2i(10, 3)],
			[Vector2i(4, 4), Vector2i(0, 0), Vector2i(2, 2)],
			[Vector2i(187, 188), Vector2i(9, 9), Vector2i(11, 11)]]:
		_pisar(m, passo[0])
		m.atualizar_pedacos(passo[0], -1)
		if _montados(m) != _quadrado(passo[1], passo[2]) or m._linhas.size() != 9:
			p.append("%s: %s" % [passo[0], _montados(m)])
	return p


func _pedacos() -> void:
	_partida_no_mundo()
	var m := _abrir()
	var p := _andar_pelos_pedacos(m)
	r.checar("andar pelo mundo: ficam montados so os 3x3 pedacos em volta do heroi (5..7 no nascimento, 8..10 x 1..3 em (150, 40)); nos cantos a janela anda para dentro",
		p.is_empty(), str(p))
	_fechar(m)
	var s := _mundo_com_rua("		pedaco_do_heroi = pedaco_da_casa(casa)\n", "		pass\n")
	var quebrou := false
	if s:
		_partida_no_mundo()
		m = _abrir(s)
		quebrou = not _andar_pelos_pedacos(m).is_empty()
		_fechar(m)
	r.checar("copia quebrada (a janela de pedacos nao segue o heroi): o teste dos pedacos REPROVA", quebrou)


# ---------------------------------------------------------------- mar e camera

## Casas do mar (as 3 de cada borda, nos pedacos do meio de cada lado) onde se pisa ou que
## nao foram pintadas de agua. Monta esses pedacos antes.
func _mar_furado(m: Node) -> Array:
	for p in [Vector2i(0, 6), Vector2i(11, 6), Vector2i(6, 0), Vector2i(6, 11)]:
		m.montar_pedaco(p)
	var furos := []
	for i in 16:
		for k in BORDA_MAR:
			for c in [Vector2i(k, 96 + i), Vector2i(LADO - 1 - k, 96 + i), Vector2i(96 + i, k), Vector2i(96 + i, LADO - 1 - k)]:
				if m.pode_andar(c) or not m.chao.get_cell_source_id(c) in m.AGUA:
					furos.append(c)
	return furos


## O heroi parte de uma casa de terra encostada no mar (x = 3) e anda 3 casas para o mar.
## Devolve [x de partida, x onde parou] ([-1, -1] se nao achou onde partir).
func _andar_para_o_mar(m: Node) -> Array:
	for y in range(96, 112):
		var p := Vector2(BORDA_MAR, y)
		if not m.cabe(p, RAIO_PE):
			continue
		for i in 30:
			p = m.deslizar(p, Vector2(-0.1, 0.0), RAIO_PE)
		return [BORDA_MAR, p.x]
	return [-1, -1]


func _limite(m: Node) -> Rect2:
	var cam: Camera2D = m.heroi.camera
	return Rect2(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top)


func _mar_e_camera() -> void:
	_partida_no_mundo()
	var m := _abrir()
	var furos := _mar_furado(m)
	var andou := _andar_para_o_mar(m)
	r.checar("mar da borda: as 3 casas de cada lado sao agua e ninguem pisa; andando para o mar o heroi para na terra (x >= 2,75)",
		furos.is_empty() and andou[0] == BORDA_MAR and andou[1] >= BORDA_MAR - 0.25 and andou[1] < BORDA_MAR,
		"%s %s" % [furos.slice(0, 5), andou])
	r.checar("a camera do heroi para na borda do mundo: limites (0, 0) a (6144, 6144), sem nada de fora",
		_limite(m) == LIMITE_CAMERA, str(_limite(m)))
	_fechar(m)
	var s := _mundo_com_rua("		if tipo == Dados.AGUA or tipo == Dados.FOSSO:\n", "		if tipo == Dados.FOSSO:\n")
	var quebrou := false
	if s:
		_partida_no_mundo()
		m = _abrir(s)
		quebrou = not _mar_furado(m).is_empty()
		_fechar(m)
	r.checar("copia quebrada (o mar pintado de terra): o teste do mar REPROVA", quebrou)
	s = _copia(MUNDO, "const MARGEM_CAMERA := 0 ", "const MARGEM_CAMERA := 2 ")
	quebrou = false
	if s:
		_partida_no_mundo()
		m = _abrir(s)
		quebrou = _limite(m) != LIMITE_CAMERA
		_fechar(m)
	r.checar("copia quebrada (a camera mostra 2 casas fora do mundo): o teste da camera REPROVA", quebrou)


# ---------------------------------------------------------------- sair no meio da montagem

## Abre o mundo (ou a copia "s"), anda para longe, monta so umas linhas e fecha a cena no meio.
## Devolve [ainda havia trabalho, objetos na reserva, quantos deles sobraram soltos].
func _sair_no_meio(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(s)
	var longe := Vector2i(150, 40)
	_pisar(m, longe)
	var passos := 0
	while m._reserva.is_empty() and passos < 200:
		m.atualizar_pedacos(longe, 0)  # orcamento 0: uma linha por vez
		passos += 1
	var trabalho: bool = m.ha_trabalho()
	var reserva: Array = m._reserva.duplicate()
	_fechar(m)
	var soltos := reserva.filter(func(n): return is_instance_valid(n))
	for n in soltos:
		n.free()
	return [trabalho, reserva.size(), soltos.size()]


func _sair_montando() -> void:
	var res := _sair_no_meio(null)
	r.checar("sair do mundo no meio da montagem dos pedacos: nenhum no fica solto (a reserva sai junto) e nada da erro",
		res[0] and res[1] > 0 and res[2] == 0, str(res))
	var s := _mundo_com_rua("		s.free()  # fora da arvore de nos: ninguem mais solta\n", "		pass\n")
	var quebrou := false
	if s:
		var q := _sair_no_meio(s)
		quebrou = q[1] > 0 and q[2] > 0
	r.checar("copia quebrada (sair sem soltar a reserva): o teste de sair no meio REPROVA", quebrou)


# ---------------------------------------------------------------- sem travar

## Pede o mundo grande ao Telas "t" e conta os quadros desenhados ate ficar pronto.
## Devolve [ms do pedido, quadros, pior quadro ms, thread da geracao, lado do mundo].
func _pedir(t: Node, semente: int) -> Array:
	var t0 := Time.get_ticks_usec()
	t.preparar_mundo_grande(semente)
	var pedir_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var quadros := 0
	var pior := 0.0
	var ultimo := Time.get_ticks_usec()
	while not t.mundo_pronto() and quadros < 3000:
		await r.process_frame
		var agora := Time.get_ticks_usec()
		pior = maxf(pior, (agora - ultimo) / 1000.0)
		ultimo = agora
		quadros += 1
	var d: RefCounted = t.mundo_grande_de(semente)
	return [pedir_ms, quadros, pior, t.thread_do_ultimo_mundo, d.tamanho if d else 0]


func _sem_travar() -> void:
	var v: Array = await _pedir(telas, SEMENTE_PEDIR)
	r.checar("gerar o mundo grande nao trava a tela: o pedido volta em menos de %.0f ms e a tela continua desenhando ate ficar pronto (numa thread)" % TETO_MS_PEDIR,
		v[0] < TETO_MS_PEDIR and v[1] >= 3 and v[2] < 100.0 and v[3] != OS.get_main_thread_id() and v[4] == LADO,
		"pedido %.1f ms, %d quadros, pior %.1f ms" % [v[0], v[1], v[2]])
	print("    (mundo grande em segundo plano: pedido %.1f ms, %d quadros desenhados, pior quadro %.1f ms)" % [v[0], v[1], v[2]])
	var s := _copia("res://autoload/telas.gd",
		'	_tarefa_mundo = WorkerThreadPool.add_task(_gerar_grande_na_thread.bind(semente), false, "mundo grande")\n',
		"	_gerar_grande_na_thread(semente)\n	_mundo = _gerado\n	_mundo_chave = chave\n")
	var quebrou := false
	if s:
		var c: Node = s.new()
		var q: Array = await _pedir(c, SEMENTE_PEDIR_COPIA)
		quebrou = not (q[0] < TETO_MS_PEDIR and q[1] >= 3 and q[3] != OS.get_main_thread_id())
		c.free()
	r.checar("copia quebrada (gera o mundo grande direto, sem thread): o teste do sem travar REPROVA", quebrou)


# ---------------------------------------------------------------- fechar no meio

## Grava, comeca a gerar o mundo grande com o Telas "t" e fecha o jogo no meio. Devolve os
## problemas (como o teste da rua, lote M2).
func _fechar_durante(t: Node) -> Array:
	var p := []
	_partida_no_mundo()
	var relogio: int = jogo.relogio_teste
	jogo.relogio_teste = jogo.hora_maxima
	save.salvar()
	var texto := FileAccess.get_file_as_string(save.caminho)
	var antes: Dictionary = jogo.exportar_estado()
	var gravacoes: int = save.gravacoes
	t.preparar_mundo_grande(SEMENTE_FECHAR)
	if t.mundo_pronto():
		p.append("o mundo ficou pronto antes de fechar (o teste nao pegou o meio)")
	save.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t._exit_tree()  # o que a Godot chama ao fechar: espera a thread terminar
	if not t.mundo_pronto() or t._tarefa_mundo != -1:
		p.append("a thread ficou rodando depois de fechar")
	if save.gravacoes != gravacoes or FileAccess.get_file_as_string(save.caminho) != texto:
		p.append("o save foi gravado durante a geracao")
	if FileAccess.file_exists(save.caminho.get_basename() + ".tmp"):
		p.append("sobrou um .tmp")
	var abriu: bool = save.carregar()
	if not abriu or jogo.exportar_estado() != antes:
		p.append("o save de antes nao abre igual")
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(texto)
	f.close()
	save.carregar()
	jogo.relogio_teste = relogio
	return p


func _fechar_no_meio() -> void:
	var p := _fechar_durante(telas)
	r.checar("fechar o jogo no meio do Carregando (mundo grande gerando): nada e gravado, a thread termina e o save de antes abre igual",
		p.is_empty(), str(p))
	var s := _copia("res://autoload/telas.gd", "	var chave := [semente, CHAVE_GRANDE]\n	if _mundo_chave == chave or",
		"	Jogo.semente_mundo = semente\n	Save.salvar_agora()\n	var chave := [semente, CHAVE_GRANDE]\n	if _mundo_chave == chave or")
	var quebrou := false
	if s:
		var c: Node = s.new()
		quebrou = not _fechar_durante(c).is_empty()
		c.free()
	r.checar("copia quebrada (grava o save durante a geracao do mundo grande): o teste do fechar no meio REPROVA", quebrou)


# ---------------------------------------------------------------- de verdade, pelo Telas

## Espera a troca de cena do Telas terminar (ate ~20 s). Devolve [quadros, tela sempre coberta].
func _esperar_troca() -> Array:
	var quadros := 0
	var coberta := true
	while telas.trocando and quadros < 1200:
		if not telas._tela.visible or telas._tela.mouse_filter != Control.MOUSE_FILTER_STOP:
			coberta = false
		await r.process_frame
		quadros += 1
	await r.process_frame
	return [quadros, coberta]


func _de_verdade() -> void:
	var base: Node = r.current_scene
	_partida_no_mundo()
	jogo.semente_mundo = SEMENTE_CARREGAR
	jogo.saque_saida = 0
	save.salvar()
	var pediu: bool = telas.ir_para("mundo", "salvo")
	var segura: bool = pediu and telas.trocando and telas._tela.visible \
		and telas._tela.mouse_filter == Control.MOUSE_FILTER_STOP and not telas.ir_para("base", "salvo")
	var gerando: bool = not telas.mundo_pronto()
	var espera: Array = await _esperar_troca()
	var mundo: Node = r.current_scene
	r.checar("indo para o mundo: o Carregando aparece na hora, segura os toques ate o mundo abrir e nao aceita outro pedido",
		segura and espera[1] and not telas.trocando, "%s %s" % [segura, espera])
	r.checar("o mundo grande e gerado numa thread enquanto a tela continua desenhando (%d quadros)" % espera[0],
		gerando and espera[0] >= 3 and telas.thread_do_ultimo_mundo != OS.get_main_thread_id())
	var abriu: bool = mundo != base and mundo.has_method("nome_cena") and mundo.nome_cena() == "mundo"
	r.checar("abriu o mundo: o heroi no nascimento do gerador, Carregando fechado, partida no mundo",
		abriu and mundo.heroi.casa_de(mundo.heroi.pos_mapa) == mundo.mundo.nascimento and not telas._tela.visible
		and jogo.cena_atual == "mundo" and mundo.mundo.tamanho == LADO, str(mundo))
	if not abriu:
		return
	_sem_vila(mundo)
	await _saque(mundo)
	mundo = await _desmaio(mundo)
	# volta para a base, com a chave desligada (como o jogo de hoje)
	jogo.novo_jogo()
	var antes: Node = r.current_scene
	jogo.mundo_grande = false
	if telas.ir_para("base", "salvo"):
		await _esperar_troca()
	r.checar("depois do mundo volta para a base com a chave desligada",
		r.current_scene != antes and r.current_scene.has_method("nome_cena") and r.current_scene.nome_cena() == "base")


## Sem vila: nada de construir, tropas, torre ou ataque a base; o golpe sai.
func _sem_vila(mundo: Node) -> void:
	var hud: CanvasLayer = mundo.hud
	var escondidos := ["Raiz/Botoes/Construir", "Raiz/Botoes/Tropas", "Raiz/Botoes/Atacar", "Raiz/Subir",
		"Raiz/Descer"].filter(func(n): return not hud.get_node(n).visible)
	r.checar("mundo sem vila: sem Construir, Tropas, Atacar, Subir na torre nem nivel do castelo; com vida e saque; modo chao e sem saida",
		escondidos.size() == 5 and not hud.nivel_castelo.visible and hud.saque.visible and hud.heroi_info.visible
		and jogo.modo_camera == "chao" and mundo.heroi.camera.is_current() and mundo.casas_saida.is_empty()
		and mundo.destino_saida == "" and jogo.batalhas_desde_ataque == 0, str(escondidos))
	mundo.heroi.espada.cancelar()
	var bateu: bool = mundo.golpear_no_mundo(Mira.ESTOCADA, mundo.heroi.global_position + Vector2(40, 0))
	r.checar("no mundo o heroi bate (a estocada sai)", bateu)
	var espada: Node = mundo.heroi.espada
	var meio: Vector2 = mundo.get_viewport().get_visible_rect().get_center() + Vector2(40, 0)
	espada.cancelar()
	espada.pronto_em = espada.relogio
	mundo.entrada_ataque.golpe_pedido.emit(Mira.ESTOCADA, meio)
	var pela_entrada: bool = espada.golpeando
	espada.cancelar()
	espada.pronto_em = espada.relogio
	mundo.joystick.toque_rapido.emit(meio)
	var pelo_joystick: bool = espada.golpeando
	espada.cancelar()
	mundo.entrada_ataque.carga_mudou.emit(true)
	var forte: bool = mundo.heroi.sinal_forte.visible
	mundo.entrada_ataque.carga_mudou.emit(false)
	r.checar("no mundo golpeia pela entrada de ataque e pelo toque rapido do joystick; o golpe forte carregado mostra o sinal",
		pela_entrada and pelo_joystick and forte and not mundo.heroi.sinal_forte.visible,
		"%s %s %s" % [pela_entrada, pelo_joystick, forte])


## O saque das moedas fica guardado no save do mundo (vira ouro ao fundar, no M5e).
func _saque(mundo: Node) -> void:
	jogo.saque_saida = 0
	var bando: Node = mundo.goblins
	bando.soltar_moedas(mundo.heroi.pos_mapa, 3)
	for m in bando.moedas:
		m.pos_mapa = mundo.heroi.pos_mapa  # todas ao alcance
	await r.process_frame
	await r.process_frame
	var pegou: int = jogo.saque_saida
	var arq = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	jogo.saque_saida = 0
	var abriu: bool = save.carregar()
	r.checar("pegar 3 moedas no mundo da 15 de saque, que grava na hora (sem esperar) e abre de novo com 15, no mundo",
		pegou == OURO_3_MOEDAS and arq is Dictionary and int(arq.saque_saida) == OURO_3_MOEDAS
		and abriu and jogo.saque_saida == OURO_3_MOEDAS and jogo.cena_atual == "mundo",
		"pegou %d, abriu %d" % [pegou, jogo.saque_saida])
	var s := _copia("res://autoload/save.gd", '"saque_saida": maxi(0, int(d.saque_saida))', '"saque_saida": 0')
	var quebrou := false
	if s:
		var c: Node = s.new()
		c.caminho = save.caminho
		c.carregar()
		c.free()
		quebrou = jogo.saque_saida != OURO_3_MOEDAS
	r.checar("copia quebrada (o save perde o saque ao abrir): o teste do saque guardado REPROVA", quebrou)
	save.carregar()


## Casa andavel de corrupcao forte (onde os goblins nascem), longe da borda.
func _casa_forte(d: RefCounted) -> Vector2i:
	for y in range(20, LADO - 20, 4):
		for x in range(20, LADO - 20, 4):
			var c := Vector2i(x, y)
			if d.nivel_em(c) == 2 and d.andavel(c):
				return c
	return Vector2i(-1, -1)


## Desmaio antes de fundar, de verdade: devolve a cena do mundo aberta de novo.
func _desmaio(mundo: Node) -> Node:
	var casa := _casa_forte(mundo.mundo)
	if casa.x < 0:
		r.checar("o mundo da semente %d tem casa de corrupcao forte para o desmaio" % SEMENTE_CARREGAR, false)
		return mundo
	_pisar(mundo, casa)
	mundo.atualizar_pedacos(casa, -1)
	jogo.guardar_posicao_heroi("mundo", casa, "direita")
	mundo.goblins.limpar()
	jogo.saque_saida = SAQUE_DESMAIO
	jogo.curar_heroi()
	var heroi: Node = mundo.heroi
	heroi._invencivel = 0.0
	var ouro: int = jogo.recursos.ouro
	var desmaiou: bool = heroi.receber_dano(500) and heroi.desmaiado
	await r.process_frame
	r.checar("desmaio no mundo: a tela escurece com o aviso de acordar no mesmo lugar; o joystick e a entrada de ataque desligam",
		desmaiou and mundo.tela_desmaio != null and mundo.tela_desmaio.get_child(0).text == mundo.TEXTO_DESMAIO_MUNDO
		and not mundo.joystick.ativo and not mundo.entrada_ataque.ativo)
	var inicio := Time.get_ticks_msec()
	while r.current_scene == mundo and Time.get_ticks_msec() - inicio < 8000:
		await r.process_frame
	await _esperar_troca()
	var novo: Node = r.current_scene
	if novo == mundo or not novo.has_method("nome_cena") or novo.nome_cena() != "mundo":
		r.checar("depois do desmaio o mundo abre de novo", false, str(novo))
		return novo
	var h: Node = novo.heroi
	var longe: Array = novo.goblins.vivos().filter(
		func(g): return Vector2(g.pos_mapa).distance_to(h.pos_mapa) >= DISTANCIA_GOBLIN)
	r.checar("acorda no mesmo lugar %s, de pe, com a vida cheia, o saque (%d) e o ouro iguais" % [casa, SAQUE_DESMAIO],
		h.casa_de(h.pos_mapa) == casa and not h.desmaiado and jogo.heroi.vida == jogo.vida_maxima_heroi()
		and jogo.saque_saida == SAQUE_DESMAIO and jogo.recursos.ouro == ouro and jogo.cena_atual == "mundo",
		"%s vida %d saque %d" % [h.casa_de(h.pos_mapa), jogo.heroi.vida, jogo.saque_saida])
	r.checar("o bando nasce de novo e todos os goblins ficam a 8 casas ou mais do heroi",
		novo.goblins.vivos().size() >= 1 and longe.size() == novo.goblins.vivos().size(),
		"%d vivos, %d longe" % [novo.goblins.vivos().size(), longe.size()])
	var arq = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	r.checar("gravou: o save continua no mundo, com o saque e a casa do desmaio",
		arq is Dictionary and arq.cena_atual == "mundo" and int(arq.saque_saida) == SAQUE_DESMAIO
		and Vector2i(int(arq.heroi.posicoes.mundo.casa[0]), int(arq.heroi.posicoes.mundo.casa[1])) == casa)
	return novo


# ---------------------------------------------------------------- acordar (regra sem cena)

## Problemas do acordar_no_mundo do Jogo "j" (o de verdade ou uma copia).
func _problemas_acordar(j: Node) -> Array:
	j.personagem = jogo.personagem.duplicate(true)
	j.heroi = {"vida": 0, "posicoes": {"mundo": {"casa": [120, 80], "direcao": "cima"}}}
	j.saque_saida = SAQUE_DESMAIO
	j.cena_atual = "mundo"
	j.modo_camera = "torre"
	j.acordar_no_mundo()
	var p := []
	if j.heroi.vida != j.vida_maxima_heroi():
		p.append("vida %d" % j.heroi.vida)
	if j.saque_saida != SAQUE_DESMAIO:
		p.append("saque %d" % j.saque_saida)
	if j.posicao_heroi("mundo") != {"casa": [120, 80], "direcao": "cima"}:
		p.append("posicao %s" % [j.posicao_heroi("mundo")])
	if j.cena_atual != "mundo" or j.modo_camera != "chao":
		p.append("%s %s" % [j.cena_atual, j.modo_camera])
	return p


func _acordar() -> void:
	var guardado: Dictionary = jogo.exportar_estado()
	var p := _problemas_acordar(jogo)
	jogo.aplicar_estado(guardado)
	r.checar("acordar do desmaio antes de fundar: vida cheia, o saque e a casa ficam, modo chao, no mundo",
		p.is_empty(), str(p))
	var vida := "	heroi[\"vida\"] = vida_maxima_heroi()\n	cena_atual = CENA_MUNDO\n"
	var quebras := [[vida, "	cena_atual = CENA_MUNDO\n"],
		[vida, vida.replace("	cena_atual", "	saque_saida = 0\n	cena_atual")],
		[vida, vida + "	heroi.posicoes.erase(CENA_MUNDO)\n"]]
	var reprovaram := 0
	for q in quebras:
		var s := _copia("res://autoload/jogo.gd", q[0], q[1])
		if s:
			var c: Node = s.new()
			if not _problemas_acordar(c).is_empty():
				reprovaram += 1
			c.free()
	r.checar("copias quebradas (acorda sem vida cheia, perde o saque, perde o lugar): o teste do acordar REPROVA nas 3",
		reprovaram == 3, "%d de 3" % reprovaram)
