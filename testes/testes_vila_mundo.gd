extends RefCounted
## Testes do lote M5f1 (mundo grande, atras da chave Jogo.mundo_grande): a vila no mundo. Na
## semente 2027, fundando no nascimento (106, 104). Cada regra tem uma copia quebrada que
## reprova:
## a) pedacos e luta sairam da rua: rua e mundo herdam as mesmas camadas;
## b) chao da vila como na base: a cruz de terra pelo 24x24, ate o portao;
## c) toda construcao do save aparece (obra, nivel e coleta do proprio no; muro com a peca);
## d) toque no chao: quem produz coleta (sem golpe), o quartel abre o painel, o resto e golpe;
## e) modo torre: "Subir na torre" perto dela, camera livre presa ao 24x24, balao so na torre,
##    goblins parados, sem nascer e sem ferir; nada do M5f2 (construir) aparece;
## f) previa de fundar no zoom 1, voltando ao 2 em confirmar, cancelar, Voltar e desmaiar;
## g) no zoom 1 a tela nunca mostra chao sem montar (1280x720 e 1600x720), a janela cresce
##    aos poucos (orcamento) e goblin nunca nasce a vista;
## h) fundar poe as casas limpas em Jogo.removidos, sem repetir e sem render nada; reabrir e
##    mudar_vila_para() mantem;
## i) GDD: nao se funda na agua, no mar, na corrupcao forte nem colado na borda;
## e o save fechado e reaberto na torre volta na torre.
## Abre o mundo fora do Telas (como os testes do M5d e do M5e).

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const Fundacao := preload("res://mundo/fundacao.gd")
const Dados := preload("res://mundo/dados_mundo.gd")
const Mira := preload("res://combate/mira.gd")
const Muro := preload("res://muralha/muro.gd")
const MUNDO := "res://mundo/mapa_mundo.gd"
const RUA := "res://rua/mapa_rua.gd"
const LUTA := "res://combate/luta_no_mapa.gd"
const PEDACOS := "res://mundo/pedacos.gd"
const JOGO := "res://autoload/jogo.gd"
const HUD := "res://ui/hud.gd"
const GERADOR := "res://inimigos/gerador_goblins.gd"
const GOBLIN := "res://inimigos/goblin.gd"
const FUNDACAO := "res://mundo/fundacao.gd"
const GDD := "res://docs/GDD.md"
const VILA := "res://construcoes/vila_no_mapa.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"

# numeros escritos a mao
const SEMENTE := 2027
const NASCIMENTO_2027 := Vector2i(106, 104)
const PORTAO_2027 := Vector2i(118, 103)     ## ponta da direita (M5e)
const CENTRO_MATA := Vector2i(20, 20)
const PORTAO_MATA := Vector2i(32, 19)
const CRUZ_MATA := 94                       ## 2 x 24 + 2 x 24 - 4 do meio + 2 do anel do portao
const SERRARIA_EM := Vector2i(-9, -9)       ## cantos a partir do centro, fora da cruz,
const QUARTEL_EM := Vector2i(4, -9)         ## do castelo (-2..1) e da torre (3, 0)
const FAZENDA_EM := Vector2i(-9, 4)
const MUROS_EM := [Vector2i(8, 8), Vector2i(9, 8)]
const LONGE_DA_TORRE := Vector2i(-6, 6)     ## a partir do centro: longe da torre (3, 0)
const UMA_HORA := 3600
const TELAS := [Vector2i(1280, 720), Vector2i(1600, 720)]
const TELA := Vector2i(1280, 720)
const T0 := 1_800_000_000
const QUADROS_MAX := 900                    ## quadros esperando a janela de 5x5 ficar pronta
const TETO_US_ABRIR := 8000                 ## abrir a previa ou subir nao monta tudo de uma vez
const ZOOM_CHAO := 2.0
const ZOOM_LONGE := 1.0
const QUADROS_PARADO := 30                  ## quadros olhando o bando parado na torre
const NASCIMENTOS := 40                     ## tentativas de nascer goblin com a previa aberta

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
	for parte in [_camadas, _cruz_nos_dados, _removidos_no_jogo, _gdd]:
		parte.call()
		_sair()
	for parte in [_cruz_na_cena, _construcoes_do_save, _toque_no_chao, _subir_na_torre, _torre, _balao,
			_goblins_na_torre, _nada_do_m5f2, _zoom_da_previa, _chao_montado, _nascer_fora_da_vista,
			_removidos_na_cena, _reabrir_na_torre]:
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


# ---------------------------------------------------------------- ajudantes

## Depois de cada parte: chave desligada, camera no chao, relogio parado de novo.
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


## Partida nova do mundo (chave ligada, sem vila) na semente 2027.
func _partida_no_mundo() -> void:
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE


## Abre o mundo (ou a copia "s"; "hud": copia do HUD) na tela "tela".
func _abrir(s: GDScript = null, tela := TELA, hud: GDScript = null) -> Node:
	r.root.size = tela
	r.root.content_scale_size = TELA
	var m: Node = load(CENA_MUNDO).instantiate()
	if s != null:
		m.set_script(s)
	if hud != null:
		m.get_node("HUD").set_script(hud)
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


## Abre o mundo (ou a copia) e funda no nascimento. null se nao fundou.
func _vila(s: GDScript = null, tela := TELA, hud: GDScript = null) -> Node:
	_partida_no_mundo()
	var m := _abrir(s, tela, hud)
	_pisar(m, NASCIMENTO_2027)
	if not m.fundar_aqui():
		_fechar(m)
		return null
	await r.process_frame
	return m


## Espera a janela de pedacos ficar pronta (e o zoom pedido entrar). false se nao ficou.
func _esperar_janela(m: Node) -> bool:
	for i in QUADROS_MAX:
		await r.process_frame
		if not m.ha_trabalho() and m._longe_pedido == "":
			return true
	return false


