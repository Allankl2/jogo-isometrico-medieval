extends RefCounted
## Testes do lote M5f2 (mundo grande, atras da chave Jogo.mundo_grande): construir na vila do
## mundo com as regras da base (construcoes/mapa_vila.gd). Na semente 2027, fundando no
## nascimento (106, 104), menos o teste da divisa de pedacos. Cada regra tem uma copia quebrada
## que reprova:
## a) as regras moram numa camada so: a base e os pedacos herdam de construcoes/mapa_vila.gd, e
##    a base nao repete o codigo dela;
## b) castelo 1 a 4: area 14/18/24/24 em volta do centro da vila (fora dela nao se constroi),
##    construir, mover, limpar, melhorar o castelo, muro em sequencia e remover; cada acao grava
##    na hora; arvores da area nova continuam la ate o jogador limpar;
## c) quartel 1 a 3: "Melhorar quartel" do painel, patio 3x3 (4x4 no nivel 3), tropas no patio,
##    treino e o contador do exercito;
## d) nao fechar a vila: a busca sai do portao (o muro que fecharia nao entra);
## e) vila maior que a janela de pedacos (na divisa de pedacos): arvore de pedaco nao montado
##    conta para construir e para o patio, e o passo vem dos dados;
## f) reabrir da o mesmo resultado (construcoes, removidos, a arvore limpa nao volta) e a
##    guardada volta no lugar escolhido;
## g) fundar limpa a cruz de terra ate o portao;
## h) levar dano fecha o painel do quartel;
## i) goblin embaixo de uma construcao nova vai para a casa livre mais perto;
## j) previa de construir e mover no modo torre do mundo (loja -> previa; descer cancela);
## k) desmaio na rua volta para a base (a rua tambem herda a camada, sem as ferramentas dela);
## Correcao do qa (M5f2): logo depois de fundar, Tropas no chao e Atacar nao (Tropas abre o
## quartel tambem longe da vila); lugar do heroi, agua e caminho do mundo recusam construir; o
## passo atras do castelo e nao pela frente; goblin embaixo tambem ao mover e ao por de volta;
## arvore limpa sai dos montados e vai para a reserva; descer larga a construcao levantada e
## esconde os baloes; desmontar uma linha esconde o balao; rota refeita no meio do passo nao
## faz a tropa voltar.
## So confere se compila no lote; quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const Fundacao := preload("res://mundo/fundacao.gd")
const Dados := preload("res://mundo/dados_mundo.gd")
const MapaBase := preload("res://base/mapa_base.gd")
const MUNDO := "res://mundo/mapa_mundo.gd"
const RUA := "res://rua/mapa_rua.gd"
const BASE := "res://base/mapa_base.gd"
const VILA := "res://construcoes/mapa_vila.gd"
const PEDACOS := "res://mundo/pedacos.gd"
const FUNDACAO := "res://mundo/fundacao.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"
const CENA_RUA := "res://rua/rua.tscn"

# numeros escritos a mao
const SEMENTE := 2027
const NASCIMENTO_2027 := Vector2i(106, 104)
const LADOS := {1: 14, 2: 18, 3: 24, 4: 24}      ## area por nivel do castelo (GDD, decisao 20/12)
const PATIOS := {1: 9, 2: 9, 3: 16}               ## casas do patio por nivel do quartel
const TELA := Vector2i(1280, 720)
const T0 := 1_800_000_000
const QUADROS_MAX := 900
const MUITO := 5000                               ## de cada recurso, para nada faltar
const LONGE_DA_VILA := 30                         ## casas a direita do centro: so metade da vila montada
const PROCURA_DIVISA := 40                        ## casas em volta do nascimento para achar a vila na divisa
const SOLDADOS := 3

var r
var jogo: Node
var save: Node


