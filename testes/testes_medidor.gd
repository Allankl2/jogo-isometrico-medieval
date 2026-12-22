extends RefCounted
## Testes do lote M0 do mapa novo: medidor de lag e passeio automatico (pasta medidor/).
## - contas do medidor (percentis e engasgos);
## - resumo da rua: mesma semente = mesmo resumo (o celular grava o dele no registro e o
##   relatorio compara com RESUMO_RUA_2027, pedido do QA);
## - registro: cabecalho, linhas e gravacao em blocos (nunca uma escrita por quadro);
## - passeio: percurso fixo e o heroi andando ele inteiro na rua de verdade;
## - so no APK de teste (pedido do QA): marca e pasta so no export "Android medidor", o
##   Telas so liga o medidor com a marca e nada do jogo aponta para medidor/.
## Cada um com copia quebrada que reprova. Chamado por rodar_testes.gd com a rua aberta.

const Estatistica := preload("res://medidor/estatistica.gd")
const ResumoMapa := preload("res://medidor/resumo_mapa.gd")
const Passeio := preload("res://medidor/passeio.gd")
const Medidor := preload("res://medidor/medidor.gd")
const PASTA_TESTE := "user://medidor_teste"
const ACELERAR := 8.0     ## o passeio roda 8x mais rapido no teste (Engine.time_scale)
const ESPERA_MAXIMA := 60.0  ## s de relogio para o passeio terminar no teste

var r
var jogo: Node
var rua: Node2D


func rodar(executor, j: Node, m: Node2D) -> void:
	r = executor
	jogo = j
	rua = m
	_contas()
	_resumo()
	await _registro()
	await _limite_do_registro()
	await _guarda_os_mais_novos()
	await _tela_do_nome()
	_rota()
	await _passeio_de_verdade()
	await _so_no_apk_de_teste()


func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if not de in fonte:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


# ---------------------------------------------------------------- contas

## 100 quadros: 90 de 10 ms, 6 de 20, 3 de 40 e 1 de 60.
func _lista() -> Array:
	var l := []
	for i in 90:
		l.append(10.0)
	for i in 6:
		l.append(20.0)
	for i in 3:
		l.append(40.0)
	l.append(60.0)
	l.shuffle()
	return l


func _contas_certas(res: Dictionary) -> bool:
	return res.quadros == 100 and res.p50 == 10.0 and res.p95 == 20.0 and res.p99 == 40.0 and res.pior == 60.0 \
		and res.acima_meta == 10 and res.engasgos == 4 and res.engasgos_fortes == 1


func _contas() -> void:
	var res: Dictionary = Estatistica.resumo(_lista())
	r.checar("medidor: percentis (comum 10, 95% 20, 99% 40, pior 60 ms) e engasgos (4 acima de 33 ms, 1 acima de 50)",
		_contas_certas(res), str(res))
	r.checar("medidor: lista vazia nao quebra", Estatistica.resumo([]).quadros == 0)
	var s := _copia("res://medidor/estatistica.gd", "		if q > ENGASGO_MS:", "		if q > ENGASGO_FORTE_MS:")
	r.checar("copia quebrada (engasgo contado so acima de 50 ms): o teste das contas REPROVA",
		s != null and not _contas_certas(s.resumo(_lista())))


# ---------------------------------------------------------------- resumo da rua

func _resumo() -> void:
	var a := ResumoMapa.resumo(rua)
	var b := ResumoMapa.resumo(rua)
	r.checar("resumo da rua (semente %d): igual nas duas contas e igual ao gravado em RESUMO_RUA_2027 (o celular tem que dar o mesmo)" % rua.semente,
		a == b and a == ResumoMapa.RESUMO_RUA_2027 and a.length() == 16, "%s / %s" % [a, ResumoMapa.RESUMO_RUA_2027])
	var s := _copia("res://medidor/resumo_mapa.gd", "			objetos.append(\"%s@%d,%d\" % [n.get_meta(\"nome\"), c.x, c.y])",
		"			objetos.append(\"%s@%d,%d#%d\" % [n.get_meta(\"nome\"), c.x, c.y, n.get_instance_id()])")
	r.checar("copia quebrada (resumo depende do no na memoria, nao do mapa): o teste do resumo REPROVA",
		s != null and s.resumo(rua) != ResumoMapa.RESUMO_RUA_2027)


