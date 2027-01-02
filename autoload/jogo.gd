extends Node
## Autoload "Jogo": a "foto" da partida, em dados simples (Dictionary, Array, int,
## float, String; nada de nos nem Resources), para o Save gravar em JSON.
## Faz as contas de tempo real (obra, producao) pela HORA DO SISTEMA, nunca contando
## quadros nem com Timer: assim a obra anda mesmo com o app fechado.
## Excecao (lote D1): o relogio do dia (dia e noite) e tempo de jogo e anda pelo _process,
## so com o mundo aberto e fora de menu (ver "relogio do dia" no fim).

signal recursos_mudaram  ## so quando algum valor muda de verdade
signal estado_mudou      ## algo da foto mudou (o Save usa para saber que ha o que gravar)
## O relogio do dia andou o bastante para gravar (lote D1): a cada MARCAR_DIA_A_CADA s, na troca
## de fase e ao perder o foco, pausar ou fechar. Sinal proprio (nao estado_mudou, que avisa a
## tela de outras mudancas): quem ouve e so o Save._marcar.
signal relogio_marcou
signal segundo_passou    ## 1 vez por segundo, do unico Timer do jogo (HUD, construcoes)
signal modo_camera_mudou(modo: String)  ## "chao" ou "torre"; o mapa troca camera, heroi e joystick

const RECURSOS_INICIAIS := {"ouro": 500, "madeira": 200, "pedra": 100, "comida": 50}
## Recursos do Novo jogo no mundo grande (lote F2, decisao do Allan): so a comida. Abrir um save
## nao usa isto (mantem os recursos dele); so o Novo jogo (novo_jogo_no_mundo).
const RECURSOS_INICIAIS_MUNDO := {"ouro": 0, "madeira": 0, "pedra": 0, "comida": 50}
const PASTA_FICHAS := "res://construcoes/fichas/"
## Posicoes vem das constantes dos mapas (nada de numero solto).
const Mapa := preload("res://base/mapa_base.gd")
const MapaRua := preload("res://rua/mapa_rua.gd")
const CENAS := ["base", "rua"]
## Cena do mundo grande (lote M5d): so existe com a chave ligada (ver cenas()).
const CENA_MUNDO := "mundo"
## Chave do mundo grande (lote M5 do plano): ligada de vez no M5h2, o jogo abre no mundo
## grande (a base e a rua antigas so com ela desligada, como nos testes delas).
const MUNDO_GRANDE := true
## A chave em uso (lote M5c): comeca em MUNDO_GRANDE. So os testes mudam (o jogo nao).
## Ligada, o save grava e abre a v11 (semente_mundo, vila e a marca mudar_para_mundo).
var mundo_grande := MUNDO_GRANDE
const VIDA_BASE_HEROI := 100  ## vida maxima com Vigor 1 (provisorio; o Vigor soma, ver personagem/status.gd)
const Status := preload("res://personagem/status.gd")
const Nome := preload("res://personagem/nome.gd")
const Itens := preload("res://inventario/itens.gd")

var recursos := {}
## Lista de {id_unico, tipo, casa: [x, y], fim_obra, ultima_coleta}; tempos em segundos Unix.
var construcoes: Array = []
## {vida, posicoes: {cena: {casa: [x, y], direcao}}}: cada cena guarda onde o heroi estava.
var heroi := {}
var cena_atual := "base"         ## "base" ou "rua": a partida salva abre nela
var saque_saida := 0             ## ouro pego na rua desde que saiu da base (ainda nao guardado)
const MODOS_CAMERA := ["chao", "torre"]
var modo_camera := "chao"        ## "chao" (segue o heroi) ou "torre" (camera livre)
var batalhas_desde_ataque := 0   ## a cada 2 batalhas, ataque a base (so o contador por enquanto)
var proximo_id := 1
## O personagem: nome, status (personagem/status.gd) e se a criacao ja foi feita (as telas
## de status e de nome vem nos lotes P3 e P4; ate la os status ficam todos em 1).
var personagem := {}
## Casas [x, y] das arvores e pedras da base que o jogador limpou (a base gera sempre os
## mesmos objetos pela semente; estes nao voltam).
var removidos: Array = []
## true quando um save de antes da v10 foi convertido e a base ainda nao abriu: ao abrir,
## a base tira as arvores e pedras dos patios dos quarteis (com o quartel 3x3 o patio desceu
## e podia pegar natureza) e volta para false. Fora da conversao, natureza no patio avisa.
var limpar_patios := false
## true quando a base mudou construcoes de lugar (ou guardou) e o jogador ainda nao viu o aviso
## "Sua base foi reorganizada...": volta para false so depois de o aviso aparecer inteiro.
var avisar_reorganizada := false
## Fila de treino do quartel: [{id, tipo, inicio, fim}] em ordem; um treina por vez, pela
## hora do sistema (o proximo comeca quando o anterior termina). Pronto vai para o exercito.
var fila: Array = []
## Tropas prontas: tipo -> quantidade (ex.: {"soldado": 2}).
var exercito: Dictionary = {}
## Maior hora ja vista (segundos Unix). Serve para perceber o relogio voltando.
var hora_maxima := 0
## Semente da rua (lote M2 do mapa novo): o gerador do mundo (mundo/gerador_mundo.gd) monta
## a rua por ela. Sorteada no Novo jogo; o save guarda como TEXTO (o JSON perde numeros
## acima de 2^53). Save antigo (ate a v6) recebe SEMENTE_ANTIGA_RUA.
var semente_rua := SEMENTE_ANTIGA_RUA
const SEMENTE_ANTIGA_RUA := 2027
## Centro da vila (lote M5a): o mapa da base tira dele o lugar do castelo, da torre, da area,
## da ponte e do chao, ao abrir. Vem de vila.centro (lote M5c): o aplicar_estado() le do save
## antes de a cena abrir. Com a chave do mundo grande desligada (so nos testes) o save e v10, sem a vila, e o
## centro e sempre o padrao (Mapa.CENTRO_PADRAO). Muda tambem pelo novo_jogo(centro) (testes)
## e pelo mudar_vila_para().
var centro_vila := Mapa.CENTRO_PADRAO
## Mundo grande (lote M5c; so vai para o save com a chave ligada). Semente do mundo (a mesma
## da rua por enquanto) e a vila em casas do mundo: {} antes de fundar, ou {centro: [x, y],
## portao: [x, y] (a entrada da regra da muralha; hoje a chegada da ponte), fundada_em (hora;
## 0 = vila de um save de antes do mundo grande)}.
var semente_mundo := SEMENTE_ANTIGA_RUA
var vila := {}
## true quando um save de antes do mundo grande foi convertido e a vila ainda nao mudou para o
## lugar dela no mundo (quem abre o mundo, no M5h, chama mudar_vila_para() e volta para false).
var mudar_para_mundo := false

## So para testes: se >= 0, agora() devolve este valor em vez da hora do sistema.
var relogio_teste := -1

## Relogio do dia (lote D1, so com a chave do mundo grande; save v12): o dia (1 ou mais), a
## hora dentro dele (segundos desde o comeco da manha, de 0 ate DURACAO_DIA_TOTAL) e a ultima
## noite ja resolvida (bando que apareceu ou desmaio; quem usa e o lote D5).
var dia := 1
var hora_do_dia := 0.0
var noite_resolvida := 0
## Lote L1 (save v14, so com a chave do mundo grande): a mochila do heroi, id do item ->
## quantidade (inventario/itens.gd diz o que cada um e). Nada tira item dela por enquanto.
var inventario := {}
## Lote L1: o senhor da floresta. {} = sem senhor (partida de teste ou save de antes dele);
## senao {estado, desde_dia}: estado e um de ESTADOS_SENHOR e desde_dia o dia em que o heroi
## acordou no acampamento. Quem mostra o acampamento, o senhor e o bilhete e o mapa do mundo.
var senhor := {}
var senhor_perto := false  ## lote L1b: o heroi esta perto do senhor agora (o acampamento diz; fora do save)
## O mundo grande aberto (ele se registra no _ready): o relogio do dia so anda com ele.
var mapa_do_dia: Node = null
## false nos testes: o relogio do dia so anda quando o teste manda (avancar_relogio).
var relogio_do_dia_no_process := true
var _com_foco := true       ## o app tem o foco (perder o foco ou pausar para o relogio)
var _desde_marca := 0.0     ## segundos de relogio do dia desde a ultima marca de mudanca

var _fichas := {}


func _ready() -> void:
	if construcoes.is_empty():
		novo_jogo()
	var t := Timer.new()
	t.name = "Segundo"
	t.wait_time = 1.0
	t.timeout.connect(_a_cada_segundo)
	add_child(t)
	t.start()


# ---------------------------------------------------------------- estado