func rodar(executor, j: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	var relogio: int = jogo.relogio_teste
	var modo: String = jogo.modo_camera
	jogo.relogio_teste = T0
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	var da_base := _desligar_base()
	for parte in [_camadas, _desmaio_na_rua_volta_a_base]:
		parte.call()
		_sair()
	for parte in [_castelo_por_nivel, _quartel_por_nivel, _portao, _janela_de_pedacos, _reabrir,
			_cruz_limpa, _dano_fecha_painel, _goblin_embaixo, _previa_na_torre, _botoes_ao_fundar,
			_casas_recusadas, _passo_do_castelo, _limpar_vai_para_reserva, _descer_larga,
			_desmontar_esconde_balao, _rota_no_meio_do_passo]:
		await parte.call()
		_sair()
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	CopiaMapa.apagar()
	jogo.novo_jogo()
	if texto_save != "":
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(texto_save)
		f.close()
	save.carregar()
	jogo.modo_camera = modo
	jogo.relogio_teste = relogio
	_religar_base(da_base)


# ---------------------------------------------------------------- ajudantes

## Desliga de modo_camera_mudou o _aplicar_modo de quem ja estava aberto (a base do executor e o
## HUD dela), como nos testes do M5f1. Devolve as ligacoes tiradas.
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


func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


func _partida_no_mundo() -> void:
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE


func _abrir(s: GDScript = null) -> Node:
	r.root.size = TELA
	r.root.content_scale_size = TELA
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
	m.atualizar_pedacos(casa, -1)


## Abre o mundo (ou a copia) e funda em "onde". null se nao fundou.
func _vila(s: GDScript = null, onde := NASCIMENTO_2027) -> Node:
	_partida_no_mundo()
	var m := _abrir(s)
	_pisar(m, onde)
	if not m.fundar_aqui():
		_fechar(m)
		return null
	await r.process_frame
	return m


func _esperar_janela(m: Node) -> bool:
	for i in QUADROS_MAX:
		await r.process_frame
		if not m.ha_trabalho() and m._longe_pedido == "":
			return true
	return false


func _subir(m: Node) -> bool:
	jogo.mudar_modo_camera("torre")
	return await _esperar_janela(m) and m.get_viewport().get_camera_2d() == m.camera


func _centro() -> Vector2i:
	return Vector2i(int(jogo.vila.centro[0]), int(jogo.vila.centro[1]))


func _portao_da_vila() -> Vector2i:
	return Vector2i(int(jogo.vila.portao[0]), int(jogo.vila.portao[1]))


func _no(m: Node, tipo: String) -> Node:
	for id in m.construcoes_nos:
		var n = m.construcoes_nos[id]
		if is_instance_valid(n) and n.dados.tipo == tipo:
			return n
	return null


func _rico() -> void:
	for k in ["ouro", "madeira", "pedra", "comida"]:
		jogo.recursos[k] = MUITO
	jogo.estado_mudou.emit()


## Castelo no nivel n, pronto (sem obra), como nos testes da base.
func _nivel_castelo(n: int) -> void:
	var c: Dictionary = jogo.castelo()
	c["nivel"] = n
	c.fim_obra = jogo.agora() - 1
	jogo.estado_mudou.emit()


## Primeiro canto da area onde "tipo" cabe agora (com o nivel do patio). (-1, -1) se nenhum.
## Confere primeiro as casas (barato) e so depois a regra inteira (com a busca da passagem).
func _lugar(m: Node, tipo: String, nivel := 1, ignorar: Node = null, longe_de := Vector2i(-99, -99)) -> Vector2i:
	var tam: Vector2i = jogo.ficha(tipo).tamanho
	var a: Vector2i = m.canto_area()
	var b: Vector2i = m.ultima_da_area()
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var canto := Vector2i(x, y)
			if Rect2i(longe_de - Vector2i.ONE * 4, Vector2i.ONE * 9).has_point(canto):
				continue
			var serve := true
			for k in m.casas_da_area(canto, tam):
				if m.motivo_casa_nao_serve(k, ignorar) != "":
					serve = false
					break
			if serve and m.motivo_nao_cabe(tipo, canto, ignorar, nivel) == "":
				return canto
	return Vector2i(-1, -1)


## Arvore ou pedra montada dentro da area e fora do 14x14 ja limpo. null se nao ha.
func _arvore_na_area(m: Node) -> Node2D:
	var limpa := Fundacao.area_limpa(_centro())
	for k in m.ocupacao:
		var o = m.ocupacao[k]
		if o is Sprite2D and o.get_meta("nome", "") in m.NATUREZA and m.dentro_da_area(k) and not limpa.has_point(k):
			return o
	return null


# ---------------------------------------------------------------- a) uma camada so

func _camadas() -> void:
	var base: GDScript = load(BASE)
	var pedacos: GDScript = load(PEDACOS)
	var vila: GDScript = load(VILA)
	r.checar("M5f2 a: a base e os pedacos (rua e mundo) herdam da camada da vila (construcoes/mapa_vila.gd)",
		base.get_base_script() == vila and pedacos.get_base_script() == vila)
	var fonte_base := FileAccess.get_file_as_string(BASE)
	var fonte_mundo := FileAccess.get_file_as_string(MUNDO)
	var repetido := []
	for f in ["func motivo_casa_nao_serve(", "func fecharia_passagem(", "func alcancaveis(", "func casas_patio(",
			"func melhorar_quartel(", "func remover_construcao(", "func motivo_patio_melhoria_quartel("]:
		if f in fonte_base or f in fonte_mundo:
			repetido.append(f)
	r.checar("M5f2 a: a base e o mundo nao repetem as regras de construir (moram na camada da vila)",
		repetido.is_empty(), str(repetido))
	# a camada nao sabe da cena: cada mapa da a entrada da busca
	var b: Node = load("res://base/base.tscn").instantiate()
	var entrada_base: Vector2i = b.casa_chegada_ponte()
	r.checar("M5f2 a: na base a busca de nao fechar sai da chegada da ponte, como antes",
		b.entrada_da_vila() == entrada_base)
	b.free()


# ---------------------------------------------------------------- b) castelo 1 a 4

## Problemas das acoes no nivel n do castelo (mundo ja com a vila, no chao).
func _acoes_no_nivel(m: Node, n: int) -> Array:
	var p := []
	_nivel_castelo(n)
	_rico()
	var c := _centro()
	if m.lado_area() != LADOS[n]:
		p.append("nivel %d: area %d (e %d)" % [n, m.lado_area(), LADOS[n]])
	var canto: Vector2i = m.canto_area()
	if canto != c - Vector2i.ONE * (LADOS[n] / 2):
		p.append("nivel %d: area fora do centro da vila (%s)" % [n, canto])
	if m.motivo_casa_nao_serve(canto - Vector2i.ONE) != m.MOTIVO_FORA:
		p.append("nivel %d: constroi fora da area" % n)
	if n >= 2 and n <= 3 and _arvore_na_area(m) == null:
		p.append("nivel %d: as arvores da area nova sumiram" % n)
	# construir (grava na hora)
	var lugar := _lugar(m, "serraria")
	if lugar.x < 0:
		p.append("nivel %d: sem lugar para a serraria" % n)
		return p
	var g: int = save.gravacoes
	if not m.construir("serraria", lugar):
		p.append("nivel %d: construir falhou" % n)
		return p
	var serraria: Node = m.ocupacao.get(lugar)
	if serraria == null or not ("dados" in serraria) or save.gravacoes == g:
		p.append("nivel %d: construir sem no ou sem gravar" % n)
		return p
	# mover
	var novo := _lugar(m, "serraria", 1, serraria, lugar)
	g = save.gravacoes
	if novo.x < 0 or not m.mover_construcao(serraria, novo) or m.ocupacao.get(novo) != serraria or save.gravacoes == g:
		p.append("nivel %d: mover falhou (%s)" % [n, novo])
	# limpar (so ha arvore fora do 14x14: nivel 2 em diante)
	var arvore := _arvore_na_area(m)
	if arvore != null:
		var casa: Vector2i = arvore.get_meta("casa")
		g = save.gravacoes
		var qtd: int = m.limpar(arvore)
		if qtd <= 0 or not [casa.x, casa.y] in jogo.removidos or m.natureza_na_casa(casa) != "" or save.gravacoes == g:
			p.append("nivel %d: limpar falhou em %s" % [n, casa])
	# muro em sequencia e remover
	var m1 := _lugar(m, "muro")
	if m1.x < 0 or not m.construir("muro", m1):
		p.append("nivel %d: sem muro" % n)
	else:
		var m2 := m1 + Vector2i.RIGHT
		if m.motivo_nao_cabe("muro", m2) == "" and not m.construir("muro", m2):
			p.append("nivel %d: segundo muro falhou" % n)
		var muro: Node = m.ocupacao.get(m1)
		var pedra: int = int(jogo.recursos.pedra)
		g = save.gravacoes
		if m.remover_construcao(muro) <= 0 or m.ocupacao.has(m1) or int(jogo.recursos.pedra) <= pedra or save.gravacoes == g:
			p.append("nivel %d: remover o muro falhou" % n)
	# melhorar o castelo (ate o 4)
	if n < jogo.NIVEL_MAXIMO_CASTELO:
		g = save.gravacoes
		if not m.melhorar_castelo() or int(jogo.castelo().nivel) != n + 1 or save.gravacoes == g:
			p.append("nivel %d: melhorar o castelo falhou" % n)
	return p


func _castelo_por_nivel() -> void:
	var m: Node = await _vila()
	if m == null:
		r.checar("M5f2 b: fundou no nascimento", false)
		return
	var p := []
	for n in [1, 2, 3, 4]:
		p.append_array(_acoes_no_nivel(m, n))
	r.checar("M5f2 b: castelo 1 a 4 no mundo: area 14/18/24/24 no centro da vila, construir, mover, limpar, muro e remover, melhorar o castelo (cada um grava)",
		p.is_empty(), str(p))
	_fechar(m)
	# copia quebrada: a area pelo centro da base (32, 32), nao pela vila
	var s := CopiaMapa.copia(MUNDO, "\treturn centro_da_vila() - Vector2i.ONE * (lado_area() / 2)",
		"\treturn Vector2i(32, 32) - Vector2i.ONE * (lado_area() / 2)")
	var quebrou := false
	if s != null:
		var q: Node = await _vila(s)
		if q != null:
			quebrou = not _acoes_no_nivel(q, 1).is_empty()
			_fechar(q)
	r.checar("M5f2 b: copia quebrada (area no centro padrao da base): o teste REPROVA", quebrou)
	# copia quebrada: limpar nao marca a casa como sem objeto (a arvore continua nos dados da vila)
	s = CopiaMapa.copia(MUNDO, "\t\tsem_objeto[casa] = true\n\treturn qtd", "\t\tpass\n\treturn qtd")
	quebrou = false
	if s != null:
		var q2: Node = await _vila(s)
		if q2 != null:
			quebrou = (_acoes_no_nivel(q2, 2)).any(func(x): return "limpar falhou" in x)
			_fechar(q2)
	r.checar("M5f2 b: copia quebrada (limpar sem tirar a arvore dos dados da vila): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- c) quartel 1 a 3

## Problemas do quartel do nivel 1 ao 3 (pelo botao do painel), do patio, das tropas, do treino
## e do contador.
func _quartel_no(m: Node) -> Array:
	var p := []
	_nivel_castelo(3)
	_rico()
	var lugar := _lugar(m, "quartel", 3)  # cabe ja com o 4x4 (para melhorar ate o 3)
	if lugar.x < 0 or not m.construir("quartel", lugar):
		return ["sem lugar para o quartel (%s)" % lugar]
	var q: Dictionary = jogo.quartel()
	q.fim_obra = jogo.agora() - 1
	var no: Node = m._no_do_quartel()
	if no == null:
		return ["sem no do quartel"]
	for n in [1, 2, 3]:
		var patio: Array = m.casas_patio("quartel", lugar, MapaBase.nivel_do_patio(q))
		if int(q.get("nivel", 1)) != n or patio.size() != PATIOS[n]:
			p.append("nivel %d: patio de %d casas" % [n, patio.size()])
		if m.patios().size() != PATIOS[n]:
			p.append("nivel %d: o mapa reserva %d casas de patio" % [n, m.patios().size()])
		if n < 3:
			var g: int = save.gravacoes
			m.hud.painel_quartel.pediu_melhorar.emit()  # o botao "Melhorar quartel"
			if int(q.get("nivel", 1)) != n + 1 or save.gravacoes == g:
				p.append("nivel %d: o botao do painel nao melhorou (%s)" % [n, m.motivo_patio_melhoria_quartel()])
				break
			q.fim_obra = jogo.agora() - 1
			jogo.estado_mudou.emit()
	# tropas no patio
	jogo.exercito = {"soldado": SOLDADOS}
	jogo.estado_mudou.emit()
	m.tropas_patio.atualizar()
	var tropas: Array = m.tropas_patio.tropas()
	var patio_agora: Array = m.casas_patio("quartel", lugar, MapaBase.nivel_do_patio(q))
	# as novas saem da porta e andam: vale a casa do patio de cada uma (o destino)
	var fora := tropas.filter(func(t): return not t.get_meta("casa_patio", Vector2i(-1, -1)) in patio_agora)
	if tropas.size() != SOLDADOS or not fora.is_empty():
		p.append("%d tropas, %d fora do patio" % [tropas.size(), fora.size()])
	# treino e contador
	m.hud.painel_quartel.abrir()
	m.hud.painel_quartel._treinar("soldado")
	if jogo.fila.size() != 1:
		p.append("treino nao entrou na fila")
	m.hud.painel_quartel.atualizar()
	var contador: String = m.hud.painel_quartel.exercito_texto.text
	if not str(SOLDADOS) in contador:
		p.append("contador: %s" % contador)
	jogo.relogio_teste = jogo.agora() + 3600
	jogo.atualizar_treino()
	if jogo.total_exercito() != SOLDADOS + 1:
		p.append("treino nao terminou: %d" % jogo.total_exercito())
	m.hud.painel_quartel.fechar()
	return p


func _quartel_por_nivel() -> void:
	var m: Node = await _vila()
	var p: Array = ["nao fundou"] if m == null else _quartel_no(m)
	r.checar("M5f2 c: quartel 1 a 3 no mundo: Melhorar quartel do painel (grava), patio 3x3/3x3/4x4, tropas no patio, treino e contador",
		p.is_empty(), str(p))
	if m != null:
		_fechar(m)
	# copia quebrada: o painel do quartel sem o botao ligado ao mapa
	var s := CopiaMapa.copia(MUNDO, "\thud.painel_quartel.pediu_melhorar.connect(melhorar_quartel)\n", "")
	var quebrou := false
	if s != null:
		var q: Node = await _vila(s)
		if q != null:
			quebrou = (_quartel_no(q)).any(func(x): return "botao do painel" in x)
			_fechar(q)
	r.checar("M5f2 c: copia quebrada (o mundo nao liga o painel do quartel): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- d) nao fechar pelo portao

## Cerca o heroi com 4 muros; o ultimo (o do caminho ate o portao) nao pode entrar. Problemas.
func _cercar_no(s: GDScript) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	_rico()
	var c := _centro()
	var h := _casa_para_cercar(m)
	if h.x < 0:
		_fechar(m)
		return ["sem casa para cercar o heroi"]
	var ultimo := _vizinha_do_caminho(m, h)  # a que segue ligada ao portao com as outras 3 fechadas
	var outros: Array[Vector2i] = []
	for v in m.VIZINHOS:
		if h + v != ultimo:
			outros.append(h + v)
	_pisar(m, h)
	var p := []
	for k in outros:
		if not m.construir("muro", k):
			p.append("muro em %s: %s" % [k, m.motivo_nao_cabe("muro", k)])
	var motivo: String = m.motivo_nao_cabe("muro", ultimo)
	if motivo != m.MOTIVO_FECHA_PASSAGEM or m.construir("muro", ultimo):
		p.append("o muro que fecha entrou (%s)" % motivo)
	if m.entrada_da_vila() != _portao_da_vila():
		p.append("a busca nao sai do portao")
	if m.na_busca(Fundacao.area_base(c).grow(2).position):
		p.append("a busca sai do 24x24 e do anel")
	_fechar(m)
	return p


## Primeira casa da area em que ela e as 4 vizinhas servem para construir (e, com a busca de
## verdade, chegam ao portao). (-1, -1) se nenhuma.
func _casa_para_cercar(m: Node) -> Vector2i:
	var antes: Dictionary = m.alcancaveis()
	var a: Vector2i = m.canto_area()
	var b: Vector2i = m.ultima_da_area()
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var h := Vector2i(x, y)
			if m.motivo_casa_nao_serve(h) != "" or (not antes.is_empty() and not antes.has(h)):
				continue
			var serve := true
			for v in m.VIZINHOS:
				if m.motivo_casa_nao_serve(h + v) != "":
					serve = false
					break
			if serve:
				return h
	return Vector2i(-1, -1)


## Vizinha de h que deixa h ligada ao portao com as outras 3 fechadas (com a busca quebrada,
## sem entrada, a primeira).
func _vizinha_do_caminho(m: Node, h: Vector2i) -> Vector2i:
	if m.alcancaveis().is_empty():
		return h + m.VIZINHOS[0]
	for u in m.VIZINHOS:
		var fechadas := {}
		for v in m.VIZINHOS:
			if v != u:
				fechadas[h + v] = true
		if m.alcancaveis(fechadas).has(h):
			return h + u
	return h + m.VIZINHOS[0]


func _portao() -> void:
	var p: Array = await _cercar_no(null)
	r.checar("M5f2 d: o muro que tiraria o ultimo caminho do heroi ate o portao nao entra (a busca sai do portao, no 24x24 e no anel)",
		p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\treturn Vector2i(int(Jogo.vila.portao[0]), int(Jogo.vila.portao[1]))",
		"\treturn Vector2i(-1, -1)")
	var quebrou := false
	if s != null:
		quebrou = (await _cercar_no(s)).any(func(x): return x.begins_with("o muro que fecha entrou"))
	r.checar("M5f2 d: copia quebrada (a busca sem entrada no portao): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- e) janela de pedacos

## Lugar de fundar com o centro na divisa de pedacos (x e y multiplos de 16), perto do nascimento.
func _centro_na_divisa(m: Node) -> Vector2i:
	var lado := Dados.LADO_PEDACO
	var de := NASCIMENTO_2027 - Vector2i.ONE * PROCURA_DIVISA
	var ini := Vector2i(ceili(float(de.x) / lado) * lado, ceili(float(de.y) / lado) * lado)
	for y in range(ini.y, NASCIMENTO_2027.y + PROCURA_DIVISA, lado):
		for x in range(ini.x, NASCIMENTO_2027.x + PROCURA_DIVISA, lado):
			var c := Vector2i(x, y)
			if Fundacao.motivo_pela_tabela(m.mundo, c) == "":
				return c
	return Vector2i(-1, -1)


## Vila na divisa, heroi a LONGE_DA_VILA casas: metade esquerda da vila sem montar. Problemas.
func _janela_no(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(s)
	var c := _centro_na_divisa(m)
	if c.x < 0:
		_fechar(m)
		return ["sem lugar de fundar na divisa"]
	_pisar(m, c)
	if not m.fundar_aqui():
		_fechar(m)
		return ["nao fundou na divisa %s" % c]
	_nivel_castelo(3)
	_pisar(m, c + Vector2i(LONGE_DA_VILA, 0))
	await r.process_frame
	var p := []
	var arvore := Vector2i(-1, -1)
	var livre := Vector2i(-1, -1)
	var a: Vector2i = m.canto_area()
	for y in range(a.y, a.y + m.lado_area()):
		for x in range(a.x, c.x - 1):
			var k := Vector2i(x, y)
			if m.chao.get_cell_source_id(k) != -1 or m.sem_objeto.has(k) or m.no_caminho(k):
				continue
			if arvore.x < 0 and m.mundo.objeto_em(k) != Dados.NADA:
				arvore = k
			elif livre.x < 0 and m.mundo.objeto_em(k) == Dados.NADA and m.mundo.chao_em(k) == Dados.TERRA \
					and m.motivo_casa_nao_serve(k) == "":
				livre = k
	if arvore.x < 0 or livre.x < 0:
		_fechar(m)
		return ["sem casa de teste fora da janela (%s %s)" % [arvore, livre]]
	if m.motivo_casa_nao_serve(arvore) != m.MOTIVO_OCUPADA:
		p.append("constroi em cima de arvore nao montada")
	if m.motivo_casa_patio(arvore) != m.MOTIVO_OCUPADA:
		p.append("patio em cima de arvore nao montada")
	if m.pode_andar(arvore):
		p.append("anda pela arvore nao montada")
	if not m.pode_andar(livre):
		p.append("nao anda pela casa livre nao montada")
	_fechar(m)
	return p


func _janela_de_pedacos() -> void:
	var p: Array = await _janela_no(null)
	r.checar("M5f2 e: vila na divisa de pedacos e maior que a janela: arvore de pedaco nao montado conta (construir e patio) e o passo vem dos dados",
		p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\treturn not chao_bloqueia(casa) and objeto_da_casa(casa) == Dados.NADA and not ocupacao.has(casa)",
		"\treturn not chao_bloqueia(casa) and not ocupacao.has(casa)")
	var quebrou := false
	if s != null:
		quebrou = (await _janela_no(s)).has("constroi em cima de arvore nao montada")
	r.checar("M5f2 e: copia quebrada (so o que esta montado conta para construir): o teste REPROVA", quebrou)
	s = CopiaMapa.copia(MUNDO, "\tif chao.get_cell_source_id(casa) == -1 and mundo != null and mundo.dentro(casa):\n\t\treturn pode_andar_na_vila(casa)\n", "")
	quebrou = false
	if s != null:
		quebrou = (await _janela_no(s)).has("nao anda pela casa livre nao montada")
	r.checar("M5f2 e: copia quebrada (o passo so pelo chao montado): o teste REPROVA", quebrou)
	s = CopiaMapa.copia(MUNDO, "\tif dono == null and natureza_na_casa(casa) != \"\":\n\t\treturn MOTIVO_OCUPADA  # mundo grande: arvore ou pedra de um pedaco ainda nao montado\n", "")
	quebrou = false
	if s != null:
		quebrou = (await _janela_no(s)).has("patio em cima de arvore nao montada")
	r.checar("M5f2 e: copia quebrada (o patio so ve o que esta montado): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- f) reabrir

func _retrato(m: Node) -> Array:
	var nos := []
	for id in m.construcoes_nos:
		var n = m.construcoes_nos[id]
		if is_instance_valid(n):
			nos.append([n.dados.tipo, n.dados_casa()])
	nos.sort()
	var rem: Array = jogo.removidos.duplicate()
	rem.sort()
	return [nos, rem]


func _reabrir() -> void:
	var m: Node = await _vila()
	if m == null:
		r.checar("M5f2 f: fundou", false)
		return
	_nivel_castelo(2)
	_rico()
	var p := []
	var a := _lugar(m, "serraria")
	var b := _lugar(m, "fazenda", 1, null, a)
	if a.x < 0 or b.x < 0 or not m.construir("serraria", a) or not m.construir("fazenda", b):
		p.append("nao construiu")
	var arvore := _arvore_na_area(m)
	var casa_arvore := Vector2i(-1, -1)
	if arvore != null:
		casa_arvore = arvore.get_meta("casa")
		m.limpar(arvore)
	else:
		p.append("sem arvore para limpar")
	var fazenda: Node = m.ocupacao.get(b)
	var id_fazenda: int = fazenda.dados.id_unico if fazenda != null else -1
	if fazenda != null:
		jogo.guardar_construcao(fazenda.dados)  # como a reorganizacao: guardada sai do mapa
		m._tirar_objeto(fazenda)
	else:
		p.append("sem a fazenda")
	var antes := _retrato(m)
	save.salvar_agora()
	_fechar(m)
	save.carregar()
	m = _abrir()
	await r.process_frame
	var depois := _retrato(m)
	if depois != antes:
		p.append("retrato mudou: %s -> %s" % [str(antes).left(120), str(depois).left(120)])
	if casa_arvore.x >= 0:
		var o = m.ocupacao.get(casa_arvore)
		if m.natureza_na_casa(casa_arvore) != "" or (o != null and o.get_meta("nome", "") in m.NATUREZA):
			p.append("a arvore limpa voltou ao reabrir")
	if m.construcoes_nos.has(id_fazenda):
		p.append("a guardada apareceu no mapa")
	var g: int = save.gravacoes
	if id_fazenda < 0 or not m.por_de_volta(id_fazenda, b) or not m.construcoes_nos.has(id_fazenda) or save.gravacoes == g:
		p.append("a guardada nao voltou para %s" % b)
	_fechar(m)
	r.checar("M5f2 f: reabrir da o mesmo resultado (construcoes e removidos), a arvore limpa nao volta e a guardada volta no lugar",
		p.is_empty(), str(p))


# ---------------------------------------------------------------- g) cruz limpa

func _cruz_limpa() -> void:
	var m: Node = await _vila()
	if m == null:
		r.checar("M5f2 g: fundou", false)
		return
	var cruz := Fundacao.cruz_de_terra(_centro(), _portao_da_vila())
	var tinham := cruz.filter(func(k): return m.mundo.dentro(k) and m.mundo.objeto_em(k) != Dados.NADA)
	var sobrou := cruz.filter(func(k): return m.natureza_na_casa(k) != "" or (m.ocupacao.has(k) and m.ocupacao[k].get_meta("nome", "") in m.NATUREZA))
	var sem_registro := tinham.filter(func(k): return not [k.x, k.y] in jogo.removidos)
	r.checar("M5f2 g: fundar limpa as arvores e pedras da cruz ate o portao (%d casas tinham) e guarda em Jogo.removidos" % tinham.size(),
		not tinham.is_empty() and sobrou.is_empty() and sem_registro.is_empty(), "sobrou %s, sem registro %s" % [sobrou, sem_registro])
	_fechar(m)
	var s := _copia(FUNDACAO, "\tfor c in cruz_de_terra(centro, casa_portao):\n\t\tif not ja.has(c)", "\tfor c in []:\n\t\tif not ja.has(c)")
	var quebrou := false
	if s != null:
		_partida_no_mundo()
		var q := _abrir()
		_pisar(q, NASCIMENTO_2027)
		var lugar: Vector2i = q.heroi.casa_de(q.heroi.pos_mapa)
		var portao := Fundacao.portao(q.mundo, lugar)
		var lista: Array = s.casas_da_vila(q.mundo, lugar, portao)
		var faltam := Fundacao.cruz_de_terra(lugar, portao).filter(
			func(k): return q.mundo.objeto_em(k) != Dados.NADA and not k in lista)
		quebrou = not faltam.is_empty()
		_fechar(q)
	r.checar("M5f2 g: copia quebrada (fundar sem limpar a cruz): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- h) dano fecha o painel

func _painel_depois_do_dano(s: GDScript) -> bool:
	var m: Node = await _vila(s)
	if m == null:
		return true
	m.hud.painel_quartel.abrir()
	m.heroi.receber_dano(1)
	var aberto: bool = m.hud.painel_quartel.visible
	_fechar(m)
	return aberto


func _dano_fecha_painel() -> void:
	r.checar("M5f2 h: levar dano no mundo fecha o painel do quartel", not await _painel_depois_do_dano(null))
	var s := CopiaMapa.copia(MUNDO, "\theroi.levou_dano.connect(_ao_levar_dano)\n", "")
	var quebrou := false
	if s != null:
		quebrou = await _painel_depois_do_dano(s)
	r.checar("M5f2 h: copia quebrada (o dano nao fecha o painel): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- i) goblin embaixo da construcao

## Goblin numa casa livre da area; a serraria ("como": construida, movida ou posta de volta)
## cai em cima dessa casa. Problemas.
func _goblin_no(s: GDScript, como := "construir") -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	_rico()
	var lugar := _lugar(m, "serraria")
	if lugar.x < 0:
		_fechar(m)
		return ["sem lugar"]
	var serraria: Node = null
	var id := -1
	if como != "construir":
		var de := _lugar(m, "serraria", 1, null, lugar)
		if de.x < 0 or not m.construir("serraria", de):
			_fechar(m)
			return ["sem a serraria de antes"]
		serraria = m.ocupacao.get(de)
		id = int(serraria.dados.id_unico)
		if como == "por_de_volta":
			jogo.guardar_construcao(serraria.dados)
			m._tirar_objeto(serraria)
	m.goblins.limpar()
	await r.process_frame
	var g: Node2D = m.goblins.nascer(lugar + Vector2i.ONE)
	if g == null:
		_fechar(m)
		return ["goblin nao nasceu"]
	var p := []
	var foi := false
	if como == "construir":
		foi = m.construir("serraria", lugar)
	elif como == "mover":
		foi = m.mover_construcao(serraria, lugar)
	else:
		foi = m.por_de_volta(id, lugar)
	if not foi:
		p.append("nao fez %s em cima do goblin" % como)
	var casa: Vector2i = m.heroi.casa_de(g.pos_mapa)
	if m.ocupacao.has(casa) or not m.cabe(g.pos_mapa, m.heroi.RAIO_PE):
		p.append("goblin ficou preso em %s" % casa)
	_fechar(m)
	return p


func _goblin_embaixo() -> void:
	var trechos := {
		"construir": "\t_soltar_presos()  # goblin ou moeda embaixo da construcao nova\n",
		"mover": "\t_soltar_presos()  # goblin ou moeda embaixo da construcao movida\n",
		"por_de_volta": "\t_soltar_presos()  # goblin ou moeda embaixo da construcao guardada que voltou\n",
	}
	for como in trechos:
		var p: Array = await _goblin_no(null, como)
		r.checar("M5f2 i: goblin embaixo da construcao (%s) vai para a casa livre mais perto" % como, p.is_empty(), str(p))
		var s := CopiaMapa.copia(MUNDO, trechos[como], "")
		var quebrou := false
		if s != null:
			quebrou = (await _goblin_no(s, como)).any(func(x): return x.begins_with("goblin ficou preso"))
		r.checar("M5f2 i: copia quebrada (%s: o goblin fica embaixo): o teste REPROVA" % como, quebrou)


# ---------------------------------------------------------------- j) previa e mover na torre

func _previa_no(s: GDScript) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	var p := []
	if m.posicionador == null or m.movedor == null or m.area_base == null or m.balao_acao == null or m.tropas_patio == null:
		_fechar(m)
		return ["sem as ferramentas da vila"]
	if not await _subir(m):
		_fechar(m)
		return ["nao subiu"]
	_rico()
	m.hud.construcao_escolhida.emit("serraria")  # escolher na loja
	if not m.posicionador.ativo:
		p.append("a loja nao abriu a previa")
	var antes: Vector2i = m.posicionador.canto
	m.camera.toque_no_mundo.emit(m.centro_da_casa(_centro() + Vector2i(-6, -6)))
	if m.posicionador.canto == antes:
		p.append("o toque nao levou a previa")
	jogo.mudar_modo_camera("chao")
	await r.process_frame
	if m.posicionador.ativo:
		p.append("descer nao cancelou a previa")
	_fechar(m)
	return p


func _previa_na_torre() -> void:
	var p: Array = await _previa_no(null)
	r.checar("M5f2 j: no modo torre do mundo a loja abre a previa, o toque a leva e descer cancela (movedor e area existem)",
		p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\tif posicionador.ativo:\n\t\tposicionador.mover_para_ponto(pos_mundo)  # a previa de construir vai para o toque\n\t\treturn\n", "")
	var quebrou := false
	if s != null:
		quebrou = (await _previa_no(s)).has("o toque nao levou a previa")
	r.checar("M5f2 j: copia quebrada (o toque na torre nao leva a previa): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- k) desmaio na rua

func _desmaio_na_rua_volta_a_base() -> void:
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.cena_atual = "rua"
	jogo.heroi["vida"] = 0
	jogo.voltar_desmaiado()
	var casa := MapaBase.no_centro_em(MapaBase.CASA_INICIAL_HEROI, jogo.centro_vila)
	var pos: Dictionary = jogo.heroi.posicoes.get("base", {})
	r.checar("M5f2 k: desmaio na rua volta para a base (cena base, chao, vida cheia, ao lado da torre)",
		jogo.cena_atual == "base" and jogo.modo_camera == "chao" and int(jogo.heroi.vida) == jogo.vida_maxima_heroi()
		and not pos.is_empty() and Vector2i(int(pos.casa[0]), int(pos.casa[1])) == casa)
	var fonte_rua := CopiaMapa.fonte_toda(RUA)
	r.checar("M5f2 k: a rua manda o desmaio para a base (Telas.ir_para(\"base\", \"desmaio\"))",
		"\tTelas.ir_para(\"base\", \"desmaio\")" in fonte_rua)
	var rua: Node = load(CENA_RUA).instantiate()
	r.root.add_child(rua)
	var sem_ferramentas: bool = rua.posicionador == null and rua.movedor == null and rua.tropas_patio == null
	_fechar(rua)
	r.checar("M5f2 k: a rua herda a camada da vila mas nao cria as ferramentas de construir", sem_ferramentas)
	jogo.mundo_grande = false


# ---------------------------------------------------------------- correcao do qa (M5f2)

## Logo depois de fundar (no chao): Tropas aparece e Atacar nao; Tropas abre o quartel tambem
## longe da vila. Problemas.
func _botoes_no(hud: GDScript) -> Array:
	_partida_no_mundo()
	r.root.size = TELA
	r.root.content_scale_size = TELA
	var m: Node = load(CENA_MUNDO).instantiate()
	if hud != null:
		m.get_node("HUD").set_script(hud)
	r.root.add_child(m)
	_pisar(m, NASCIMENTO_2027)
	var p := []
	if not m.fundar_aqui():
		_fechar(m)
		return ["nao fundou"]
	if not m.hud.tropas.is_visible_in_tree():
		p.append("sem Tropas no chao logo depois de fundar")
	if m.hud.atacar.is_visible_in_tree():
		p.append("Atacar no chao do mundo")
	_pisar(m, _centro() + Vector2i(LONGE_DA_VILA * 2, 0))
	m.hud.tropas.pressed.emit()
	if not m.hud.painel_quartel.visible:
		p.append("Tropas longe da vila nao abriu o quartel")
	_fechar(m)
	return p


func _botoes_ao_fundar() -> void:
	var p: Array = _botoes_no(null)
	r.checar("M5f2 qa: logo depois de fundar, Tropas aparece no chao (abre o quartel tambem longe da vila) e Atacar nao",
		p.is_empty(), str(p))
	var s := _copia("res://ui/hud.gd", "\ttropas.visible = no_chao and com_vila", "\ttropas.visible = no_chao and na_base")
	r.checar("M5f2 qa: copia quebrada (Tropas so na base): o teste REPROVA",
		s != null and _botoes_no(s).has("sem Tropas no chao logo depois de fundar"))


## Lugar do heroi (com ele longe), agua e caminho do mundo recusam construir. Agua e caminho
## sao postos a mao nos dados (a vila nao tem agua) e voltam no fim. Problemas.
func _recusas_no(s: GDScript) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	_nivel_castelo(3)
	_pisar(m, _centro() + Vector2i(LONGE_DA_VILA * 2, 0))  # o heroi sai do lugar dele
	var p := []
	var lugar: Vector2i = m.casa_de_nascer_na_vila()
	if m.motivo_casa_nao_serve(lugar) != m.MOTIVO_RESERVADA:
		p.append("constroi no lugar do heroi (%s)" % m.motivo_casa_nao_serve(lugar))
	var livres := []
	var a: Vector2i = m.canto_area()
	for y in range(a.y, a.y + m.lado_area()):
		for x in range(a.x, a.x + m.lado_area()):
			var k := Vector2i(x, y)
			if livres.size() < 2 and m.motivo_casa_nao_serve(k) == "":
				livres.append(k)
	if livres.size() < 2:
		_fechar(m)
		return ["sem casas livres"]
	var agua: Vector2i = livres[0]
	var estrada: Vector2i = livres[1]
	var i_agua: int = m.mundo.indice(agua)
	var i_estrada: int = m.mundo.indice(estrada)
	var antes_agua: int = m.mundo.chao[i_agua]
	var antes_estrada: int = m.mundo.chao[i_estrada]
	m.mundo.chao[i_agua] = Dados.AGUA
	m.mundo.chao[i_estrada] = Dados.CAMINHO
	if m.motivo_casa_nao_serve(agua) != m.MOTIVO_OCUPADA:
		p.append("constroi na agua")
	if m.motivo_casa_nao_serve(estrada) != m.MOTIVO_CAMINHO:
		p.append("constroi no caminho do mundo")
	m.mundo.chao[i_agua] = antes_agua
	m.mundo.chao[i_estrada] = antes_estrada
	_fechar(m)
	return p


func _casas_recusadas() -> void:
	var p: Array = await _recusas_no(null)
	r.checar("M5f2 qa: no mundo, o lugar do heroi, a agua e o caminho do mundo recusam construir", p.is_empty(), str(p))
	var copias := [
		[CopiaMapa.copia(MUNDO, "\tif casa == casa_de_nascer_na_vila() or (heroi != null and casa in casas_do_heroi()):",
			"\tif (heroi != null and casa in casas_do_heroi()):"), "constroi no lugar do heroi"],
		[CopiaMapa.copia(MUNDO, "\treturn not mundo.dentro(casa) or chao_da_casa(casa) in [Dados.AGUA, Dados.FOSSO]",
			"\treturn not mundo.dentro(casa)"), "constroi na agua"],
		[CopiaMapa.copia(MUNDO, "\treturn mundo != null and mundo.dentro(casa) and chao_da_casa(casa) == Dados.CAMINHO",
			"\treturn false"), "constroi no caminho do mundo"],
	]
	for c in copias:
		var quebrou := false
		if c[0] != null:
			quebrou = (await _recusas_no(c[0])).any(func(x): return x.begins_with(c[1]))
		r.checar("M5f2 qa: copia quebrada (%s): o teste REPROVA" % c[1], quebrou)


## pode_andar_na_vila: passa nas fileiras de tras do castelo, nao nas da frente. Problemas.
func _castelo_no(s: GDScript) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	var castelo := _no(m, "castelo")
	var canto: Vector2i = castelo.dados_casa()
	var tam: Vector2i = castelo.ficha.tamanho
	var p := []
	if not m.pode_andar_na_vila(canto + Vector2i(1, 0)):
		p.append("nao passa atras do castelo")
	if m.pode_andar_na_vila(canto + Vector2i(1, tam.y - 1)):
		p.append("passa pela frente do castelo")
	_fechar(m)
	return p


func _passo_do_castelo() -> void:
	var p: Array = await _castelo_no(null)
	r.checar("M5f2 qa: no mundo, o passo (pode_andar_na_vila) vai por tras do castelo e nao pela frente", p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\treturn dono == null or not bloqueia_passo(dono, casa)", "\treturn dono == null")
	var quebrou := false
	if s != null:
		quebrou = (await _castelo_no(s)).has("nao passa atras do castelo")
	r.checar("M5f2 qa: copia quebrada (o castelo barra inteiro): o teste REPROVA", quebrou)


## Arvore limpa sai dos montados do pedaco e vai para a reserva (fora da cena). Problemas.
func _reserva_no(s: GDScript) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	_nivel_castelo(2)
	var arvore := _arvore_na_area(m)
	if arvore == null:
		_fechar(m)
		return ["sem arvore na area"]
	var casa: Vector2i = arvore.get_meta("casa")
	var pedaco: Vector2i = casa / Dados.LADO_PEDACO
	var p := []
	if not arvore in m.montados.get(pedaco, []):
		p.append("a arvore nao estava nos montados")
	if m.limpar(arvore) <= 0:
		p.append("nao limpou")
	if arvore in m.montados.get(pedaco, []):
		p.append("a arvore ficou nos montados")
	if not arvore in m._reserva or arvore.is_inside_tree():
		p.append("a arvore nao foi para a reserva")
	_fechar(m)
	return p


func _limpar_vai_para_reserva() -> void:
	var p: Array = await _reserva_no(null)
	r.checar("M5f2 qa: arvore limpa sai dos montados do pedaco e vai para a reserva", p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\tif montados.has(p):\n\t\tmontados[p].erase(s)\n", "")
	var quebrou := false
	if s != null:
		quebrou = (await _reserva_no(s)).has("a arvore ficou nos montados")
	r.checar("M5f2 qa: copia quebrada (a arvore limpa fica nos montados): o teste REPROVA", quebrou)


## Na torre: levanta uma serraria e mostra os baloes; descer larga a serraria no lugar dela e
## esconde os baloes. Problemas.
func _descer_no(s: GDScript) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	_rico()
	var lugar := _lugar(m, "serraria")
	if lugar.x < 0 or not m.construir("serraria", lugar):
		_fechar(m)
		return ["sem serraria"]
	var serraria: Node = m.ocupacao.get(lugar)
	if not await _subir(m):
		_fechar(m)
		return ["nao subiu"]
	m.movedor.alvo = serraria
	m.movedor._inicio_tela = _tela_de(m, serraria.global_position)
	m.movedor._levantar()
	if not m.movedor.movendo:
		_fechar(m)
		return ["nao levantou"]
	serraria.position += Vector2(40, 40)  # arrastando
	m._mostrar_balao_castelo()
	m.balao.show()
	jogo.mudar_modo_camera("chao")
	var p := []
	if m.movedor.movendo or serraria.position != m.pe_da_area(lugar, serraria.ficha.tamanho):
		p.append("descer nao largou a serraria")
	if m.balao_acao.visible:
		p.append("o balao de acao ficou")
	if m.balao.visible:
		p.append("o balao do nome ficou")
	_fechar(m)
	return p


func _tela_de(m: Node, pos: Vector2) -> Vector2:
	return m.get_viewport().get_canvas_transform() * pos


func _descer_larga() -> void:
	var p: Array = await _descer_no(null)
	r.checar("M5f2 qa: descer da torre larga a construcao levantada (volta ao lugar) e esconde os baloes", p.is_empty(), str(p))
	var copias := [
		[CopiaMapa.copia(MUNDO, "\t\tposicionador.cancelar()  # construir e mover so na torre (como na base)\n\t\tmovedor.cancelar()\n",
			"\t\tposicionador.cancelar()  # construir e mover so na torre (como na base)\n"), "descer nao largou a serraria"],
		[CopiaMapa.copia(MUNDO, "\tbalao_acao.esconder()\n\tif not na_torre():", "\tif not na_torre():"), "o balao de acao ficou"],
	]
	for c in copias:
		var quebrou := false
		if c[0] != null:
			quebrou = (await _descer_no(c[0])).has(c[1])
		r.checar("M5f2 qa: copia quebrada (%s): o teste REPROVA" % c[1], quebrou)


## Com o balao de acao aberto, desmontar uma linha de pedaco esconde o balao. Problemas.
func _desmontar_no(s: GDScript) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	m._mostrar_balao_castelo()
	if not m.balao_acao.visible:
		_fechar(m)
		return ["o balao nao abriu"]
	if m._linhas.is_empty():
		_fechar(m)
		return ["sem pedaco montado"]
	m._desmontar_linha(m._linhas.keys()[0])
	var p := []
	if m.balao_acao.visible:
		p.append("o balao ficou depois de desmontar")
	_fechar(m)
	return p


func _desmontar_esconde_balao() -> void:
	var p: Array = await _desmontar_no(null)
	r.checar("M5f2 qa: desmontar uma linha de pedaco esconde o balao de acao (a arvore dele pode voltar em outra casa)",
		p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\tif balao_acao != null:\n\t\tbalao_acao.esconder()\n\tsuper(p)", "\tsuper(p)")
	var quebrou := false
	if s != null:
		quebrou = (await _desmontar_no(s)).has("o balao ficou depois de desmontar")
	r.checar("M5f2 qa: copia quebrada (o balao fica): o teste REPROVA", quebrou)


## Quartel com 1 soldado saindo da porta (as tropas do patio com o script "tropas", copia).
## Quando ele acaba de sair de uma casa da rota, a rota e refeita (como ao montar um pedaco):
## ele nao pode voltar para o meio da casa de onde saiu. Problemas.
func _rota_no(tropas: GDScript) -> Array:
	var m: Node = await _vila()
	if m == null:
		return ["nao fundou"]
	_nivel_castelo(3)
	_rico()
	if tropas != null:
		var velho: Node = m.tropas_patio
		m.remove_child(velho)
		velho.free()
		var novo := Node.new()
		novo.set_script(tropas)
		novo.name = "TropasPatio"
		m.add_child(novo)
		novo.configurar(m)
		m.tropas_patio = novo
	var lugar := _lugar(m, "quartel", 3)
	if lugar.x < 0 or not m.construir("quartel", lugar):
		_fechar(m)
		return ["sem quartel"]
	jogo.quartel().fim_obra = jogo.agora() - 1
	jogo.exercito = {"soldado": 1}
	jogo.estado_mudou.emit()
	m.tropas_patio.atualizar()
	var lista: Array = m.tropas_patio.tropas()
	if lista.is_empty():
		_fechar(m)
		return ["sem tropa"]
	var t: Node = lista[0]
	var achou := false
	for i in 2000:
		if not t.has_meta("rota"):
			break
		var rota: Array = t.get_meta("rota")
		var passo: int = t.get_meta("passo")
		if passo >= 1 and passo < rota.size():
			var de := Vector2(rota[passo - 1])
			var d: float = m.tropas_patio.pos_de(t).distance_to(de)
			if d > 0.05 and d < 0.4:
				achou = true
				break
		m.tropas_patio.passar(0.02)
	if not achou:
		_fechar(m)
		return ["a tropa nao andou entre duas casas"]
	var rota0: Array = t.get_meta("rota")
	var saiu_de := Vector2(rota0[int(t.get_meta("passo")) - 1])
	var antes: float = m.tropas_patio.pos_de(t).distance_to(saiu_de)
	t.set_meta("versao", -1)  # a grade mudou: refaz a rota no proximo passo
	m.tropas_patio.passar(0.02)
	var depois: float = m.tropas_patio.pos_de(t).distance_to(saiu_de)
	var p := []
	if depois < antes - 0.001:
		p.append("a tropa voltou para a casa de onde saiu")
	_fechar(m)
	return p


func _rota_no_meio_do_passo() -> void:
	var p: Array = await _rota_no(null)
	r.checar("M5f2 qa: rota refeita no meio do passo (pedaco montou): a tropa segue e nao volta para o meio da casa",
		p.is_empty(), str(p))
	var fonte := FileAccess.get_file_as_string("res://tropas/tropas_patio.gd")
	var de := "\tt.set_meta(\"passo\", 1 if ja_passou else 0)\n"
	var quebrou := false
	if fonte.count(de) == 1:
		var s := GDScript.new()
		s.source_code = fonte.replace(de, "\tt.set_meta(\"passo\", 0)\n")
		if s.reload() == OK:
			quebrou = (await _rota_no(s)).has("a tropa voltou para a casa de onde saiu")
	r.checar("M5f2 qa: copia quebrada (a rota refeita comeca do passo 0): o teste REPROVA", quebrou)