# ---------------------------------------------------------------- registro

func _cenario_registro(script: GDScript) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(PASTA_TESTE)
	for arq in DirAccess.get_files_at(PASTA_TESTE):
		DirAccess.remove_absolute(PASTA_TESTE.path_join(arq))
	var m: CanvasLayer = script.new()
	m.name = "MedidorTeste"
	m.pasta = PASTA_TESTE
	m.gerar_mundos = script == Medidor  # so na primeira rodada (a copia nao precisa)
	r.root.add_child(m)
	for i in 140:
		await r.process_frame
	var blocos: int = m.blocos_gravados
	var linhas: int = m.linhas_gravadas
	var painel: String = m.painel.text
	var botao_ok: bool = m.botao.visible and m.botao.size.y >= m.ALTURA_BOTAO
	var caminho: String = m.caminho_registro
	r.root.remove_child(m)  # sair da arvore grava o que sobrou
	m.free()
	var texto := FileAccess.get_file_as_string(caminho)
	return {"blocos": blocos, "linhas": linhas, "texto": texto, "painel": painel, "botao": botao_ok,
		"linhas_no_arquivo": texto.count("\n")}


func _registro() -> void:
	var c: Dictionary = await _cenario_registro(Medidor)
	var t: String = c.texto
	r.checar("registro: cabecalho (versao e aparelho), colunas e uma linha por quadro, com a cena, a semente, o resumo da rua e os dois mundos de prova (M1)",
		t.begins_with("# jogo ") and "aparelho" in t and Medidor.CABECALHO in t and c.linhas_no_arquivo >= 130
		and "cena:rua" in t and "semente:2027" in t and ("resumo:" + ResumoMapa.RESUMO_RUA_2027) in t
		and (":%s:" % ResumoMapa.RESUMO_MUNDO_2027_3X3) in t and (":%s:" % ResumoMapa.RESUMO_MUNDO_2027_12X12_MAR) in t,
		"%d linhas" % c.linhas_no_arquivo)
	r.checar("registro: grava em blocos de %d linhas (nao escreve no arquivo a cada quadro)" % Medidor.LINHAS_POR_BLOCO,
		c.linhas >= Medidor.LINHAS_POR_BLOCO and c.blocos >= 1 and c.blocos <= 2, "blocos %d, linhas %d" % [c.blocos, c.linhas])
	r.checar("painel do medidor mostra FPS e tempo do quadro; o botao Passeio aparece na rua com 80 px",
		c.painel.begins_with("FPS ") and "quadro" in c.painel and c.botao, c.painel)
	var s := _copia("res://medidor/medidor.gd", "const LINHAS_POR_BLOCO := 120", "const LINHAS_POR_BLOCO := 1")
	var q: Dictionary = await _cenario_registro(s) if s else {}
	r.checar("copia quebrada (escreve no arquivo a cada quadro): o teste dos blocos REPROVA",
		s != null and q.blocos > 2, str(q.get("blocos")))
	for arq in DirAccess.get_files_at(PASTA_TESTE):
		DirAccess.remove_absolute(PASTA_TESTE.path_join(arq))
	DirAccess.remove_absolute(PASTA_TESTE)


# ---------------------------------------------------------------- limite do registro

func _limpar_pasta() -> void:
	DirAccess.make_dir_recursive_absolute(PASTA_TESTE)
	for arq in DirAccess.get_files_at(PASTA_TESTE):
		DirAccess.remove_absolute(PASTA_TESTE.path_join(arq))