## Heroi de uma partida nova: vida cheia, na base, na casa onde o mapa da base faz ele
## nascer (Mapa.CASA_INICIAL_HEROI na vila de centro_vila, perto da torre e sem nada cobrindo ele).
func novo_estado_heroi() -> Dictionary:
	var c: Vector2i = Mapa.no_centro_em(Mapa.CASA_INICIAL_HEROI, centro_vila)
	return {"vida": VIDA_BASE_HEROI, "posicoes": {"base": {"casa": [c.x, c.y], "direcao": "direita"}}}


## Comeca uma partida do zero: recursos iniciais, castelo e torre de comando prontos.
## centro: o centro da vila (lote M5a; o jogo usa sempre o padrao, os testes mudam).
func novo_jogo(centro := Mapa.CENTRO_PADRAO) -> void:
	centro_vila = centro
	recursos = RECURSOS_INICIAIS.duplicate()
	construcoes = []
	personagem = {"nome": "", "status": Status.iniciais(), "criado": false}
	heroi = novo_estado_heroi()
	cena_atual = "base"
	saque_saida = 0
	modo_camera = "chao"
	batalhas_desde_ataque = 0
	proximo_id = 1
	removidos = []
	limpar_patios = false
	avisar_reorganizada = false
	fila = []
	exercito = {}
	hora_maxima = agora()
	dia = 1
	hora_do_dia = 0.0
	noite_resolvida = 0
	_desde_marca = 0.0
	inventario = {}
	senhor = {}
	senhor_perto = false
	semente_rua = sortear_semente()
	semente_mundo = semente_rua
	vila = vila_em(centro_vila, hora_maxima)
	mudar_para_mundo = false
	adicionar_construcao("castelo", Mapa.no_centro_em(Mapa.CANTO_CASTELO, centro_vila), true)
	adicionar_construcao("torre_comando", Mapa.no_centro_em(Mapa.CASA_TORRE_COMANDO, centro_vila), true)
	recursos_mudaram.emit()
	estado_mudou.emit()


## Recursos do Novo jogo no mundo grande (lote F2; quem chama e o Save, no Novo jogo, logo
## depois do comecar_no_mundo()): RECURSOS_INICIAIS_MUNDO. Abrir um save nao passa por aqui.
func recursos_do_novo_jogo_no_mundo() -> void:
	recursos = RECURSOS_INICIAIS_MUNDO.duplicate()
	recursos_mudaram.emit()
	estado_mudou.emit()


## Partida nova do mundo grande, antes de fundar a vila (lote M5d; so com a chave ligada: quem
## chama e o Save, no Novo jogo, logo depois do novo_jogo()): sem castelo, sem torre e sem
## vila, aberta no mundo e sem posicao salva nele (o mundo poe o heroi no nascimento
## sorteado pelo gerador). Recursos, personagem e semente ficam os do novo_jogo().
func comecar_no_mundo() -> void:
	construcoes = []
	proximo_id = 1
	vila = {}
	heroi["posicoes"] = {}
	cena_atual = CENA_MUNDO
	modo_camera = "chao"
	estado_mudou.emit()


## Cenas em que a partida pode estar salva: base e rua; com a chave do mundo grande, tambem
## o mundo (lote M5d).
func cenas() -> Array:
	return CENAS + [CENA_MUNDO] if mundo_grande else CENAS


## true depois de fundar a vila (no mundo grande, antes de fundar, vila e {}).
func vila_fundada() -> bool:
	return not vila.is_empty()


const TITULO_SOBREVIVENTE := "Sobrevivente"  ## antes de fundar a vila (GDD: ninguem coroa ele)
const TITULO_REI := "Rei"                    ## depois de fundar


## Titulo do heroi ao lado do nome, no mundo grande: "Sobrevivente" antes de fundar, "Rei"
## depois. Nao vai para o save: vem de a vila existir.
func titulo_heroi() -> String:
	return TITULO_REI if vila_fundada() else TITULO_SOBREVIVENTE


## Funda a vila no mundo grande (lote M5e; so com a chave ligada e uma vez so): vila {centro,
## portao, fundada_em}, a fogueira acesa no meio (lote F2: no 2x2 do meio do 4x4 do castelo;
## o castelo e a torre de comando vem depois, em virar_castelo()), sem cobrar nada, e o saque
## guardado vira ouro. Quem chama (o mapa do mundo) ja conferiu o lugar
## (mundo/fundacao.gd), poe o heroi numa casa livre e grava logo depois. false se nao fundou.
## limpas (lote M5f1): as casas que a fundacao limpou (Fundacao.casas_limpas) entram em
## removidos, sem repetir e sem render nada (nao e o limpar do jogador).
func fundar(centro: Vector2i, portao: Vector2i, limpas: Array = []) -> bool:
	if not mundo_grande or vila_fundada() or cena_atual != CENA_MUNDO:
		return false
	if senhor_segura_a_vila():
		return false  # lote L1b: nao funda enquanto o senhor guia
	for k in limpas:
		if not _removida(k):
			removidos.append([k.x, k.y])
	centro_vila = centro
	vila = {"centro": [centro.x, centro.y], "portao": [portao.x, portao.y], "fundada_em": agora()}
	if fundar_com_castelo:  # so os testes de antes do F2 (testes/vila_pronta.gd)
		adicionar_construcao("castelo", Mapa.no_centro_em(Mapa.CANTO_CASTELO, centro), true)
		adicionar_construcao("torre_comando", Mapa.no_centro_em(Mapa.CASA_TORRE_COMANDO, centro), true)
	else:
		adicionar_construcao(TIPO_FOGUEIRA, Mapa.no_centro_em(Mapa.CANTO_FOGUEIRA, centro), true)
	if saque_saida > 0:
		var qtd := saque_saida
		saque_saida = 0
		adicionar("ouro", qtd)
	estado_mudou.emit()
	return true


# ---------------------------------------------------------------- mochila (lote L1)

## Quantos "id" a mochila tem (0 se nenhum).
func quantidade_item(id: String) -> int:
	return int(inventario.get(id, 0))


## true se a mochila tem pelo menos 1 "id".
func tem_item(id: String) -> bool:
	return quantidade_item(id) > 0


## Poe "qtd" de "id" na mochila, ate Itens.maximo (o unico fica com 1). Devolve quantos
## entraram (0 se o item nao existe ou ja esta no maximo). Mudou: emite estado_mudou.
func dar_item(id: String, qtd := 1) -> int:
	if not Itens.existe(id) or qtd <= 0:
		return 0
	var tinha := quantidade_item(id)
	var fica := mini(tinha + qtd, Itens.maximo(id))
	if fica == tinha:
		return 0
	inventario[id] = fica
	estado_mudou.emit()
	return fica - tinha


## true se a mochila tem um item que e a ferramenta "ferramenta" ("machado", "picareta").
func tem_ferramenta(ferramenta: String) -> bool:
	if ferramenta == "":
		return false
	for id in inventario:
		if Itens.ferramenta(id) == ferramenta and int(inventario[id]) > 0:
			return true
	return false


# ---------------------------------------------------------------- senhor da floresta (lote L1)

## GDD rev 287: o senhor guia por 3 dias e, no fim, da o machado velho.
const DIAS_DO_SENHOR := 3
const SENHOR_GUIANDO := "guiando"      ## no acampamento, guiando o heroi
const SENHOR_DESPEDIDA := "despedida"  ## os 3 dias acabaram e ele deu o machado: some ao sair da tela
const SENHOR_PARTINDO := "partindo"    ## lote L1b: fim dos 3 dias com o heroi longe (antes do L1b: fundou antes); some ao sair da tela e deixa o bilhete
const SENHOR_BILHETE := "bilhete"      ## ja sumiu; o bilhete ficou no chao do acampamento
const SENHOR_FOI := "foi"              ## acabou (ou partida sem senhor)
const ESTADOS_SENHOR := [SENHOR_GUIANDO, SENHOR_DESPEDIDA, SENHOR_PARTINDO, SENHOR_BILHETE, SENHOR_FOI]


## Novo jogo do mundo grande (quem chama e o Save, no Novo jogo, depois de comecar_no_mundo()):
## o heroi acorda no acampamento, com o senhor guiando desde hoje.
func comecar_acampamento() -> void:
	senhor = {"estado": SENHOR_GUIANDO, "desde_dia": dia}
	estado_mudou.emit()


## Estado do senhor (um de ESTADOS_SENHOR; sem senhor e SENHOR_FOI).
func estado_senhor() -> String:
	return String(senhor.get("estado", SENHOR_FOI))


## true enquanto o acampamento e o senhor estao no mundo (guiando, despedida ou partindo).
func senhor_no_acampamento() -> bool:
	return estado_senhor() in [SENHOR_GUIANDO, SENHOR_DESPEDIDA, SENHOR_PARTINDO]


## Dia do guia (1, 2 ou 3; mais que isso depois do fim), contado do dia em que acordou.
func dia_com_senhor() -> int:
	return dia - int(senhor.get("desde_dia", dia)) + 1


