extends RefCounted
## Lote C2: arte nova (4 estagios), areas novas (castelo 4x4; quartel e producao 3x3; torres
## 1x1), pe no meio da borda de baixo, save v10 e os ajustes do qa no plano. Cada teste tem
## a sua copia quebrada (o mesmo teste com o defeito tem de REPROVAR).

const CopiaMapa := preload("res://testes/copia_mapa.gd")  ## M5f2: copias da base pela cadeia (camada da vila)
const Reorganizar := preload("res://base/reorganizar_base.gd")
const Movedor := preload("res://construir/movedor.gd")
const CENA_CONSTRUCAO := preload("res://construcoes/construcao.tscn")
const T0 := 1_950_000_000  ## hora simulada (Jogo.relogio_teste)
const TELA := Vector2(1280, 720)  ## tela do jogo (no teste sem janela a viewport e outra)
const TIPOS := ["serraria", "fazenda", "quartel", "pedreira", "mina_de_ouro", "torre_arqueiros"]
## Os 48 PNG da arte recebida pronta (commit 922dee6), sha256 de cada um.
const ARTE := {
	"res://assets/construcoes/topdown/castelo/castelo_estagio1.png": "fd02e6542145ff1252ffb59f6c65c8257a6d89cde609bc009d8501e1045d54f4",
	"res://assets/construcoes/topdown/castelo/castelo_estagio2.png": "f5ee350e87571a674011212dc5b34b7d0f3213808b9f0eb72a637c1cbf69390c",
	"res://assets/construcoes/topdown/castelo/castelo_estagio3.png": "a93899d86eb4ba5bcd81f173aa1f797bfc98b30056f0eac32ed6912ac097a8e6",
	"res://assets/construcoes/topdown/castelo/castelo_estagio4.png": "786e37aad1133bb3fb6db84675b1637ee22947ccfe291af479ec6a6bf15767b0",
	"res://assets/construcoes/topdown/fazenda/fazenda_estagio1.png": "4a402eef9e3ae21487f94f9e04c88b9be696717fcea508eb941610a488610a1c",
	"res://assets/construcoes/topdown/fazenda/fazenda_estagio2.png": "1ebb3ab77e32ad07b9df32be2dc2eb6e9cbc22fdf8a317d07c715c41a085578d",
	"res://assets/construcoes/topdown/fazenda/fazenda_estagio3.png": "6eeaf6e9e03947f28e0b11b0e19b6965342f2358df81052ce1dc856a9af09b7f",
	"res://assets/construcoes/topdown/fazenda/fazenda_estagio4.png": "1cd88095ca2dffed06c5ee2944a54028624474c7e1300335264387c21ba3ff86",
	"res://assets/construcoes/topdown/mina_de_ouro/mina_de_ouro_estagio1.png": "646c94b8d7e1c14270f270c1b9a98987a3ab3d2e3e6c9c8c9410a67698d996c0",
	"res://assets/construcoes/topdown/mina_de_ouro/mina_de_ouro_estagio2.png": "7bc8a237cdeef127abf7183e8ac974afe269bc1c47413b51dda608a43410ba61",
	"res://assets/construcoes/topdown/mina_de_ouro/mina_de_ouro_estagio3.png": "2b156b79ed2ad37019b20fdafb28df8b859a9e6bde93017a4fd4a178cbedc864",
	"res://assets/construcoes/topdown/mina_de_ouro/mina_de_ouro_estagio4.png": "1c976df3e75792392cdb4ba741ac59c3934e38a079143242f9b35b6d1b161823",
	"res://assets/construcoes/topdown/muralha/muro_horizontal_estagio1.png": "1b3ef8407852aaa346f3aa04cb00ca16ad9528b6443f91dbd3eacaa3e10b905f",
	"res://assets/construcoes/topdown/muralha/muro_horizontal_estagio2.png": "3b351e199522de224f78b6ea64ed4832301bdb3c1e713bb79b248e68d8bf4794",
	"res://assets/construcoes/topdown/muralha/muro_horizontal_estagio3.png": "30c0c36adad6fd72299132da9658af5709535a2a400b7fe4a2990f827a65ca3e",
	"res://assets/construcoes/topdown/muralha/muro_horizontal_estagio4.png": "10c61b47183b02260b49300ef9c68e5602a6b293063466b27299ebdffb2b3ba5",
	"res://assets/construcoes/topdown/muralha/muro_meio_direita_estagio1.png": "e8a7e8234b20a1b5d5db192d05db669996a482783e7efbb8513af6a5ddcbd4b2",
	"res://assets/construcoes/topdown/muralha/muro_meio_direita_estagio2.png": "21cc96163fa9b91c77e60491759c0d21f454b945ba98a97b7792688898460ee4",
	"res://assets/construcoes/topdown/muralha/muro_meio_direita_estagio3.png": "a9f7500ae277d0b1fc18e3fda64fe944434bd1b3f66ca6aa782d309f19c1a5eb",
	"res://assets/construcoes/topdown/muralha/muro_meio_direita_estagio4.png": "ccdaa4a4a68e3ff4e80ef04e7d67545bf897de6807c2da89a572c4296d08e85f",
	"res://assets/construcoes/topdown/muralha/muro_meio_esquerda_estagio1.png": "9e29ebc4ce357c36f892a3e27c98aefdb877de3ad572d53c10f33449f62d9b3f",
	"res://assets/construcoes/topdown/muralha/muro_meio_esquerda_estagio2.png": "bd01bb4a7e8e42ea464fe2cb262940d75a5e70bf8914ffcfb776565658a4cb1a",
	"res://assets/construcoes/topdown/muralha/muro_meio_esquerda_estagio3.png": "8eb740fbfd56817e937bb9c78f2d4641371da6881aa7fc7117ce06b2e172d89d",
	"res://assets/construcoes/topdown/muralha/muro_meio_esquerda_estagio4.png": "8875f0f14498039dab5a8ee58f3a64fc74b09e66c59b48441a8ece3d890d69ac",
	"res://assets/construcoes/topdown/muralha/muro_poste_estagio1.png": "d8141e60a0e807673b2be87511dbdf2515bb91b3331cacf1fba1f2de5e929fd9",
	"res://assets/construcoes/topdown/muralha/muro_poste_estagio2.png": "cee74474922864abc06b46b38c2b11d5f50d4a134dff0c820ce9b6c4b72c5f3e",
	"res://assets/construcoes/topdown/muralha/muro_poste_estagio3.png": "7d4ad1137ae28def63b6610d0e698ac3462380b673d69a115aa8dd5d51d42be3",
	"res://assets/construcoes/topdown/muralha/muro_poste_estagio4.png": "5ffc4693367a444a1f48eef51ea25d0a472b3e985442aace8ede8e4ba6f00b9c",
	"res://assets/construcoes/topdown/muralha/muro_vertical_estagio1.png": "0bc0fe9c2e29b7d9b602bcff6a8723ef774d904750e56607f7208c72d55967b9",
	"res://assets/construcoes/topdown/muralha/muro_vertical_estagio2.png": "56e1a665dbba1e690ba40b8393c0bb06ce52532710964201f5fa3f620694c88a",
	"res://assets/construcoes/topdown/muralha/muro_vertical_estagio3.png": "22ca42bf7a25fc10cbdda3fb5d8a97981743895524b66b7f2090dbbadececee6",
	"res://assets/construcoes/topdown/muralha/muro_vertical_estagio4.png": "00d3c4ae537a03ef9c4cea90945ec95b2405a776998bda7b2ce42658d4041b9d",
	"res://assets/construcoes/topdown/pedreira/pedreira_estagio1.png": "a12289cf4eaa2ee6fc7fcc3c2525a20e787938f385ea84e14a05fffd72b98368",
	"res://assets/construcoes/topdown/pedreira/pedreira_estagio2.png": "9c027a5d33155ef7e886b4cf6e07edff597f330b3d602e573f17dfd03f0ee25b",
	"res://assets/construcoes/topdown/pedreira/pedreira_estagio3.png": "dd9a88ba7f26789b6013c1191b78d602c2c1e57391bac01c31b4ea929bfae050",
	"res://assets/construcoes/topdown/pedreira/pedreira_estagio4.png": "1c56dd37011662b1243d98fe58ff4d2f67fd1be1f75149cd01b6aeba35459e68",
	"res://assets/construcoes/topdown/quartel/quartel_estagio1.png": "9643c8b067d36a087dbeadef1c7892e535d972541a69e9ee4be39564ce5dc5e3",
	"res://assets/construcoes/topdown/quartel/quartel_estagio2.png": "ce07f40d9fb2507c84b17336ce493a4777be03ef30ef3f13b982a82ab7198414",
	"res://assets/construcoes/topdown/quartel/quartel_estagio3.png": "3867b98edd240aa25dd282e73a4350447501e92fdaf3ff9fdcd9e834d00c0155",
	"res://assets/construcoes/topdown/quartel/quartel_estagio4.png": "8933c7dc7a0cf7b473db3e40eb822d72d063a93a7eaf47c2fbde230c3b1e621a",
	"res://assets/construcoes/topdown/serraria/serraria_estagio1.png": "b52ddb919fa68c1edccafc744330468ef16f6d2c532bdc60d310bcefff9d20ea",
	"res://assets/construcoes/topdown/serraria/serraria_estagio2.png": "f9aa9ceb007182daf5d00f63d2e80703be6ec00075cd2001742ec80372913827",
	"res://assets/construcoes/topdown/serraria/serraria_estagio3.png": "377c64044ea379d70b62748712c7097c909e870f8f9d9772b61dedeb44e1613e",
	"res://assets/construcoes/topdown/serraria/serraria_estagio4.png": "a2bdd9b211d38ae5444b9fbabebd2d96f7bf0f8f36aad9a4a082ee44547b0717",
	"res://assets/construcoes/topdown/torre_arqueiros/torre_arqueiros_estagio1.png": "6b3735b5b35e1fb67c7bf04f44bd1387ab21de2214cefdd41d29d264954e7a66",
	"res://assets/construcoes/topdown/torre_arqueiros/torre_arqueiros_estagio2.png": "fcb63ff4eb5211a697365921126d6bdbbe43e072e7296193fd6e7f40e5279f35",
	"res://assets/construcoes/topdown/torre_arqueiros/torre_arqueiros_estagio3.png": "16d72ef048aa170658e706b11a2951fb450c941967800b4ac75728e6b01d03d4",
	"res://assets/construcoes/topdown/torre_arqueiros/torre_arqueiros_estagio4.png": "0db7e922dcf775603ecdadb6ab480a01a5d593a66d03bcd864e2b6d57b3ddc25",
}
## Nivel 1: o quartel com o patio em cima do caminho e mais 10 construcoes 3x3 (conta do qa).
const QUARTEL_NIVEL_1 := Vector2i(25, 28)
const OUTRAS_NIVEL_1 := [Vector2i(25, 25), Vector2i(28, 25), Vector2i(33, 25), Vector2i(36, 25),
	Vector2i(34, 28), Vector2i(35, 33), Vector2i(25, 34), Vector2i(28, 34), Vector2i(33, 36), Vector2i(36, 36)]

var r
var jogo: Node
var mapa: Node2D
var save: Node
var _guardado: Dictionary
var _originais: Array
var _relogio_antes := -1