## Medidor de teste rodando "quadros" quadros com o limite dado (0 = o normal).
func _rodar_medidor(script: GDScript, quadros: int, limite := 0) -> Dictionary:
	var m: CanvasLayer = script.new()
	m.name = "MedidorTeste"
	m.pasta = PASTA_TESTE
	if limite > 0:
		m.limite_bytes = limite
	m.gerar_mundos = false
	r.root.add_child(m)
	for i in quadros:
		await r.process_frame
	var c := {"no_limite": m.no_limite, "caminho": m.caminho_registro, "bytes": m.bytes_gravados}
	r.root.remove_child(m)
	m.free()
	c["tamanho"] = FileAccess.get_file_as_string(c.caminho).to_utf8_buffer().size()
	c["texto"] = FileAccess.get_file_as_string(c.caminho)
	return c


const LIMITE_TESTE := 15000  ## bytes


func _limite_do_registro() -> void:
	_limpar_pasta()
	# limite de uns 2 blocos e meio (um bloco de 120 linhas tem uns 6 KB)
	var c: Dictionary = await _rodar_medidor(Medidor, 600, LIMITE_TESTE)
	r.checar("registro com limite (%d bytes no teste; 20 MB de verdade): para de gravar, anota \"# limite\" e o arquivo nao passa do limite" % LIMITE_TESTE,
		c.no_limite and "# limite" in c.texto and c.tamanho <= LIMITE_TESTE + 100 and c.tamanho > LIMITE_TESTE / 3,
		"%d bytes" % c.tamanho)
	r.checar("o limite de verdade e 20 MB por registro e ficam 5 registros",
		Medidor.LIMITE_BYTES == 20 * 1024 * 1024 and Medidor.REGISTROS_GUARDADOS == 5)
	var s := _copia("res://medidor/medidor.gd", "	if bytes_gravados + bloco.size() > limite_bytes:", "	if false:")
	_limpar_pasta()
	var q: Dictionary = await _rodar_medidor(s, 600, LIMITE_TESTE) if s else {}
	r.checar("copia quebrada (sem o limite): o teste do limite REPROVA",
		s != null and not q.no_limite and q.tamanho > LIMITE_TESTE + 100, str(q.get("tamanho")))
	_limpar_pasta()


## 7 registros velhos (e um arquivo que nao e registro) na pasta: ao abrir, ficam so os 4
## mais novos + o novo; o outro arquivo fica.
func _cenario_guardar(script: GDScript) -> Dictionary:
	_limpar_pasta()
	var velhos := []
	for i in 7:
		var nome := "lag_2026010%d_120000_000.csv" % (i + 1)
		velhos.append(nome)
		var f := FileAccess.open(PASTA_TESTE.path_join(nome), FileAccess.WRITE)
		f.store_string("velho\n")
		f.close()
	var outro := FileAccess.open(PASTA_TESTE.path_join("anotacao.txt"), FileAccess.WRITE)
	outro.store_string("nao e registro\n")
	outro.close()
	var c: Dictionary = await _rodar_medidor(script, 3)
	var ficaram := Array(DirAccess.get_files_at(PASTA_TESTE))
	_limpar_pasta()
	return {"ficaram": ficaram, "novo": c.caminho.get_file(), "velhos": velhos}


func _guarda_os_mais_novos() -> void:
	var c: Dictionary = await _cenario_guardar(Medidor)
	var registros: Array = c.ficaram.filter(func(a): return a.begins_with("lag_"))
	var esperado: Array = c.velhos.slice(3)
	esperado.append(c.novo)
	esperado.sort()
	registros.sort()
	r.checar("ao abrir, o medidor guarda so os 5 registros mais novos (4 velhos + o novo) e nao mexe no que nao e registro",
		registros == esperado and "anotacao.txt" in c.ficaram, str(c.ficaram))
	var s := _copia("res://medidor/medidor.gd", "	DirAccess.make_dir_recursive_absolute(pasta)\n	apagar_antigos()\n",
		"	DirAccess.make_dir_recursive_absolute(pasta)\n")
	var q: Dictionary = await _cenario_guardar(s) if s else {}
	r.checar("copia quebrada (nao apaga os antigos): o teste dos 5 registros REPROVA",
		s != null and q.ficaram.filter(func(a): return a.begins_with("lag_")).size() > 5, str(q.get("ficaram")))