## Os 3 dias acabaram (o dia DIAS_DO_SENHOR + 1 comecou) com o senhor guiando: ele se despede
## e o machado velho vai para a mochila. true se aconteceu agora.
## Lote L1b: com o heroi perto (senhor_perto) ele entrega o machado e se despede; longe, vai
## embora sem entregar ("partindo"): some ao sair da tela e deixa o machado com o bilhete.
func conferir_senhor() -> bool:
	if estado_senhor() != SENHOR_GUIANDO or dia_com_senhor() <= DIAS_DO_SENHOR:
		return false
	if senhor_perto:
		senhor["estado"] = SENHOR_DESPEDIDA
		dar_item(Itens.MACHADO_VELHO)
	else:
		senhor["estado"] = SENHOR_PARTINDO
	estado_mudou.emit()
	return true


## Lote L1b: true enquanto o senhor guia (os 3 dias): ate ele se despedir, nao da para fundar a vila.
func senhor_segura_a_vila() -> bool:
	return estado_senhor() == SENHOR_GUIANDO


## O mapa avisa que o senhor saiu da tela: na despedida ele vai de vez; partindo, deixa o bilhete.
func senhor_saiu_da_tela() -> void:
	match estado_senhor():
		SENHOR_DESPEDIDA:
			senhor["estado"] = SENHOR_FOI
		SENHOR_PARTINDO:
			senhor["estado"] = SENHOR_BILHETE
		_:
			return
	estado_mudou.emit()


## O heroi leu o bilhete: o machado velho vai para a mochila e o senhor acaba. true se leu agora.
func ler_bilhete() -> bool:
	if estado_senhor() != SENHOR_BILHETE:
		return false
	senhor["estado"] = SENHOR_FOI
	dar_item(Itens.MACHADO_VELHO)
	estado_mudou.emit()
	return true


# ---------------------------------------------------------------- loja

## Construcoes da loja, na ordem dos cartoes (lista fixa: no APK a pasta das fichas
## nao pode ser listada com seguranca).
const TIPOS_LOJA := ["serraria", "fazenda", "quartel", "pedreira", "mina_de_ouro", "torre_arqueiros", "muro", "tocha"]
## Motivos de nao poder comprar (mostrados no cartao da loja).
const MOTIVO_NIVEL := "Castelo nível %d"
const MOTIVO_LIMITE := "Limite: %d"
const MOTIVO_RECURSO := "Falta recurso"


## GDD: nivel 3 libera o mago. Nivel 4 (decisao do Allan, 20/12/2026): estagio
## "fortificado" da arte; a area da base continua 24x24.
const NIVEL_MAXIMO_CASTELO := 4
const MOTIVO_NIVEL_MAXIMO := "Nível máximo"
const MOTIVO_MELHORANDO := "Melhorando"
## Limpar terreno: o que cada objeto rende, de graca e na hora (decidido pelo Allan em
## 20/12/2026: 15, cerca de 2,5 min de producao de uma serraria ou pedreira).
const RENDE_LIMPAR := {"Árvore": ["madeira", 15], "Pedra": ["pedra", 15]}


# ---------------------------------------------------------------- fogueira (lote F2)
# A vila do mundo grande comeca pela fogueira (nivel 0 do castelo): libera 1 serraria e 1
# fazenda (LIMITE_NA_FOGUEIRA). Virar castelo cobra CUSTO_VIRAR_CASTELO, poe o castelo 1 em obra
# por TEMPO_VIRAR_CASTELO s no mesmo lugar e a torre de comando pronta, de graca, ja no comeco.
# Do Allan so o custo (60 madeira + 30 pedra). Os 30 s e os limites da fogueira vieram do plano do
# F2 (o GDD nao define).

const TIPO_FOGUEIRA := "fogueira"
const CUSTO_VIRAR_CASTELO := {"madeira": 60, "pedra": 30}
const TEMPO_VIRAR_CASTELO := 30
## Na fogueira (nivel 0) a loja libera so estes tipos, ate este tanto de cada.
const LIMITE_NA_FOGUEIRA := {"serraria": 1, "fazenda": 1}
const MOTIVO_FALTA := "Falta %s"  ## "Falta 20 madeira, 10 pedra"
# ---------------------------------------------------------------- tocha (lote F3)
# 5 madeira, na hora, 1x1, em sequencia, removivel (devolve os 5), nao se move nem barra o passo
# (ficha construcoes/fichas/tocha.tres). Quantas: pelo nivel do castelo em uso (na fogueira e nos
# 30 s da obra dela, nivel 0). Numeros do plano do F3 (o GDD nao define).
const TIPO_TOCHA := "tocha"
const LIMITE_TOCHAS_POR_NIVEL := {0: 2, 1: 4, 2: 6, 3: 8, 4: 10}


## Quantas tochas a vila pode ter agora (pelo nivel do castelo em uso).
func limite_tochas() -> int:
	return int(LIMITE_TOCHAS_POR_NIVEL.get(nivel_castelo(), LIMITE_TOCHAS_POR_NIVEL[NIVEL_MAXIMO_CASTELO]))


## So os testes de antes do F2 ligam (testes/vila_pronta.gd): fundar poe o castelo 1 e a torre
## prontos, como era antes da fogueira. O jogo nunca liga.
var fundar_com_castelo := false


## A entrada da fogueira em construcoes ({} se nao houver).
func fogueira() -> Dictionary:
	for c in construcoes:
		if c.tipo == TIPO_FOGUEIRA:
			return c
	return {}


## O que falta para pagar "custo" (recurso -> quantidade; {} = da para pagar).
func falta_para(custo: Dictionary) -> Dictionary:
	var f := {}
	for tipo in custo:
		var n: int = int(custo[tipo]) - int(recursos.get(tipo, 0))
		if n > 0:
			f[tipo] = n
	return f


## Por que a fogueira nao pode virar castelo agora ("" = pode). Sem recurso, diz o que falta.
func motivo_nao_virar_castelo() -> String:
	if fogueira().is_empty() or not castelo().is_empty():
		return "?"
	var f := falta_para(CUSTO_VIRAR_CASTELO)
	if not f.is_empty():
		return MOTIVO_FALTA % ", ".join(f.keys().map(func(k): return "%d %s" % [f[k], k]))
	return ""


## A fogueira vira o castelo 1: cobra CUSTO_VIRAR_CASTELO uma vez so, tira a fogueira, poe o
## castelo nivel 1 em obra por TEMPO_VIRAR_CASTELO s no canto do castelo e a torre de comando
## pronta, de graca. Nao confere o mapa (quem chama, mapa_mundo.virar_castelo, tira quem esta
## embaixo). Devolve true se virou.
func virar_castelo() -> bool:
	if motivo_nao_virar_castelo() != "":
		return false
	if not gastar(CUSTO_VIRAR_CASTELO):
		return false
	construcoes.erase(fogueira())
	var canto_castelo := Mapa.no_centro_em(Mapa.CANTO_CASTELO, centro_vila)
	var casa_torre := Mapa.no_centro_em(Mapa.CASA_TORRE_COMANDO, centro_vila)
	var c := adicionar_construcao("castelo", canto_castelo, true)
	c["nivel"] = 1
	c.fim_obra = agora() + TEMPO_VIRAR_CASTELO
	c.ultima_coleta = c.fim_obra
	adicionar_construcao("torre_comando", casa_torre, true)
	estado_mudou.emit()
	return true


## A entrada do castelo em construcoes ({} se nao houver).
func castelo() -> Dictionary:
	for c in construcoes:
		if c.tipo == "castelo":
			return c
	return {}


## Nivel do castelo em uso. Durante a melhoria (obra do castelo) vale o nivel de antes;
## o novo comeca quando a obra termina. Sem o campo "nivel" (saves antigos), 1.
## Lote F2: sem castelo (antes de fundar ou com a fogueira) e na obra da fogueira para o
## castelo 1, 0.
func nivel_castelo() -> int:
	var c := castelo()
	if c.is_empty():
		return 0
	var n := int(c.get("nivel", 1))
	return n if obra_pronta(c) else maxi(0, n - 1)


## Por que o castelo nao pode ser melhorado agora ("" = pode).
func motivo_nao_melhorar() -> String:
	var c := castelo()
	if c.is_empty():
		return "?"
	if not obra_pronta(c):
		return MOTIVO_MELHORANDO
	if nivel_castelo() >= NIVEL_MAXIMO_CASTELO:
		return MOTIVO_NIVEL_MAXIMO
	if not tem(ficha("castelo").custo):
		return MOTIVO_RECURSO
	return ""


## Melhorar o castelo: cobra o custo da ficha (200 ouro) e o castelo entra em obra pelo
## tempo da ficha (30 s); o nivel novo vale quando a obra termina. Devolve true se comecou.
func melhorar_castelo() -> bool:
	if motivo_nao_melhorar() != "":
		return false
	var f := ficha("castelo")
	if not gastar(f.custo):
		return false
	var c := castelo()
	c["nivel"] = nivel_castelo() + 1
	c.fim_obra = agora() + f.tempo_obra
	c.ultima_coleta = c.fim_obra
	estado_mudou.emit()
	return true


