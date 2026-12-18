extends Node
## Autoload "Save": grava e carrega a partida (estado do Jogo) em user://save.json.
## So cuida do ARQUIVO: quem sabe o que e o estado e o Jogo.
##
## Quando grava (nunca a cada mudanca):
## - na hora, quando alguem chama salvar_agora() (subir/descer da torre; no futuro,
##   construir e voltar da batalha);
## - quando o app vai para segundo plano, fecha ou recebe o "Voltar" do Android;
## - fora disso, no maximo 1 vez a cada INTERVALO_MINIMO segundos e so se algo mudou.
##   A posicao do heroi muda o tempo todo e entra so por aqui.

const VERSAO := 1                 ## formato do arquivo; suba ao mudar campos e trate a migracao
const INTERVALO_MINIMO := 10.0    ## segundos entre gravacoes automaticas

var caminho := "user://save.json"  ## os testes trocam por um arquivo proprio
var gravacoes := 0                 ## quantas vezes gravou desde que abriu (usado nos testes)

var _sujo := false
var _ultima_gravacao_ms := -1000000


func _ready() -> void:
	carregar()
	Jogo.estado_mudou.connect(_marcar)
	Jogo.segundo_passou.connect(_a_cada_segundo)


func _notification(what: int) -> void:
	# APPLICATION_PAUSED: celular (app para segundo plano). WM_CLOSE_REQUEST: fechar no PC.
	# WM_GO_BACK_REQUEST: botao Voltar do Android, que fecha o jogo por padrao.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST,
			NOTIFICATION_WM_GO_BACK_REQUEST]:
		if _sujo:
			salvar()


## true se ha mudanca ainda nao gravada.
func tem_mudanca() -> bool:
	return _sujo


## Grava ja (use depois de mudancas importantes). Devolve false se nao conseguiu.
func salvar_agora() -> bool:
	return salvar()


## Grava o estado do Jogo. Escreve primeiro em .tmp e depois renomeia: se o app for
## cortado no meio da escrita, o save.json anterior continua inteiro.
func salvar() -> bool:
	var dados: Dictionary = Jogo.exportar_estado()
	dados["versao"] = VERSAO
	var tmp := caminho.get_basename() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Save: nao consegui abrir %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(dados, "\t"))
	f.close()
	var pasta := DirAccess.open(caminho.get_base_dir())
	var err := pasta.rename(tmp.get_file(), caminho.get_file()) if pasta else ERR_CANT_OPEN
	if err != OK:
		push_warning("Save: nao consegui renomear %s (%s)" % [tmp, error_string(err)])
		return false
	gravacoes += 1
	_sujo = false
	_ultima_gravacao_ms = Time.get_ticks_msec()
	return true


## Le o arquivo e passa para o Jogo. Arquivo faltando: fica o jogo novo (devolve false).
## Arquivo corrompido ou invalido: guarda uma copia (.corrompido.json), comeca um jogo
## novo e registra um aviso, sem travar.
func carregar() -> bool:
	if not FileAccess.file_exists(caminho):
		return false
	var texto := FileAccess.get_file_as_string(caminho)
	var json := JSON.new()
	var dados = json.data if json.parse(texto) == OK else null
	var limpo = _validar(dados)
	if limpo == null:
		push_warning("Save: %s corrompido ou invalido; comecando um jogo novo" % caminho)
		var pasta := DirAccess.open(caminho.get_base_dir())
		if pasta:
			pasta.copy(caminho, caminho.get_basename() + ".corrompido.json")
		Jogo.novo_jogo()
		_sujo = false
		return false
	Jogo.aplicar_estado(limpo)
	Jogo.verificar_relogio()
	_sujo = false
	return true


func _marcar() -> void:
	_sujo = true


func _a_cada_segundo() -> void:
	if _sujo and Time.get_ticks_msec() - _ultima_gravacao_ms >= INTERVALO_MINIMO * 1000.0:
		salvar()


## Confere o formato e converte os numeros (o JSON devolve todo numero como float).
## Devolve o Dictionary limpo ou null se algo estiver errado.
func _validar(d):
	if not (d is Dictionary) or not _numero(d.get("versao")) or int(d.versao) > VERSAO:
		return null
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
		construcoes.append({"id_unico": int(c.id_unico), "tipo": c.tipo,
			"casa": [int(c.casa[0]), int(c.casa[1])], "fim_obra": int(c.fim_obra),
			"ultima_coleta": int(c.ultima_coleta)})
	var h = d.get("heroi")
	if not (h is Dictionary) or not _casa(h.get("casa")) or not (h.get("direcao") is String):
		return null
	if not (d.get("modo_camera") in ["chao", "torre"]):
		return null
	for campo in ["batalhas_desde_ataque", "proximo_id", "hora_maxima"]:
		if not _numero(d.get(campo)):
			return null
	return {
		"recursos": recursos, "construcoes": construcoes,
		"heroi": {"casa": [int(h.casa[0]), int(h.casa[1])], "direcao": h.direcao},
		"modo_camera": d.modo_camera, "batalhas_desde_ataque": int(d.batalhas_desde_ataque),
		"proximo_id": int(d.proximo_id), "hora_maxima": int(d.hora_maxima),
	}


func _numero(v) -> bool:
	return v is float or v is int


func _casa(v) -> bool:
	return v is Array and v.size() == 2 and _numero(v[0]) and _numero(v[1])