# ---------------------------------------------------------------- tela do nome (QA)

## Na tela do nome o "heroi" e uma imagem (TextureRect). O medidor so le o heroi de
## verdade: nenhum erro de script e uma linha por quadro, com a cena "nome" e casa -1.
func _tela_do_nome() -> void:
	var tela: Control = preload("res://personagem/tela_nome.tscn").instantiate()
	tela.navegar = false
	r.root.add_child(tela)
	r.checar("tela do nome: o \"heroi\" dela e uma imagem, e o medidor nao a toma por heroi (na rua, toma o heroi de verdade)",
		tela.heroi is TextureRect and Medidor.heroi_da_cena(tela) == null and Medidor.heroi_da_cena(rua) == rua.heroi)
	_limpar_pasta()
	var m: CanvasLayer = Medidor.new()
	m.name = "MedidorTeste"
	m.pasta = PASTA_TESTE
	m.cena_de_teste = tela
	m.gerar_mundos = false
	r.root.add_child(m)
	for i in 30:
		await r.process_frame
	var caminho: String = m.caminho_registro
	r.root.remove_child(m)
	m.free()
	var texto := FileAccess.get_file_as_string(caminho)
	var linhas_nome := 0
	for linha in texto.split("\n"):
		if ",%s,-1,-1," % tela.name in linha:
			linhas_nome += 1
	r.checar("QA M0: medidor ligado com a tela do nome aberta: sem erro de script e uma linha por quadro no registro (cena da tela do nome, sem casa)",
		linhas_nome >= 25 and ("cena:%s" % tela.name) in texto, "%d linhas da tela do nome (%s)" % [linhas_nome, tela.name])
	_limpar_pasta()
	# copia quebrada: sem a conferencia, a imagem passaria por heroi (e o medidor leria
	# pos_mapa dela: 2 erros por quadro). Testada so na funcao, sem rodar o erro.
	var s := _copia("res://medidor/medidor.gd",
		"	if h is Node2D and is_instance_valid(h) and \"pos_mapa\" in h and h.has_method(\"casa_de\"):",
		"	if h != null and is_instance_valid(h):")
	r.checar("copia quebrada (aceita qualquer \"heroi\"): o teste da tela do nome REPROVA",
		s != null and s.heroi_da_cena(tela) != null)
	r.root.remove_child(tela)
	tela.free()


# ---------------------------------------------------------------- passeio

func _problemas_da_rota(rota: Array) -> Array:
	var p := []
	if rota.size() < 20:
		return ["rota curta"]
	var chegada := Vector2(rua.CASA_CHEGADA_PONTE)
	if rota[0].distance_to(chegada) > 2.0:
		p.append("nao comeca na chegada")
	if rota[-1].distance_to(chegada) > 2.0:
		p.append("nao volta para perto da ponte")
	var maior := 0.0
	var travessias := {16: 0, 32: 0}
	for i in rota.size():
		var c := Vector2i(rota[i].round())
		maior = maxf(maior, rota[i].x)
		if not rua.pode_andar(c):
			p.append("ponto bloqueado %s" % c)
		if c in rua.casas_saida or c in rua.CASAS_PONTE:
			p.append("pisa na ponte ou na saida %s" % c)
		if i > 0:
			for e in travessias:
				if (rota[i - 1].x < e) != (rota[i].x < e):
					travessias[e] += 1
	if maior < rua.TAMANHO - 3:
		p.append("nao chega na outra borda (x %d)" % maior)
	for e in travessias:
		if travessias[e] < Passeio.TRAVESSIAS:
			p.append("poucas travessias na emenda x=%d (%d)" % [e, travessias[e]])
	return p