## Limpar terreno: registra a arvore ou pedra da casa como removida e soma o que ela
## rende. Devolve quanto rendeu (0 se nao e arvore/pedra ou ja foi limpa).
func limpar_terreno(casa: Vector2i, nome: String) -> int:
	if not RENDE_LIMPAR.has(nome) or [casa.x, casa.y] in removidos:
		return 0
	removidos.append([casa.x, casa.y])
	var r: Array = RENDE_LIMPAR[nome]
	adicionar(r[0], r[1])
	estado_mudou.emit()
	return r[1]


## Quantas construcoes desse tipo existem, contando as que ainda estao em obra.
func contar(tipo: String) -> int:
	return construcoes.filter(func(c): return c.tipo == tipo).size()


## Por que a loja nao deixa comprar esse tipo agora ("" = pode): nivel do castelo,
## limite por base (obra em andamento conta) ou recurso.
func motivo_nao_compra(tipo: String) -> String:
	var f := ficha(tipo)
	if f == null or not f.construivel:
		return "?"
	var na_fogueira := nivel_castelo() == 0 and LIMITE_NA_FOGUEIRA.has(tipo)  # lote F2
	if nivel_castelo() < f.nivel_castelo and not na_fogueira:
		return MOTIVO_NIVEL % f.nivel_castelo
	if na_fogueira and contar(tipo) >= int(LIMITE_NA_FOGUEIRA[tipo]):
		return MOTIVO_LIMITE % int(LIMITE_NA_FOGUEIRA[tipo])
	if tipo == TIPO_TOCHA and contar(tipo) >= limite_tochas():  # lote F3
		return MOTIVO_LIMITE % limite_tochas()
	if f.maximo_por_base > 0 and contar(tipo) >= f.maximo_por_base:
		return MOTIVO_LIMITE % f.maximo_por_base
	if not tem(f.custo):
		return MOTIVO_RECURSO
	return ""


## Compra: confere de novo, cobra o custo e registra a obra (termina daqui a tempo_obra
## segundos, pela hora do sistema). Devolve a entrada nova, ou {} se nao pode.
## Nao confere o mapa: quem chama (mapa_base.construir) ja conferiu a area.
func construir(tipo: String, casa: Vector2i) -> Dictionary:
	if motivo_nao_compra(tipo) != "":
		return {}
	if not gastar(ficha(tipo).custo):
		return {}
	return adicionar_construcao(tipo, casa)


# ---------------------------------------------------------------- personagem e status

## Valor de um status (1 a 6).
func status(nome: String) -> int:
	return int(personagem.get("status", {}).get(nome, Status.MINIMO))


## Troca os status do personagem (tela de status). false se nao servem (fora de 1 a 6 ou
## sem usar os 12 pontos) e nada muda. A vida acompanha a vida maxima nova.
func definir_status(s: Dictionary) -> bool:
	if not Status.validos(s):
		return false
	personagem["status"] = s.duplicate()
	heroi["vida"] = mini(int(heroi.get("vida", VIDA_BASE_HEROI)), vida_maxima_heroi())
	estado_mudou.emit()
	return true


## Nome do heroi ("" antes da tela de nome).
func nome_heroi() -> String:
	return str(personagem.get("nome", ""))


## O que falta da criacao do personagem: "" (pronto: criado e com nome), "nome" (os status
## ja foram escolhidos, como no save do P3, so falta o nome) ou "status" (status e nome).
func falta_na_criacao() -> String:
	if personagem.get("criado", false) and Nome.valido(nome_heroi()):
		return ""
	if Status.validos(personagem.get("status", {})):
		return "nome"
	return "status"


## Fim da criacao (Comecar da tela de nome): grava os status e o nome e marca o personagem
## como criado. false se o nome ou os status nao servem (e nada muda).
func concluir_personagem(nome: String, s: Dictionary) -> bool:
	if not Nome.valido(nome) or not Status.validos(s):
		return false
	personagem["nome"] = Nome.limpo(nome)
	personagem["criado"] = true
	return definir_status(s)


## Vida maxima do heroi com o Vigor (100 a 130).
func vida_maxima_heroi() -> int:
	return Status.vida_maxima(VIDA_BASE_HEROI, personagem.get("status", {}))


## Multiplicadores da Forca (dano da espada) e da Agilidade (andar e recarga do golpe).
func multiplicador_dano() -> float:
	return Status.multiplicador_dano(personagem.get("status", {}))


func multiplicador_velocidade() -> float:
	return Status.multiplicador_velocidade(personagem.get("status", {}))


func multiplicador_recarga() -> float:
	return Status.multiplicador_recarga(personagem.get("status", {}))


# ---------------------------------------------------------------- quartel e treino

const TROPAS_TREINO := ["soldado", "arqueiro", "mago"]   ## ordem dos cartoes do quartel
const PASTA_FICHAS_TROPAS := "res://tropas/fichas/"
const NIVEL_MAXIMO_QUARTEL := 3
## Por nivel do quartel (decisao do Allan, 20/12/2026): tropas liberadas, tamanho da fila
## e do exercito. Tropa na fila ja conta no exercito.
const QUARTEL_POR_NIVEL := {
	1: {"tropas": ["soldado"], "fila": 3, "exercito": 4},
	2: {"tropas": ["soldado", "arqueiro"], "fila": 4, "exercito": 7},
	3: {"tropas": ["soldado", "arqueiro", "mago"], "fila": 5, "exercito": 10},
}
const MOTIVO_SEM_QUARTEL := "Construa um quartel"
const MOTIVO_QUARTEL_OBRA := "Quartel em obra"
const MOTIVO_NIVEL_QUARTEL := "Quartel nível %d"
const MOTIVO_FILA_CHEIA := "Fila cheia"
const MOTIVO_EXERCITO_CHEIO := "Exército cheio"
const MOTIVO_NIVEL_CASTELO_QUARTEL := "Melhore o castelo antes"
const MOTIVO_QUARTEL_GUARDADO := "Quartel guardado"

var _fichas_tropa := {}


## Ficha (so leitura) de uma tropa.
func ficha_tropa(tipo: String) -> DadosTropa:
	if not _fichas_tropa.has(tipo):
		_fichas_tropa[tipo] = load(PASTA_FICHAS_TROPAS + tipo + ".tres")
	return _fichas_tropa[tipo]


## A entrada do quartel ({} se nao houver; o limite e 1 por base).
func quartel() -> Dictionary:
	for c in construcoes:
		if c.tipo == "quartel":
			return c
	return {}


## Estagio do desenho de uma construcao (1 palha, 2 madeira, 3 pedra, 4 fortificado), pela
## hora (decisao do Allan, lote C2): o quartel segue o nivel dele em uso (o 4o desenho fica
## sem uso); todas as outras, o nivel do castelo em uso. Durante a melhoria vale o nivel de
## antes; quando a obra termina, o desenho troca (mesmo com o jogo fechado).
## c vazio = construcao nova (loja, previa): estagio do castelo, ou 1 no quartel.
func estagio_desenho(c: Dictionary, tipo := "") -> int:
	var t: String = c.get("tipo", tipo)
	if t == "quartel":
		if c.is_empty():
			return 1
		var n := int(c.get("nivel", 1))
		return n if obra_pronta(c) else maxi(1, n - 1)
	return maxi(1, nivel_castelo())  # lote F2: na fogueira (nivel 0) o desenho e o do estagio 1


## Nivel do quartel em uso (durante a melhoria vale o de antes, como no castelo); 0 sem quartel.
func nivel_quartel() -> int:
	var q := quartel()
	if q.is_empty():
		return 0
	var n := int(q.get("nivel", 1))
	return n if obra_pronta(q) else maxi(1, n - 1)


## Regras do nivel do quartel em uso (tropas, fila, exercito); vazio sem quartel.
func regras_quartel() -> Dictionary:
	return QUARTEL_POR_NIVEL.get(nivel_quartel(), {})


## Tropas prontas mais as da fila (a fila ja conta no limite do exercito).
func total_exercito() -> int:
	var n := fila.size()
	for t in exercito:
		n += int(exercito[t])
	return n


## true se o quartel esta sendo melhorado (obra de um nivel acima do que esta em uso).
func quartel_melhorando() -> bool:
	var q := quartel()
	return not q.is_empty() and not obra_pronta(q) and int(q.get("nivel", 1)) > nivel_quartel()