## Retangulo do mundo (pixels) que a camera atual mostra.
func _na_tela(m: Node) -> Rect2:
	var cam: Camera2D = m.get_viewport().get_camera_2d()
	var tam: Vector2 = m.get_viewport_rect().size / cam.zoom
	return Rect2(cam.get_screen_center_position() - tam / 2.0, tam)


## Casas do mundo que aparecem na tela e ainda nao tem chao montado.
func _sem_chao(m: Node) -> Array:
	var ret := _na_tela(m)
	var a: Vector2i = m.casa_da_posicao(ret.position)
	var b: Vector2i = m.casa_da_posicao(ret.end)
	var faltam := []
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var k := Vector2i(x, y)
			if m.dentro_do_mapa(k) and m.chao.get_cell_source_id(k) == -1:
				faltam.append(k)
	return faltam


func _centro() -> Vector2i:
	return Vector2i(int(jogo.vila.centro[0]), int(jogo.vila.centro[1]))


## Ponto da tela onde esta o ponto "pos" do mundo.
func _tela_de(m: Node, pos: Vector2) -> Vector2:
	return m.get_viewport().get_canvas_transform() * pos


## Sobe na torre e espera a camera livre entrar. false se nao entrou.
func _subir(m: Node) -> bool:
	jogo.mudar_modo_camera("torre")
	return await _esperar_janela(m) and m.get_viewport().get_camera_2d() == m.camera


# ---------------------------------------------------------------- a) camadas