func _rota() -> void:
	var p := _problemas_da_rota(Passeio.rota_da_rua(rua))
	r.checar("passeio: percurso fixo da chegada da ponte ate a outra borda e de volta, %d travessias em cada emenda (x = 16 e 32), sem pisar na ponte" % Passeio.TRAVESSIAS,
		p.is_empty(), str(p))
	var s := _copia("res://medidor/passeio.gd", "	r.append_array(volta)\n	return r\n",
		"	r.append_array(volta)\n	r.append(Vector2(m.CASA_SAIDA_PONTE))\n	return r\n")
	r.checar("copia quebrada (o passeio termina na saida da ponte e trocaria de cena): o teste da rota REPROVA",
		s != null and not _problemas_da_rota(s.rota_da_rua(rua)).is_empty())


## O passeio de verdade na rua aberta, sem goblins (para o heroi nao desmaiar no meio
## dos testes), com o tempo do jogo 8x mais rapido.
func _passeio_de_verdade() -> void:
	rua.goblins.limpar()
	var ps: Node = Passeio.new()
	ps.name = "PasseioTeste"
	r.root.add_child(ps)
	var fim := [""]
	ps.terminou.connect(func(motivo): fim[0] = motivo)
	ps.comecar(rua)
	Engine.time_scale = ACELERAR
	var inicio := Time.get_ticks_msec()
	var maior_x := 0.0
	while ps.rodando and Time.get_ticks_msec() - inicio < ESPERA_MAXIMA * 1000.0:
		await r.process_frame
		maior_x = maxf(maior_x, rua.heroi.pos_mapa.x)
	Engine.time_scale = 1.0
	var rodando: bool = ps.rodando
	ps.parar()
	var perto: float = rua.heroi.pos_mapa.distance_to(Vector2(rua.CASA_CHEGADA_PONTE))
	r.checar("passeio de verdade: o heroi anda o percurso inteiro sozinho e volta para perto da ponte, sem trocar de cena",
		not rodando and fim[0] == "ok" and ps.presos <= 3 and maior_x >= rua.TAMANHO - 4 and perto <= 2.0
		and r.current_scene == rua and rua.joystick.vetor == Vector2.ZERO,
		"fim %s, presos %d, x max %.1f, longe da chegada %.1f, %.0f s de jogo" % [fim[0], ps.presos, maior_x, perto, ps.tempo])
	print("    (passeio: %.0f s de jogo, %d pontos, %d pulados)" % [ps.tempo, ps.rota.size(), ps.presos])
	r.root.remove_child(ps)
	ps.free()


# ---------------------------------------------------------------- so no APK de teste

## name -> {features, exclude} de cada export em export_presets.cfg.
func _presets(texto: String) -> Dictionary:
	var lista := {}
	var atual := ""
	for linha in texto.split("\n"):
		if linha.begins_with("[preset.") and not "options" in linha:
			atual = ""
		elif linha.begins_with("name="):
			atual = linha.trim_prefix("name=").trim_prefix("\"").trim_suffix("\"")
			lista[atual] = {"features": "", "exclude": ""}
		elif atual != "" and linha.begins_with("custom_features="):
			lista[atual].features = linha
		elif atual != "" and linha.begins_with("exclude_filter="):
			lista[atual].exclude = linha
	return lista


func _problemas_presets(texto: String) -> Array:
	var p := []
	var lista := _presets(texto)
	if not lista.has("Android") or not lista.has("Android medidor"):
		return ["falta export: %s" % lista.keys()]
	if "medidor" in lista["Android"].features:
		p.append("o export normal tem a marca medidor")
	if not "medidor/*" in lista["Android"].exclude:
		p.append("o export normal leva a pasta medidor/")
	if not "\"medidor\"" in lista["Android medidor"].features:
		p.append("o export de teste sem a marca medidor")
	if "medidor/*" in lista["Android medidor"].exclude:
		p.append("o export de teste sem a pasta medidor/")
	return p


func _arquivos_do_jogo(pasta: String, saida: Dictionary) -> void:
	for sub in DirAccess.get_directories_at(pasta):
		var c := pasta.path_join(sub)
		if c in ["res://testes", "res://medidor", "res://assets/_preview", "res://.godot", "res://builds"]:
			continue
		_arquivos_do_jogo(c, saida)
	for arq in DirAccess.get_files_at(pasta):
		if arq.get_extension() in ["gd", "tscn", "tres", "godot"]:
			saida[pasta.path_join(arq)] = FileAccess.get_file_as_string(pasta.path_join(arq))