## Por que nao da para treinar essa tropa agora ("" = pode). Durante a MELHORIA o quartel
## continua treinando (decisao do Allan, 21/12/2026), com as tropas e os limites do nivel
## atual; so a obra da construcao (quartel ainda nao pronto) impede.
func motivo_nao_treinar(tipo: String) -> String:
	var q := quartel()
	if q.is_empty():
		return MOTIVO_SEM_QUARTEL
	if esta_guardada(q):
		return MOTIVO_QUARTEL_GUARDADO  # guardado nao treina (decisao do Allan, 23/12/2026)
	if not obra_pronta(q) and not quartel_melhorando():
		return MOTIVO_QUARTEL_OBRA
	var regras := regras_quartel()
	if not tipo in regras.tropas:
		for n in QUARTEL_POR_NIVEL:
			if tipo in QUARTEL_POR_NIVEL[n].tropas:
				return MOTIVO_NIVEL_QUARTEL % n
		return "?"
	if fila.size() >= regras.fila:
		return MOTIVO_FILA_CHEIA
	if total_exercito() >= regras.exercito:
		return MOTIVO_EXERCITO_CHEIO
	if not tem(ficha_tropa(tipo).custo):
		return MOTIVO_RECURSO
	return ""


## Poe uma tropa na fila: cobra e marca inicio e fim (comeca quando a ultima da fila
## termina, ou agora). Devolve o item da fila, ou {} se nao pode.
func treinar(tipo: String) -> Dictionary:
	if motivo_nao_treinar(tipo) != "":
		return {}
	var f := ficha_tropa(tipo)
	if not gastar(f.custo):
		return {}
	var inicio := agora()
	if not fila.is_empty():
		inicio = maxi(inicio, int(fila.back().fim))
	var t := {"id": proximo_id, "tipo": tipo, "inicio": inicio, "fim": inicio + f.tempo_treino}
	proximo_id += 1
	fila.append(t)
	estado_mudou.emit()
	return t


## Tira da fila o treino com esse id e devolve o custo inteiro. Os que vinham depois
## andam para a frente. Id que nao esta na fila (ja cancelado, ou ja terminou) nao faz nada.
## Hora em que a fila do quartel esta: agora, ou, com o quartel guardado, a hora em que ele
## foi guardado (a fila esta parada nela).
func hora_da_fila() -> int:
	var q := quartel()
	return int(q.guardada_em) if esta_guardada(q) else agora()


func cancelar_treino(id: int) -> bool:
	atualizar_treino()  # o que ja terminou vai para o exercito antes (nao da mais para cancelar)
	var k := -1
	for i in fila.size():
		if int(fila[i].id) == id:
			k = i
	if k < 0:
		return false
	var t: Dictionary = fila[k]
	var a := hora_da_fila()
	var adianta: int = int(t.fim) - maxi(int(t.inicio), a)  # o que faltava dele
	fila.remove_at(k)
	for i in range(k, fila.size()):
		fila[i].inicio -= adianta
		fila[i].fim -= adianta
	var custo: Dictionary = ficha_tropa(t.tipo).custo
	for r in custo:
		adicionar(r, custo[r])
	estado_mudou.emit()
	return true


## Passa para o exercito os treinos que ja terminaram (chamado no tique de 1 s e ao carregar).
## Com o quartel guardado a fila fica parada: ao por de volta ela anda o tempo que ficou
## guardado (devolver_construcao), entao a tropa em andamento continua faltando o mesmo.
func atualizar_treino() -> void:
	if esta_guardada(quartel()):
		return
	var a := agora()
	var mudou := false
	while not fila.is_empty() and a >= int(fila[0].fim):
		var t: Dictionary = fila.pop_front()
		exercito[t.tipo] = int(exercito.get(t.tipo, 0)) + 1
		mudou = true
	if mudou:
		estado_mudou.emit()


## Por que o quartel nao pode ser melhorado agora ("" = pode). O patio do nivel novo e
## conferido pelo mapa (mapa_base.melhorar_quartel).
func motivo_nao_melhorar_quartel() -> String:
	var q := quartel()
	if q.is_empty():
		return MOTIVO_SEM_QUARTEL
	if esta_guardada(q):
		return MOTIVO_QUARTEL_GUARDADO
	if not obra_pronta(q):
		return MOTIVO_MELHORANDO
	var n := nivel_quartel()
	if n >= NIVEL_MAXIMO_QUARTEL:
		return MOTIVO_NIVEL_MAXIMO
	if n + 1 > nivel_castelo():
		return MOTIVO_NIVEL_CASTELO_QUARTEL
	if not tem(ficha("quartel").custo):
		return MOTIVO_RECURSO
	return ""


## Melhorar o quartel: custo e tempo da ficha do quartel (60 madeira + 40 pedra, 20 s;
## decidido pelo Allan); o quartel entra em obra, a fila continua treinando, e o nivel novo
## (tropas, fila, exercito, patio) vale quando a obra termina.
func melhorar_quartel() -> bool:
	if motivo_nao_melhorar_quartel() != "":
		return false
	var f := ficha("quartel")
	if not gastar(f.custo):
		return false
	var q := quartel()
	q["nivel"] = nivel_quartel() + 1
	q.fim_obra = agora() + f.tempo_obra
	q.ultima_coleta = q.fim_obra
	estado_mudou.emit()
	return true


## Muda a construcao de lugar (canto novo). Nao confere o mapa: quem chama
## (mapa_base.mover_construcao) ja conferiu a area. A obra e a producao continuam iguais.
func mover_construcao(c: Dictionary, casa: Vector2i) -> void:
	c.casa = [casa.x, casa.y]
	estado_mudou.emit()


# ---------------------------------------------------------------- guardadas (lote C1)
# Construcao sem lugar quando a base se reorganiza (save antigo) fica "guardada": continua
# em Jogo.construcoes (conta no limite do tipo; a hora voltada e a obra seguem iguais), so
# nao esta no mapa. A producao rende ate o teto de sempre e so se coleta depois de por de
# volta; quartel guardado nao treina, torre guardada nao atira. Volta de graca pela loja.
# Decisoes do Allan, 23/12/2026. Nao ha botao de guardar por vontade.

## true se a entrada esta guardada (fora do mapa).
func esta_guardada(c: Dictionary) -> bool:
	return bool(c.get("guardada", false))


## As entradas guardadas (todas, ou so de um tipo), na ordem da lista.
func guardadas(tipo := "") -> Array:
	return construcoes.filter(func(c): return esta_guardada(c) and (tipo == "" or c.tipo == tipo))


## A entrada com esse id_unico ({} se nao houver).
func construcao_por_id(id: int) -> Dictionary:
	for c in construcoes:
		if int(c.id_unico) == id:
			return c
	return {}


## Guarda a construcao (a base nao achou lugar para ela). Nao confere o mapa.
func guardar_construcao(c: Dictionary) -> void:
	if esta_guardada(c):
		return
	c["guardada"] = true
	c["guardada_em"] = agora()
	estado_mudou.emit()


## Poe de volta no mapa, com o canto em "casa", de graca e com o mesmo id_unico. O quartel
## volta com a fila andando o tempo que ficou guardado. Nao confere o mapa: quem chama
## (mapa_base.por_de_volta) ja conferiu a area. false se nao estava guardada.
func devolver_construcao(c: Dictionary, casa: Vector2i) -> bool:
	if not esta_guardada(c):
		return false
	if is_same(c, quartel()):  # a fila e do quartel em uso (save antigo pode ter dois)
		var parado := decorrido(int(c.get("guardada_em", agora())))
		for t in fila:
			t.inicio += parado
			t.fim += parado
	c.casa = [casa.x, casa.y]
	c.erase("guardada")
	c.erase("guardada_em")
	estado_mudou.emit()
	return true


## Remove uma construcao removivel (ficha.removivel: o muro, lote C4) e devolve o custo
## inteiro da ficha. Nao confere o mapa: quem chama (mapa_base.remover_construcao) tira o
## no. Devolve o que voltou (recurso -> quantidade), ou {} se nao pode remover.
func remover_construcao(c: Dictionary) -> Dictionary:
	if not construcoes.has(c):
		return {}
	var f := ficha(c.tipo)
	if f == null or not f.removivel:
		return {}
	construcoes.erase(c)
	var devolvido: Dictionary = f.custo.duplicate()  # a ficha e so leitura
	for tipo in devolvido:
		adicionar(tipo, devolvido[tipo])
	estado_mudou.emit()
	return devolvido


## Ficha (so leitura) de um tipo de construcao. Guardada aqui para nao procurar o arquivo
## toda vez.
func ficha(tipo: String) -> DadosConstrucao:
	if not _fichas.has(tipo):
		_fichas[tipo] = load(PASTA_FICHAS + tipo + ".tres")
	return _fichas[tipo]


## Registra uma construcao nova na casa (canto de menor x e y). Com pronta = true ja
## nasce terminada (jogo novo); senao a obra termina daqui a tempo_obra segundos.
## Nao cobra recursos nem confere o mapa: quem chama (a loja, na Etapa 2) faz isso.
func adicionar_construcao(tipo: String, casa: Vector2i, pronta := false) -> Dictionary:
	var fim := agora() if pronta else agora() + ficha(tipo).tempo_obra
	var c := {
		"id_unico": proximo_id,
		"tipo": tipo,
		"casa": [casa.x, casa.y],
		"fim_obra": fim,
		"ultima_coleta": fim,  # a producao comeca quando a obra termina
	}
	proximo_id += 1
	construcoes.append(c)
	estado_mudou.emit()
	return c