func _camadas() -> void:
	var rua: GDScript = load(RUA)
	var mundo: GDScript = load(MUNDO)
	var luta: GDScript = load(LUTA)
	r.checar("M5f1 a: a rua e o mundo herdam de combate/luta_no_mapa.gd, que herda de mundo/pedacos.gd",
		rua.get_base_script() == luta and mundo.get_base_script() == luta
		and luta.get_base_script() == load(PEDACOS),
		"%s %s" % [rua.get_base_script().resource_path, mundo.get_base_script().resource_path])
	var fonte_rua := FileAccess.get_file_as_string(RUA)
	var fonte_mundo := FileAccess.get_file_as_string(MUNDO)
	var copiado := []
	for f in ["func montar_pedaco(", "func desmontar_pedaco(", "func golpear_no_mundo(", "func _ligar_luta("]:
		if f in fonte_rua or f in fonte_mundo:
			copiado.append(f)
	r.checar("M5f1 a: rua e mundo nao repetem o codigo dos pedacos e da luta", copiado.is_empty(), str(copiado))
	var p := _luta_no(null)
	r.checar("M5f1 a: o mundo tem a entrada de ataque, o bando que segue o heroi e a estocada (da camada da luta)", p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\treturn heroi.atacar_para(golpe, d)", "\treturn false")
	r.checar("M5f1 a: copia quebrada da camada da luta (o golpe nunca sai): o teste REPROVA",
		s != null and _luta_no(s).has("a estocada nao saiu"))


## O mundo (ou a copia) tem entrada de ataque e bando, e o toque rapido golpeia. Problemas.
func _luta_no(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(s)
	_pisar(m, NASCIMENTO_2027)
	var p := []
	if m.entrada_ataque == null or m.goblins == null or not m.goblins.seguir_heroi:
		p.append("sem luta")
	elif not m.pedir_golpe(Mira.ESTOCADA, _tela_de(m, m.heroi.global_position + Vector2(40, 0))):
		p.append("a estocada nao saiu")
	_fechar(m)
	return p


# ---------------------------------------------------------------- b) cruz de terra

func _cruz_nos_dados() -> void:
	var cruz := Fundacao.cruz_de_terra(CENTRO_MATA, PORTAO_MATA)
	var base := Fundacao.area_base(CENTRO_MATA)
	var fora := cruz.filter(func(k): return not base.has_point(k) and k != PORTAO_MATA and k != PORTAO_MATA + Vector2i(0, 1))
	var sem_repetir := {}
	for k in cruz:
		sem_repetir[k] = true
	r.checar("M5f1 b: a cruz de terra tem 2 casas de largura pelo 24x24 e chega ao portao (94 casas, sem repetir)",
		cruz.size() == CRUZ_MATA and sem_repetir.size() == CRUZ_MATA and PORTAO_MATA in cruz and fora.is_empty(),
		"%d casas, fora: %s" % [cruz.size(), fora])
	var s := _copia(FUNDACAO,
		"\tif casa_portao.x < base.position.x or casa_portao.x >= base.end.x:\n\t\tlista.append_array([Vector2i(casa_portao.x, centro.y - 1), Vector2i(casa_portao.x, centro.y)])",
		"\tif false:\n\t\tpass")
	var quebrou: bool = s != null and not PORTAO_MATA in s.cruz_de_terra(CENTRO_MATA, PORTAO_MATA)
	r.checar("M5f1 b: copia quebrada (a cruz para no 24x24, sem chegar ao portao): o teste REPROVA", quebrou)


## Casas da cruz montadas sem a terra (ou terra fora da cruz no 24x24). Problemas.
func _erros_cruz(m: Node) -> Array:
	var c := _centro()
	var cruz := {}
	for k in Fundacao.cruz_de_terra(c, Vector2i(int(jogo.vila.portao[0]), int(jogo.vila.portao[1]))):
		cruz[k] = true
	var p := []
	var base := Fundacao.area_base(c)
	for y in range(base.position.y, base.end.y):
		for x in range(base.position.x, base.end.x):
			var k := Vector2i(x, y)
			var fonte: int = m.chao.get_cell_source_id(k)
			if fonte == -1:
				continue
			var terra: bool = fonte == m.CAMINHO[m.mundo.nivel_em(k)]
			if cruz.has(k) and not terra:
				p.append("sem terra em %s" % k)
	var pt := Vector2i(int(jogo.vila.portao[0]), int(jogo.vila.portao[1]))
	if m.chao.get_cell_source_id(pt) != m.CAMINHO[m.mundo.nivel_em(pt)]:
		p.append("portao sem terra")
	return p.slice(0, 5)


func _cruz_na_cena() -> void:
	var m: Node = await _vila()
	var p: Array = ["nao fundou"] if m == null else _erros_cruz(m)
	r.checar("M5f1 b: ao fundar, a cruz de terra aparece no chao ja montado, ate o portao", p.is_empty(), str(p))
	if m != null:
		save.salvar_agora()
		_fechar(m)
	save.carregar()
	m = _abrir()
	p = _erros_cruz(m)
	r.checar("M5f1 b: reabrindo, os pedacos montam a cruz de terra", p.is_empty(), str(p))
	_fechar(m)
	# copia quebrada: os pedacos nao pintam a cruz (so a pintura na hora de fundar)
	var s := CopiaMapa.copia(MUNDO, "\treturn Dados.CAMINHO if cruz.has(casa) else mundo.chao_em(casa)",
		"\treturn mundo.chao_em(casa)")
	var quebrou := false
	if s != null:
		save.carregar()
		var q := _abrir(s)
		quebrou = not _erros_cruz(q).is_empty()
		_fechar(q)
	r.checar("M5f1 b: copia quebrada (os pedacos esquecem a cruz): o teste do reabrir REPROVA", quebrou)
	s = CopiaMapa.copia(MUNDO, "\t\t\tpintar_chao(k, CAMINHO[mundo.nivel_em(k)])", "\t\t\tpass")
	quebrou = false
	if s != null:
		var q: Node = await _vila(s)
		quebrou = q != null and not _erros_cruz(q).is_empty()
		_fechar(q)
	r.checar("M5f1 b: copia quebrada (fundar sem pintar o chao ja montado): o teste do fundar REPROVA", quebrou)


# ---------------------------------------------------------------- c) construcoes do save

## Funda, poe serraria pronta (produzindo 1 h), quartel, fazenda em obra e 2 muros no Jogo,
## grava e reabre (o mundo ou a copia "s"). Devolve o mapa.
func _vila_cheia(s: GDScript = null, hud: GDScript = null) -> Node:
	var m: Node = await _vila()
	if m == null:
		return null
	var c := _centro()
	jogo.adicionar_construcao("serraria", c + SERRARIA_EM, true)
	jogo.adicionar_construcao("quartel", c + QUARTEL_EM, true)
	for k in MUROS_EM:
		jogo.adicionar_construcao("muro", c + k, true)
	jogo.relogio_teste = T0 + UMA_HORA
	jogo.adicionar_construcao("fazenda", c + FAZENDA_EM, false)
	save.salvar_agora()
	_fechar(m)
	save.carregar()
	m = _abrir(s, TELA, hud)
	await r.process_frame
	return m


func _no(m: Node, tipo: String) -> Node:
	for id in m.construcoes_nos:
		if m.construcoes_nos[id].dados.tipo == tipo:
			return m.construcoes_nos[id]
	return null


func _erros_construcoes(m: Node) -> Array:
	if m == null:
		return ["nao fundou"]
	var p := []
	if m.construcoes_nos.size() != jogo.construcoes.size():
		p.append("%d nos para %d construcoes" % [m.construcoes_nos.size(), jogo.construcoes.size()])
	for id in m.construcoes_nos:
		var n: Node2D = m.construcoes_nos[id]
		var casa: Vector2i = n.dados_casa()
		var pe: Vector2 = m.pe_da_area(casa, n.ficha.tamanho)
		if not n.position.is_equal_approx(pe) or m.ocupacao.get(casa) != n:
			p.append("%s fora do lugar" % n.dados.tipo)
		for k in m.casas_da_area(casa, n.ficha.tamanho):
			if m.ocupacao.get(k) != n:
				p.append("%s sem a casa %s" % [n.dados.tipo, k])
				break
	var serraria := _no(m, "serraria")
	if serraria == null or jogo.producao_acumulada(serraria.dados) <= 0:
		p.append("serraria sem producao")
	var fazenda := _no(m, "fazenda")
	if fazenda == null or jogo.obra_pronta(fazenda.dados) or fazenda.barra == null or not fazenda.barra.visible:
		p.append("fazenda sem a barra da obra")
	var muros: Array = m.muros.values()
	if muros.size() != MUROS_EM.size() or not muros.all(func(x): return x is Muro and x.texture != null):
		p.append("muros: %d" % muros.size())
	elif muros.any(func(x): return x.peca.is_empty()):
		p.append("muro sem peca")
	return p


func _construcoes_do_save() -> void:
	var m: Node = await _vila_cheia()
	var p := _erros_construcoes(m)
	r.checar("M5f1 c: reabrindo, todas as construcoes do save aparecem no pe certo (obra com a barra, serraria produzindo, muros com a peca)",
		p.is_empty(), str(p))
	_fechar(m)
	var s := CopiaMapa.copia(MUNDO, "\tif not construcoes_nos.has(dados.id_unico) and not Jogo.esta_guardada(dados) and Jogo.ficha(dados.tipo) != null:",
		"\tif not construcoes_nos.has(dados.id_unico) and dados.tipo in [\"castelo\", \"torre_comando\"]:")
	var quebrou := false
	if s != null:
		var q: Node = await _vila_cheia(s)
		quebrou = not _erros_construcoes(q).is_empty()
		_fechar(q)
	r.checar("M5f1 c: copia quebrada (so castelo e torre aparecem, como no M5e): o teste REPROVA", quebrou)
	s = CopiaMapa.copia(MUNDO, "\tvar n: Node2D = Muro.new() if dados.tipo == TIPO_MURO else CENA_CONSTRUCAO.instantiate()",
		"\tvar n: Node2D = CENA_CONSTRUCAO.instantiate()")
	quebrou = false
	if s != null:
		var q: Node = await _vila_cheia(s)
		quebrou = not _erros_construcoes(q).is_empty()
		_fechar(q)
	r.checar("M5f1 c: copia quebrada (muro como construcao comum, sem a peca): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- d) toque no chao

## Toca a serraria, o quartel e o chao vazio (no mundo ou na copia). Devolve os problemas.
func _erros_toque(m: Node) -> Array:
	if m == null:
		return ["nao fundou"]
	var p := []
	var c := _centro()
	var serraria := _no(m, "serraria")
	var madeira: int = jogo.recursos.madeira
	var no_meio := Vector2i.ONE  # casa do meio de uma area 3x3
	var saiu: bool = m.pedir_golpe(Mira.ESTOCADA, _tela_de(m, m.centro_da_casa(c + SERRARIA_EM + no_meio)))
	if saiu or m.heroi.espada.golpeando:
		p.append("tocar na serraria golpeou")
	if jogo.recursos.madeira <= madeira or jogo.producao_acumulada(serraria.dados) > 0:
		p.append("a serraria nao coletou (%d -> %d)" % [madeira, jogo.recursos.madeira])
	saiu = m.pedir_golpe(Mira.ESTOCADA, _tela_de(m, m.centro_da_casa(c + QUARTEL_EM + no_meio)))
	if saiu or not m.hud.painel_quartel.visible:
		p.append("o quartel nao abriu o painel")
	m.hud.painel_quartel.hide()
	await r.process_frame
	var vazio: Vector2 = m.heroi.global_position + Vector2(40, 0)
	if m.ocupacao.has(m.casa_tocada(vazio)):
		p.append("casa do lado do heroi ocupada")
	elif not m.pedir_golpe(Mira.ESTOCADA, _tela_de(m, vazio)):
		p.append("no chao vazio a estocada nao saiu")
	return p


func _toque_no_chao() -> void:
	var m: Node = await _vila_cheia()
	var p: Array = await _erros_toque(m)
	r.checar("M5f1 d: tocar a serraria coleta (sem golpe), o quartel abre o painel e o chao vazio e estocada",
		p.is_empty(), str(p))
	_fechar(m)
	var s := CopiaMapa.copia(MUNDO, "\tif golpe == Mira.ESTOCADA and tocar_na_vila(", "\tif false and tocar_na_vila(")
	var quebrou := false
	if s != null:
		var q: Node = await _vila_cheia(s)
		quebrou = not (await _erros_toque(q)).is_empty()
		_fechar(q)
	r.checar("M5f1 d: copia quebrada (o toque so golpeia, como no M5e): o teste REPROVA", quebrou)
	s = _copia(VILA, "\t\tif so_quem_produz and not (\"ficha\" in obj and obj.ficha != null and obj.ficha.produz()):\n\t\t\treturn false\n", "")
	quebrou = false
	if s != null:
		var q: Node = await _vila_cheia()
		var castelo := _no(q, "castelo")
		var vila: GDScript = load(VILA)
		quebrou = s.tocar_construcao(castelo, q.hud, true) and not vila.tocar_construcao(castelo, q.hud, true)
		_fechar(q)
	r.checar("M5f1 d: copia quebrada (o castelo, que nao produz, engole o toque): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- e) modo torre

func _subir_no(s: GDScript) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	var p := []
	if not m.hud.subir.visible:
		p.append("ao lado da torre sem \"Subir na torre\"")
	_pisar(m, _centro() + LONGE_DA_TORRE)
	await r.process_frame
	if m.hud.subir.visible:
		p.append("longe da torre com \"Subir na torre\"")
	_pisar(m, m.casa_torre_comando() + Vector2i(0, 1))
	await r.process_frame
	if not m.hud.subir.visible:
		p.append("voltou para perto e o botao nao voltou")
	_fechar(m)
	return p


func _subir_na_torre() -> void:
	var p: Array = await _subir_no(null)
	r.checar("M5f1 e: \"Subir na torre\" aparece so perto da torre de comando (e volta ao chegar perto)", p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\t\t_perto_torre = perto\n\t\thud.mostrar_subir(perto)\n", "\t\t_perto_torre = perto\n")
	var quebrou := false
	if s != null:
		quebrou = not (await _subir_no(s)).is_empty()
	r.checar("M5f1 e: copia quebrada (o botao nao acompanha o heroi): o teste REPROVA", quebrou)
	_partida_no_mundo()
	var m := _abrir()
	_pisar(m, NASCIMENTO_2027)
	r.checar("M5f1 e: sem vila nao ha \"Subir na torre\"", not m.hud.subir.visible and not m.perto_da_torre())
	_fechar(m)


## Sobe na torre (no mundo ou na copia) na tela "tela". Devolve [mapa, problemas].
func _torre_no(s: GDScript, tela: Vector2i) -> Array:
	var m: Node = await _vila(s, tela)
	if m == null:
		return [null, ["nao fundou"]]
	var p := []
	var abriu: int = Time.get_ticks_usec()
	jogo.mudar_modo_camera("torre")
	abriu = Time.get_ticks_usec() - abriu
	if abriu > TETO_US_ABRIR:
		p.append("subir levou %d us (montou tudo de uma vez)" % abriu)
	var faltou := []
	for i in QUADROS_MAX:
		await r.process_frame
		faltou.append_array(_sem_chao(m))
		if not m.ha_trabalho() and m._longe_pedido == "":
			break
	if not faltou.is_empty():
		p.append("chao sem montar na tela: %s" % [faltou.slice(0, 3)])
	if m.get_viewport().get_camera_2d() != m.camera or not is_equal_approx(m.camera.zoom.x, ZOOM_LONGE) or not m.camera.livre:
		p.append("camera da torre nao entrou")
	if m.heroi.visible or m.heroi.ativo or m.joystick.ativo or m.entrada_ataque.ativo or not m.goblins.parados:
		p.append("heroi %s joystick %s ataque %s" % [m.heroi.visible, m.joystick.ativo, m.entrada_ataque.ativo])
	var area: Rect2 = m._retangulo_das_casas(Fundacao.area_base(_centro()))
	m.camera.position = area.position - Vector2(5000, 5000)
	m.camera._prender()
	var meia: Vector2 = m.get_viewport_rect().size / 2.0
	var ok_area: bool = is_equal_approx(m.camera.limit_left, area.position.x) and is_equal_approx(m.camera.limit_bottom, area.end.y) \
		and (m.camera.position.x >= area.position.x + meia.x - 1.0 or is_equal_approx(m.camera.position.x, area.get_center().x))
	if not ok_area:
		p.append("camera solta fora do 24x24 (%s, area %s)" % [m.camera.position, area])
	return [m, p]


func _torre() -> void:
	for tela in TELAS:
		var res: Array = await _torre_no(null, tela)
		r.checar("M5f1 e/g: tela %dx%d: subir na torre poe a camera livre no zoom 1 presa ao 24x24, esconde o heroi, desliga joystick e ataque, para o bando, sem nunca mostrar chao sem montar e sem montar tudo num quadro" % [tela.x, tela.y],
			res[1].is_empty(), str(res[1]))
		_fechar(res[0])
		_sair()
	var quebras := [
		["\t\tcamera.definir_area(_retangulo_das_casas(Fundacao.area_base(Jogo.centro_vila)))", "\t\tcamera.definir_area(_area_do_mundo())", "camera solta", "camera presa ao mundo todo"],
		["\tjanela = JANELA_LONGE\n\t_longe_pedido = qual", "\t_longe_pedido = qual", "chao sem montar", "torre sem crescer a janela"],
		["\t_seguir(casa_do_foco())\n\tif not ha_trabalho():\n\t\t_aplicar_longe()", "\tatualizar_pedacos(casa_do_foco(), -1)\n\t_aplicar_longe()", "subir levou", "monta tudo de uma vez"],
		["\tif _longe_pedido != \"\" and not ha_trabalho():", "\tif _longe_pedido != \"\":", "chao sem montar", "zoom 1 antes da janela pronta"],
	]
	for q in quebras:
		var s := CopiaMapa.copia(MUNDO, q[0], q[1])
		var quebrou := false
		if s != null:
			var res: Array = await _torre_no(s, TELAS[1])
			quebrou = res[1].any(func(x): return x.begins_with(q[2]))
			_fechar(res[0])
			_sair()
		r.checar("M5f1 e/g: copia quebrada (%s): o teste da torre REPROVA" % q[3], quebrou)


func _balao_no(s: GDScript) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	var p := []
	var castelo := _no(m, "castelo")
	var ponto: Vector2 = m.centro_da_casa(castelo.dados_casa() + Vector2i.ONE)
	m.camera.toque_no_mundo.emit(ponto)
	if m.balao.visible:
		p.append("balao no chao")
	if await _subir(m):
		m.camera.toque_no_mundo.emit(ponto)
		if not m.balao.visible or m.balao.text != castelo.ficha.nome:
			p.append("sem balao na torre (%s)" % m.balao.text)
		jogo.mudar_modo_camera("chao")
		await r.process_frame
		if m.balao.visible:
			p.append("balao ficou ao descer")
	else:
		p.append("nao subiu")
	_fechar(m)
	return p


func _balao() -> void:
	var p: Array = await _balao_no(null)
	r.checar("M5f1 e: o balao com o nome so aparece na torre (tocar o castelo mostra o nome; no chao, nada)", p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\tif not na_torre() or hud.painel_aberto():", "\tif hud.painel_aberto():")
	var quebrou := false
	if s != null:
		quebrou = (await _balao_no(s)).has("balao no chao")
	r.checar("M5f1 e: copia quebrada (balao tambem no chao): o teste REPROVA", quebrou)


## Na torre: o bando nao anda, nao nasce e nao fere (no mundo, com o gerador "gerador" ou com
## o goblin "goblin", copias). O goblin nasce a mao ao lado do heroi. Problemas.
func _parados_no(s: GDScript, gerador: GDScript, goblin: GDScript) -> Array:
	var m: Node = await _vila(s)
	if m == null:
		return ["nao fundou"]
	if gerador != null:
		m.goblins.set_script(gerador)
		m.goblins.seguir_heroi = true
		m.goblins.configurar(m, m.heroi)
	var p := []
	m.goblins.limpar()
	await r.process_frame
	var g: Node2D = load("res://inimigos/goblin.tscn").instantiate()
	if goblin != null:
		g.set_script(goblin)
	m.objetos.add_child(g)
	var casa: Vector2i = m.heroi.casa_livre_perto(m.heroi.casa_de(m.heroi.pos_mapa) + Vector2i(1, 0))
	g.configurar(m, m.heroi, m.goblins, casa, 0.0)
	if not await _subir(m):
		_fechar(m)
		return ["nao subiu"]
	var onde: Vector2 = g.pos_mapa
	var relogio: float = m.goblins.relogio
	for i in QUADROS_PARADO:
		await r.process_frame
	if not g.pos_mapa.is_equal_approx(onde) or not is_equal_approx(m.goblins.relogio, relogio):
		p.append("o bando andou")
	if m.goblins.nascer() != null:
		p.append("nasceu goblin")
	var vida: int = int(jogo.heroi.get("vida", 0))
	g.estado = g.Estado.ATACAR
	if g.golpear_heroi():
		p.append("o goblin feriu")
	if int(jogo.heroi.get("vida", 0)) < vida:
		p.append("o heroi perdeu vida")
	_fechar(m)
	return p


func _goblins_na_torre() -> void:
	var p: Array = await _parados_no(null, null, null)
	r.checar("M5f1 e: na torre os goblins param, nao nascem e nao ferem", p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "\t\tgoblins.definir_parados(true)\n", "")
	var quebrou := false
	if s != null:
		quebrou = not (await _parados_no(s, null, null)).is_empty()
	r.checar("M5f1 e: copia quebrada (subir sem parar o bando): o teste REPROVA", quebrou)
	var g := _copia(GERADOR, "\tif parados or vivos().size() >= MAXIMO_VIVOS:", "\tif vivos().size() >= MAXIMO_VIVOS:")
	quebrou = false
	if g != null:
		quebrou = (await _parados_no(null, g, null)).has("nasceu goblin")
	r.checar("M5f1 e: copia quebrada (nasce goblin com o bando parado): o teste REPROVA", quebrou)
	var gb := _copia(GOBLIN, " or (bando != null and bando.parados):", ":")
	quebrou = false
	if gb != null:
		quebrou = (await _parados_no(null, null, gb)).has("o goblin feriu")
	r.checar("M5f1 e: copia quebrada (o goblin parado ainda fere): o teste REPROVA", quebrou)


## Nada do M5f2 aparece na torre do mundo (construir, tropas, atacar). Problemas.
func _m5f2_no(hud: GDScript) -> Array:
	var m: Node = await _vila(null, TELA, hud)
	if m == null:
		return ["nao fundou"]
	var p := []
	if not await _subir(m):
		_fechar(m)
		return ["nao subiu"]
	var h: CanvasLayer = m.hud
	for nome in ["construir", "tropas", "atacar"]:
		var b: Control = h.get(nome)
		if b != null and b.is_visible_in_tree():
			p.append("%s na torre do mundo" % nome)
	if not h.descer.is_visible_in_tree():
		p.append("sem o botao de descer")
	var castelo := _no(m, "castelo")
	m.camera.toque_no_mundo.emit(m.centro_da_casa(castelo.dados_casa() + Vector2i.ONE))
	if h.painel_aberto():
		p.append("abriu painel no castelo")
	_fechar(m)
	return p


func _nada_do_m5f2() -> void:
	var p: Array = await _m5f2_no(null)
	r.checar("M5f1 e: na torre do mundo nao aparecem construir, tropas, atacar nem painel do castelo (M5f2); o botao de descer aparece",
		p.is_empty(), str(p))
	var s := _copia(HUD, "\tconstruir.visible = not no_chao and na_base", "\tconstruir.visible = not no_chao")
	var quebrou := false
	if s != null:
		quebrou = (await _m5f2_no(s)).has("construir na torre do mundo")
	r.checar("M5f1 e: copia quebrada (o HUD mostra construir na torre do mundo): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- f) zoom da previa

## Abre a previa e fecha de cada jeito (no mundo ou na copia). Devolve os problemas.
func _zoom_no(s: GDScript) -> Array:
	var p := []
	for jeito in ["cancelar", "voltar", "desmaiar", "confirmar"]:
		_partida_no_mundo()
		var m := _abrir(s)
		_pisar(m, NASCIMENTO_2027)
		m.hud.fundar.pressed.emit()
		if m.previa == null or not await _esperar_janela(m):
			p.append("%s: previa nao abriu" % jeito)
			_fechar(m)
			continue
		if not is_equal_approx(m.heroi.camera.zoom.x, ZOOM_LONGE):
			p.append("%s: previa no zoom %.1f" % [jeito, m.heroi.camera.zoom.x])
		match jeito:
			"cancelar":
				m.previa.cancelar.pressed.emit()
			"voltar":
				m.previa.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			"desmaiar":
				m.heroi.desmaiar()
			"confirmar":
				m.previa.confirmar.pressed.emit()
		await r.process_frame
		await r.process_frame
		if m.previa != null or not is_equal_approx(m.heroi.camera.zoom.x, ZOOM_CHAO) or m.janela != m.JANELA:
			p.append("%s: ficou no zoom %.1f (janela %d)" % [jeito, m.heroi.camera.zoom.x, m.janela])
		_fechar(m)
		_sair()
	return p


func _zoom_da_previa() -> void:
	var p: Array = await _zoom_no(null)
	r.checar("M5f1 f: a previa de fundar usa o zoom 1 e volta ao 2 em Cancelar, Voltar, desmaiar e Confirmar",
		p.is_empty(), str(p))
	var quebras := [["\thud.mostrar_previa(false)\n\t_voltar_de_perto()", "\thud.mostrar_previa(false)", "fechar sem voltar ao zoom 2"],
		["\t\theroi.camera.zoom = Vector2.ONE * ZOOM_LONGE", "\t\tpass", "previa sem o zoom 1"]]
	for q in quebras:
		var s := CopiaMapa.copia(MUNDO, q[0], q[1])
		var quebrou := false
		if s != null:
			quebrou = not (await _zoom_no(s)).is_empty()
		r.checar("M5f1 f: copia quebrada (%s): o teste REPROVA" % q[2], quebrou)


# ---------------------------------------------------------------- g) chao montado no zoom 1

## Abre a previa na tela "tela" e anda com ela aberta, olhando cada quadro. Problemas.
func _chao_no(s: GDScript, tela: Vector2i) -> Array:
	_partida_no_mundo()
	var m := _abrir(s, tela)
	_pisar(m, NASCIMENTO_2027)
	var p := []
	var t: int = Time.get_ticks_usec()
	m.hud.fundar.pressed.emit()
	t = Time.get_ticks_usec() - t
	if t > TETO_US_ABRIR:
		p.append("abrir levou %d us" % t)
	var faltou := []
	var maior := 0
	for i in QUADROS_MAX:
		await r.process_frame
		faltou.append_array(_sem_chao(m))
		maior = maxi(maior, m.trabalho_us)
		if not m.ha_trabalho() and m._longe_pedido == "":
			break
	# anda com a previa aberta: a janela acompanha sem mostrar chao sem montar
	for i in QUADROS_MAX / 3:
		m.heroi.pos_mapa += Vector2(0.3, 0.0)
		m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
		await r.process_frame
		faltou.append_array(_sem_chao(m))
	if not faltou.is_empty():
		p.append("chao sem montar na tela: %s" % [faltou.slice(0, 3)])
	if not is_equal_approx(m.heroi.camera.zoom.x, ZOOM_LONGE):
		p.append("zoom %.1f" % m.heroi.camera.zoom.x)
	_fechar(m)
	return p


func _chao_montado() -> void:
	for tela in TELAS:
		var p: Array = await _chao_no(null, tela)
		r.checar("M5f1 g: tela %dx%d: com a previa (zoom 1) a tela nunca mostra chao sem montar, parada ou andando, e abrir nao monta tudo num quadro" % [tela.x, tela.y],
			p.is_empty(), str(p))
		_sair()
	var quebras := [["const JANELA_LONGE := 2 ", "const JANELA_LONGE := 1 ", "janela de 3x3 no zoom 1"],
		["\tif _longe_pedido != \"\" and not ha_trabalho():", "\tif _longe_pedido != \"\":", "zoom 1 antes da janela pronta"]]
	for q in quebras:
		var s := CopiaMapa.copia(MUNDO, q[0], q[1])
		var quebrou := false
		if s != null:
			quebrou = (await _chao_no(s, TELAS[1])).any(func(x): return x.begins_with("chao sem montar"))
			_sair()
		r.checar("M5f1 g: copia quebrada (%s): o teste do chao montado REPROVA" % q[2], quebrou)


## Com a previa aberta (zoom 1), nasce goblin NASCIMENTOS vezes (no mundo ou com o gerador
## "g"): nenhum na tela. Todo o mundo vira corrupcao 2 (onde goblin nasce) durante o teste.
func _vista_no(g: GDScript, tela: Vector2i) -> Array:
	_partida_no_mundo()
	var m := _abrir(null, tela)
	_pisar(m, NASCIMENTO_2027)
	if g != null:
		m.goblins.set_script(g)
		m.goblins.configurar(m, m.heroi)
	m.hud.fundar.pressed.emit()
	var p := []
	if not await _esperar_janela(m):
		_fechar(m)
		return ["a janela nao ficou pronta"]
	var nivel = m.mundo.nivel.duplicate()
	m.mundo.nivel.fill(m.goblins.NIVEL_NASCER)
	var tela_mundo := _na_tela(m)
	var nasceram := 0
	for i in NASCIMENTOS:
		m.goblins.limpar()
		var gob: Node2D = m.goblins.nascer()
		if gob == null:
			continue
		nasceram += 1
		if tela_mundo.has_point(m.centro_da_casa(Vector2i(gob.pos_mapa))):
			p.append("nasceu na tela em %s" % gob.pos_mapa)
			break
	m.mundo.nivel = nivel
	if nasceram == 0:
		p.append("nenhum nasceu")
	_fechar(m)
	return p


func _nascer_fora_da_vista() -> void:
	for tela in TELAS:
		var p: Array = await _vista_no(null, tela)
		r.checar("M5f1 g: tela %dx%d: com o zoom 1 nenhum goblin nasce a vista" % [tela.x, tela.y], p.is_empty(), str(p))
		_sair()
	var g := _copia(GERADOR, "\t\tif mapa.has_method(\"a_vista\") and mapa.a_vista(c):", "\t\tif false:")
	var quebrou := false
	if g != null:
		quebrou = (await _vista_no(g, TELAS[1])).any(func(x): return x.begins_with("nasceu na tela"))
	r.checar("M5f1 g: copia quebrada (goblin nasce sem olhar a tela): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- h) casas limpas em removidos

## Funda pelo Jogo (o de verdade ou a copia "j") com as casas limpas, uma delas ja removida
## antes. Devolve os problemas.
func _removidos_em(j: Node) -> Array:
	j.relogio_teste = T0
	j.mundo_grande = true
	j.novo_jogo()
	j.comecar_no_mundo()
	var centro := Vector2i(100, 100)
	var portao := Vector2i(112, 99)
	var limpas: Array[Vector2i] = [Vector2i(95, 95), Vector2i(96, 95), Vector2i(112, 99)]
	j.removidos.append([95, 95])
	var recursos: Dictionary = j.recursos.duplicate()
	var p := []
	if not j.fundar(centro, portao, limpas):
		return ["nao fundou"]
	var vistos := {}
	for k in j.removidos:
		var c := Vector2i(int(k[0]), int(k[1]))
		if vistos.has(c):
			p.append("repetiu %s" % c)
		vistos[c] = true
	if vistos.size() != limpas.size() or not limpas.all(func(k): return vistos.has(k)):
		p.append("removidos %s" % [j.removidos])
	if j.recursos != recursos:
		p.append("rendeu %s" % j.recursos)
	return p


func _removidos_no_jogo() -> void:
	var p := _removidos_em(jogo)
	r.checar("M5f1 h: fundar poe as casas limpas em Jogo.removidos, sem repetir a que ja estava e sem render nada",
		p.is_empty(), str(p))
	var quebras := [["\t\tif not _removida(k):\n\t\t\tremovidos.append([k.x, k.y])", "\t\tremovidos.append([k.x, k.y])", "repetiu", "repete as casas"],
		["\tfor k in limpas:\n\t\tif not _removida(k):", "\tfor k in []:\n\t\tif not _removida(k):", "removidos", "nao guarda as casas"]]
	for q in quebras:
		var s := _copia(JOGO, q[0], q[1])
		var quebrou := false
		if s != null:
			var j: Node = s.new()
			quebrou = _removidos_em(j).any(func(x): return x.begins_with(q[2]))
			j.free()
		r.checar("M5f1 h: copia quebrada do Jogo (%s): o teste REPROVA" % q[3], quebrou)


## As casas limpas da vila aberta agora, como lista ordenada.
func _limpas_agora(m: Node) -> Array:
	var v: Dictionary = jogo.vila
	var l: Array = Fundacao.casas_limpas(m.mundo, Vector2i(int(v.centro[0]), int(v.centro[1])),
		Vector2i(int(v.portao[0]), int(v.portao[1])))
	l.sort()
	return l


func _removidos_ordenados() -> Array:
	var l := []
	for k in jogo.removidos:
		l.append(Vector2i(int(k[0]), int(k[1])))
	l.sort()
	return l


func _removidos_na_cena() -> void:
	var m: Node = await _vila()
	var antes := _removidos_ordenados()
	var limpas: Array = [] if m == null else _limpas_agora(m)
	r.checar("M5f1 h: fundar na cena guarda as %d casas limpas em Jogo.removidos" % limpas.size(),
		m != null and not limpas.is_empty() and antes == limpas, "%d de %d" % [antes.size(), limpas.size()])
	if m != null:
		_fechar(m)
	save.carregar()
	m = _abrir()
	var reaberto := _removidos_ordenados()
	var arvores: Array = limpas.filter(func(k): return m.ocupacao.has(k) and m.ocupacao[k].get_meta("nome", "") in ["Árvore", "Pedra"])
	r.checar("M5f1 h: reabrindo, Jogo.removidos e o mesmo e as casas limpas seguem sem arvore nem pedra",
		reaberto == antes and arvores.is_empty(), "%d removidos, %d arvores" % [reaberto.size(), arvores.size()])
	_fechar(m)
	var c := _centro()
	var passo := Vector2i(1, 0)
	jogo.mudar_vila_para(c + passo)
	var depois := _removidos_ordenados()
	var esperado := antes.map(func(k): return k + passo)
	esperado.sort()
	r.checar("M5f1 h: mudar_vila_para() leva as casas limpas junto com a vila, sem perder nenhuma",
		depois == esperado, "%d -> %d" % [antes.size(), depois.size()])


# ---------------------------------------------------------------- i) GDD

func _gdd() -> void:
	var texto := FileAccess.get_file_as_string(GDD)
	var funda := "- Pode fundar em qualquer lugar, menos na água, no mar, na corrupção forte ou colado na borda do mapa."
	var borda := "- Fundar colado na borda do mapa não é permitido"
	r.checar("M5f1 i: o GDD diz que nao se funda na agua, no mar, na corrupcao forte nem colado na borda",
		funda in texto and borda in texto and not "- Fundar colado na borda do mapa é permitido" in texto)
	var velho := texto.replace(funda, "- Pode fundar em qualquer lugar, menos em cima da água.")
	r.checar("M5f1 i: texto antigo do GDD (so a agua): o teste REPROVA", not funda in velho)


# ---------------------------------------------------------------- save reaberto na torre

## Funda, sobe na torre, grava, fecha e reabre (no mundo ou na copia). Problemas.
func _reabrir_no(s: GDScript, tela: Vector2i) -> Array:
	var m: Node = await _vila(null, tela)
	if m == null:
		return ["nao fundou"]
	if not await _subir(m):
		_fechar(m)
		return ["nao subiu"]
	save.salvar_agora()
	_fechar(m)
	save.carregar()
	var p := []
	if jogo.modo_camera != "torre":
		p.append("o save nao guardou a torre")
	m = _abrir(s, tela)
	var faltou := []
	for i in QUADROS_MAX:
		await r.process_frame
		faltou.append_array(_sem_chao(m))
		if not m.ha_trabalho() and m._longe_pedido == "":
			break
	if not faltou.is_empty():
		p.append("chao sem montar: %s" % [faltou.slice(0, 3)])
	if m.get_viewport().get_camera_2d() != m.camera or not is_equal_approx(m.camera.zoom.x, ZOOM_LONGE) or not m.camera.livre:
		p.append("reabriu sem a camera da torre")
	if m.heroi.visible or m.heroi.ativo or m.joystick.ativo or m.entrada_ataque.ativo or not m.goblins.parados:
		p.append("reabriu com o heroi ou o bando soltos")
	if m.hud.heroi_info.is_visible_in_tree() or not m.hud.descer.is_visible_in_tree():
		p.append("HUD do chao")
	jogo.mudar_modo_camera("chao")
	await r.process_frame
	if m.get_viewport().get_camera_2d() != m.heroi.camera or not m.heroi.visible or not m.heroi.ativo or m.goblins.parados \
			or not is_equal_approx(m.heroi.camera.zoom.x, ZOOM_CHAO):
		p.append("descer nao voltou ao chao")
	_fechar(m)
	return p


func _reabrir_na_torre() -> void:
	for tela in TELAS:
		var p: Array = await _reabrir_no(null, tela)
		r.checar("M5f1: tela %dx%d: o save fechado na torre reabre na torre (camera livre no zoom 1, heroi escondido, bando parado, chao montado) e descer volta ao chao" % [tela.x, tela.y],
			p.is_empty(), str(p))
		_sair()
	var s := CopiaMapa.copia(MUNDO, "\t_aplicar_modo(Jogo.modo_camera)\n\t_perto_torre", "\t_perto_torre")
	var quebrou := false
	if s != null:
		quebrou = not (await _reabrir_no(s, TELAS[1])).is_empty()
	r.checar("M5f1: copia quebrada (reabrir sem aplicar o modo salvo): o teste do reabrir na torre REPROVA", quebrou)