func rodar(executor, j: Node, m: Node2D, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	_guardado = jogo.exportar_estado()
	_originais = jogo.construcoes
	_relogio_antes = jogo.relogio_teste
	var modo_antes: String = jogo.modo_camera
	jogo.relogio_teste = T0
	_arte_byte_a_byte()
	await _save_v9_abre_sem_sobrepor()
	await _copia_por_versao()
	_quartel_sem_patio_do_nivel()
	_canto_fixo()
	await _pe_na_borda_de_baixo()
	await _segurar_e_soltar()
	await _camera_da_torre()
	await _previa_no_mesmo_ponto()
	await _desenho_pela_hora()
	await _tempo_passa_fechado()
	_espaco_do_nivel_1()
	_um_de_cada_por_nivel()
	await _tempo_97_empilhadas()
	_patio_sem_natureza()
	await _patio_na_conversao()
	await _aviso_reorganizada()
	await _cuidados_do_save_antigo()
	await _patio_4x4_na_conversao()
	await _texto_com_construcao_no_patio()
	await _aviso_quando_so_guarda()
	await _aviso_so_depois_de_visto()
	await _aviso_grava_ao_fechar()
	await _aviso_fora_de_foco()
	_regras_do_desenho()
	# volta a partida dos outros testes
	jogo.relogio_teste = _relogio_antes
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	save.salvar()
	jogo.mudar_modo_camera(modo_antes)
	mapa._aplicar_modo(jogo.modo_camera)
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

func _c(id: int, tipo: String, casa: Vector2i, extra := {}) -> Dictionary:
	var d := {"id_unico": id, "tipo": tipo, "casa": [casa.x, casa.y], "fim_obra": T0 - 10,
		"ultima_coleta": T0 - 10}
	d.merge(extra, true)
	return d


func _fixas(nivel := 1) -> Array:
	return [_c(1, "castelo", mapa.CANTO_CASTELO, {"nivel": nivel}), _c(2, "torre_comando", mapa.CASA_TORRE_COMANDO)]


## Poe o castelo do Jogo no nivel n, pronto (a area do mapa segue o Jogo).
func _castelo(n: int) -> void:
	var c: Dictionary = jogo.castelo()
	c["nivel"] = n
	c.fim_obra = T0 - 1


func _abrir_base() -> Node:
	var b: Node = load("res://base/base.tscn").instantiate()
	r.root.add_child(b)
	await r.process_frame
	return b


func _fechar_base(b: Node) -> void:
	r.root.remove_child(b)
	b.free()


func _no(b: Node, id: int) -> Node2D:
	for n in b.objetos.get_children():
		if n.has_meta("id_unico") and int(n.get_meta("id_unico")) == id:
			return n
	return null


## Copia de um script com as trocas dadas ([de, para], ...); null se alguma nao achou o trecho.
func _copia(caminho: String, trocas: Array) -> GDScript:
	if caminho == CopiaMapa.BASE:
		return CopiaMapa.copia_trocas(caminho, trocas)  # parte das regras mora na camada da vila (M5f2)
	var fonte := FileAccess.get_file_as_string(caminho)
	for t in trocas:
		if fonte.count(t[0]) != 1:
			return null
		fonte = fonte.replace(t[0], t[1])
	var s := GDScript.new()
	s.source_code = fonte
	return s if s.reload() == OK else null


func _gravar(d: Dictionary) -> void:
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()


## Problemas de uma base (lista de entradas): corpo fora da area, na agua, no caminho, em cima
## de outra ou de um patio; patio sem lugar. Castelo e torre de comando nao contam.
func _problemas(lista: Array) -> Array:
	var corpo := {}
	var patio := {}
	for c in lista:
		if c.get("guardada", false):
			continue
		var k0 := Vector2i(c.casa[0], c.casa[1])
		for k in mapa.casas_da_area(k0, jogo.ficha(c.tipo).tamanho):
			corpo[k] = corpo.get(k, 0) + 1
		for k in mapa.casas_patio(c.tipo, k0, int(c.get("nivel", 1))):
			patio[k] = patio.get(k, 0) + 1
	var prob := []
	for c in lista:
		if c.get("guardada", false) or not jogo.ficha(c.tipo).construivel:
			continue
		var k0 := Vector2i(c.casa[0], c.casa[1])
		for k in mapa.casas_da_area(k0, jogo.ficha(c.tipo).tamanho):
			if not mapa.dentro_da_area(k) or mapa.chao_bloqueia(k) or mapa.no_caminho(k) \
					or corpo[k] > 1 or patio.has(k):
				prob.append("%s %d em %s" % [c.tipo, c.id_unico, k])
				break
		for k in mapa.casas_patio(c.tipo, k0, int(c.get("nivel", 1))):
			if not mapa.dentro_da_area(k) or mapa.chao_bloqueia(k) or corpo.has(k) or patio[k] > 1:
				prob.append("patio do %d em %s" % [c.id_unico, k])
				break
	return prob


## A lista com o plano aplicado (casa nova ou guardada), numa copia.
func _com_plano(lista: Array, plano: Dictionary) -> Array:
	var l := lista.duplicate(true)
	for c in l:
		var p = plano.get(int(c.id_unico))
		if p == null:
			continue
		if p.has("guardada"):
			c["guardada"] = true
		else:
			c.casa = p.casa
	return l


# ---------------------------------------------------------------- arte

## Erros dos PNG contra a lista de sha256 (arquivo faltando ou diferente).
func erros_da_lista(lista: Dictionary) -> Array:
	var e := []
	for p in lista:
		var bytes := FileAccess.get_file_as_bytes(p)
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(bytes)
		if bytes.is_empty() or ctx.finish().hex_encode() != lista[p]:
			e.append(p.get_file())
	return e


func _arte_byte_a_byte() -> void:
	var e := erros_da_lista(ARTE)
	var usados := {}
	for t in TIPOS + ["castelo", "torre_comando"]:
		for tex in jogo.ficha(t).texturas_estagio:
			if tex == null or not ARTE.has(tex.resource_path):
				e.append("%s usa %s" % [t, tex.resource_path if tex else null])
			else:
				usados[tex.resource_path] = true
	r.checar("arte C2: os 48 PNG sao os do commit 922dee6 byte a byte, e as 8 fichas usam 4 deles cada (estagios 1 a 4)",
		ARTE.size() == 48 and e.is_empty() and usados.size() == 28, "%s (%d usados)" % [e, usados.size()])
	var quebrada := ARTE.duplicate()
	var p0: String = quebrada.keys()[0]
	quebrada[p0] = quebrada[p0].substr(1) + "0"
	r.checar("copia quebrada (um sha256 trocado na lista): o teste REPROVA", not erros_da_lista(quebrada).is_empty())


# ---------------------------------------------------------------- save v10

## Save v9 da base de antes (castelo 2x2 em (31,31), construcoes 2x2 encostadas) com o heroi
## dentro de onde a serraria cresce, uma obra em andamento e soldados no patio.
func _base_v9() -> Dictionary:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var d: Dictionary = jogo.exportar_estado()
	var cs: Array = d.construcoes
	for c in cs:
		if c.tipo == "castelo":
			c.casa = [mapa.CANTO_CASTELO_ANTIGO.x, mapa.CANTO_CASTELO_ANTIGO.y]
	var id := 100
	for k in [Vector2i(25, 25), Vector2i(27, 25), Vector2i(29, 25), Vector2i(33, 25), Vector2i(35, 25),
			Vector2i(37, 25), Vector2i(27, 27), Vector2i(33, 27), Vector2i(35, 29), Vector2i(29, 33)]:
		cs.append(_c(id, ["serraria", "fazenda", "pedreira", "mina_de_ouro"][id % 4], k))
		id += 1
	cs.append(_c(id, "serraria", Vector2i(36, 34), {"fim_obra": T0 + 500, "ultima_coleta": T0}))  # em obra
	cs.append(_c(id + 1, "quartel", Vector2i(26, 33)))
	cs.append(_c(id + 2, "torre_arqueiros", Vector2i(37, 37)))
	d.exercito = {"soldado": 3}
	d.cena_atual = "base"
	d.heroi.posicoes["base"] = {"casa": [26, 26], "direcao": "baixo"}  # a serraria (25,25) cresce em cima
	d.versao = 9
	return d


func _save_v9_abre_sem_sobrepor() -> void:
	var d := _base_v9()
	var ids := []
	for c in d.construcoes:
		ids.append(int(c.id_unico))
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	_gravar(d)
	r.checar("save v9 (2x2) carrega", save.carregar())
	var cast: Dictionary = jogo.castelo()
	r.checar("save v9 -> v10: o castelo vai para o canto novo (30, 30)",
		Vector2i(cast.casa[0], cast.casa[1]) == Vector2i(30, 30), str(cast.casa))
	var obra_antes: Dictionary = jogo.construcao_por_id(ids[ids.size() - 3]).duplicate()
	var grav: int = save.gravacoes
	var b := await _abrir_base()
	var depois := JSON.stringify(jogo.construcoes)
	var prob := _problemas(jogo.construcoes)
	var perdidas := ids.filter(func(i): return jogo.construcao_por_id(i).is_empty())
	r.checar("save v9 com areas 2x2 abre sem nada em cima de nada (nem patio) e sem perder nenhuma construcao",
		b.reorganizou and prob.is_empty() and perdidas.is_empty() and jogo.construcoes.size() == ids.size(),
		"%s perdidas %s" % [prob, perdidas])
	r.checar("depois de reorganizar a base grava uma vez so", save.gravacoes - grav == 1, str(save.gravacoes - grav))
	# o que cai na area nova
	var casa_h: Vector2i = b.heroi.casa_de(b.heroi.pos_mapa)
	var em_cima = b.ocupacao.get(casa_h)
	r.checar("heroi que ficou dentro da area nova: vai para uma casa livre com caminho ate a torre",
		casa_h != Vector2i(26, 26) and (em_cima == null or not em_cima.has_meta("id_unico"))
		and b.pode_andar(casa_h) and b.casa_com_caminho_ate_torre(casa_h) == casa_h, str(casa_h))
	var q: Dictionary = jogo.quartel()
	var patio: Array = b.casas_patio("quartel", Vector2i(q.casa[0], q.casa[1]), 1)
	var tropas: Array = b.tropas_patio.tropas()
	r.checar("soldados voltam para o patio do quartel (no lugar novo dele)", tropas.size() == 3
		and tropas.all(func(t): return Vector2i(t.get_meta("casa_patio")) in patio), str(tropas.size()))
	var natureza := []
	for k in b.ocupacao:
		var o = b.ocupacao[k]
		if o.get_meta("nome", "") in b.NATUREZA:
			for c in jogo.construcoes:
				if not jogo.esta_guardada(c) and k in b.casas_da_area(Vector2i(c.casa[0], c.casa[1]), jogo.ficha(c.tipo).tamanho):
					natureza.append(k)
	r.checar("arvore ou pedra que ficou dentro de uma construcao sai (nenhuma casa de construcao com natureza)",
		natureza.is_empty(), str(natureza))
	var obra: Dictionary = jogo.construcao_por_id(int(obra_antes.id_unico))
	r.checar("obra que mudou de lugar continua pela hora (mesmo fim e mesma coleta)",
		int(obra.fim_obra) == int(obra_antes.fim_obra) and int(obra.ultima_coleta) == int(obra_antes.ultima_coleta))
	_fechar_base(b)
	# abrir de novo: igual, sem reorganizar e sem gravar
	grav = save.gravacoes
	b = await _abrir_base()
	r.checar("abrir de novo: a base fica igual, nao reorganiza e nao grava",
		not b.reorganizou and JSON.stringify(jogo.construcoes) == depois and save.gravacoes == grav)
	_fechar_base(b)
	# copia quebrada: o conversor so ate v8 (sem o bloco do v9)
	var s := _copia("res://autoload/save.gd", [["if int(d.versao) == 9:", "if int(d.versao) == -9:"]])
	var conv: Dictionary = {}
	if s != null:
		var n: Node = s.new()
		conv = n._converter(_base_v9())
		n.free()
	var cast_q := Vector2i(-1, -1)
	for c in conv.get("construcoes", []):
		if c.tipo == "castelo":
			cast_q = Vector2i(c.casa[0], c.casa[1])
	r.checar("copia quebrada (converte so o v8): o castelo ficaria em (31, 31), o teste REPROVA",
		s != null and cast_q != Vector2i(30, 30), str(cast_q))
	jogo.relogio_teste = T0


func _copia_por_versao() -> void:
	var c1: String = save.caminho.get_basename() + ".antes_reorganizar.json"  # nome do C1
	var criei := not FileAccess.file_exists(c1)
	if criei:
		var f := FileAccess.open(c1, FileAccess.WRITE)
		f.store_string("{\"copia\": \"do C1\"}")
		f.close()
	var c1_antes := FileAccess.get_file_as_bytes(c1)
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	_gravar(_base_v9())
	var original := FileAccess.get_file_as_bytes(save.caminho)
	save.carregar()
	var b := await _abrir_base()
	_fechar_base(b)
	var nova := FileAccess.get_file_as_bytes(save.caminho_antes_reorganizar())
	r.checar("copia do save com o nome da versao (%s): feita antes de reorganizar, igual ao save de antes" % save.caminho_antes_reorganizar().get_file(),
		save.caminho_antes_reorganizar() != c1 and nova.size() > 0 and nova == original)
	r.checar("a copia do C1 que ja estava no disco nao e apagada nem regravada",
		FileAccess.file_exists(c1) and FileAccess.get_file_as_bytes(c1) == c1_antes)
	# copia quebrada: um nome so para todas as versoes (o do C1)
	var s := _copia("res://autoload/save.gd", [['".antes_reorganizar_v%d.json" % VERSAO', '".antes_reorganizar.json"']])
	var fez := true
	if s != null:
		var n: Node = s.new()
		n.caminho = save.caminho
		n.copiar_antes_de_reorganizar()
		fez = FileAccess.get_file_as_bytes(n.caminho_antes_reorganizar()) == original
		n.free()
	r.checar("copia quebrada (um nome so): com a copia do C1 no disco, a do C2 nao seria feita, o teste REPROVA",
		s != null and not fez)
	if criei:
		DirAccess.remove_absolute(c1)
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	jogo.relogio_teste = T0


# ---------------------------------------------------------------- regra de ficar

func _quartel_sem_patio_do_nivel() -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	_castelo(3)
	var tq: Vector2i = jogo.ficha("quartel").tamanho
	var oc := {}
	for c in _fixas(3):
		for k in mapa.casas_da_area(Vector2i(c.casa[0], c.casa[1]), jogo.ficha(c.tipo).tamanho):
			oc[k] = true
	var canto := Vector2i(-1, -1)
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var k := Vector2i(x, y)
			if canto.x < 0 and Reorganizar.serve(mapa, "quartel", tq, 1, k, oc, {}) \
					and not Reorganizar.serve(mapa, "quartel", tq, 3, k, oc, {}):
				canto = k
	var p1 := Reorganizar.planejar(mapa, _fixas(3) + [_c(10, "quartel", canto, {"nivel": 1})])
	var p3 := Reorganizar.planejar(mapa, _fixas(3) + [_c(10, "quartel", canto, {"nivel": 3})])
	r.checar("quartel nivel 3 sem lugar para o patio 4x4 muda de lugar; o de nivel 1 (patio 3x3) fica (achei o lugar: teste valido)",
		canto.x >= 0 and p1.is_empty() and p3.has(10) and p3[10].has("casa"), "%s %s %s" % [canto, p1, p3])
	var s := _copia("res://base/reorganizar_base.gd", [['var nivel: int = int(c.get("nivel", 1))', "var nivel: int = 1"]])
	var pq: Dictionary = s.planejar(mapa, _fixas(3) + [_c(10, "quartel", canto, {"nivel": 3})]) if s != null else {}
	r.checar("copia quebrada (patio sempre do nivel 1): o quartel 3 ficaria sem o patio, o teste REPROVA",
		s != null and pq.is_empty(), str(pq))
	_castelo(1)


## Para cada canto antigo cuja 3x3 nao serve, mas algum dos 4 encaixes serve: o lugar novo
## cobre a 2x2 de antes. Devolve os cantos em que isso falha.
func _falhas_canto_fixo(planejar: Callable) -> Array:
	var oc := {}
	for c in _fixas():
		for k in mapa.casas_da_area(Vector2i(c.casa[0], c.casa[1]), jogo.ficha(c.tipo).tamanho):
			oc[k] = true
	var tam: Vector2i = jogo.ficha("serraria").tamanho
	var falhas := []
	var testados := 0
	for y in range(mapa.inicio_area(), mapa.fim_area()):
		for x in range(mapa.inicio_area(), mapa.fim_area()):
			var de := Vector2i(x, y)
			if Reorganizar.serve(mapa, "serraria", tam, 1, de, oc, {}):
				continue
			var algum := false
			for e in Reorganizar.encaixes(de, tam):
				algum = algum or Reorganizar.serve(mapa, "serraria", tam, 1, e, oc, {})
			if not algum:
				continue
			testados += 1
			var p: Dictionary = planejar.call(_fixas() + [_c(10, "serraria", de)])
			var novo := Vector2i(p[10].casa[0], p[10].casa[1]) if p.has(10) and p[10].has("casa") else Vector2i(-1, -1)
			var area: Array = mapa.casas_da_area(novo, tam)
			if not mapa.casas_da_area(de, Vector2i(2, 2)).all(func(k): return k in area):
				falhas.append(de)
	if testados == 0:
		falhas.append("nenhum canto testado")
	return falhas


func _canto_fixo() -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	r.checar("encaixes da 3x3: os 4 cantos que cobrem a 2x2 de antes, o de antes primeiro",
		Reorganizar.encaixes(Vector2i(10, 10), Vector2i(3, 3)) == [Vector2i(10, 10), Vector2i(9, 10), Vector2i(10, 9), Vector2i(9, 9)]
		and Reorganizar.encaixes(Vector2i(10, 10), Vector2i(1, 1)) == [Vector2i(10, 10)],
		str(Reorganizar.encaixes(Vector2i(10, 10), Vector2i(3, 3))))
	var falhas := _falhas_canto_fixo(func(l): return Reorganizar.planejar(mapa, l))
	r.checar("canto fixo: a construcao que cresceu e nao cabe fica num dos 4 encaixes que cobrem o lugar de antes",
		falhas.is_empty(), str(falhas))
	# caso montado: duas torres (ficam) tapam o canto de antes e os encaixes de cima; so o da
	# esquerda serve entre os 4, e a procura em aneis acharia antes um que nao cobre (25, 23)
	_castelo(3)
	var de := Vector2i(24, 24)
	var lista := _fixas(3) + [_c(5, "torre_arqueiros", Vector2i(24, 23)), _c(6, "torre_arqueiros", Vector2i(26, 26)),
		_c(10, "serraria", de)]
	var p := Reorganizar.planejar(mapa, lista)
	r.checar("canto fixo, caso montado: so o encaixe da esquerda serve, e e ele que fica (23, 24)",
		p.size() == 1 and p.has(10) and p[10].get("casa", []) == [23, 24], str(p))
	var s := _copia("res://base/reorganizar_base.gd", [["for dy in maxi(1, tam.y - 1):", "for dy in 1:"],
		["for dx in maxi(1, tam.x - 1):", "for dx in 1:"]])
	var pq: Dictionary = s.planejar(mapa, lista) if s != null else {}
	r.checar("copia quebrada (so o canto de cima/esquerda e depois procura longe): iria para fora do lugar de antes, o teste REPROVA",
		s != null and pq.has(10) and pq[10].get("casa", []) != [23, 24], str(pq))
	_castelo(1)


# ---------------------------------------------------------------- pe, mover, camera, previa

func _primeiro_canto(m: Node2D, tipo: String) -> Vector2i:
	for y in range(m.inicio_area(), m.fim_area() + 1):
		for x in range(m.inicio_area(), m.fim_area() + 1):
			if m.motivo_nao_cabe(tipo, Vector2i(x, y)) == "":
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## Tira um no de construcao do mapa e do Jogo.
func _tirar(n: Node2D) -> void:
	for k in mapa.ocupacao.keys():
		if mapa.ocupacao[k] == n:
			mapa.ocupacao.erase(k)
	jogo.construcoes.erase(n.dados)
	mapa.objetos.remove_child(n)
	n.free()


## Heroi na fileira de baixo da construcao, do lado dela, fica atras; na fileira da frente, na frente.
func _ordem_certa(n: Node2D, canto: Vector2i, tam: Vector2i) -> bool:
	var ao_lado: Vector2 = mapa.heroi.mundo_de(Vector2(canto + Vector2i(tam.x, tam.y - 1)))
	var frente: Vector2 = mapa.heroi.mundo_de(Vector2(canto + Vector2i(tam.x / 2, tam.y)))
	return ao_lado.y < n.position.y and frente.y > n.position.y


func _pe_na_borda_de_baixo() -> void:
	jogo.aplicar_estado(_guardado)
	jogo.relogio_teste = T0
	var erros := []
	var nos := []
	for tipo in ["serraria", "quartel", "torre_arqueiros"]:
		var canto := _primeiro_canto(mapa, tipo)
		var c: Dictionary = jogo.adicionar_construcao(tipo, canto, true)
		var n: Node2D = mapa.colocar_construcao(c)
		nos.append(n)
		var tam: Vector2i = jogo.ficha(tipo).tamanho
		var baixo: Vector2 = (mapa.centro_da_casa(canto + Vector2i(0, tam.y - 1)) + mapa.centro_da_casa(canto + Vector2i(0, tam.y))) / 2.0
		var meio_x: float = (mapa.centro_da_casa(canto).x + mapa.centro_da_casa(canto + Vector2i(tam.x - 1, 0)).x) / 2.0
		if not n.position.is_equal_approx(Vector2(meio_x, baixo.y)) or not _ordem_certa(n, canto, tam):
			erros.append("%s %s" % [tipo, n.position])
	r.checar("pe no meio da borda de baixo da area (serraria, quartel, torre); heroi do lado fica atras e na frente fica na frente",
		erros.is_empty(), str(erros))
	# copia quebrada: o no no centro da area
	var s := _copia("res://construcoes/construcao.gd", [["position = mapa.pe_da_area(canto, ficha.tamanho)",
		"position = mapa.centro_da_area(canto, ficha.tamanho)"]])
	var ok_q := true
	if s != null:
		var c: Dictionary = nos[0].dados
		var q: Sprite2D = CENA_CONSTRUCAO.instantiate()
		q.set_script(s)
		q.configurar(c, jogo.ficha(c.tipo), mapa)
		ok_q = _ordem_certa(q, Vector2i(c.casa[0], c.casa[1]), jogo.ficha(c.tipo).tamanho)
		q.free()
	r.checar("copia quebrada (no no centro da area): o heroi do lado ficaria na frente, o teste REPROVA",
		s != null and not ok_q)
	for n in nos:
		_tirar(n)


func _segurar_e_soltar() -> void:
	jogo.aplicar_estado(_guardado)
	jogo.relogio_teste = T0
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	var mov: Node2D = mapa.movedor
	var erros := []
	for tipo in ["serraria", "torre_arqueiros"]:
		for passo in [Vector2.ZERO, Vector2(3, 2), Vector2(-3, -2)]:
			var canto := _primeiro_canto(mapa, tipo)
			var c: Dictionary = jogo.adicionar_construcao(tipo, canto, true)
			var n: Node2D = mapa.colocar_construcao(c)
			var pos_antes := n.position
			var tela := Vector2(640, 360)
			mov.alvo = n
			mov._dedo = 0
			mov._inicio_tela = tela
			mov._levantar()
			mov._arrastar(tela + passo)
			mov._soltar()
			if Vector2i(c.casa[0], c.casa[1]) != canto or not n.position.is_equal_approx(pos_antes):
				erros.append("%s %s: %s -> %s" % [tipo, passo, canto, c.casa])
			_tirar(n)
	r.checar("segurar e soltar parado (ou mexendo menos de meia casa): a construcao fica na mesma casa e no mesmo ponto",
		erros.is_empty(), str(erros))
	# copia quebrada: a casa do pe (e nao o canto) ao soltar
	var s := _copia("res://construir/movedor.gd", [["canto = mapa.canto_pelo_pe(pos_mundo, tam)", "canto = mapa.casa_da_posicao(pos_mundo)"]])
	var igual := true
	if s != null:
		var canto := _primeiro_canto(mapa, "serraria")
		var c: Dictionary = jogo.adicionar_construcao("serraria", canto, true)
		var n: Node2D = mapa.colocar_construcao(c)
		var m2: Node2D = s.new()
		m2.configurar(mapa)
		m2.alvo = n
		m2.movendo = true
		m2._levar_para(n.position)
		igual = m2.canto == canto
		m2.free()
		_tirar(n)
	r.checar("copia quebrada (canto pela casa do pe): soltar parado mudaria a casa, o teste REPROVA", s != null and not igual)


## Topo e base (y na tela) da area do castelo nivel 2 com a camera de verdade da base b.
func _area_na_tela(b: Node) -> Vector2:
	var cam: Camera2D = b.camera
	var tela: Vector2 = b.get_viewport().get_visible_rect().size
	var olho := cam.get_screen_center_position()
	var k0 := Vector2i(b.inicio_area(), b.inicio_area())
	var meia: float = (b.centro_da_casa(k0 + Vector2i(0, 1)).y - b.centro_da_casa(k0).y) / 2.0
	var cima: float = b.centro_da_casa(k0).y - meia
	var baixo: float = b.centro_da_casa(Vector2i(b.fim_area(), b.fim_area())).y + meia
	return Vector2((cima - olho.y) * cam.zoom.y + tela.y / 2.0, (baixo - olho.y) * cam.zoom.y + tela.y / 2.0)


## Abre a base (com o script s, ou o de verdade), sobe para a torre e mede a area na tela
## ((-1, -1) se o zoom nao for 1).
func _medir_torre(s: GDScript) -> Vector2:
	jogo.mudar_modo_camera("chao")
	var b: Node = load("res://base/base.tscn").instantiate()
	if s != null:
		b.set_script(s)
	r.root.add_child(b)
	await r.process_frame
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	await r.process_frame
	var y := _area_na_tela(b)
	var z: Vector2 = b.camera.zoom
	_fechar_base(b)
	return y if z == Vector2.ONE else Vector2(-1, -1)


func _camera_da_torre() -> void:
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	r.root.size = Vector2i(TELA)
	r.root.content_scale_size = Vector2i(TELA)
	jogo.aplicar_estado(_guardado)
	jogo.relogio_teste = T0
	_castelo(2)
	var y: Vector2 = await _medir_torre(null)
	r.checar("camera da torre (tela 1280x720 de verdade, zoom 1): a area do castelo nivel 2 fica inteira entre y 48 e 720 (de %.0f a %.0f)" % [y.x, y.y],
		y.x >= 48.0 and y.y <= 720.0)
	var s := _copia("res://base/mapa_base.gd", [["camera.recomecar(_meio_do_castelo())", "camera.recomecar(castelo.position)"]])
	var yq := Vector2(48, 720)
	if s != null:
		yq = await _medir_torre(s)
	r.checar("copia quebrada no codigo do jogo (camera no pe do castelo): a area sairia da tela (de %.0f a %.0f), o teste REPROVA" % [yq.x, yq.y],
		s != null and (yq.x < 48.0 or yq.y > 720.0))
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	_castelo(1)
	jogo.mudar_modo_camera("chao")
	mapa._aplicar_modo(jogo.modo_camera)
	await r.process_frame


func _previa_no_mesmo_ponto() -> void:
	jogo.aplicar_estado(_guardado)
	jogo.relogio_teste = T0
	jogo.recursos = {"ouro": 99999, "madeira": 99999, "pedra": 99999, "comida": 0}
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	var pos: Node2D = mapa.posicionador
	var erros := []
	for tipo in ["serraria", "quartel", "torre_arqueiros"]:
		var canto := _primeiro_canto(mapa, tipo)
		pos.comecar(tipo)
		pos.mover_para(canto)
		var p: Vector2 = pos._previa.position
		var tex: Texture2D = pos._previa.texture
		var off: Vector2 = pos._previa.offset
		pos.cancelar()
		var c: Dictionary = jogo.adicionar_construcao(tipo, canto, true)
		var n: Node2D = mapa.colocar_construcao(c)
		if not n.position.is_equal_approx(p) or n.texture != tex or n.offset != off:
			erros.append("%s previa %s pronta %s" % [tipo, p, n.position])
		_tirar(n)
	r.checar("previa no mesmo ponto, com o mesmo desenho e o mesmo pe da construcao pronta (serraria, quartel, torre)",
		erros.is_empty(), str(erros))
	var s := _copia("res://construir/posicionador.gd", [["_previa.position = mapa.pe_da_area(canto, ficha.tamanho)",
		"_previa.position = mapa.centro_da_area(canto, ficha.tamanho)"]])
	r.checar("copia quebrada (previa no centro da area): o ponto seria outro, o teste REPROVA", s != null
		and not mapa.centro_da_area(Vector2i(30, 25), Vector2i(3, 3)).is_equal_approx(mapa.pe_da_area(Vector2i(30, 25), Vector2i(3, 3))))


# ---------------------------------------------------------------- desenho pela hora

## Castelo 4 em obra (termina em T0 + 100), quartel 3 em obra (termina em T0 + 50), serraria
## e torre prontas. Devolve os ids [castelo, torre_comando, quartel, serraria].
func _base_estagios() -> Array:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var cast: Dictionary = jogo.castelo()
	cast["nivel"] = 4
	cast.fim_obra = T0 + 100
	var q: Dictionary = jogo.adicionar_construcao("quartel", Vector2i(25, 25), true)
	q["nivel"] = 3
	q.fim_obra = T0 + 50
	var s: Dictionary = jogo.adicionar_construcao("serraria", Vector2i(33, 25), true)
	jogo.adicionar_construcao("torre_arqueiros", Vector2i(37, 37), true)
	var tc := -1
	for c in jogo.construcoes:
		if c.tipo == "torre_comando":
			tc = int(c.id_unico)
	return [int(cast.id_unico), tc, int(q.id_unico), int(s.id_unico)]


func _estagios(b: Node, ids: Array) -> Array:
	var e := []
	for id in ids:
		var n := _no(b, id)
		var f: DadosConstrucao = n.ficha
		e.append(f.texturas_estagio.find(n.texture) + 1)
	return e


## Barra e icone em cima do desenho de agora.
func _barra_no_topo(n: Node2D) -> bool:
	var img: Image = n.texture.get_image()
	var topo: float = -n.ficha.ponto_apoio.y + img.get_used_rect().position.y
	return is_equal_approx(n.topo, topo) and is_equal_approx(n.icone_cheia.position.y, topo - n.FOLGA_ICONE - 8.0) \
		and is_equal_approx(n.barra.position.y, topo - n.barra.FOLGA_ACIMA - n.barra.ALTURA)


func _desenho_pela_hora() -> void:
	var ids := _base_estagios()
	var b := await _abrir_base()
	var e1 := _estagios(b, ids)
	var loja = b.hud.loja
	loja.atualizar()
	var loja1: Texture2D = loja._artes["serraria"].texture
	r.checar("durante a obra do castelo 4 e do quartel 3: vale o nivel de antes (castelo, torre de comando e serraria no 3; quartel no 2)",
		e1 == [3, 3, 2, 3] and loja1 == jogo.ficha("serraria").texturas_estagio[2], str(e1))
	var castelo: Node2D = _no(b, ids[0])
	var topo_antes: float = castelo.topo
	jogo.relogio_teste = T0 + 101
	jogo.segundo_passou.emit()
	var e2 := _estagios(b, ids)
	loja.atualizar()
	b.posicionador.comecar("fazenda")
	var previa: Texture2D = b.posicionador._previa.texture
	b.posicionador.cancelar()
	r.checar("obra terminou: castelo 4 com quartel 3 mostra o quartel no desenho 3 e o resto no 4 (loja e previa tambem)",
		e2 == [4, 4, 3, 4] and loja._artes["serraria"].texture == jogo.ficha("serraria").texturas_estagio[3]
		and previa == jogo.ficha("fazenda").texturas_estagio[3], str(e2))
	var barras := ids.all(func(id): return _barra_no_topo(_no(b, id)))
	r.checar("barra e icone sobem junto com a altura do desenho novo (castelo: topo %.0f -> %.0f)" % [topo_antes, castelo.topo],
		barras and not is_equal_approx(topo_antes, castelo.topo))
	# copia quebrada: o desenho lido so quando o no e criado
	jogo.relogio_teste = T0
	var s := _copia("res://construcoes/construcao.gd", [["\t_trocar_desenho()\n\tvar pronta", "\tvar pronta"]])
	var muda := true
	if s != null:
		var c: Dictionary = jogo.construcao_por_id(ids[3])
		var q: Sprite2D = CENA_CONSTRUCAO.instantiate()
		q.set_script(s)
		q.configurar(c, jogo.ficha(c.tipo), b)
		jogo.relogio_teste = T0 + 101
		q._atualizar()
		muda = q.texture == jogo.ficha("serraria").texturas_estagio[3]
		q.free()
	r.checar("copia quebrada (desenho lido so ao criar o no): ficaria no 3, o teste REPROVA", s != null and not muda)
	_fechar_base(b)
	jogo.relogio_teste = T0


func _tempo_passa_fechado() -> void:
	var ids := _base_estagios()
	jogo.cena_atual = "base"
	save.salvar()
	jogo.novo_jogo()
	jogo.relogio_teste = T0 + 500  # o jogo ficou fechado e a obra terminou
	save.carregar()
	var b := await _abrir_base()
	var e := _estagios(b, ids)
	_fechar_base(b)
	r.checar("a obra terminou com o jogo fechado: ao abrir, castelo 4 e quartel 3 ja com o desenho novo",
		e == [4, 4, 3, 4], str(e))
	jogo.relogio_teste = T0


# ---------------------------------------------------------------- espaco

func _espaco_do_nivel_1() -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var oc := {}
	for c in _fixas():
		for k in mapa.casas_da_area(Vector2i(c.casa[0], c.casa[1]), jogo.ficha(c.tipo).tamanho):
			oc[k] = true
	var livres := 0
	var agua := []
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var k := Vector2i(x, y)
			if mapa.chao_bloqueia(k):
				agua.append(k)
			elif Reorganizar._chao(mapa, {}, k) == Reorganizar.CONSTROI and not oc.has(k):
				livres += 1
	r.checar("castelo nivel 1: 133 casas livres e 6 de lagoa (x 25 a 27, y 37 e 38)", livres == 133
		and agua.size() == 6 and agua.all(func(k): return k.x >= 25 and k.x <= 27 and k.y >= 37), "%d %s" % [livres, agua])
	var lista := _fixas() + [_c(9, "quartel", QUARTEL_NIVEL_1)]
	var tipos := ["serraria", "fazenda", "pedreira", "mina_de_ouro"]
	for i in OUTRAS_NIVEL_1.size():
		lista.append(_c(10 + i, tipos[i % 4], OUTRAS_NIVEL_1[i]))
	var prob := _problemas(lista)
	var plano := Reorganizar.planejar(mapa, lista)
	r.checar("castelo nivel 1: o quartel com o patio e mais 10 construcoes 3x3 cabem (11 lugares 3x3, o patio em cima do caminho)",
		prob.is_empty() and plano.is_empty(), "%s %s" % [prob, plano])
	var s := _copia("res://base/reorganizar_base.gd", [["\t\treturn SO_PATIO\n", "\t\treturn NADA\n"]])
	var pq: Dictionary = s.planejar(mapa, lista) if s != null else {}
	r.checar("copia quebrada (patio nao pode no caminho): nao caberiam as 10, o teste REPROVA", s != null and not pq.is_empty())


func _um_de_cada_por_nivel() -> void:
	var erros := {}
	for n in [1, 2, 3, 4]:
		jogo.novo_jogo()
		jogo.relogio_teste = T0
		_castelo(n)
		var lista := _fixas(n)
		var meio: Vector2i = mapa.CANTO_CASTELO + Vector2i(-4, -4)
		for i in TIPOS.size():
			var extra := {"nivel": mini(n, 3)} if TIPOS[i] == "quartel" else {}
			lista.append(_c(10 + i, TIPOS[i], meio, extra))
		var plano := Reorganizar.planejar(mapa, lista)
		var final := _com_plano(lista, plano)
		var guardadas := final.filter(func(c): return c.get("guardada", false))
		var prob := _problemas(final)
		if not guardadas.is_empty() or not prob.is_empty():
			erros[n] = [guardadas.size(), prob]
	r.checar("castelo nivel 1, 2, 3 e 4: cabe uma de cada (quartel com o patio do nivel dele, 4x4 no 3) sem nada guardado",
		erros.is_empty(), str(erros))
	# copia quebrada: o lugar novo sem conferir o patio do proprio quartel
	jogo.novo_jogo()
	_castelo(3)
	var s := _copia("res://base/reorganizar_base.gd", [["\tfor k in mapa.casas_patio(tipo, canto, nivel):\n\t\tvar ch := _chao(mapa, chao, k)\n\t\tif ch == NADA or ch == SO_CORPO or ocupadas.has(k) or patios.has(k):\n\t\t\treturn false\n", ""]])
	var pq := []
	if s != null:
		# o quartel com o corpo num lugar bom e o patio 4x4 em cima da torre de comando
		var l := _fixas(3) + [_c(9, "quartel", mapa.CASA_TORRE_COMANDO + Vector2i(-1, -5), {"nivel": 3})]
		for i in TIPOS.size():
			if TIPOS[i] != "quartel":
				l.append(_c(10 + i, TIPOS[i], Vector2i(mapa.CENTRO_BASE + 2, mapa.CENTRO_BASE + 3)))
		pq = _problemas(_com_plano(l, s.planejar(mapa, l)))
	r.checar("copia quebrada (sem conferir o patio do quartel): o patio cairia em cima de algo, o teste REPROVA",
		s != null and not pq.is_empty(), str(pq))
	jogo.relogio_teste = T0


# ---------------------------------------------------------------- correcoes do qa (C2)

## Quartel que precisa sair (uma torre fixa no canto de baixo/direita do corpo) com o primeiro
## encaixe livre, mas com arvore ou pedra no patio. Devolve a lista ([] se nao achou).
func _quartel_com_natureza_no_encaixe() -> Array:
	var Reorg := preload("res://base/reorganizar_base.gd")
	var tq: Vector2i = jogo.ficha("quartel").tamanho
	var oc := {}
	for k in mapa.casas_da_area(mapa.CANTO_CASTELO, Vector2i(4, 4)) + [mapa.CASA_TORRE_COMANDO]:
		oc[k] = true
	for y in range(mapa.inicio_area() + 1, mapa.fim_area()):
		for x in range(mapa.inicio_area() + 1, mapa.fim_area()):
			var de := Vector2i(x, y)
			var e := de - Vector2i(1, 0)  # o primeiro encaixe depois do canto de antes
			var bloq := de + tq - Vector2i.ONE
			if oc.has(bloq) or not mapa.dentro_da_area(bloq) or not Reorg.serve(mapa, "quartel", tq, 1, e, oc, {}):
				continue
			var com_natureza := false
			for k in mapa.casas_patio("quartel", e, 1):
				var o = mapa.ocupacao.get(k)
				com_natureza = com_natureza or (o != null and o.get_meta("nome", "") in mapa.NATUREZA)
			if com_natureza:
				return [{"id_unico": 1, "tipo": "castelo", "casa": [mapa.CANTO_CASTELO.x, mapa.CANTO_CASTELO.y], "nivel": 3},
					{"id_unico": 2, "tipo": "torre_comando", "casa": [mapa.CASA_TORRE_COMANDO.x, mapa.CASA_TORRE_COMANDO.y]},
					{"id_unico": 3, "tipo": "torre_comando", "casa": [bloq.x, bloq.y]},
					{"id_unico": 10, "tipo": "quartel", "casa": [de.x, de.y], "fim_obra": T0 - 1, "ultima_coleta": T0 - 1}]
	return []


## true se o patio do quartel 10 (com o plano) tem arvore ou pedra.
func _natureza_no_patio(lista: Array, plano: Dictionary) -> bool:
	var q: Dictionary = lista[3]
	var c := Vector2i(q.casa[0], q.casa[1])
	if plano.has(10) and plano[10].has("casa"):
		c = Vector2i(plano[10].casa[0], plano[10].casa[1])
	for k in mapa.casas_patio("quartel", c, 1):
		var o = mapa.ocupacao.get(k)
		if o != null and o.get_meta("nome", "") in mapa.NATUREZA:
			return true
	return false


func _patio_sem_natureza() -> void:
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	_castelo(3)
	var lista := _quartel_com_natureza_no_encaixe()
	var Reorg := preload("res://base/reorganizar_base.gd")
	var plano: Dictionary = Reorg.planejar(mapa, lista) if not lista.is_empty() else {}
	r.checar("quartel que muda de lugar nao vai para o encaixe com arvore no patio (achei o caso: teste valido)",
		not lista.is_empty() and plano.has(10) and plano[10].has("casa") and not _natureza_no_patio(lista, plano), str(plano))
	var s := _copia("res://base/reorganizar_base.gd", [["			chao_novo[k] = SO_CORPO\n", "			pass\n"]])
	var pq: Dictionary = s.planejar(mapa, lista) if s != null and not lista.is_empty() else {}
	r.checar("copia quebrada (lugar novo sem olhar a natureza no patio, como no C2): o patio cairia na arvore, o teste REPROVA",
		s != null and _natureza_no_patio(lista, pq), str(pq))
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais


## Save v9 do qa: semente_rua 777, castelo 2, quartel 2 em (28, 35) (o patio 3x3 pega a pedra
## de (29, 40)).
func _save_v9_quartel_777() -> Dictionary:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var d: Dictionary = jogo.exportar_estado()
	for c in d.construcoes:
		if c.tipo == "castelo":
			c.casa = [mapa.CANTO_CASTELO_ANTIGO.x, mapa.CANTO_CASTELO_ANTIGO.y]
			c["nivel"] = 2
	d.construcoes.append(_c(100, "quartel", Vector2i(28, 35), {"nivel": 2}))
	d.semente_rua = "777"
	d.cena_atual = "base"
	d.erase("limpar_patios")
	d.versao = 9
	return d


## Natureza no patio dos quarteis (casas do patio no nivel de cada um) na base b.
func _natureza_nos_patios(b: Node) -> Array:
	var lista := []
	for c in jogo.construcoes:
		if c.tipo == "quartel" and not jogo.esta_guardada(c):
			for k in b.casas_patio("quartel", Vector2i(c.casa[0], c.casa[1]), b.nivel_do_patio(c)):
				var o = b.ocupacao.get(k)
				if o != null and o.get_meta("nome", "") in b.NATUREZA:
					lista.append(k)
	return lista


func _patio_na_conversao() -> void:
	var d := _save_v9_quartel_777()
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	_gravar(d)
	r.checar("QA C2: save v9 convertido fica marcado para limpar os patios", save.carregar() and jogo.limpar_patios)
	for vez in [1, 2]:
		var b := await _abrir_base()
		var q: Dictionary = jogo.quartel()
		var disco = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
		r.checar("QA C2: semente 777, castelo 2, quartel 2 em (28, 35), %d.a abertura: sem quartel sem patio, sem aviso, sem natureza no patio, a pedra de (29, 40) limpa e salva" % vez,
			b.quarteis_sem_patio().is_empty() and not b.aviso_patio.visible and _natureza_nos_patios(b).is_empty()
			and Vector2i(q.casa[0], q.casa[1]) == Vector2i(28, 35) and [29, 40] in jogo.removidos
			and not jogo.limpar_patios and disco is Dictionary and disco.get("limpar_patios") == false
			and [29.0, 40.0] in disco.get("removidos", []),
			"%s %s %s" % [b.quarteis_sem_patio(), _natureza_nos_patios(b), q.casa])
		_fechar_base(b)
		save.carregar()
	# fora da conversao a regra antiga continua: natureza no patio de um quartel que fica avisa
	var bq := await _abrir_base()
	r.checar("QA C2: sem ser conversao nao limpa (limpar_patios fica false e nada muda)", not bq.limpou_patios)
	_fechar_base(bq)
	# copia quebrada: a natureza sai so de baixo do corpo
	_gravar(d)
	save.carregar()
	var s := _copia("res://base/mapa_base.gd", [["\t\tif Jogo.limpar_patios:\n\t\t\t_limpar_patios()\n", ""]])
	var sp: Array = []
	if s != null:
		var b2: Node = load("res://base/base.tscn").instantiate()
		b2.set_script(s)
		r.root.add_child(b2)
		await r.process_frame
		sp = b2.quarteis_sem_patio()
		_fechar_base(b2)
	r.checar("QA C2: copia quebrada (a natureza so sai de baixo do corpo): o quartel ficaria sem patio, o teste REPROVA",
		s != null and not sp.is_empty(), str(sp))
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	jogo.relogio_teste = T0


## Os controles visiveis do HUD (filhos da Raiz) que cruzam o aviso de reorganizada.
func _cruza_o_aviso(b: Node) -> Array:
	var raiz: Control = b.hud.get_node("Raiz")
	var a: Rect2 = b.aviso_reorganizada.get_global_rect().grow(-0.5)
	var lista := []
	for c in raiz.get_children():
		if c is Control and c != b.aviso_reorganizada and c.visible and c.get_global_rect().intersects(a):
			lista.append(c.name)
	return lista


func _aviso_reorganizada() -> void:
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	for tam in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		r.root.size = tam
		r.root.content_scale_size = Vector2i(TELA)
		DirAccess.remove_absolute(save.caminho_antes_reorganizar())
		_gravar(_base_v9())
		save.carregar()
		var b := await _abrir_base()
		var av: Label = b.aviso_reorganizada
		b.aviso_patio.show()  # os outros avisos a mostra, para ver se cruzam
		b.hud.get_node("Raiz/Aviso").show()
		await r.process_frame
		var tela := Rect2(Vector2.ZERO, b.get_viewport().get_visible_rect().size)
		r.checar("QA C2: base reorganizada (tela %dx%d): o aviso aparece, inteiro na tela, sem cruzar a barra nem outro aviso %s" % [tam.x, tam.y, str(_cruza_o_aviso(b)) if av else ""],
			b.reorganizou and av != null and av.visible and av.text == b.TEXTO_AVISO_REORGANIZADA
			and tela.encloses(av.get_global_rect()) and _cruza_o_aviso(b).is_empty())
		r.checar("QA C2: a base grava antes de o jogador ver: no disco fica \"falta avisar\"",
			_disco().get("avisar_reorganizada") == true)
		_fechar_base(b)
		# fechou antes de o aviso aparecer inteiro: na proxima abertura ele aparece
		save.carregar()
		b = await _abrir_base()
		r.checar("QA C2: fechou antes de ver o aviso (tela %dx%d): ao abrir de novo ele aparece (nada muda de lugar)" % [tam.x, tam.y],
			not b.reorganizou and b.aviso_reorganizada != null and b.aviso_reorganizada.visible)
		b._tween_aviso.custom_step(b.TEMPO_AVISO_REORGANIZADA + 1.0)  # o aviso apareceu inteiro
		save.salvar()  # a gravacao agrupada
		r.checar("QA C2: depois de aparecer inteiro o aviso some e a marca apaga (no Jogo e no disco)",
			not b.aviso_reorganizada.visible and not jogo.avisar_reorganizada and _disco().get("avisar_reorganizada") == false)
		_fechar_base(b)
		save.carregar()
		b = await _abrir_base()
		r.checar("QA C2: abertura seguinte (tela %dx%d): nada mudou, nenhum aviso" % [tam.x, tam.y],
			not b.reorganizou and b.aviso_reorganizada == null)
		_fechar_base(b)
		# copia quebrada: aviso toda vez que abre
		var s := _copia("res://base/mapa_base.gd", [["\tif Jogo.avisar_reorganizada:\n\t\t_mostrar_aviso_reorganizada()", "\tif true:\n\t\t_mostrar_aviso_reorganizada()"]])
		var com_aviso := false
		if s != null:
			var b2: Node = load("res://base/base.tscn").instantiate()
			b2.set_script(s)
			r.root.add_child(b2)
			await r.process_frame
			com_aviso = b2.aviso_reorganizada != null
			_fechar_base(b2)
		r.checar("QA C2: copia quebrada (aviso a cada abertura): apareceria sem nada mudar, o teste REPROVA", s != null and com_aviso)
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	jogo.relogio_teste = T0


func _disco() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	return d if d is Dictionary else {}


## Os cuidados do qa com o save antigo: rua primeiro, so a natureza muda, jogo novo, limpar
## a frente do quartel e o texto da melhoria.
func _cuidados_do_save_antigo() -> void:
	# save v9 aberto primeiro na rua: regravado como v10, a marca continua ate a base abrir
	var d := _save_v9_quartel_777()
	d.cena_atual = "rua"
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	_gravar(d)
	save.carregar()
	save.salvar()  # a rua grava como v10
	var disco := _disco()
	r.checar("QA C2: save v9 aberto na rua: regravado como v10 com a marca \"falta limpar o patio\"",
		int(disco.get("versao", 0)) == save.VERSAO and disco.get("limpar_patios") == true)
	save.carregar()
	jogo.cena_atual = "base"
	var madeira: int = jogo.recursos.madeira
	var pedra: int = jogo.recursos.pedra
	var grav: int = save.gravacoes
	var b := await _abrir_base()
	disco = _disco()
	r.checar("QA C2: depois, na base: o patio fica limpo e salvo, sem dar madeira nem pedra",
		_natureza_nos_patios(b).is_empty() and [29.0, 40.0] in disco.get("removidos", [])
		and disco.get("limpar_patios") == false and jogo.recursos.madeira == madeira and jogo.recursos.pedra == pedra)
	r.checar("QA C2: so a natureza saiu (nada mudou de lugar): faz a copia do save e grava uma vez, sem aviso",
		not b.reorganizou and FileAccess.file_exists(save.caminho_antes_reorganizar()) and save.gravacoes - grav == 1
		and b.aviso_reorganizada == null)
	_fechar_base(b)
	# copia quebrada: sem a copia quando so a natureza sai
	_gravar(_save_v9_quartel_777())
	save.carregar()
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	var s := _copia("res://base/mapa_base.gd", [["\t\t\t\t\tSave.copiar_antes_de_reorganizar()  # so a natureza muda: a copia tambem\n", "\t\t\t\t\tpass\n"]])
	var copiou := true
	if s != null:
		var b2: Node = load("res://base/base.tscn").instantiate()
		b2.set_script(s)
		r.root.add_child(b2)
		await r.process_frame
		copiou = FileAccess.file_exists(save.caminho_antes_reorganizar())
		_fechar_base(b2)
	r.checar("QA C2: copia quebrada (sem a copia quando so a natureza sai): o teste REPROVA", s != null and not copiou)
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	# jogo novo: nada de aviso nem de limpeza
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	jogo.cena_atual = "base"
	b = await _abrir_base()
	r.checar("QA C2: jogo novo: sem aviso de reorganizada e sem limpar nada",
		b.aviso_reorganizada == null and not b.limpou_patios and not jogo.avisar_reorganizada)
	_fechar_base(b)
	# limpar a pedra da frente do quartel apaga o aviso na hora; o texto da melhoria
	jogo.construcoes = _fixas(2) + [_c(100, "quartel", Vector2i(28, 35), {"nivel": 2})]
	jogo.removidos = []
	b = await _abrir_base()
	var p = b.ocupacao.get(Vector2i(29, 40))
	r.checar("QA C2: quartel v10 (sem conversao) com a pedra de (29, 40) no patio: o aviso de mover aparece (teste valido)",
		p != null and p.get_meta("nome", "") == "Pedra" and b.aviso_patio.visible)
	b.limpar(p)
	r.checar("QA C2: limpar a pedra da frente do quartel: o aviso some na hora", not b.aviso_patio.visible)
	_fechar_base(b)
	# copia quebrada: limpar sem atualizar o aviso
	jogo.removidos = []
	var sl := _copia("res://base/mapa_base.gd", [["\tatualizar_aviso_patio()  # a pedra ou arvore da frente do quartel: o aviso some na hora\n", ""]])
	var ficou := false
	if sl != null:
		var b3: Node = load("res://base/base.tscn").instantiate()
		b3.set_script(sl)
		r.root.add_child(b3)
		await r.process_frame
		b3.limpar(b3.ocupacao.get(Vector2i(29, 40)))
		ficou = b3.aviso_patio.visible
		_fechar_base(b3)
	r.checar("QA C2: copia quebrada (limpar sem atualizar o aviso): o aviso ficaria, o teste REPROVA", sl != null and ficou)
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	jogo.relogio_teste = T0


## Caminhos dos desenhos de uma ficha que nao seguem a regra (4, _estagio{i+1}.png, pasta do tipo;
## a torre de comando usa a da torre de arqueiros).
func _erros_texturas(tipo: String, f: DadosConstrucao) -> Array:
	var pasta := "torre_arqueiros" if tipo == "torre_comando" else tipo
	var erros := []
	if f.texturas_estagio.size() != 4:
		erros.append("%s: %d desenhos" % [tipo, f.texturas_estagio.size()])
	for i in f.texturas_estagio.size():
		var t: Texture2D = f.texturas_estagio[i]
		var p := t.resource_path if t != null else ""
		if p != "res://assets/construcoes/topdown/%s/%s_estagio%d.png" % [pasta, pasta, i + 1]:
			erros.append("%s[%d] = %s" % [tipo, i, p])
	return erros


## Desenho da previa de um posicionador (script s) para comecar(tipo) ou comecar_guardada(id).
func _previa_de(s: GDScript, tipo: String, id := -1) -> Texture2D:
	var p: Node2D = s.new()
	mapa.add_child(p)
	p.configurar(mapa)
	if id >= 0:
		p.comecar_guardada(id)
	else:
		p.comecar(tipo)
	var t: Texture2D = p._previa.texture
	mapa.remove_child(p)
	p.free()
	return t


## Desenho do cartao da loja (script s) do tipo.
func _cartao_de(s: GDScript, tipo: String) -> Texture2D:
	var l: Control = s.new()
	r.root.add_child(l)
	l.atualizar()
	var t: Texture2D = l._artes[tipo].texture
	r.root.remove_child(l)
	l.free()
	return t


func _regras_do_desenho() -> void:
	var erros := []
	for tipo in ["castelo", "torre_comando", "quartel", "serraria", "fazenda", "pedreira", "mina_de_ouro", "torre_arqueiros"]:
		erros += _erros_texturas(tipo, jogo.ficha(tipo))
	r.checar("QA C2: os 4 desenhos de cada ficha terminam em _estagio1..4.png e vem da pasta certa (torre de comando: a da torre de arqueiros)",
		erros.is_empty(), str(erros))
	var trocada: DadosConstrucao = jogo.ficha("quartel").duplicate()
	var lista := trocada.texturas_estagio.duplicate()
	lista.reverse()
	trocada.texturas_estagio = lista
	var torre: DadosConstrucao = jogo.ficha("torre_comando").duplicate()
	torre.texturas_estagio = jogo.ficha("castelo").texturas_estagio.duplicate()
	r.checar("QA C2: copia quebrada (desenhos fora de ordem e torre de comando com a pasta do castelo): o teste REPROVA",
		_erros_texturas("quartel", trocada).size() == 4 and _erros_texturas("torre_comando", torre).size() == 4)
	var pos_s: GDScript = load("res://construir/posicionador.gd")
	var loja_s: GDScript = load("res://construir/loja.gd")
	var fq: DadosConstrucao = jogo.ficha("quartel")
	jogo.recursos = {"ouro": 99999, "madeira": 99999, "pedra": 99999, "comida": 0}
	# quartel novo com o castelo 3: desenho 1
	jogo.construcoes = _fixas(3)
	r.checar("QA C2: quartel novo com o castelo 3: desenho 1 na loja e na previa",
		_cartao_de(loja_s, "quartel") == fq.texturas_estagio[0] and _previa_de(pos_s, "quartel") == fq.texturas_estagio[0])
	var pq := _copia("res://construir/posicionador.gd", [["Jogo.estagio_desenho(Jogo.construcao_por_id(id), t)", "Jogo.nivel_castelo()"]])
	var lq := _copia("res://construir/loja.gd", [["Jogo.estagio_desenho(g[0] if n > 0 else {}, tipo))", "Jogo.nivel_castelo())"]])
	r.checar("QA C2: copia quebrada (quartel novo pelo nivel do castelo): loja e previa mostrariam o desenho 3, o teste REPROVA",
		pq != null and lq != null and _cartao_de(lq, "quartel") == fq.texturas_estagio[2] and _previa_de(pq, "quartel") == fq.texturas_estagio[2])
	# quartel guardado nivel 2 e 3: o desenho do nivel dele
	var pg := _copia("res://construir/posicionador.gd", [["Jogo.estagio_desenho(Jogo.construcao_por_id(id), t)", "Jogo.estagio_desenho({}, t)"]])
	var lg := _copia("res://construir/loja.gd", [["Jogo.estagio_desenho(g[0] if n > 0 else {}, tipo))", "Jogo.estagio_desenho({}, tipo))"]])
	for n in [2, 3]:
		jogo.construcoes = _fixas(1) + [_c(10, "quartel", Vector2i(24, 24), {"nivel": n, "guardada": true, "guardada_em": T0 - 5})]
		r.checar("QA C2: quartel guardado nivel %d: desenho %d na previa e no cartao da loja" % [n, n],
			_previa_de(pos_s, "quartel", 10) == fq.texturas_estagio[n - 1] and _cartao_de(loja_s, "quartel") == fq.texturas_estagio[n - 1])
		r.checar("QA C2: copia quebrada (guardado sem o nivel dele) nivel %d: previa e loja mostrariam o desenho 1, o teste REPROVA" % n,
			pg != null and lg != null and _previa_de(pg, "quartel", 10) == fq.texturas_estagio[0] and _cartao_de(lg, "quartel") == fq.texturas_estagio[0])
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais


# ---------------------------------------------------------------- aviso de base reorganizada (lote 2)

## Abre a base com o script s (copia), ou a de verdade se s for null.
func _abrir_com(s: GDScript) -> Node:
	var b: Node = load("res://base/base.tscn").instantiate()
	if s != null:
		b.set_script(s)
	r.root.add_child(b)
	await r.process_frame
	return b


## Um canto de quartel nivel 3 (castelo 3) que serve e tem arvore ou pedra nas casas do patio
## 4x4 que o patio do nivel 1 nao usa. Vector2i(-1, -1) se nao achou.
func _canto_quartel_3_com_natureza() -> Vector2i:
	var Reorg := preload("res://base/reorganizar_base.gd")
	var tq: Vector2i = jogo.ficha("quartel").tamanho
	var oc := {}
	for k in mapa.casas_da_area(mapa.CANTO_CASTELO, Vector2i(4, 4)) + [mapa.CASA_TORRE_COMANDO]:
		oc[k] = true
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var e := Vector2i(x, y)
			if not Reorg.serve(mapa, "quartel", tq, 3, e, oc, {}):
				continue
			var p1: Array = mapa.casas_patio("quartel", e, 1)
			for k in mapa.casas_patio("quartel", e, 3):
				var o = mapa.ocupacao.get(k)
				if not k in p1 and o != null and o.get_meta("nome", "") in mapa.NATUREZA:
					return e
	return Vector2i(-1, -1)


func _patio_4x4_na_conversao() -> void:
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	_castelo(3)
	var e := _canto_quartel_3_com_natureza()
	var d := _save_v9_quartel_777()
	for c in d.construcoes:
		if c.tipo == "castelo":
			c.nivel = 3
		elif c.tipo == "quartel":
			c.casa = [e.x, e.y]
			c.nivel = 3
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	_gravar(d)
	save.carregar()
	var b := await _abrir_base()
	var q: Dictionary = jogo.quartel()
	r.checar("lote 2: quartel 3 com arvore ou pedra no patio 4x4 (%d, %d): na conversao o patio 4x4 sai limpo, o quartel fica, sem aviso" % [e.x, e.y],
		e.x >= 0 and Vector2i(q.casa[0], q.casa[1]) == e and _natureza_nos_patios(b).is_empty()
		and b.quarteis_sem_patio().is_empty() and not b.aviso_patio.visible, str(_natureza_nos_patios(b)))
	_fechar_base(b)
	_gravar(d)
	save.carregar()
	var s := _copia("res://base/mapa_base.gd", [["		for k in casas_patio(c.tipo, Vector2i(c.casa[0], c.casa[1]), nivel_do_patio(c)):\n			var obj = ocupacao.get(k)\n			if obj and obj.get_meta(\"nome\", \"\") in NATUREZA:\n				if not tirou",
		"		for k in casas_patio(c.tipo, Vector2i(c.casa[0], c.casa[1]), 1):\n			var obj = ocupacao.get(k)\n			if obj and obj.get_meta(\"nome\", \"\") in NATUREZA:\n				if not tirou"]])
	var sp: Array = []
	if s != null:
		var b2 := await _abrir_com(s)
		sp = b2.quarteis_sem_patio()
		_fechar_base(b2)
	r.checar("lote 2: copia quebrada (limpa so o patio do nivel 1): o quartel 3 ficaria sem patio, o teste REPROVA", s != null and not sp.is_empty())
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	jogo.relogio_teste = T0


func _texto_com_construcao_no_patio() -> void:
	var q := _c(100, "quartel", Vector2i(28, 35), {"nivel": 2})
	var patio: Array = mapa.casas_patio("quartel", Vector2i(28, 35), 2)
	var k: Vector2i = patio[0] if patio[0] != Vector2i(29, 40) else patio[1]
	jogo.removidos = []
	jogo.construcoes = _fixas(2) + [q]
	var b := await _abrir_base()
	r.checar("lote 2: so a pedra no patio: o aviso do topo diz \"Limpe a frente do quartel ou mova-o\"",
		b.aviso_patio.visible and b.aviso_patio.text == "Limpe a frente do quartel ou mova-o", b.aviso_patio.text)
	# um bloqueio que nao e natureza na casa do patio (ao abrir, a reorganizacao tiraria
	# uma construcao de verdade de cima do patio)
	var bloco := Sprite2D.new()
	bloco.set_meta("nome", "Torre")
	bloco.set_meta("casa", k)
	b.objetos.add_child(bloco)
	b.ocupacao[k] = bloco
	b.atualizar_aviso_patio()
	r.checar("lote 2: algo que nao e natureza no patio (em %s): o aviso do topo e a melhoria dizem para mover o quartel" % str(k),
		b.aviso_patio.visible and b.aviso_patio.text == b.TEXTO_AVISO_PATIO
		and b.motivo_patio_melhoria_quartel() == b.MOTIVO_MOVER_QUARTEL, b.aviso_patio.text)
	b.ocupacao.erase(k)
	_fechar_base(b)
	var s := _copia("res://base/mapa_base.gd", [["so_natureza = so_natureza and bloqueio_do_patio(n.ficha.id", "so_natureza = so_natureza or bloqueio_do_patio(n.ficha.id"]])
	var txt := ""
	if s != null:
		var b2 := await _abrir_com(s)
		var bl := Sprite2D.new()
		bl.set_meta("nome", "Torre")
		b2.objetos.add_child(bl)
		b2.ocupacao[k] = bl
		b2.atualizar_aviso_patio()
		txt = b2.aviso_patio.text
		b2.ocupacao.erase(k)
		_fechar_base(b2)
	r.checar("lote 2: copia quebrada (qualquer bloqueio vira \"limpe\"): diria para limpar uma construcao, o teste REPROVA",
		s != null and txt == "Limpe a frente do quartel ou mova-o", txt)
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais


## Save v9 do nivel 1 cheio (o quartel e as 10 do qa) e mais uma serraria em cima da primeira:
## a conversao so guarda (ninguem muda de lugar).
func _save_v9_so_guarda() -> Dictionary:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var d: Dictionary = jogo.exportar_estado()
	for c in d.construcoes:
		if c.tipo == "castelo":
			c.casa = [mapa.CANTO_CASTELO_ANTIGO.x, mapa.CANTO_CASTELO_ANTIGO.y]
	d.construcoes.append(_c(9, "quartel", QUARTEL_NIVEL_1))
	var tipos := ["serraria", "fazenda", "pedreira", "mina_de_ouro"]
	for i in OUTRAS_NIVEL_1.size():
		d.construcoes.append(_c(10 + i, tipos[i % 4], OUTRAS_NIVEL_1[i]))
	d.construcoes.append(_c(30, "serraria", OUTRAS_NIVEL_1[0]))
	d.cena_atual = "base"
	d.erase("limpar_patios")
	d.versao = 9
	return d


func _aviso_quando_so_guarda() -> void:
	var d := _save_v9_so_guarda()
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	_gravar(d)
	save.carregar()
	var antes := {}
	for c in jogo.construcoes:
		antes[int(c.id_unico)] = c.casa.duplicate()
	var b := await _abrir_base()
	var mudou := 0
	for c in jogo.construcoes:
		if not jogo.esta_guardada(c) and c.casa != antes[int(c.id_unico)]:
			mudou += 1
	var g: int = jogo.guardadas().size()
	r.checar("lote 2: a conversao so guardou (%d guardada, %d mudou de lugar): o aviso aparece e a marca fica no disco" % [g, mudou],
		g == 1 and mudou == 0 and b.aviso_reorganizada != null and b.aviso_reorganizada.visible
		and _disco().get("avisar_reorganizada") == true)
	_fechar_base(b)
	_gravar(d)
	save.carregar()
	var s := _copia("res://base/mapa_base.gd", [["			Jogo.avisar_reorganizada = true  # grava na mesma gravacao do fim do _ready",
		"			Jogo.avisar_reorganizada = plano.values().any(func(p): return p.has(\"casa\"))"]])
	var com := true
	if s != null:
		var b2 := await _abrir_com(s)
		com = b2.aviso_reorganizada != null
		_fechar_base(b2)
	r.checar("lote 2: copia quebrada (aviso so quando muda de lugar): nao avisaria, o teste REPROVA", s != null and not com)
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	jogo.relogio_teste = T0


## Com a loja ou o painel do quartel aberto o aviso some e o tempo dele para: a marca so
## apaga depois de ele aparecer inteiro. E os dois avisos ficam no meio da tela.
func _aviso_so_depois_de_visto() -> void:
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	var s := _copia("res://base/mapa_base.gd", [["			_tween_aviso.pause()", "			pass"]])
	var c_old := _copia("res://base/mapa_base.gd", [["	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)\n	l.offset_top = y\n	l.offset_bottom = y + ALTURA_AVISO",
		"	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)\n	l.position.y = y"]])
	for tam in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		r.root.size = tam
		r.root.content_scale_size = Vector2i(TELA)
		for painel in ["loja", "painel_quartel"]:
			jogo.aplicar_estado(_guardado)
			jogo.construcoes = _originais
			jogo.avisar_reorganizada = true
			var b := await _abrir_base()
			var av: Label = b.aviso_reorganizada
			b.hud.get(painel).abrir()
			for i in 5:
				await r.process_frame
			r.checar("lote 2: %s aberto (tela %dx%d): o aviso some, o tempo dele para e a marca fica" % [painel, tam.x, tam.y],
				not av.visible and not b._tween_aviso.is_running() and jogo.avisar_reorganizada)
			b.hud.get(painel).fechar()
			await r.process_frame
			r.checar("lote 2: %s fechado (tela %dx%d): o aviso volta e o tempo continua" % [painel, tam.x, tam.y],
				av.visible and b._tween_aviso.is_running() and jogo.avisar_reorganizada)
			b._tween_aviso.custom_step(b.TEMPO_AVISO_REORGANIZADA + 1.0)
			save.salvar()
			r.checar("lote 2: depois de visto inteiro (%s, tela %dx%d): a marca apaga e fica gravada" % [painel, tam.x, tam.y],
				not jogo.avisar_reorganizada and _disco().get("avisar_reorganizada") == false)
			_fechar_base(b)
		# os dois avisos no meio da tela
		jogo.aplicar_estado(_guardado)
		jogo.construcoes = _originais
		jogo.avisar_reorganizada = true
		var bc := await _abrir_base()
		bc.aviso_patio.show()
		await r.process_frame
		var meio: float = bc.get_viewport().get_visible_rect().size.x / 2.0
		var dx_r: float = bc.aviso_reorganizada.get_global_rect().get_center().x - meio
		var dx_p: float = bc.aviso_patio.get_global_rect().get_center().x - meio
		r.checar("lote 2: tela %dx%d: os avisos de reorganizada e do patio ficam no meio (%.0f e %.0f px do meio)" % [tam.x, tam.y, dx_r, dx_p],
			absf(dx_r) <= 1.0 and absf(dx_p) <= 1.0
			and bc.aviso_reorganizada.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER
			and bc.aviso_patio.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER)
		_fechar_base(bc)
		# copias quebradas
		var corre := false
		if s != null:
			jogo.avisar_reorganizada = true
			var b2 := await _abrir_com(s)
			b2.hud.loja.abrir()
			await r.process_frame
			corre = b2._tween_aviso.is_running()
			b2.hud.loja.fechar()
			_fechar_base(b2)
		r.checar("lote 2: copia quebrada (o tempo corre com a loja aberta): o teste REPROVA (tela %dx%d)" % [tam.x, tam.y], s != null and corre)
		var torto := 0.0
		if c_old != null:
			jogo.avisar_reorganizada = true
			var b3 := await _abrir_com(c_old)
			await r.process_frame
			torto = b3.aviso_reorganizada.get_global_rect().get_center().x - b3.get_viewport().get_visible_rect().size.x / 2.0
			_fechar_base(b3)
		r.checar("lote 2: copia quebrada (o jeito de antes): o aviso ficaria %.0f px fora do meio, o teste REPROVA (tela %dx%d)" % [torto, tam.x, tam.y],
			c_old != null and absf(torto) > 1.0)
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	jogo.avisar_reorganizada = false
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais


## Aviso visto e o jogo fechado logo depois, sem ninguem chamar salvar(): a marca apagada
## precisa ir para o disco (o aviso marca a mudanca, e o Save grava ao fechar).
func _aviso_grava_ao_fechar() -> void:
	var resultados := []
	for s in [null, _copia("res://base/mapa_base.gd", [["	Jogo.avisar_reorganizada = false\n	Jogo.marcar_mudanca()", "	Jogo.avisar_reorganizada = false"]])]:
		jogo.aplicar_estado(_guardado)
		jogo.construcoes = _originais
		jogo.avisar_reorganizada = true
		var b := await _abrir_com(s)
		save.salvar()
		var limpo: bool = not save.tem_mudanca() and _disco().get("avisar_reorganizada") == true
		b._tween_aviso.custom_step(b.TEMPO_AVISO_REORGANIZADA + 1.0)
		var sujo: bool = save.tem_mudanca()
		save.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		resultados.append([limpo, sujo, _disco().get("avisar_reorganizada")])
		_fechar_base(b)
	var certo: Array = resultados[0]
	r.checar("lote 3: aviso visto sem salvar(): fica uma mudanca para gravar (teste valido: antes o disco tinha a marca)",
		certo[0] and certo[1])
	r.checar("lote 3: aviso visto e o jogo fechado (WM_CLOSE_REQUEST): o disco fica com a marca apagada", certo[2] == false)
	var q: Array = resultados[1]
	r.checar("lote 3: copia quebrada (sem marcar a mudanca): o disco ficaria com a marca, o teste REPROVA",
		q[0] and not q[1] and q[2] == true)
	jogo.avisar_reorganizada = false
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	save.salvar()


## Fora da janela (ou app pausado) o tempo do aviso para e a marca fica; ao voltar, o tempo
## continua de onde parou.
func _aviso_fora_de_foco() -> void:
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	jogo.avisar_reorganizada = true
	var b := await _abrir_base()
	var t: Tween = b._tween_aviso
	b.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var parou_em := t.get_total_elapsed_time()
	for i in 10:
		await r.process_frame
	r.checar("lote 3: fora da janela (10 quadros): o aviso continua na tela, o tempo nao andou e a marca fica",
		b.aviso_reorganizada.visible and not t.is_running() and jogo.avisar_reorganizada
		and is_equal_approx(t.get_total_elapsed_time(), parou_em), "parou %.2f, agora %.2f" % [parou_em, t.get_total_elapsed_time()])
	b.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await r.process_frame
	await r.process_frame
	var depois := t.get_total_elapsed_time()
	r.checar("lote 3: ao voltar, o tempo continua de onde parou (%.2f -> %.2f s)" % [parou_em, depois],
		t.is_running() and depois > parou_em and depois < parou_em + 0.5 and jogo.avisar_reorganizada)
	for par in [[Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_IN, "trocar de janela"],
			[Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_RESUMED, "app pausado"]]:
		b.notification(par[0])
		var antes := t.get_total_elapsed_time()
		for i in 10:
			await r.process_frame
		var parado: bool = not t.is_running() and is_equal_approx(t.get_total_elapsed_time(), antes)
		b.notification(par[1])
		await r.process_frame
		r.checar("lote 3: %s: o tempo para e volta a correr" % par[2], parado and t.is_running())
	# com a loja aberta e o foco voltando, o tempo continua parado (o jogador nao ve o aviso)
	b.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	b.hud.loja.abrir()
	await r.process_frame
	b.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await r.process_frame
	r.checar("lote 3: foco volta com a loja aberta: o aviso continua escondido e parado", not t.is_running() and not b.aviso_reorganizada.visible)
	b.hud.loja.fechar()
	await r.process_frame
	r.checar("lote 3: fecha a loja: o aviso volta e o tempo corre", t.is_running() and b.aviso_reorganizada.visible)
	_fechar_base(b)
	# copias quebradas
	var sem_pausa := _copia("res://base/mapa_base.gd", [["		if pode and not _sem_foco:", "		if pode:"]])
	var corre := false
	if sem_pausa != null:
		jogo.avisar_reorganizada = true
		var b2 := await _abrir_com(sem_pausa)
		b2.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		await r.process_frame
		corre = b2._tween_aviso.is_running()
		_fechar_base(b2)
	r.checar("lote 3: copia quebrada (o tempo corre fora da janela): o teste REPROVA", sem_pausa != null and corre)
	var sem_volta := _copia("res://base/mapa_base.gd", [["		_sem_foco = false\n", ""]])
	var preso := false
	if sem_volta != null:
		jogo.avisar_reorganizada = true
		var b3 := await _abrir_com(sem_volta)
		b3.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		b3.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await r.process_frame
		preso = not b3._tween_aviso.is_running()
		_fechar_base(b3)
	r.checar("lote 3: copia quebrada (nao continua ao voltar): o aviso ficaria parado para sempre, o teste REPROVA", sem_volta != null and preso)
	# a base abre com a janela ja sem foco (PC): o tempo so anda depois do FOCUS_IN
	var sem_foco_func := "func _janela_sem_foco() -> bool:\n"
	var abre_sem_foco := _copia("res://base/mapa_base.gd", [[sem_foco_func, sem_foco_func + "\treturn true\n"]])
	var parado := false
	var anda_depois := false
	if abre_sem_foco != null:
		jogo.avisar_reorganizada = true
		var b4 := await _abrir_com(abre_sem_foco)
		var t4: Tween = b4._tween_aviso
		var e0 := t4.get_total_elapsed_time()
		for i in 10:
			await r.process_frame
		parado = not t4.is_running() and is_equal_approx(t4.get_total_elapsed_time(), e0) and jogo.avisar_reorganizada \
			and b4.aviso_reorganizada.visible
		b4.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await r.process_frame
		await r.process_frame
		anda_depois = t4.is_running() and t4.get_total_elapsed_time() > e0
		_fechar_base(b4)
	r.checar("lote 3: a base abre com a janela sem foco: o aviso aparece, o tempo nao anda e a marca fica ate o FOCUS_IN",
		abre_sem_foco != null and parado)
	r.checar("lote 3: chegou o FOCUS_IN: o tempo do aviso comeca a andar", abre_sem_foco != null and anda_depois)
	# copia quebrada: sem a leitura do foco ao mostrar o aviso (com a janela sem foco)
	var sem_leitura := _copia("res://base/mapa_base.gd", [[sem_foco_func, sem_foco_func + "\treturn true\n"],
		["	_sem_foco = _janela_sem_foco()  # abriu ja fora da janela (Alt+Tab no Carregando)\n", ""]])
	var gasta := false
	if sem_leitura != null:
		jogo.avisar_reorganizada = true
		var b5 := await _abrir_com(sem_leitura)
		var e5: float = b5._tween_aviso.get_total_elapsed_time()
		for i in 10:
			await r.process_frame
		gasta = b5._tween_aviso.get_total_elapsed_time() > e5
		_fechar_base(b5)
	r.checar("lote 3: copia quebrada (sem ler o foco ao abrir): o tempo andaria sem o jogador ver, o teste REPROVA",
		sem_leitura != null and gasta)
	# a regra do foco ao abrir (funcao pura): [celular, sem janela, tem foco, comeca parado]
	var tabela := [[false, false, true, false], [false, false, false, true], [true, false, false, false],
		[false, true, false, false], [false, true, true, false]]
	var MapaBase: GDScript = load("res://base/mapa_base.gd")
	var erros := tabela.filter(func(l): return MapaBase.sem_foco_ao_abrir(l[0], l[1], l[2]) != l[3])
	r.checar("lote 3: foco ao abrir: PC com foco = anda, PC sem foco = parado, celular sem foco = anda, sem janela = anda",
		erros.is_empty(), str(erros))
	var regra_quebrada := _copia("res://base/mapa_base.gd", [["	if celular or sem_janela:\n		return false\n	return not tem_foco", "	return not tem_foco"]])
	var erros_q := []
	if regra_quebrada != null:
		erros_q = tabela.filter(func(l): return regra_quebrada.sem_foco_ao_abrir(l[0], l[1], l[2]) != l[3])
	r.checar("lote 3: copia quebrada (le o foco tambem no celular e sem janela): a tabela erra, o teste REPROVA",
		regra_quebrada != null and not erros_q.is_empty(), str(erros_q))
	jogo.avisar_reorganizada = false
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais


# ---------------------------------------------------------------- tempo

func _tempo_97_empilhadas() -> void:
	# abre 3 vezes (cada uma do zero, com tudo empilhado) e fica com o menor tempo
	var menor := INF
	var total := 0
	var guardadas := 0
	var prob := []
	var uma_gravacao := true
	for vez in 3:
		jogo.novo_jogo()
		jogo.relogio_teste = T0
		_castelo(3)
		var a := Vector2i(mapa.CENTRO_BASE + 2, mapa.CENTRO_BASE + 3)
		var q: Dictionary = jogo.adicionar_construcao("quartel", a, true)
		q["nivel"] = 3
		var tipos := ["serraria", "pedreira", "mina_de_ouro", "fazenda", "torre_arqueiros"]
		for i in 94:
			jogo.adicionar_construcao(tipos[i % tipos.size()], a, true)
		total = jogo.construcoes.size()
		jogo.cena_atual = "base"
		save.salvar()
		DirAccess.remove_absolute(save.caminho_antes_reorganizar())
		var grav: int = save.gravacoes
		var t := Time.get_ticks_usec()
		var b: Node = load("res://base/base.tscn").instantiate()
		r.root.add_child(b)
		menor = minf(menor, (Time.get_ticks_usec() - t) / 1000.0)
		await r.process_frame
		guardadas = jogo.construcoes.filter(func(c): return jogo.esta_guardada(c)).size()
		prob = _problemas(jogo.construcoes)
		uma_gravacao = uma_gravacao and save.gravacoes - grav == 1 and jogo.construcoes.size() == 97
		_fechar_base(b)
		DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	r.checar("abrir a base com %d construcoes empilhadas (castelo 3), menor de 3 aberturas: %.0f ms (teto 800), %d guardadas, nada em cima de nada, uma gravacao" % [total, menor, guardadas],
		total == 97 and menor < 800.0 and prob.is_empty() and uma_gravacao, str(prob.slice(0, 3)))