## Dados da vila com o centro em "centro" (portao na chegada da ponte daquela vila).
static func vila_em(centro: Vector2i, fundada_em: int) -> Dictionary:
	var p: Vector2i = Mapa.no_centro_em(Mapa.CASA_CHEGADA_PONTE, centro)
	return {"centro": [centro.x, centro.y], "portao": [p.x, p.y], "fundada_em": fundada_em}


## A foto da partida para gravar (copia; so dados simples). Com a chave do mundo grande
## ligada leva tambem semente_mundo, vila e mudar_para_mundo (save v11).
func exportar_estado() -> Dictionary:
	var d := {
		"recursos": recursos.duplicate(), "construcoes": construcoes.duplicate(true),
		"heroi": heroi.duplicate(true), "modo_camera": modo_camera,
		"cena_atual": cena_atual, "saque_saida": saque_saida,
		"batalhas_desde_ataque": batalhas_desde_ataque, "proximo_id": proximo_id,
		"hora_maxima": hora_maxima, "removidos": removidos.duplicate(true), "limpar_patios": limpar_patios,
		"avisar_reorganizada": avisar_reorganizada,
		"fila": fila.duplicate(true), "exercito": exercito.duplicate(),
		"personagem": personagem.duplicate(true), "semente_rua": str(semente_rua),
	}
	if mundo_grande:
		d["semente_mundo"] = str(semente_mundo)
		d["vila"] = vila.duplicate(true)
		d["mudar_para_mundo"] = mudar_para_mundo
		d["dia"] = dia  # lote D1 (save v12): o relogio do dia, em segundos inteiros
		d["hora_do_dia"] = int(hora_do_dia)
		d["noite_resolvida"] = noite_resolvida
		d["inventario"] = inventario.duplicate()  # lote L1 (save v14)
		d["senhor"] = senhor.duplicate()
	return d


## Troca a partida pela foto carregada (ja validada pelo Save).
func aplicar_estado(d: Dictionary) -> void:
	# o centro da vila sai do save (v11) antes de a cena abrir; sem a vila (v10, chave
	# desligada) e a vila padrao
	var v = d.get("vila") if mundo_grande else null
	if v is Dictionary and v.has("centro"):
		vila = v.duplicate(true)
		centro_vila = Vector2i(int(v.centro[0]), int(v.centro[1]))
	else:
		centro_vila = Mapa.CENTRO_PADRAO
		vila = {} if v is Dictionary else vila_em(centro_vila, 0)
	recursos = d.recursos
	construcoes = d.construcoes
	heroi = d.heroi
	cena_atual = d.cena_atual
	saque_saida = d.saque_saida
	modo_camera = d.modo_camera
	modo_camera_mudou.emit(modo_camera)
	batalhas_desde_ataque = d.batalhas_desde_ataque
	proximo_id = d.proximo_id
	hora_maxima = d.hora_maxima
	removidos = d.get("removidos", [])
	limpar_patios = bool(d.get("limpar_patios", false))
	avisar_reorganizada = bool(d.get("avisar_reorganizada", false))
	fila = d.get("fila", [])
	exercito = d.get("exercito", {})
	personagem = d.get("personagem", {"nome": "", "status": Status.iniciais(), "criado": false})
	semente_rua = int(d.get("semente_rua", SEMENTE_ANTIGA_RUA))
	semente_mundo = int(d.get("semente_mundo", semente_rua))
	mudar_para_mundo = bool(d.get("mudar_para_mundo", false))
	dia = int(d.get("dia", 1))  # sem os campos (v10, chave desligada): dia 1, de manha
	hora_do_dia = float(d.get("hora_do_dia", 0))
	noite_resolvida = int(d.get("noite_resolvida", 0))
	inventario = d.get("inventario", {}).duplicate()  # lote L1: sem o campo (chave desligada), vazia
	senhor = d.get("senhor", {}).duplicate()
	_desde_marca = 0.0
	atualizar_treino()
	recursos_mudaram.emit()


## A foto "d" (exportar_estado, com a vila) com tudo o que tem casa na vila andado "dif":
## construcoes (guardadas e muros tambem), o heroi na base, as arvores e pedras limpas e o
## centro e o portao da vila. Fila, exercito, recursos e obras nao tem casa: ficam iguais.
static func deslocar_vila(d: Dictionary, dif: Vector2i) -> Dictionary:
	var n := d.duplicate(true)
	for c in n.construcoes:
		c["casa"] = [int(c.casa[0]) + dif.x, int(c.casa[1]) + dif.y]
	var b = n.heroi.get("posicoes", {}).get("base")
	if b is Dictionary and b.has("casa"):
		b["casa"] = [int(b.casa[0]) + dif.x, int(b.casa[1]) + dif.y]
	var rem := []
	for k in n.removidos:
		rem.append([int(k[0]) + dif.x, int(k[1]) + dif.y])
	n["removidos"] = rem
	var v = n.get("vila")
	if v is Dictionary and v.has("centro"):
		v["centro"] = [int(v.centro[0]) + dif.x, int(v.centro[1]) + dif.y]
		v["portao"] = [int(v.portao[0]) + dif.x, int(v.portao[1]) + dif.y]
	return n


## true se a casa ja esta em removidos (o save traz os numeros como float).
func _removida(casa: Vector2i) -> bool:
	for k in removidos:
		if int(k[0]) == casa.x and int(k[1]) == casa.y:
			return true
	return false


## Muda a vila inteira para o centro "centro" do mundo (lote M5c; quem chama e o mundo grande,
## no M5h): antes guarda a copia do save de antes do mundo, depois anda tudo a mesma diferenca
## (deslocar_vila), tira a marca mudar_para_mundo e grava. A base tem que estar fechada (o
## mapa le o centro ao abrir).
## Lote M5h1: devolve true so se gravou. Sem a copia de antes do mundo inteira nada muda; se
## gravar falha, tudo volta como era (a marca fica: tenta de novo na proxima). plano (a vila
## antiga indo para o mundo, mundo/vila_antiga.gd): "portao" (casa: o da regra, nao o
## deslocado), "removidos" (casas: trocam os da base, que eram da natureza da base), "tirar"
## (id_unico dos muros que saem, devolvendo o custo) e "no_mundo" (true: o heroi acorda ao lado
## da torre, no mundo, no modo chao).
func mudar_vila_para(centro: Vector2i, plano := {}) -> bool:
	if not Save.copiar_antes_do_mundo():
		return false  # sem a copia de antes inteira, nada muda
	var foto := _foto_da_vila()
	var arrumar: Dictionary = plano.get("arrumar", {})
	for id in arrumar:  # a arrumacao da base (Reorganizar.planejar), nas casas de antes
		var c: Dictionary = construcao_por_id(int(id))
		if c.is_empty():
			continue
		if arrumar[id].has("guardada"):
			guardar_construcao(c)
		else:
			mover_construcao(c, Vector2i(int(arrumar[id].casa[0]), int(arrumar[id].casa[1])))
	if not arrumar.is_empty():
		avisar_reorganizada = true  # M5h2: o mundo mostra "Sua base foi reorganizada" uma vez
	var d := exportar_estado()
	d["vila"] = vila if not vila.is_empty() else vila_em(centro_vila, 0)
	d = deslocar_vila(d, centro - centro_vila)
	construcoes = d.construcoes
	heroi = d.heroi
	removidos = d.removidos
	vila = d.vila
	centro_vila = centro
	if plano.has("portao"):
		vila["portao"] = [plano.portao.x, plano.portao.y]
	if plano.has("removidos"):
		removidos = []
		for k in plano.removidos:
			removidos.append([k.x, k.y])
	for id in plano.get("tirar", []):
		for c in construcoes.duplicate():
			if int(c.id_unico) == int(id) and c.tipo == TIPO_MURO_VILA:
				remover_construcao(c)  # devolve o custo do muro (5 de pedra)
	if plano.get("no_mundo", false):
		var casa: Vector2i = Mapa.no_centro_em(Mapa.CASA_INICIAL_HEROI, centro)  # ao lado da torre
		heroi.posicoes[CENA_MUNDO] = {"casa": [casa.x, casa.y], "direcao": "direita"}
		cena_atual = CENA_MUNDO
		modo_camera = "chao"
	mudar_para_mundo = false
	estado_mudou.emit()
	if Save.salvar_agora():
		return true
	_voltar_foto(foto)  # nao gravou: tudo volta como era
	return false


## Tipo do muro (lote M5h1: so muro sai pela regra da passagem).
const TIPO_MURO_VILA := "muro"


## O que mudar_vila_para() muda, copiado (para voltar se nao gravar).
func _foto_da_vila() -> Dictionary:
	return {"recursos": recursos.duplicate(true), "construcoes": construcoes.duplicate(true),
		"heroi": heroi.duplicate(true), "removidos": removidos.duplicate(true), "vila": vila.duplicate(true),
		"centro_vila": centro_vila, "mudar_para_mundo": mudar_para_mundo, "cena_atual": cena_atual,
		"modo_camera": modo_camera, "avisar_reorganizada": avisar_reorganizada}


