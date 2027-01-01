extends Node
## Autoload "Save": grava e carrega a partida (estado do Jogo) em user://save.json.
## So cuida do ARQUIVO: quem sabe o que e o estado e o Jogo.
##
## Quando grava (nunca a cada mudanca):
## - na hora, quando alguem chama salvar_agora() (subir/descer da torre, atravessar a
##   ponte; no futuro, construir e voltar da batalha);
## - quando o app vai para segundo plano, fecha ou recebe o "Voltar" do Android;
## - fora disso, no maximo 1 vez a cada INTERVALO_MINIMO segundos e so se algo mudou.
##   A posicao do heroi muda o tempo todo e entra so por aqui.

## Formato do arquivo; suba ao mudar campos e converta o antigo em _converter().
## 1: Etapa 2A. 2: cena atual, saque da saida, vida e posicao do heroi por cena.
## 9: construcao guardada (lote C1). 10: castelo 4x4 em (30, 30) e as areas novas (lote C2).
## 11: mundo grande (lote M5c): semente_mundo, vila {centro, portao, fundada_em} e a marca
## mudar_para_mundo. Com a chave do mundo grande ligada (Jogo.mundo_grande, o jogo desde o
## M5h2); desligada (so nos testes), grava e abre a v10 e recusa a v11 (sem gravar por cima).
## 12: relogio do dia (lote D1): dia, hora_do_dia (0 a 599) e noite_resolvida. A v11 abre no
## dia 1, de manha; valor estranho se conserta (nunca recusa o save por causa do relogio).
## 13: a vila comeca pela fogueira (lote F2): construcao "fogueira" e vila com a fogueira no
## meio (sem castelo). Nada se converte: a v12 abre igual. Sobe para um APK antigo nao abrir a
## vila com fogueira como save invalido (ele diz que e de versao mais nova).
## 14: a mochila e o senhor da floresta (lote L1): inventario {id: quantidade} e senhor {estado,
## desde_dia}. A v13 ganha o machado velho (ela nunca viu o senhor, e sem ele nao ha como juntar
## madeira) e fica sem senhor. Valor estranho nos dois se conserta (nunca recusa o save por eles).
const Direcoes := preload("res://heroi/direcoes.gd")
## Lote M5h1: a vila do save v11 precisa caber no mundo grande (o 26x26 dela dentro do mundo e
## fora do mar) e ter o castelo no lugar do centro; o portao errado se recalcula.
const Fundacao := preload("res://mundo/fundacao.gd")
const MundoGrande := preload("res://mundo/mundo_grande.gd")
const DadosMundo := preload("res://mundo/dados_mundo.gd")
const VERSAO := 10        ## versao gravada com a chave do mundo grande desligada (so nos testes)
const VERSAO_MUNDO := 14  ## versao gravada com a chave ligada (14 desde o lote L1)
## A primeira versao do mundo grande: save abaixo dela e "de antes do mundo" (vai para o mundo e
## ganha a copia de antes, com este numero no nome). Fixa: a v11 nunca e copiada de novo.
const VERSAO_PRIMEIRO_MUNDO := 11
const DIA_MAXIMO := 1_000_000_000  ## dia maior que isso no save e estranho (vira este)
const INTERVALO_MINIMO := 10.0    ## segundos entre gravacoes automaticas

var caminho := "user://save.json"  ## os testes trocam por um arquivo proprio
var gravacoes := 0                 ## quantas vezes gravou desde que abriu (usado nos testes)

## Como foi a ultima leitura: "sem_save" (nao ha arquivo), "ok" (carregou) ou "recusado"
## (arquivo estragado ou invalido). A tela inicial usa para mostrar ou nao o Continuar.
var estado_carga := "sem_save"
## true depois de recusar um arquivo: nada e gravado por cima do save.json ate o jogador
## escolher Novo jogo (apagar_e_recomecar). Assim a base que estava no arquivo nao some.
var bloqueado := false

var _sujo := false
## Lote M5h2: o save aberto era de antes da v11 e a copia de antes do mundo nao saiu (sem
## espaco). A proxima gravacao tenta de novo antes de gravar a v11 por cima; depois de uma
## gravacao, o save.json ja e outro e a copia nao sai mais dele.
var falta_copia_do_mundo := false
var _ultima_gravacao_ms := -1000000