## Arquivos do jogo (fora de testes/ e medidor/) que apontam para a pasta medidor/. So o
## Telas pode, e so na linha do CAMINHO_MEDIDOR.
func _quem_aponta_medidor(arquivos: Dictionary) -> Array:
	var achados := []
	for c in arquivos:
		for linha in String(arquivos[c]).split("\n"):
			if linha.strip_edges().begins_with("#") or not "res://medidor/" in linha:
				continue
			if c == "res://autoload/telas.gd" and linha.begins_with("const CAMINHO_MEDIDOR :="):
				continue
			achados.append(c)
			break
	return achados


func _so_no_apk_de_teste() -> void:
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	var p := _problemas_presets(presets)
	r.checar("QA M0: so o export \"Android medidor\" tem a marca medidor e leva a pasta medidor/; o normal tira a pasta",
		p.is_empty(), str(p))
	var normal_com_marca := presets.replace("custom_features=\"\"", "custom_features=\"medidor\"")
	r.checar("copia quebrada (o export normal ganha a marca medidor): o teste dos exports REPROVA",
		normal_com_marca != presets and not _problemas_presets(normal_com_marca).is_empty())
	var normal_com_pasta := presets.replace(", medidor/*\"", "\"")
	r.checar("copia quebrada (o export normal leva a pasta medidor/): o teste dos exports REPROVA",
		normal_com_pasta != presets and not _problemas_presets(normal_com_pasta).is_empty())
	# o Telas so liga com a marca: no PC (sem a marca) nada liga
	var telas: Node = r.root.get_node("Telas")
	var caixa := Node.new()
	r.root.add_child(caixa)
	var ligou = telas.ligar_medidor(caixa)
	await r.process_frame
	r.checar("QA M0: sem a marca medidor (jogo normal, PC) o Telas nao liga o medidor e ele nao existe na arvore",
		ligou == null and caixa.get_child_count() == 0 and r.root.get_node_or_null("Medidor") == null)
	var s := _copia("res://autoload/telas.gd", "	if not OS.has_feature(MARCA_MEDIDOR) or not ResourceLoader.exists(CAMINHO_MEDIDOR):",
		"	if not ResourceLoader.exists(CAMINHO_MEDIDOR):")
	var quebrado = s.new() if s else null
	var ligou_quebrado = quebrado.ligar_medidor(caixa) if quebrado else null
	await r.process_frame
	r.checar("copia quebrada do Telas (liga o medidor sem olhar a marca): o teste do gancho REPROVA",
		ligou_quebrado != null and caixa.get_child_count() == 1)
	var lixo: String = ligou_quebrado.caminho_registro if ligou_quebrado else ""
	r.root.remove_child(caixa)
	caixa.free()
	if lixo != "":
		DirAccess.remove_absolute(lixo)  # o registro que a copia quebrada abriu
	if quebrado:
		quebrado.free()
	# nada do jogo aponta para medidor/ (o passeio e o registro so abrem pelo medidor)
	var arquivos := {}
	_arquivos_do_jogo("res://", arquivos)
	var achados := _quem_aponta_medidor(arquivos)
	r.checar("QA M0: nada do jogo aponta para medidor/ (so o Telas, pela marca); %d arquivos" % arquivos.size(),
		arquivos.size() > 50 and achados.is_empty(), str(achados))
	var base := arquivos.duplicate()
	base["res://base/mapa_base.gd"] = String(arquivos["res://base/mapa_base.gd"]) \
		+ "\nfunc _passeio() -> void:\n\tadd_child(load(\"res://medidor/passeio.gd\").new())\n"
	r.checar("copia quebrada (a base abre o passeio): o teste REPROVA",
		_quem_aponta_medidor(base) == ["res://base/mapa_base.gd"])