func _voltar_foto(f: Dictionary) -> void:
	recursos = f.recursos
	construcoes = f.construcoes
	heroi = f.heroi
	removidos = f.removidos
	vila = f.vila
	centro_vila = f.centro_vila
	mudar_para_mundo = f.mudar_para_mundo
	cena_atual = f.cena_atual
	modo_camera = f.modo_camera
	avisar_reorganizada = f.avisar_reorganizada
	recursos_mudaram.emit()
	estado_mudou.emit()


## Semente nova para a rua de uma partida nova: numero grande e positivo (ate 2^63).
static func sortear_semente() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return (int(rng.randi() & 0x7FFFFFFF) << 32) | int(rng.randi())


## Troca o modo da camera ("chao": anda com o heroi; "torre": camera livre).
## Valor invalido ou igual ao atual nao faz nada.
func mudar_modo_camera(modo: String) -> void:
	if not modo in MODOS_CAMERA or modo == modo_camera:
		return
	modo_camera = modo
	modo_camera_mudou.emit(modo)
	estado_mudou.emit()


## Posicao salva do heroi nessa cena ({casa: [x, y], direcao}) ou {} se nao houver.
func posicao_heroi(cena: String) -> Dictionary:
	return heroi.posicoes.get(cena, {})


## Guarda onde o heroi esta nessa cena. So avisa o Save se mudou (nunca grava na hora).
func guardar_posicao_heroi(cena: String, casa: Vector2i, direcao: String) -> void:
	var nova := {"casa": [casa.x, casa.y], "direcao": direcao}
	if heroi.posicoes.get(cena) == nova:
		return
	heroi.posicoes[cena] = nova
	estado_mudou.emit()


## Tira vida do heroi (nunca abaixo de 0) e avisa. Devolve a vida que sobrou.
func ferir_heroi(dano: int) -> int:
	var vida: int = maxi(int(heroi.get("vida", vida_maxima_heroi())) - maxi(dano, 0), 0)
	heroi["vida"] = vida
	estado_mudou.emit()
	return vida


## Ouro juntado na rua (moedas). So vira ouro de verdade ao entrar na base pela ponte. No
## mundo grande, antes de fundar, fica guardado (vai para o save) ate a fundacao (lote M5e).
func somar_saque(qtd: int) -> void:
	if qtd <= 0:
		return
	saque_saida += qtd
	estado_mudou.emit()


## O heroi desmaiou na rua: perde o saque, volta para a base (perto da torre) com a
## vida cheia, no modo chao. Nao grava: quem chama (o Telas) grava logo depois.
func voltar_desmaiado() -> void:
	saque_saida = 0
	heroi["vida"] = vida_maxima_heroi()
	var casa: Vector2i = Mapa.no_centro_em(Mapa.CASA_INICIAL_HEROI, centro_vila)  # perto da torre, sem nada cobrindo
	heroi.posicoes["base"] = {"casa": [casa.x, casa.y], "direcao": "direita"}
	cena_atual = "base"
	modo_camera = "chao"
	estado_mudou.emit()


## O heroi desmaiou no mundo grande antes de fundar a vila (lote M5d, decisoes D5 e D7 do
## plano): acorda no mesmo lugar (a posicao do mundo fica a que ja estava guardada), com a
## vida cheia, no modo chao, e o saque continua guardado. Nao grava: quem chama (o Telas)
## grava logo depois.
func acordar_no_mundo() -> void:
	heroi["vida"] = vida_maxima_heroi()
	cena_atual = CENA_MUNDO
	modo_camera = "chao"
	estado_mudou.emit()


## Onde o heroi acorda na vila do mundo grande (o mapa usa a mesma, casa_de_nascer_na_vila): com a
## fogueira (lote F3), na casa da frente dela, com "Construir" a vista; com o castelo, ao lado da
## torre, como antes.
func casa_de_acordar_na_vila() -> Vector2i:
	var perto: Vector2i = Mapa.CASA_FRENTE_FOGUEIRA if not fogueira().is_empty() else Mapa.CASA_INICIAL_HEROI
	return Mapa.no_centro_em(perto, centro_vila)


## O heroi desmaiou no mundo grande com a vila fundada (lote M5g): perde o saque daquela saida
## e acorda em casa_de_acordar_na_vila() (ao lado da torre; na frente da fogueira, lote F3), com a
## vida cheia, no modo chao. Nao grava: quem chama (o mapa, ja no desmaio, e o Telas) grava logo depois.
func acordar_na_vila() -> void:
	saque_saida = 0
	heroi["vida"] = vida_maxima_heroi()
	var casa: Vector2i = casa_de_acordar_na_vila()
	heroi.posicoes[CENA_MUNDO] = {"casa": [casa.x, casa.y], "direcao": "direita"}  # como voltar_desmaiado
	cena_atual = CENA_MUNDO
	modo_camera = "chao"
	estado_mudou.emit()


## O saque guardado vira ouro (lote M5g: o heroi esta no 24x24 da vila do mundo). Devolve
## quanto entrou (0 = nada guardado). Nao grava: quem chama grava.
func depositar_saque() -> int:
	if saque_saida <= 0:
		return 0
	var qtd := saque_saida
	saque_saida = 0
	adicionar("ouro", qtd)
	estado_mudou.emit()
	return qtd


## Casas cujas arvores e pedras sairam pela regra (lote M5g: a trilha da vila) entram em
## removidos, sem repetir e sem render nada. Devolve quantas entraram agora.
func marcar_removidas(casas: Array) -> int:
	var novas := 0
	for k in casas:
		if not _removida(k):
			removidos.append([k.x, k.y])
			novas += 1
	if novas > 0:
		estado_mudou.emit()
	return novas


## Vida cheia de novo.
func curar_heroi() -> void:
	heroi["vida"] = vida_maxima_heroi()
	estado_mudou.emit()


## O heroi atravessou a ponte para "cena": ela vira a cena atual e o heroi aparece na
## ponta da ponte daquele lado, virado para longe dela. Entrando na base, o saque da
## saida vai para os recursos. Nao grava: quem chama (o Telas) grava logo depois.
func entrar_pela_ponte(cena: String) -> void:
	if not cena in CENAS:
		return
	var casa: Vector2i = Mapa.no_centro_em(Mapa.CASA_CHEGADA_PONTE, centro_vila) if cena == "base" \
		else MapaRua.CASA_CHEGADA_PONTE
	var direcao: String = Mapa.DIRECAO_CHEGADA_PONTE if cena == "base" else MapaRua.DIRECAO_CHEGADA_PONTE
	heroi.posicoes[cena] = {"casa": [casa.x, casa.y], "direcao": direcao}
	cena_atual = cena
	modo_camera = "chao"
	if cena == "base" and saque_saida > 0:
		var qtd := saque_saida
		saque_saida = 0
		adicionar("ouro", qtd)
	estado_mudou.emit()


## Avisa que algo da foto mudou sem passar pelas funcoes acima (ex.: o heroi andou).
## Nao grava nada: o Save decide quando gravar.
func marcar_mudanca() -> void:
	estado_mudou.emit()


## Lote D5: a noite "n" ficou resolvida (o bando da noite nao vem, ja nasceu ou o heroi desmaiou
## nela). Nunca volta para tras. Quem chama grava na hora (Save.salvar_agora).
func resolver_noite(n: int) -> void:
	if n > noite_resolvida:
		noite_resolvida = n
		estado_mudou.emit()


# ---------------------------------------------------------------- tempo real

## Hora atual em segundos Unix inteiros, pela hora do sistema (sobrevive ao app fechado).
## O jogador pode mudar o relogio do aparelho: ver "Tempo real" em docs/arquitetura.md.
func agora() -> int:
	if relogio_teste >= 0:
		return relogio_teste
	return int(Time.get_unix_time_from_system())


## Se o relogio do aparelho voltou (hora menor que a maior ja vista), recua todos os
## tempos guardados pela mesma diferenca: a obra continua faltando o mesmo tanto e a
## producao segue contando, em vez de parar ate o relogio alcancar. Chamado a cada
## segundo e depois de carregar o save. Adiantar o relogio continua sendo possivel
## (jogo offline; ver docs/arquitetura.md).
func verificar_relogio() -> void:
	var a := agora()
	if a >= hora_maxima:
		hora_maxima = a
		return
	var atraso := hora_maxima - a
	for c in construcoes:
		c.fim_obra -= atraso
		c.ultima_coleta -= atraso
		if c.has("guardada_em"):
			c.guardada_em -= atraso
	for t in fila:  # o treino continua faltando o mesmo
		t.inicio -= atraso
		t.fim -= atraso
	hora_maxima = a
	estado_mudou.emit()


func _a_cada_segundo() -> void:
	verificar_relogio()
	atualizar_treino()
	segundo_passou.emit()