func _ready() -> void:
	carregar()
	Jogo.estado_mudou.connect(_marcar)
	Jogo.relogio_marcou.connect(_marcar)  # lote D1: o relogio do dia tem sinal proprio
	Jogo.segundo_passou.connect(_a_cada_segundo)


func _notification(what: int) -> void:
	# APPLICATION_PAUSED: celular (app para segundo plano). APPLICATION_FOCUS_OUT: o app
	# perdeu o foco (no celular vem antes de pausar; garante a gravacao se o sistema matar
	# o app logo depois). WM_CLOSE_REQUEST: fechar no PC. WM_GO_BACK_REQUEST: botao Voltar
	# do Android, que fecha o jogo por padrao.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT,
			NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		if _sujo:
			salvar()


## true se ha mudanca ainda nao gravada.
func tem_mudanca() -> bool:
	return _sujo


## Versao que o jogo grava e o maior que ele abre: VERSAO_MUNDO com a chave do mundo grande
## ligada, VERSAO com ela desligada.
func versao() -> int:
	return VERSAO_MUNDO if Jogo.mundo_grande else VERSAO


## Grava ja (use depois de mudancas importantes). Devolve false se nao conseguiu.
func salvar_agora() -> bool:
	return salvar()


## Grava o estado do Jogo. Escreve primeiro em .tmp e depois renomeia: se o app for
## cortado no meio da escrita, o save.json anterior continua inteiro. Antes de renomear, rele o
## .tmp: se ele nao ficou inteiro (aparelho sem espaco), apaga o .tmp, avisa e devolve false,
## e o save.json anterior fica como estava.
func salvar() -> bool:
	if bloqueado:
		return false  # arquivo recusado: nao grava por cima ate o Novo jogo
	if falta_copia_do_mundo and copiar_antes_do_mundo():
		falta_copia_do_mundo = false  # saiu agora, antes de a v11 gravar por cima
	var dados: Dictionary = Jogo.exportar_estado()
	dados["versao"] = versao()
	var tmp := caminho.get_basename() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Save: nao consegui abrir %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	var texto := JSON.stringify(dados, "\t")
	f.store_string(texto)
	f.close()
	if FileAccess.get_file_as_bytes(tmp) != texto.to_utf8_buffer():
		push_warning("Save: %s ficou cortado (sem espaco?); o save anterior fica como estava" % tmp)
		DirAccess.remove_absolute(tmp)
		return false
	var pasta := DirAccess.open(caminho.get_base_dir())
	var err := pasta.rename(tmp.get_file(), caminho.get_file()) if pasta else ERR_CANT_OPEN
	if err != OK:
		push_warning("Save: nao consegui renomear %s (%s)" % [tmp, error_string(err)])
		return false
	gravacoes += 1
	estado_carga = "ok"
	_sujo = false
	_ultima_gravacao_ms = Time.get_ticks_msec()
	falta_copia_do_mundo = false  # gravou (com ou sem a copia): o save.json ja e outro
	return true


## Le o arquivo e passa para o Jogo. Arquivo faltando: fica o jogo novo (devolve false).
## Arquivo corrompido ou invalido: guarda uma copia com data e hora no nome
## (caminho_copia_corrompida), comeca um jogo novo na memoria, registra um aviso e BLOQUEIA
## a gravacao (o save.json fica como estava) ate o jogador escolher Novo jogo.
func carregar() -> bool:
	falta_copia_do_mundo = false
	if not FileAccess.file_exists(caminho):
		estado_carga = "sem_save"
		bloqueado = false
		return false
	var texto := FileAccess.get_file_as_string(caminho)
	var json := JSON.new()
	var dados = json.data if json.parse(texto) == OK else null
	var limpo = _validar(dados)
	if limpo == null:
		push_warning("Save: %s corrompido ou invalido; comecando um jogo novo (sem gravar por cima)" % caminho)
		var pasta := DirAccess.open(caminho.get_base_dir())
		if pasta:
			pasta.copy(caminho, caminho_copia_corrompida())
		Jogo.novo_jogo()
		estado_carga = "recusado"
		bloqueado = true
		_sujo = false
		return false
	if Jogo.mundo_grande and int(dados.versao) < VERSAO_PRIMEIRO_MUNDO:
		# save de antes do mundo grande: copia do arquivo como esta, antes de a v11 gravar por cima
		copiar_antes_do_mundo()
		falta_copia_do_mundo = not FileAccess.file_exists(caminho_antes_do_mundo())  # M5h2: tenta de novo ao gravar
	Jogo.aplicar_estado(limpo)
	Jogo.verificar_relogio()
	estado_carga = "ok"
	bloqueado = false
	_sujo = false
	return true


## Nome da copia de um arquivo recusado, com data e hora (um segundo arquivo recusado nao
## apaga a copia do primeiro). Ex.: save.corrompido-2026-12-21_10-30-05.json
func caminho_copia_corrompida() -> String:
	var hora := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var base := "%s.corrompido-%s" % [caminho.get_basename(), hora]
	var nome := base + ".json"
	var n := 2
	while FileAccess.file_exists(nome):
		nome = "%s-%d.json" % [base, n]
		n += 1
	return nome


## Novo jogo: guarda uma copia do save atual em save.anterior.json (por garantia), apaga o
## save.json, libera a gravacao e comeca um jogo novo. Devolve true se comecou (havendo save ou
## nao). Lote M5h1: so apaga se a copia saiu inteira (copiar_anterior); se nao, avisa, nao
## apaga, nao comeca nada e devolve false (o save.json fica como estava).
func apagar_e_recomecar() -> bool:
	var havia := FileAccess.file_exists(caminho)
	if not copiar_anterior():
		push_warning("Save: a copia %s nao saiu inteira (sem espaco?); nada foi apagado" % caminho_anterior())
		return false
	var pasta := DirAccess.open(caminho.get_base_dir())
	if havia and pasta:
		pasta.remove(caminho.get_file())
	bloqueado = false
	estado_carga = "sem_save"
	falta_copia_do_mundo = false
	Jogo.novo_jogo()
	if Jogo.mundo_grande:
		Jogo.comecar_no_mundo()  # lote M5d: no mundo grande, sem vila (o jogador funda)
		Jogo.recursos_do_novo_jogo_no_mundo()  # lote F2: so a comida
		Jogo.comecar_acampamento()  # lote L1: acorda no acampamento do senhor da floresta
	_sujo = false
	return true


## Guarda o save.json em save.anterior.json, inteira (lote M5h1, antes do Novo jogo apagar):
## true se nao ha save, se a copia ja e igual ao save ou se a copia saiu inteira agora.
func copiar_anterior() -> bool:
	if not FileAccess.file_exists(caminho):
		return true
	var destino := caminho_anterior()
	if FileAccess.file_exists(destino) and FileAccess.get_file_as_bytes(destino) == FileAccess.get_file_as_bytes(caminho):
		return true
	return _copiar_inteiro(destino)


## Copia do save de antes da primeira reorganizacao da base (lote C1).
## Um nome por versao do jogo (lote C2): a copia de uma versao nunca e apagada nem regravada
## pela seguinte. A do C1 (v9) se chamava save.antes_reorganizar.json e continua la.
func caminho_antes_reorganizar() -> String:
	return caminho.get_basename() + ".antes_reorganizar_v%d.json" % VERSAO


## Guarda uma copia do save.json como esta no disco antes de a base se reorganizar, so na
## primeira vez: uma copia que ja existe nunca e regravada. Devolve true se a copia existe.
func copiar_antes_de_reorganizar() -> bool:
	var destino := caminho_antes_reorganizar()
	if FileAccess.file_exists(destino):
		return true
	if not FileAccess.file_exists(caminho):
		return false
	return _copiar_inteiro(destino)


## Copia do save de antes do mundo grande (lote M5c): o save.json ate a v10, como estava,
## antes de virar v11 (e antes de a vila mudar de lugar no mundo).
func caminho_antes_do_mundo() -> String:
	return caminho.get_basename() + ".antes_mundo_v%d.json" % VERSAO_PRIMEIRO_MUNDO


## Guarda a copia de antes do mundo grande so na primeira vez: uma copia que ja existe nunca
## e regravada. Devolve true se a copia existe.
func copiar_antes_do_mundo() -> bool:
	var destino := caminho_antes_do_mundo()
	if FileAccess.file_exists(destino):
		return true
	if not FileAccess.file_exists(caminho):
		return false
	return _copiar_inteiro(destino)