## Segundos desde "desde", nunca negativo (o relogio do aparelho pode ter voltado).
func decorrido(desde: int) -> int:
	return maxi(0, agora() - desde)


func obra_pronta(c: Dictionary) -> bool:
	return agora() >= c.fim_obra


## Quanto falta para a obra terminar; 0 se ja terminou.
func segundos_para_terminar(c: Dictionary) -> int:
	return maxi(0, c.fim_obra - agora())


## Recurso guardado na construcao desde a ultima coleta: tempo x taxa, ate a capacidade.
## So conta depois de a obra terminar.
func producao_acumulada(c: Dictionary) -> int:
	var f := ficha(c.tipo)
	if not f.produz() or not obra_pronta(c):
		return 0
	var desde: int = maxi(c.ultima_coleta, c.fim_obra)
	var qtd := floori(decorrido(desde) * f.producao_por_minuto / 60.0)
	return mini(qtd, f.capacidade)


## Passa o que esta guardado na construcao para os recursos. Devolve quanto coletou.
## Guarda o resto: a contagem nova comeca do tempo que as unidades coletadas gastaram,
## e nao de agora (a 6/min, 25 s viram 2 de madeira e os 5 s que sobram continuam
## contando). Cheia e diferente: o que passou da capacidade nao produziu, recomeca agora.
func coletar(c: Dictionary) -> int:
	verificar_relogio()
	var qtd := producao_acumulada(c)
	if qtd <= 0:
		return 0
	var f := ficha(c.tipo)
	if qtd >= f.capacidade:
		c.ultima_coleta = agora()
	else:
		var desde: int = maxi(c.ultima_coleta, c.fim_obra)
		var gasto := ceili(qtd * 60.0 / f.producao_por_minuto)  # segundos que as unidades levaram
		c.ultima_coleta = mini(desde + gasto, agora())
	adicionar(ficha(c.tipo).producao_tipo, qtd)
	return qtd


# ---------------------------------------------------------------- recursos

## true se ha recursos para pagar o custo inteiro. Ex.: tem({"ouro": 100, "madeira": 50})
func tem(custo: Dictionary) -> bool:
	for tipo in custo:
		if recursos.get(tipo, 0) < custo[tipo]:
			return false
	return true


## Desconta o custo se der para pagar tudo; senao nao muda nada e devolve false.
## So emite recursos_mudaram se algum valor mudou (custo vazio ou zerado nao emite).
func gastar(custo: Dictionary) -> bool:
	if not tem(custo):
		return false
	var mudou := false
	for tipo in custo:
		if custo[tipo] != 0:
			recursos[tipo] -= custo[tipo]
			mudou = true
	if mudou:
		recursos_mudaram.emit()
		estado_mudou.emit()
	return true


## Soma (ou tira, com qtd negativa) sem nunca deixar o recurso abaixo de 0.
## So emite recursos_mudaram se o valor mudou.
func adicionar(tipo: String, qtd: int) -> void:
	var antes: int = recursos.get(tipo, 0)
	var depois := maxi(0, antes + qtd)
	if depois == antes:
		return
	recursos[tipo] = depois
	recursos_mudaram.emit()
	estado_mudou.emit()


# ---------------------------------------------------------------- relogio do dia (lote D1)
# Tempo de jogo, nao da hora do sistema: anda pelo _process so com o mundo grande aberto, fora
# de menu e com o app em primeiro plano (obras, producao e treino seguem em agora()). Numeros
# provisorios (o GDD fala em uns 10 minutos por dia).

const DURACAO_DIA_TOTAL := 600.0   ## s de um dia inteiro (dia + noite)
const DURACAO_DIA_CLARO := 420.0   ## s do dia; os ultimos DURACAO_ENTARDECER sao o entardecer
const DURACAO_ENTARDECER := 30.0
const DURACAO_AMANHECER := 30.0    ## os ultimos s da noite
const INICIO_ENTARDECER := DURACAO_DIA_CLARO - DURACAO_ENTARDECER  ## 390
const INICIO_AMANHECER := DURACAO_DIA_TOTAL - DURACAO_AMANHECER    ## 570
const PASSO_MAXIMO_DIA := 0.25     ## s no maximo por quadro (um travamento nao pula o entardecer)
const MARCAR_DIA_A_CADA := 10.0    ## s de relogio do dia entre marcas de mudanca (a gravacao e agrupada)
const FASE_DIA := "dia"
const FASE_ENTARDECER := "entardecer"
const FASE_NOITE := "noite"
const FASE_AMANHECER := "amanhecer"


## Fase na hora "hora" (segundos desde o comeco da manha).
static func fase_em(hora: float) -> String:
	if hora < INICIO_ENTARDECER:
		return FASE_DIA
	if hora < DURACAO_DIA_CLARO:
		return FASE_ENTARDECER
	if hora < INICIO_AMANHECER:
		return FASE_NOITE
	return FASE_AMANHECER


## Quanto esta escuro na hora "hora": 0 de dia, sobe ate 1 no entardecer, 1 de noite e desce
## ate 0 no amanhecer (em linha reta). Quanto isso escurece a tela e do lote D2.
static func escuro_em(hora: float) -> float:
	match fase_em(hora):
		FASE_ENTARDECER:
			return (hora - INICIO_ENTARDECER) / DURACAO_ENTARDECER
		FASE_NOITE:
			return 1.0
		FASE_AMANHECER:
			return 1.0 - (hora - INICIO_AMANHECER) / DURACAO_AMANHECER
	return 0.0


## Fase de agora: "dia", "entardecer", "noite" ou "amanhecer".
func fase() -> String:
	return fase_em(hora_do_dia)


## Escuro de agora (0 a 1).
func escuro() -> float:
	return escuro_em(hora_do_dia)


## Numero da noite de agora (a noite N e a do dia N, ate o amanhecer acabar); 0 fora da noite.
func numero_da_noite() -> int:
	return dia if fase() in [FASE_NOITE, FASE_AMANHECER] else 0


## Se o relogio do dia pode andar agora, pelas partes: com o mundo grande aberto, sem o
## "Carregando...", sem menu (loja, painel do quartel), fora do desmaio e com o app em
## primeiro plano. A previa de fundar nao e menu (o heroi anda com ela aberta).
static func relogio_anda(no_mundo: bool, carregando: bool, menu: bool, desmaio: bool, com_foco: bool) -> bool:
	return no_mundo and not carregando and not menu and not desmaio and com_foco


## Se o relogio do dia pode andar agora (a tabela do relogio_anda com o estado de verdade).
## O mundo diz se ha menu ou desmaio (mapa_mundo.relogio_parado()).
func relogio_do_dia_anda() -> bool:
	var no_mundo := mundo_grande and is_instance_valid(mapa_do_dia) and mapa_do_dia.is_inside_tree()
	if not no_mundo:
		return false
	var arvore := mapa_do_dia.get_tree()
	var telas := arvore.root.get_node_or_null("Telas")
	var carregando: bool = telas != null and bool(telas.get("trocando"))
	return relogio_anda(true, carregando, mapa_do_dia.relogio_parado(), false, _com_foco and not arvore.paused)


## Anda o relogio do dia "seg" segundos (no maximo PASSO_MAXIMO_DIA). Passou de
## DURACAO_DIA_TOTAL: comeca a manha do dia seguinte. Marca mudanca (para o Save gravar,
## agrupado) a cada MARCAR_DIA_A_CADA s e em toda troca de fase.
func avancar_relogio(seg: float) -> void:
	var passo := clampf(seg, 0.0, PASSO_MAXIMO_DIA)
	if passo <= 0.0:
		return
	var antes := fase()
	hora_do_dia += passo
	if hora_do_dia >= DURACAO_DIA_TOTAL:
		hora_do_dia -= DURACAO_DIA_TOTAL
		dia += 1  # o dia vira quando a manha comeca
		conferir_senhor()  # lote L1: no fim dos 3 dias o senhor da o machado
	_desde_marca += passo
	if fase() != antes or _desde_marca >= MARCAR_DIA_A_CADA:
		_marcar_relogio()


func _marcar_relogio() -> void:
	_desde_marca = 0.0
	relogio_marcou.emit()


func _process(delta: float) -> void:
	if relogio_do_dia_no_process and relogio_do_dia_anda():
		avancar_relogio(delta)


## Perder o foco ou pausar para o relogio do dia e marca o que ele andou desde a ultima marca
## (o Jogo vem antes do Save na arvore: o Save ja ve a mudanca e grava ao fechar). Fechar no
## PC ou o Voltar do Android so marcam (o foco fica como esta: o Voltar pode nao fechar).
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT,
			NOTIFICATION_APPLICATION_PAUSED]:
		_com_foco = false
		if _desde_marca > 0.0:
			_marcar_relogio()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN,
			NOTIFICATION_APPLICATION_RESUMED]:
		_com_foco = true
	elif what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		if _desde_marca > 0.0:  # fechar: so marca, o Save grava em seguida
			_marcar_relogio()