## Copia o save.json para "destino" (na mesma pasta) sem nunca deixar uma copia cortada: copia
## para um .tmp, confere os bytes com o save.json e so entao da o nome final. Se falhar
## (aparelho sem espaco), apaga o .tmp e devolve false: a proxima tentativa copia de novo.
func _copiar_inteiro(destino: String) -> bool:
	var pasta := DirAccess.open(caminho.get_base_dir())
	if pasta == null:
		return false
	var tmp := destino.get_basename() + ".tmp"
	var err := pasta.copy(caminho, tmp)
	if err != OK or FileAccess.get_file_as_bytes(tmp) != FileAccess.get_file_as_bytes(caminho):
		push_warning("Save: a copia %s ficou cortada (sem espaco?); nao foi guardada" % destino)
		DirAccess.remove_absolute(tmp)
		return false
	if pasta.rename(tmp.get_file(), destino.get_file()) != OK:
		push_warning("Save: nao consegui renomear %s" % tmp)
		DirAccess.remove_absolute(tmp)
		return false
	return true


## Copia escondida do save apagado pelo Novo jogo.
func caminho_anterior() -> String:
	return caminho.get_basename() + ".anterior.json"


func _marcar() -> void:
	_sujo = true


func _a_cada_segundo() -> void:
	if _sujo and Time.get_ticks_msec() - _ultima_gravacao_ms >= INTERVALO_MINIMO * 1000.0:
		salvar()


## Confere o formato e converte os numeros (o JSON devolve todo numero como float).
## Devolve o Dictionary limpo ou null se algo estiver errado.
func _validar(d):
	if Jogo.mundo_grande:
		if not (d is Dictionary) or not _numero(d.get("versao")) or int(d.versao) > VERSAO_MUNDO:
			return null
	elif not (d is Dictionary) or not _numero(d.get("versao")) or int(d.versao) > VERSAO:
		return null
	d = _converter(d)
	var rec = d.get("recursos")
	if not (rec is Dictionary):
		return null
	var recursos := {}
	for tipo in Jogo.RECURSOS_INICIAIS:
		if not _numero(rec.get(tipo)):
			return null
		recursos[tipo] = maxi(0, int(rec[tipo]))
	var lista = d.get("construcoes")
	if not (lista is Array):
		return null
	var construcoes := []
	for c in lista:
		if not (c is Dictionary) or not (c.get("tipo") is String) or not _casa(c.get("casa")) \
				or not _numero(c.get("id_unico")) or not _numero(c.get("fim_obra")) \
				or not _numero(c.get("ultima_coleta")) \
				or not ResourceLoader.exists(Jogo.PASTA_FICHAS + c.tipo + ".tres"):
			return null
		var limpa := {"id_unico": int(c.id_unico), "tipo": c.tipo,
			"casa": [int(c.casa[0]), int(c.casa[1])], "fim_obra": int(c.fim_obra),
			"ultima_coleta": int(c.ultima_coleta)}
		if c.has("nivel"):
			if not _numero(c.nivel):
				return null
			var maximo: int = Jogo.NIVEL_MAXIMO_QUARTEL if c.tipo == "quartel" else Jogo.NIVEL_MAXIMO_CASTELO
			limpa["nivel"] = clampi(int(c.nivel), 1, maximo)
		# v9: construcao guardada (sem lugar na base; volta pela loja) e desde quando
		if c.has("guardada"):
			if not (c.guardada is bool) or (c.guardada and not _numero(c.get("guardada_em"))):
				return null
			if c.guardada:
				limpa["guardada"] = true
				limpa["guardada_em"] = int(c.guardada_em)
		construcoes.append(limpa)
	var h = d.get("heroi")
	if not (h is Dictionary) or not _numero(h.get("vida")) or not (h.get("posicoes") is Dictionary):
		return null
	var posicoes := {}
	for cena in h.posicoes:
		var p = h.posicoes[cena]
		if not (cena in Jogo.cenas()) or not (p is Dictionary) or not _casa(p.get("casa")) \
				or not (p.get("direcao") is String):
			return null
		posicoes[cena] = {"casa": [int(p.casa[0]), int(p.casa[1])], "direcao": p.direcao if p.direcao in Direcoes.DIRECOES else Direcoes.PADRAO}
	if not (d.get("modo_camera") in ["chao", "torre"]) or not (d.get("cena_atual") in Jogo.cenas()):
		return null
	for campo in ["batalhas_desde_ataque", "proximo_id", "hora_maxima", "saque_saida"]:
		if not _numero(d.get(campo)):
			return null
	var lista_removidos = d.get("removidos")
	if not (lista_removidos is Array):
		return null
	var removidos := []
	for k in lista_removidos:
		if not _casa(k):
			return null
		removidos.append([int(k[0]), int(k[1])])
	var lp = d.get("limpar_patios", false)  # sem o campo: false (v10 de antes dele)
	var ar = d.get("avisar_reorganizada", false)  # sem o campo: false
	if not (lp is bool) or not (ar is bool):
		return null
	var lista_fila = d.get("fila")
	var dic_exercito = d.get("exercito")
	if not (lista_fila is Array) or not (dic_exercito is Dictionary):
		return null
	var fila := []
	for t in lista_fila:
		if not (t is Dictionary) or not (t.get("tipo") in Jogo.TROPAS_TREINO) or not _numero(t.get("id")) \
				or not _numero(t.get("inicio")) or not _numero(t.get("fim")):
			return null
		fila.append({"id": int(t.id), "tipo": t.tipo, "inicio": int(t.inicio), "fim": int(t.fim)})
	var exercito := {}
	for tipo in dic_exercito:
		if not (tipo in Jogo.TROPAS_TREINO) or not _numero(dic_exercito[tipo]):
			return null
		exercito[tipo] = maxi(0, int(dic_exercito[tipo]))
	var p = d.get("personagem")
	if not (p is Dictionary) or not (p.get("nome") is String) or not (p.get("criado") is bool) \
			or not (p.get("status") is Dictionary):
		return null
	var st := {}
	for n in p.status:
		if not _numero(p.status[n]):
			return null
		st[n] = int(p.status[n])
	if not Jogo.Status.validos(st, true):  # 1 a 6 cada; ate 12 pontos (todos, depois da criacao)
		return null
	if p.criado and not Jogo.Status.validos(st):
		return null  # criado: os 12 pontos usados
	var sr = d.get("semente_rua")
	if not _semente_valida(sr):
		return null
	var personagem := {"nome": p.nome, "status": st, "criado": p.criado}
	if p.criado and not Jogo.Nome.valido(p.nome):
		# criado sem um nome que serve: a partida abre e pede o nome uma vez (a base fica)
		personagem = {"nome": "", "status": st, "criado": false}
	var mundo := {}  # v11 (chave do mundo grande ligada): semente do mundo, vila e a marca
	if Jogo.mundo_grande:
		mundo = _validar_mundo(d)
		if mundo.is_empty():
			return null
	var limpo := {
		"recursos": recursos, "construcoes": construcoes,
		# a vida vai ate a vida maxima com o Vigor (100 a 130), nao so ate a base
		"heroi": {"vida": clampi(int(h.vida), 1, Jogo.Status.vida_maxima(Jogo.VIDA_BASE_HEROI, st)),
			"posicoes": posicoes},
		"cena_atual": d.cena_atual, "saque_saida": maxi(0, int(d.saque_saida)),
		"modo_camera": d.modo_camera, "batalhas_desde_ataque": int(d.batalhas_desde_ataque),
		"proximo_id": int(d.proximo_id), "hora_maxima": int(d.hora_maxima),
		"removidos": removidos, "limpar_patios": lp, "avisar_reorganizada": ar, "fila": fila, "exercito": exercito, "personagem": personagem,
		"semente_rua": sr.to_int(),
	}
	limpo.merge(mundo)
	return limpo


## Campos da v11: {semente_mundo, vila, mudar_para_mundo} limpos, ou {} se algo esta errado.
## vila e {} (ainda nao fundada) ou {centro: [x, y], portao: [x, y], fundada_em} em casas do mundo.
func _validar_mundo(d: Dictionary) -> Dictionary:
	var sm = d.get("semente_mundo")
	var v = d.get("vila")
	var marca = d.get("mudar_para_mundo", false)
	if not _semente_valida(sm) or not (v is Dictionary) or not (marca is bool):
		return {}
	var vila := {}
	if not v.is_empty():
		if not _casa(v.get("centro")) or not _casa(v.get("portao")) or not _numero(v.get("fundada_em")):
			return {}
		var centro := Vector2i(int(v.centro[0]), int(v.centro[1]))
		if not vila_cabe_no_mundo(centro) or not _castelo_no_centro(d.get("construcoes"), centro):
			return {}
		var portao := Vector2i(int(v.portao[0]), int(v.portao[1]))
		if not portao in portoes_da_vila(centro):
			# portao que nao e ponta da cruz: recalcula pela regra (gera o mundo so neste caso raro)
			portao = Fundacao.portao(MundoGrande.gerar(sm.to_int()), centro)
		vila = {"centro": [centro.x, centro.y], "portao": [portao.x, portao.y], "fundada_em": int(v.fundada_em)}
	var relogio := _validar_relogio(d)
	return {"semente_mundo": sm.to_int(), "vila": vila, "mudar_para_mundo": marca,
		"inventario": _validar_inventario(d.get("inventario")),
		"senhor": _validar_senhor(d.get("senhor"), int(relogio.dia))}.merged(relogio)


## Lote L1 (v14): a mochila limpa, sem recusar o save. Item que o jogo nao conhece ou quantidade
## estranha sai; a quantidade fica entre 1 e o maximo do item. Sem o campo: vazia.
func _validar_inventario(v) -> Dictionary:
	var limpo := {}
	if not (v is Dictionary):
		return limpo
	for id in v:
		var q = v[id]
		if not (id is String) or not Jogo.Itens.existe(id) or not _numero(q) or is_nan(float(q)) or float(q) < 1.0:
			continue
		limpo[id] = int(minf(float(q), Jogo.Itens.maximo(id)))
	return limpo


## Lote L1 (v14): o senhor limpo, sem recusar o save. Estado desconhecido ou campo estranho:
## sem senhor ({}). O dia em que acordou vai de 1 ate o dia do relogio.
func _validar_senhor(v, o_dia: int) -> Dictionary:
	if not (v is Dictionary) or not (v.get("estado") in Jogo.ESTADOS_SENHOR):
		return {}
	var desde := o_dia
	var dv = v.get("desde_dia")
	if _numero(dv) and not is_nan(float(dv)) and float(dv) >= 1.0:
		desde = int(minf(float(dv), o_dia))
	return {"estado": v.estado, "desde_dia": desde}


## Campos do relogio do dia (v12), sempre validos: valor estranho se conserta (dia 1 ou mais,
## hora de 0 a 599 em segundos inteiros, noite resolvida de 0 ate o dia) e nao recusa o save.
func _validar_relogio(d: Dictionary) -> Dictionary:
	var dv = d.get("dia")
	var hv = d.get("hora_do_dia")
	var nv = d.get("noite_resolvida")
	var o_dia := 1
	if _numero(dv) and not is_nan(float(dv)) and float(dv) >= 1.0:
		o_dia = int(minf(float(dv), DIA_MAXIMO))
	var hora := 0
	if _numero(hv) and not is_nan(float(hv)) and float(hv) >= 0.0 and float(hv) < Jogo.DURACAO_DIA_TOTAL:
		hora = int(float(hv))
	var noite := 0
	if _numero(nv) and not is_nan(float(nv)) and float(nv) >= 0.0:
		noite = int(minf(float(nv), o_dia))
	return {"dia": o_dia, "hora_do_dia": hora, "noite_resolvida": noite}


## true se o 26x26 da vila com o centro em "centro" fica dentro do mundo grande (192 de lado)
## e fora do mar da borda (lote M5h1).
static func vila_cabe_no_mundo(centro: Vector2i) -> bool:
	var lado: int = MundoGrande.PEDACOS_DE_LADO * DadosMundo.LADO_PEDACO
	var mar: int = MundoGrande.BORDA_MAR
	var a := Fundacao.area(centro)
	return a.position.x >= mar and a.position.y >= mar and a.end.x <= lado - mar and a.end.y <= lado - mar


## As 4 pontas da cruz da vila (onde o portao pode estar).
static func portoes_da_vila(centro: Vector2i) -> Array[Vector2i]:
	var l: Array[Vector2i] = []
	for ponta in Fundacao.PONTAS:
		l.append(Fundacao.ponta_da_cruz(centro, ponta))
	return l


## true se a lista crua de construcoes tem o castelo no canto do centro (centro - (2, 2)) ou,
## sem castelo (lote F2), a fogueira no 2x2 do meio (centro - (1, 1)).
func _castelo_no_centro(lista, centro: Vector2i) -> bool:
	if not (lista is Array):
		return false
	var canto: Vector2i = Jogo.Mapa.no_centro_em(Jogo.Mapa.CANTO_CASTELO, centro)
	for c in lista:
		if c is Dictionary and c.get("tipo") == "castelo" and _casa(c.get("casa")):
			return Vector2i(int(c.casa[0]), int(c.casa[1])) == canto
	var canto_fogueira: Vector2i = Jogo.Mapa.no_centro_em(Jogo.Mapa.CANTO_FOGUEIRA, centro)
	for c in lista:
		if c is Dictionary and c.get("tipo") == Jogo.TIPO_FOGUEIRA and _casa(c.get("casa")):
			return Vector2i(int(c.casa[0]), int(c.casa[1])) == canto_fogueira
	return false


## Converte um save de versao antiga para a atual (passo a passo, versao por versao).
## As conversoes usam as constantes da VILA PADRAO (Jogo.Mapa.CENTRO_PADRAO) de proposito
## (lote M5a): todo save ate a v10 tem a vila no centro padrao (o centro so entra no save no M5c).
func _converter(d: Dictionary) -> Dictionary:
	d = d.duplicate(true)
	if int(d.versao) == 1:
		# v1 -> v2: heroi {casa, direcao} vira a posicao na base. O terreno de fora da base
		# deixou de existir: se o heroi estava la, nasce no lugar inicial.
		var h = d.get("heroi")
		var posicoes := {}
		if h is Dictionary and _casa(h.get("casa")) and h.get("direcao") is String:
			var M = Jogo.Mapa
			var x := int(h.casa[0])
			var y := int(h.casa[1])
			if x >= M.PRIMEIRA_CASA and x <= M.ULTIMA_CASA and y >= M.PRIMEIRA_CASA and y <= M.ULTIMA_CASA:
				posicoes["base"] = {"casa": [x, y], "direcao": h.direcao}
		d["heroi"] = {"vida": Jogo.VIDA_BASE_HEROI, "posicoes": posicoes}
		d["cena_atual"] = "base"
		d["saque_saida"] = 0
		d["versao"] = 2
	if int(d.versao) == 2:
		# v2 -> v3: a torre de comando andou 1 casa para longe do castelo (issue #9).
		# Se o heroi estava parado na casa nova da torre, vai para o lado dela.
		var M = Jogo.Mapa
		var antiga := [M.CASA_TORRE_COMANDO_ANTIGA.x, M.CASA_TORRE_COMANDO_ANTIGA.y]
		var nova := [M.CASA_TORRE_COMANDO.x, M.CASA_TORRE_COMANDO.y]
		var cs = d.get("construcoes")
		if cs is Array:
			for c in cs:
				if c is Dictionary and c.get("tipo") == "torre_comando" and _casa(c.get("casa")) \
						and [int(c.casa[0]), int(c.casa[1])] == antiga:
					c["casa"] = nova
		var h = d.get("heroi")
		if h is Dictionary and h.get("posicoes") is Dictionary and h.posicoes.get("base") is Dictionary:
			var b: Dictionary = h.posicoes.base
			if _casa(b.get("casa")) and [int(b.casa[0]), int(b.casa[1])] == nova:
				b["casa"] = [nova[0], nova[1] + 1]
		d["versao"] = 3
	if int(d.versao) == 3:
		# v3 -> v4: lista das arvores e pedras limpas (nenhuma ainda); o nivel do castelo
		# e opcional na entrada dele (sem o campo = nivel 1).
		d["removidos"] = []
		d["versao"] = 4
	if int(d.versao) == 4:
		# v4 -> v5: fila de treino e exercito (vazios); o quartel pode ter "nivel" (1 a 3).
		d["fila"] = []
		d["exercito"] = {}
		d["versao"] = 5
	if int(d.versao) == 5:
		# v5 -> v6: personagem com os status todos em 1 (o heroi fica como era) e a criacao
		# ainda por fazer: o save antigo mostra a tela de status e a de nome uma vez (P4).
		d["personagem"] = {"nome": "", "status": Jogo.Status.iniciais(), "criado": false}
		d["versao"] = 6
	if int(d.versao) == 6:
		# v6 -> v7: a rua passa a sair do gerador do mundo por semente (M2). O save antigo fica
		# com a semente de antes (2027); a base nao muda. O desenho da rua muda (Allan, 22/12):
		# o heroi que estava numa casa que virou arvore ou agua vai para a casa livre mais perto.
		d["semente_rua"] = str(Jogo.SEMENTE_ANTIGA_RUA)
		d["versao"] = 7
	if int(d.versao) == 7:
		# v7 -> v8: o heroi olha para as 4 direcoes retas da tela (etapa 2): cada nome antigo
		# (sudeste...) vira a reta do mesmo eixo do mapa; desconhecido vira "baixo".
		var h = d.get("heroi")
		if h is Dictionary and h.get("posicoes") is Dictionary:
			for cena in h.posicoes:
				var p = h.posicoes[cena]
				if p is Dictionary and p.get("direcao") is String:
					p["direcao"] = Direcoes.de_nome(p.direcao)
		d["versao"] = 8
	if int(d.versao) == 8:
		# v8 -> v9: a construcao pode estar "guardada" (com "guardada_em"): ficou sem lugar
		# quando a base se reorganizou (lote C1). Nada muda nos dados antigos: a base confere
		# a regra toda vez que abre (sem marca no save) e reorganiza se precisar.
		d["versao"] = 9
	if int(d.versao) == 9:
		# v9 -> v10: as construcoes crescem (castelo 4x4; quartel e producao 3x3) e o castelo
		# vai para o canto novo (30, 30). As outras ficam com a casa (canto) que tinham: a
		# base confere a regra ao abrir e muda de lugar (ou guarda) quem nao cabe mais.
		var M = Jogo.Mapa
		var cs = d.get("construcoes")
		if cs is Array:
			for c in cs:
				if c is Dictionary and c.get("tipo") == "castelo":
					c["casa"] = [M.CANTO_CASTELO.x, M.CANTO_CASTELO.y]
		# o patio do quartel 3x3 desceu: a base tira a natureza dos patios na primeira abertura
		d["limpar_patios"] = true
		d["versao"] = 10
	if int(d.versao) == 10 and Jogo.mundo_grande:
		# v10 -> v11 (lote M5c, so com a chave do mundo grande ligada): a semente da rua vira
		# tambem a do mundo; a vila e a de sempre (centro padrao, portao na chegada da ponte,
		# fundada_em 0 = vila de antes do mundo grande) e fica marcada para ir para o mundo:
		# quem abre o mundo (M5h) acha o lugar e chama Jogo.mudar_vila_para(). Nada muda de casa aqui.
		var M = Jogo.Mapa
		d["semente_mundo"] = d.get("semente_rua")
		d["vila"] = {"centro": [M.CENTRO_PADRAO.x, M.CENTRO_PADRAO.y],
			"portao": [M.CASA_CHEGADA_PONTE.x, M.CASA_CHEGADA_PONTE.y], "fundada_em": 0}
		d["mudar_para_mundo"] = true
		d["versao"] = 11
	if int(d.versao) == 11 and Jogo.mundo_grande:
		# v11 -> v12 (lote D1): o relogio do dia comeca no dia 1, de manha, sem noite resolvida
		d["dia"] = 1
		d["hora_do_dia"] = 0
		d["noite_resolvida"] = 0
		d["versao"] = 12
	if int(d.versao) == 12 and Jogo.mundo_grande:
		# v12 -> v13 (lote F2): nada muda; a vila de antes fica com o castelo, a sem vila mantem
		# os recursos e funda com a fogueira
		d["versao"] = 13
	if int(d.versao) == 13 and Jogo.mundo_grande:
		# v13 -> v14 (lote L1): a mochila com o machado velho (o save de antes nunca viu o senhor;
		# sem machado nao ha como juntar madeira) e sem senhor (o acampamento nao aparece)
		d["inventario"] = {Jogo.Itens.MACHADO_VELHO: 1}
		d["senhor"] = {"estado": Jogo.SENHOR_FOI, "desde_dia": 1}
		d["versao"] = 14
	return d


## Semente gravada como texto de um inteiro de 64 bits, escrito do jeito normal (so
## algarismos com um "-" opcional, sem zeros na frente e sem passar do maior que cabe).
func _semente_valida(v) -> bool:
	if not (v is String):
		return false
	var digitos: String = v.trim_prefix("-")
	if digitos == "" or digitos.lstrip("0123456789") != "" \
			or (digitos.begins_with("0") and v != "0") or digitos.length() > 19:
		return false
	var maior := "9223372036854775808" if v.begins_with("-") else "9223372036854775807"
	return digitos.length() < 19 or digitos <= maior


func _numero(v) -> bool:
	return v is float or v is int


func _casa(v) -> bool:
	return v is Array and v.size() == 2 and _numero(v[0]) and _numero(v[1])
