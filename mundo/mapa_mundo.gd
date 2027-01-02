extends "res://combate/luta_no_mapa.gd"
## O mundo grande (lote M5d; o jogo abre esta cena desde o M5h2, com a chave
## Jogo.mundo_grande ligada): 192x192 casas do gerador do M5b (mundo/mundo_grande.gd), com mar nos 4 lados.
##
## Usa, como a rua, os pedacos de 16x16 que seguem o heroi (mundo/pedacos.gd: janela montada,
## com reserva de nos, chao e objetos por nivel de corrupcao) e a luta (combate/luta_no_mapa.gd:
## entrada de ataque, estocada do joystick, bando de goblins, desmaio). Aqui o bando segue o
## heroi (seguir_heroi). O que muda da rua:
## - sem ponte e sem fosso: o mar da borda e agua (o heroi nao pisa) e nao ha saida;
## - o heroi nasce no lugar sorteado pelo gerador na faixa seca (DadosMundo.nascimento); com
##   posicao salva no mundo, volta onde estava;
## - a camera nao mostra nada fora do mundo (MARGEM_CAMERA = 0; a rua deixa 2 casas);
## - desmaiar acorda no mesmo lugar, com a vida cheia, sem perder o saque, e com um bando
##   novo (que nasce a 8 casas ou mais do heroi): a cena abre de novo pelo Telas.
## O Telas gera os dados numa thread durante o "Carregando..."; aqui so monta os pedacos.
## Lote M5e: fundar a vila. O botao "Fundar vila" do HUD abre a previa (fundar/previa_fundar.gd)
## que segue o heroi; com ela aberta ele anda, mas o toque nao ataca. Confirmar confere o lugar
## de novo e funda uma vez so (Jogo.fundar): castelo nivel 1 e torre de comando nos lugares da
## vila, o portao na ponta da cruz mais perto do caminho do mundo, sem as arvores e pedras do
## 14x14 e as do trajeto do portao ate ele (mundo/fundacao.gd: casas_limpas), o saque vira
## ouro, o heroi vai para uma casa livre ao lado da torre e o jogo grava.
## Lote M5f1: a vila no mundo.
## - chao como na base: a cruz de terra (2 casas de largura) pelo 24x24, ate o portao;
## - todas as construcoes do save aparecem (obra, nivel e coleta sao do proprio no, como na
##   base; muros com a peca dos vizinhos), e o que a base e o mundo fazem igual mora em
##   construcoes/vila_no_mapa.gd;
## - ao fundar, as casas limpas vao para Jogo.removidos (sem render nada): reabrir e
##   Jogo.mudar_vila_para() mantem;
## - toque no chao: quem produz coleta, o quartel abre o painel, no resto e a estocada;
## - modo torre: "Subir na torre" perto dela, camera livre (base/camera_base.gd) presa ao 24x24,
##   balao com o nome so na torre; la os goblins param, nao nascem e nao ferem. Construir,
##   mover, limpar, melhorar o castelo, muro e tropas ficam para o M5f2;
## - no zoom 1 (previa de fundar e torre) a janela de pedacos cresce para 5x5 (80 casas: a
##   tela de 1600 px mostra 50), montada no mesmo orcamento de 2 ms; o zoom 1 so entra quando
##   ela ficou pronta, para a tela nunca mostrar chao sem montar. Goblin nunca nasce a vista.
## Lote M5f2: construir na vila do mundo, com as mesmas regras da base (construcoes/mapa_vila.gd,
## a camada de baixo de pedacos.gd): loja e construir, por de volta a guardada, segurar e mover,
## limpar arvore e pedra, melhorar o castelo e o quartel, o muro, as tropas no patio e o
## treino. O que e do mundo grande fica nos ganchos daqui:
## - a busca de "nao fechar a vila" sai do portao e fica no 24x24 e no anel em volta;
## - chao, arvore e pedra de cada casa vem dos dados do mundo (objeto_da_casa, chao_da_casa), nao
##   so do que esta montado: a vila pode ser maior que a janela de pedacos;
## - limpar vai para Jogo.removidos (e sem_objeto): a arvore nao volta ao desmontar nem ao reabrir;
## - construir, mover ou por de volta em cima de um goblin ou moeda manda ele para a casa livre
##   mais perto (as tropas o tropas_patio ja manda);
## - levar dano fecha o painel do quartel.
## Lote M5g: caminho, saque e desmaio com a vila (sem a vila, tudo como antes).
## - trilha de terra do portao ate o caminho do mundo mais perto (mundo/trilha.gd), pela regra
##   como a cruz (nada novo no save); as arvores e pedras dela vao para Jogo.removidos sem
##   render. Ao fundar a busca anda aos poucos (CASAS_TRILHA_POR_QUADRO) e a trilha aparece
##   quando acaba; ao reabrir sai inteira atras do "Carregando...";
## - o saque vira ouro quando o heroi esta no 24x24 da vila (conferir_saque), com "+N ouro";
## - desmaiar perde o saque e acorda em casa_de_nascer_na_vila() (Jogo.acordar_na_vila, gravado
##   ja no desmaio, antes de trocar a cena);
## - goblin nao nasce no 26x26 da vila (nascer_proibido), mas pode seguir o heroi ate dentro.
## Lote D3: de noite o balao com o nome vai para a camada de cima do escuro (como a previa de
## fundar e os losangos de construir e mover); de dia volta para o mapa, como antes. As luzes da
## vila sao do escuro (noite/luzes_vila.gd).
## Lote F1: a pe, o heroi bate em arvore e pedra em qualquer lugar do mundo, antes e depois de
## fundar (natureza/bater.gd; a espada chama bater_na_natureza). As batidas ficam em "batidas",
## por casa, so na memoria. Derrubar e o limpar de sempre; o que foi derrubado entra em
## Jogo.removidos e nao volta ao desmontar o pedaco, ao reabrir nem ao fundar depois.
## Lote L1: bater so rende com a ferramenta certa na mochila (machado na arvore, picareta na
## pedra; inventario/itens.gd). Sem ela a arvore ou a pedra so treme, nao conta batida e aparece
## "Precisa de um machado" (ou picareta) em cima do heroi.
## Lote L1: o acampamento do senhor da floresta em volta do ponto de nascer (senhor/acampamento.gd,
## criado logo depois de montar a vila; ao fundar ele confere se a vila cobriu o acampamento).

const NOME_MUNDO := "mundo"      ## a mesma Jogo.CENA_MUNDO (posicao do heroi em Jogo.heroi.posicoes)
const MARGEM_CAMERA := 0         ## casas alem do mundo que a camera pode mostrar
const DIRECAO_NASCIMENTO := "baixo"
const TEXTO_DESMAIO_MUNDO := "Você desmaiou… e acordou no mesmo lugar"
const Fundacao := preload("res://mundo/fundacao.gd")
const PreviaFundar := preload("res://fundar/previa_fundar.gd")
const Escuro := preload("res://noite/escuro.gd")
const BandoNoite := preload("res://noite/bando_noite.gd")
const Bater := preload("res://natureza/bater.gd")
const Itens := preload("res://inventario/itens.gd")
const Acampamento := preload("res://senhor/acampamento.gd")
const TEXTO_SEM_FERRAMENTA := {"machado": "Precisa de um machado", "picareta": "Precisa de uma picareta"}
const TEXTO_ESPERE_SENHOR := "Espere o senhor da floresta"  ## lote L1b: "Fundar vila" enquanto ele guia
const TEXTO_BILHETE_NO_ACAMPAMENTO := "O senhor deixou um bilhete no acampamento"  ## lote L1b: fundou sem o machado
const MapaBase := preload("res://base/mapa_base.gd")
const RAIO_FORA_DO_CASTELO := 8  ## casas olhadas para tirar alguem do 4x4 do castelo (lote F2)
const DISTANCIA_CONSTRUIR_FOGUEIRA := 1.5  ## casas da borda da fogueira em que aparece "Construir" (Allan)
const MOTIVO_LUGAR_CASTELO := "lugar do castelo"  ## casa guardada para o castelo e a torre (lote F2)
const TEXTO_FOGUEIRA := "Fogueira"
const TEXTURA_TERRA_FOGUEIRA := preload("res://assets/construcoes/topdown/fogueira/fogueira_chao.png")
const TEXTO_VIRAR_CASTELO := "Virar castelo (%s, %d s)"
const JANELA_LONGE := 2          ## pedacos de cada lado no zoom 1: 5x5 = 80 casas (a tela mostra 50)
const ZOOM_LONGE := 1.0          ## zoom da previa de fundar (a torre usa o ZOOM_INICIAL da camera, 1)
const FOLGA_VISTA := 2           ## casas alem da borda da tela onde goblin tambem nao nasce
const TAMANHO_BASE := MapaBase.TAMANHO_BASE  ## o 24x24 da vila (o desenho da area usa)
const Trilha := preload("res://mundo/trilha.gd")
const MapaRua := preload("res://rua/mapa_rua.gd")
const CASAS_TRILHA_POR_QUADRO := 500  ## casas que a busca da trilha olha por quadro (~1 ms; provisorio)
const TEXTO_SAQUE := "+%d ouro"
const ALTURA_TEXTO_SAQUE := -40.0     ## px acima do pe do heroi
## Lote M5h2: a vila antiga chegou arrumada (Jogo.avisar_reorganizada). Como o da base: uma
## vez, embaixo do aviso do patio, e some so depois de aparecer inteiro.
const TEXTO_AVISO_REORGANIZADA := "Sua base foi reorganizada"
const TEXTO_AVISO_NA_LOJA := "O que ficou guardado está na loja, de graça"
const Y_AVISO_REORGANIZADA := MapaBase.Y_AVISO_REORGANIZADA
const TEMPO_AVISO_REORGANIZADA := MapaBase.TEMPO_AVISO_REORGANIZADA

@onready var camera: Camera2D = $Camera  ## camera livre do modo torre (base/camera_base.gd)
@onready var balao: Label = $Balao       ## nome do que foi tocado (so na torre)
var previa: Node2D = null     ## fundar/previa_fundar.gd aberta (null = fechada)
var camada_escuro: CanvasLayer = null  ## noite/escuro.gd (lote D2): o escuro da noite, entre o mundo e o HUD
var bando_noite: Node = null  ## noite/bando_noite.gd (lote D5): os goblins da noite
var limpas := {}              ## casas da vila sem arvore nem pedra (Fundacao.casas_limpas)
var construcoes_nos := {}     ## id_unico -> no da construcao
var sem_objeto := {}          ## casas sem arvore nem pedra: as limpas, Jogo.removidos e as das construcoes
var cruz := {}                ## casas da cruz de terra da vila (Fundacao.cruz_de_terra)
var trilha := {}              ## casas da trilha de terra do portao ate o caminho do mundo (M5g)
var _busca_trilha: RefCounted = null  ## mundo/trilha.gd andando aos poucos (null = nenhuma)
var _perto_torre := false
var _longe_pedido := ""       ## "previa" ou "torre": esperando a janela de 5x5 para o zoom 1
var _tween_balao: Tween
var aviso_reorganizada: Label = null  ## "sua base foi reorganizada" (null = nao mostrou)
var _tween_aviso: Tween
var _sem_foco := false  ## fora da janela/pausado: o tempo do aviso nao conta
var balao_acima := false  ## lote D3: o balao do nome esta por cima do escuro (de noite)
var _indice_balao := -1   ## lugar do balao no mapa (volta para ele de dia)
var batidas := {}         ## lote F1: casa -> batidas na arvore ou pedra (so na memoria, fora do save)
var golpes_na_natureza := 0  ## lote F1: quantas vezes a espada pediu para bater (os testes contam)
var fogueira: Node2D = null  ## lote F2: no da fogueira (null = sem fogueira; virou castelo ou sem vila)
var terra_fogueira: Sprite2D = null  ## lote F2: a terra batida em volta da fogueira, na camada do chao
var camada_chao: Node2D = null  ## lote F2: desenhos no chao, entre o Chao e os Objetos (embaixo de quem anda)
var acampamento: Node = null  ## lote L1: senhor/acampamento.gd (o senhor da floresta, a fogueira dele e o bilhete)


func _ready() -> void:
	if Telas.abrir_cena_salva(NOME_MUNDO):
		return
	Jogo.mapa_do_dia = self  # lote D1: o relogio do dia so anda com o mundo aberto
	tree_exiting.connect(_sair_do_relogio)
	semente = Jogo.semente_mundo
	usar_mundo(Telas.mundo_grande_de(semente))
	var salva: Dictionary = Jogo.posicao_heroi(NOME_MUNDO)
	if not salva.is_empty() and not dentro_do_mapa(Vector2i(salva.casa[0], salva.casa[1])):
		Jogo.heroi.posicoes.erase(NOME_MUNDO)  # casa fora do mundo: nasce no sorteado
		salva = {}
	var onde := casa_inicial_heroi()
	if not salva.is_empty():
		onde = Vector2i(salva.casa[0], salva.casa[1])
	if mundo.tabelas_fundar.is_empty():
		Fundacao.preparar_tabelas(mundo)  # a previa de fundar nao pode pesar (o Telas ja faz)
	montar_vila()  # antes dos pedacos (as arvores limpas nem aparecem) e do heroi (nasce livre)
	acampamento = Acampamento.new()  # lote L1: depois da vila (refaz o sem_objeto) e antes dos pedacos
	acampamento.name = "Acampamento"
	add_child(acampamento)
	acampamento.configurar(self, casa_inicial_heroi())
	if Jogo.modo_camera != "chao" and not Jogo.vila_fundada():
		Jogo.mudar_modo_camera("chao")  # antes de fundar nao ha torre
	if na_torre():
		janela = JANELA_LONGE  # abriu na torre: a janela de 5x5 ja monta atras do "Carregando..."
		camera.position = _meio_do_castelo()
		onde = casa_da_posicao(camera.position)
	atualizar_pedacos(onde, -1)  # monta a janela inteira ja (atras do "Carregando...")
	trabalho_us = 0
	_criar_heroi()
	_criar_ferramentas_da_vila()  # previa de construir, mover, area e aviso do patio (mapa_vila)
	_criar_tropas_do_patio()
	atualizar_aviso_patio()
	if Jogo.avisar_reorganizada and Jogo.vila_fundada():
		_mostrar_aviso_reorganizada()
	_criar_balao_acao()
	heroi.levou_dano.connect(_ao_levar_dano)
	_criar_escuro()
	hud.configurar_cena(NOME_MUNDO)
	balao.hide()
	camera.definir_livre(false)
	camera.toque_no_mundo.connect(_ao_tocar_torre)
	_definir_area_camera()
	heroi.camera.make_current()
	heroi.camera.reset_smoothing()
	_ligar_luta(true)  # o bando segue o heroi pelo mundo
	bando_noite = BandoNoite.new()  # lote D5: os goblins da noite
	bando_noite.name = "BandoNoite"
	add_child(bando_noite)
	bando_noite.configurar(self, goblins)
	hud.fundar_pedido.connect(abrir_previa)
	Jogo.modo_camera_mudou.connect(_aplicar_modo)
	Jogo.segundo_passou.connect(conferir_estagio_muros)
	conferir_estagio_muros()
	_aplicar_modo(Jogo.modo_camera)
	_perto_torre = perto_da_torre() or perto_da_fogueira()
	hud.definir_texto_subir(fogueira != null)
	hud.mostrar_subir(_perto_torre)


func _process(delta: float) -> void:
	super(delta)
	conferir_balao_noite()
	if heroi == null:
		return
	if _longe_pedido != "" and not ha_trabalho():
		_aplicar_longe()
	if _busca_trilha != null:
		avancar_trilha(CASAS_TRILHA_POR_QUADRO)
	conferir_saque()
	var perto := perto_da_torre() or perto_da_fogueira()
	if perto != _perto_torre:
		_perto_torre = perto
		hud.mostrar_subir(perto)


## Toque rapido do joystick: a estocada (como na rua), menos com a previa de fundar aberta.
func _ao_toque_rapido(pos_tela: Vector2) -> void:
	if previa == null:
		pedir_golpe(Mira.ESTOCADA, pos_tela)


## Toque no chao (entrada de ataque ou joystick): numa construcao que produz, coleta; no
## quartel, abre o painel; no resto, o golpe. Coletar nao golpeia.
func pedir_golpe(golpe: String, ponto_tela: Vector2) -> bool:
	if golpe == Mira.ESTOCADA and tocar_na_vila(get_viewport().get_canvas_transform().affine_inverse() * ponto_tela):
		return false
	return super(golpe, ponto_tela)


## O toque no chao em "pos_mundo" caiu numa construcao da vila que coleta ou no quartel: faz
## isso e devolve true (sem golpe). Senao false.
func tocar_na_vila(pos_mundo: Vector2) -> bool:
	if not Jogo.vila_fundada():
		return false
	return VilaNoMapa.tocar_construcao(ocupacao.get(casa_tocada(pos_mundo)), hud, true)


# ---------------------------------------------------------------- fundar a vila (M5e)

## Abre a previa de fundar (botao "Fundar vila"). Ja fundada, desmaiado ou ja aberta: nada.
## Lote L1b: com o senhor guiando (os 3 dias) nao abre; so o aviso em cima do heroi.
## A camera vai para o zoom 1 quando a janela de 5x5 ficar pronta.
func abrir_previa() -> void:
	if previa != null or Jogo.vila_fundada() or heroi == null or heroi.desmaiado:
		return
	if Jogo.senhor_segura_a_vila():
		_aviso_em_cima(TEXTO_ESPERE_SENHOR)
		return
	previa = PreviaFundar.new()
	previa.name = "PreviaFundar"
	add_child(previa)
	move_child(previa, objetos.get_index())  # por cima do chao, por baixo do heroi e da natureza
	previa.configurar(self)
	previa.confirmou.connect(fundar_aqui)
	previa.cancelou.connect(fechar_previa)
	entrada_ataque.definir_ativo(false)  # com a previa o toque nao ataca (o joystick anda)
	hud.mostrar_previa(true)
	_pedir_longe("previa")


## Um aviso curto subindo em cima do heroi, um de cada vez (o mesmo texto nao repete na tela).
func _aviso_em_cima(texto: String) -> void:
	if heroi != null and not objetos.get_children().any(func(c): return c is Label and c.text == texto):
		_mostrar_ganho(heroi.position + Vector2(0, ALTURA_TEXTO_SAQUE), texto)


## Esc (pausa): a previa de fundar fecha antes do construir e do mover (mapa_vila).
func fechar_o_aberto() -> bool:
	if previa != null:
		fechar_previa()
		return true
	return super()


## Fecha a previa (Cancelar, Voltar do Android, depois de fundar ou ao desmaiar): o toque volta
## a atacar e a camera volta ao zoom 2.
func fechar_previa() -> void:
	if previa == null:
		return
	remove_child(previa)  # sai da arvore ja (tira o texto e os botoes do HUD)
	previa.queue_free()   # pode estar no meio do sinal dela (Confirmar, Cancelar)
	previa = null
	if heroi != null and not heroi.desmaiado:
		entrada_ataque.definir_ativo(true)
	hud.mostrar_previa(false)
	_voltar_de_perto()


## Confirmar: confere de novo a casa do heroi e funda ali, uma vez so. false se nao fundou
## (lugar ruim, ja fundada, desmaiado). Depois grava na hora.
func fundar_aqui() -> bool:
	if Jogo.vila_fundada() or heroi == null or heroi.desmaiado:
		return false
	var lugar: Vector2i = heroi.casa_de(heroi.pos_mapa)
	if Fundacao.motivo_pela_tabela(mundo, lugar) != "":
		if previa != null:
			previa.atualizar(true)
		return false
	var portao := Fundacao.portao(mundo, lugar)
	if not Jogo.fundar(lugar, portao, Fundacao.casas_da_vila(mundo, lugar, portao)):
		return false
	montar_vila(false)  # a trilha sai aos poucos, sem travar a tela
	if acampamento != null:
		acampamento.depois_de_fundar(lugar)  # lote L1: a vila em cima do acampamento tira ele
	_definir_area_camera()
	_heroi_ao_lado_da_torre()
	_soltar_presos()
	fechar_previa()
	hud.configurar_cena(NOME_MUNDO)  # com a vila: construir (na torre) e tropas (no chao)
	conferir_botao_subir()  # lote F2: "Construir" ja aparece, sem esperar o proximo quadro
	if Jogo.estado_senhor() == Jogo.SENHOR_BILHETE and not Jogo.tem_item(Itens.MACHADO_VELHO):
		_aviso_em_cima(TEXTO_BILHETE_NO_ACAMPAMENTO)  # lote L1b: o senhor foi sem entregar o machado
	atualizar_aviso_patio()
	Save.salvar_agora()  # fundar e mudanca importante: grava na hora
	return true


## Poe a vila de Jogo.vila (se fundada): a cruz de terra no chao, sem as arvores e pedras das
## casas limpas, de Jogo.removidos e das construcoes (as ja montadas vao para a reserva), e
## monta as construcoes do save que ainda nao estao no mapa. Sem vila: nada.
## trilha_toda (M5g): true faz a trilha inteira agora (ao abrir, atras do "Carregando...");
## false comeca a busca, que anda CASAS_TRILHA_POR_QUADRO por quadro (ao fundar).
func montar_vila(trilha_toda := true) -> void:
	if not Jogo.vila_fundada():
		_marcar_removidos()  # lote F1: o que o heroi derrubou antes de fundar nao volta
		return
	var v: Dictionary = Jogo.vila
	var c := Vector2i(int(v.centro[0]), int(v.centro[1]))
	var p := Vector2i(int(v.portao[0]), int(v.portao[1]))
	limpas.clear()
	for k in Fundacao.casas_da_vila(mundo, c, p):  # M5f2: com a cruz ate o portao
		limpas[k] = true
	sem_objeto = limpas.duplicate()
	_marcar_removidos()
	for dados in Jogo.construcoes:
		if not Jogo.esta_guardada(dados):
			var f: DadosConstrucao = Jogo.ficha(dados.tipo)
			if f != null:
				for k in casas_da_area(Vector2i(dados.casa[0], dados.casa[1]), f.tamanho):
					sem_objeto[k] = true
	cruz.clear()
	for k in Fundacao.cruz_de_terra(c, p):
		cruz[k] = true
		if chao.get_cell_source_id(k) != -1:
			pintar_chao(k, CAMINHO[mundo.nivel_em(k)])  # a parte ja montada ganha a terra agora
	for pedaco in montados:
		var ficam: Array = []
		for s: Sprite2D in montados[pedaco]:
			var casa: Vector2i = s.get_meta("casa")
			if not sem_objeto.has(casa):
				ficam.append(s)
				continue
			ocupacao.erase(casa)
			_na_frente.erase(s)
			_clareados.erase(s)
			objetos.remove_child(s)
			_reserva.append(s)
		montados[pedaco] = ficam
	for dados in Jogo.construcoes:
		if not construcoes_nos.has(dados.id_unico) and not Jogo.esta_guardada(dados) and Jogo.ficha(dados.tipo) != null:
			_colocar(dados)
	trilha.clear()
	_busca_trilha = Trilha.new(mundo, c, p)
	if trilha_toda:
		avancar_trilha(1 << 30)


## As casas de Jogo.removidos ficam sem objeto (limpas pela torre, pela fundacao, pela trilha ou
## derrubadas a pe), com ou sem vila.
func _marcar_removidos() -> void:
	if Jogo.removidos.is_empty():
		return
	for k in Jogo.removidos:
		sem_objeto[Vector2i(int(k[0]), int(k[1]))] = true


## Anda a busca da trilha ate "limite" casas; quando acaba poe a trilha (aplicar_trilha) e
## grava. true se nao ha mais busca.
func avancar_trilha(limite: int) -> bool:
	if _busca_trilha == null:
		return true
	if not _busca_trilha.avancar(limite):
		return false
	var casas: Array[Vector2i] = _busca_trilha.casas
	_busca_trilha = null
	aplicar_trilha(casas)
	return true


## Poe a trilha: terra no chao (a parte ja montada agora; o resto ao montar, por chao_da_casa)
## e as arvores e pedras dela vao para Jogo.removidos (sem render) e saem do mapa. Grava se
## alguma casa nova foi para removidos.
func aplicar_trilha(casas: Array[Vector2i]) -> void:
	var com_objeto: Array[Vector2i] = []
	for k in casas:
		trilha[k] = true
		if mundo.objeto_em(k) != Dados.NADA:
			com_objeto.append(k)
			sem_objeto[k] = true
			_guardar_natureza(k)
		if chao.get_cell_source_id(k) != -1:
			pintar_chao(k, CAMINHO[mundo.nivel_em(k)])
	if Jogo.marcar_removidas(com_objeto) > 0:
		Save.salvar_agora()  # a trilha limpou: grava na hora (reabrir ja da o mesmo)


## true quando a trilha ja saiu (ou nao ha vila).
func trilha_pronta() -> bool:
	return _busca_trilha == null


## Monta o no de uma construcao do Jogo: o mesmo no da base (construcoes/construcao.tscn, com
## obra, nivel e coleta; o muro e muralha/muro.gd, com a peca pelos vizinhos).
func _colocar(dados: Dictionary) -> Node2D:
	var f: DadosConstrucao = Jogo.ficha(dados.tipo)
	var n: Node2D = Muro.new() if dados.tipo == TIPO_MURO else CENA_CONSTRUCAO.instantiate()
	n.configurar(dados, f, self)
	objetos.add_child(n)
	var casa := Vector2i(dados.casa[0], dados.casa[1])
	for k in casas_da_area(casa, f.tamanho):
		ocupacao[k] = n
	construcoes_nos[dados.id_unico] = n
	if dados.tipo == "castelo":
		castelo = n
	if dados.tipo == Jogo.TIPO_FOGUEIRA:
		fogueira = n
		_por_terra_fogueira(n)
	if dados.tipo == TIPO_MURO:
		muros[casa] = n
		VilaNoMapa.atualizar_muros_perto(muros, casa)
	return n


## Tique de 1 s: se o nivel do castelo mudou, os muros trocam de estagio (como na base).
func conferir_estagio_muros() -> void:
	_estagio_muros = VilaNoMapa.conferir_estagio_muros(muros, _estagio_muros)


## Depois de fundar o heroi (que estava no centro, embaixo do castelo) vai para a casa livre
## mais perto do lado da torre, como na base.
func _heroi_ao_lado_da_torre() -> void:
	var c := Vector2i(int(Jogo.vila.centro[0]), int(Jogo.vila.centro[1]))
	var perto := MapaBase.CASA_INICIAL_HEROI
	if fogueira != null:
		perto = MapaBase.CASA_FRENTE_FOGUEIRA  # lote F2: na frente da fogueira, com "Construir"
	var casa: Vector2i = heroi.casa_livre_perto(MapaBase.no_centro_em(perto, c))
	heroi.pos_mapa = Vector2(casa)
	heroi.position = heroi.mundo_de(heroi.pos_mapa)
	Jogo.guardar_posicao_heroi(NOME_MUNDO, casa, heroi.direcao)


## Goblins e moedas que ficaram embaixo de uma construcao (castelo e torre ao fundar; a nova,
## movida ou posta de volta no M5f2) vao para a casa livre mais perto.
func _soltar_presos() -> void:
	if goblins == null:
		return
	var todos: Array = goblins.todos_vivos() + goblins.moedas
	for n in todos:
		if not is_instance_valid(n) or cabe(n.pos_mapa, heroi.RAIO_PE):
			continue
		var casa: Vector2i = heroi.casa_livre_perto(heroi.casa_de(n.pos_mapa))
		n.pos_mapa = Vector2(casa)
		n.position = mundo_de(n.pos_mapa)


## Arvore e pedra da casa, menos nas casas da vila sem objeto (limpas, removidas, construcoes).
func objeto_da_casa(casa: Vector2i) -> int:
	return Dados.NADA if sem_objeto.has(casa) else mundo.objeto_em(casa)


## Chao da casa: a cruz de terra da vila e a trilha (M5g) por cima dos dados do mundo.
func chao_da_casa(casa: Vector2i) -> int:
	if trilha.has(casa):
		return Dados.CAMINHO
	return Dados.CAMINHO if cruz.has(casa) else mundo.chao_em(casa)


## Como na base: o castelo so barra o passo nas fileiras da frente (o heroi passa atras dele).
func bloqueia_passo(dono: Node, casa: Vector2i) -> bool:
	if "ficha" in dono and dono.ficha != null and not dono.ficha.barra_passo:
		return false  # lote F3: a tocha nao barra quem anda
	return VilaNoMapa.bloqueia_passo(dono, casa)


## Pe de uma construcao (o meio da borda de baixo da area), como no mapa_base.
func pe_da_area(canto: Vector2i, tamanho: Vector2i) -> Vector2:
	return VilaNoMapa.pe_da_area(self, canto, tamanho)


func casas_da_area(canto: Vector2i, tamanho: Vector2i) -> Array[Vector2i]:
	return VilaNoMapa.casas_da_area(canto, tamanho)


## Meio da area do castelo: a camera da torre olha para ele (como na base). Com a fogueira
## (lote F2), o meio dela (o mesmo meio do castelo).
func _meio_do_castelo() -> Vector2:
	if castelo == null and fogueira != null:
		return VilaNoMapa.centro_da_area(self, fogueira.dados_casa(), fogueira.ficha.tamanho)
	if castelo == null:
		return heroi.position if heroi != null else Vector2.ZERO
	return VilaNoMapa.centro_da_area(self, castelo.dados_casa(), castelo.ficha.tamanho)


# ---------------------------------------------------------------- construir na vila (M5f2)

## Primeira casa do 24x24 da vila (o desenho da area usa).
func inicio_base() -> Vector2i:
	return Fundacao.area_base(Jogo.centro_vila).position


## A busca de "nao fechar a vila" sai do portao. Sem vila: nenhuma entrada.
func entrada_da_vila() -> Vector2i:
	if not Jogo.vila_fundada():
		return Vector2i(-1, -1)
	return Vector2i(int(Jogo.vila.portao[0]), int(Jogo.vila.portao[1]))


## A busca fica no 24x24 da vila e no anel em volta (onde esta o portao).
func na_busca(casa: Vector2i) -> bool:
	return Jogo.vila_fundada() and Fundacao.area_base(Jogo.centro_vila).grow(1).has_point(casa)


## O lugar do heroi ao lado da torre (como na base) fica reservado. E onde ele acorda do desmaio:
## a mesma casa do Jogo (lote F3: na frente da fogueira enquanto ela existe).
func casa_de_nascer_na_vila() -> Vector2i:
	return Jogo.casa_de_acordar_na_vila()


## Agua, fosso e fora do mundo: nada se constroi (pelos dados, montado ou nao).
func chao_bloqueia(casa: Vector2i) -> bool:
	return not mundo.dentro(casa) or chao_da_casa(casa) in [Dados.AGUA, Dados.FOSSO]


## Livre para construir: chao bom, sem arvore nem pedra (pelos dados) e sem construcao.
func livre_para_obra(casa: Vector2i) -> bool:
	return not chao_bloqueia(casa) and objeto_da_casa(casa) == Dados.NADA and not ocupacao.has(casa)


## Passo pelos dados (a busca da passagem e as tropas): chao bom, sem arvore nem pedra, e a
## construcao da casa nao barra (o castelo libera as fileiras de tras).
func pode_andar_na_vila(casa: Vector2i) -> bool:
	if chao_bloqueia(casa) or objeto_da_casa(casa) != Dados.NADA:
		return false
	var dono = ocupacao.get(casa)
	return dono == null or not bloqueia_passo(dono, casa)


## Pedaco ainda nao montado (sem chao): o passo vem dos dados, para as tropas e a busca
## enxergarem a vila inteira. Montado: como antes.
func pode_andar(casa: Vector2i) -> bool:
	if chao.get_cell_source_id(casa) == -1 and mundo != null and mundo.dentro(casa):
		return pode_andar_na_vila(casa)
	return super(casa)


## "Árvore", "Pedra" ou "" na casa, pelos dados (conta tambem num pedaco nao montado).
func natureza_na_casa(casa: Vector2i) -> String:
	return Dados.NOMES_OBJETO[objeto_da_casa(casa)] if mundo.dentro(casa) else ""


## As construcoes montadas da vila.
func nos_da_vila() -> Array:
	return construcoes_nos.values().filter(func(n): return is_instance_valid(n))


## Construcao nova ou posta de volta: as casas dela ficam sem objeto (a arvore montada vai para
## a reserva) e o no e o mesmo de montar_vila.
func colocar_construcao(c: Dictionary) -> Node2D:
	var f: DadosConstrucao = Jogo.ficha(c.tipo)
	for k in casas_da_area(Vector2i(c.casa[0], c.casa[1]), f.tamanho):
		sem_objeto[k] = true
		_guardar_natureza(k)
	return _colocar(c)


## Arvore ou pedra limpa volta para a reserva de pedacos; construcao removida sai da lista.
func _tirar_objeto(obj: Node2D) -> void:
	if obj.has_meta("casa") and obj.get_meta("nome", "") in NATUREZA:
		_guardar_natureza(obj.get_meta("casa"))
		return
	if "dados" in obj and obj.dados is Dictionary:
		construcoes_nos.erase(obj.dados.get("id_unico"))
	super(obj)


## Tira da cena a arvore ou pedra montada na casa (vai para a reserva, como ao desmontar).
func _guardar_natureza(casa: Vector2i) -> void:
	var s = ocupacao.get(casa)
	if not (s is Sprite2D) or not s.get_meta("nome", "") in NATUREZA:
		return
	var p := casa / Dados.LADO_PEDACO
	if montados.has(p):
		montados[p].erase(s)
	ocupacao.erase(casa)
	_na_frente.erase(s)
	_clareados.erase(s)
	objetos.remove_child(s)
	_reserva.append(s)


## Limpar: como na base (Jogo.removidos, render, grava) e a casa fica sem objeto.
func limpar(obj: Node2D) -> int:
	if obj == null or not is_instance_valid(obj) or not obj.has_meta("casa"):
		return 0
	var casa: Vector2i = obj.get_meta("casa")
	var qtd := super(obj)
	if qtd > 0:
		sem_objeto[casa] = true
	return qtd


## Lote F1: a espada pede 1 batida do golpe "golpe" (do heroi em "origem", olhando para "frente").
## A arvore ou pedra mais perto dentro da area treme; na BATIDAS_PARA_DERRUBAR cai (o limpar de
## sempre). So olha as casas em volta do heroi. true se bateu em alguma.
func bater_na_natureza(golpe: String, origem: Vector2, frente: Vector2) -> bool:
	golpes_na_natureza += 1
	var alvos: Array = []
	var posicoes: Array = []
	for k in Bater.casas_em_volta(origem):
		var o = ocupacao.get(k)
		if o is Sprite2D and o.get_meta("nome", "") in NATUREZA:
			alvos.append(o)
			posicoes.append(Vector2(k))
	var i: int = Bater.escolher(golpe, origem, frente, posicoes)
	if i < 0:
		return false
	var obj: Sprite2D = alvos[i]
	var casa := Vector2i(posicoes[i])
	var precisa := Itens.ferramenta_para(String(obj.get_meta("nome", "")))
	if not Jogo.tem_ferramenta(precisa):
		_sem_ferramenta(obj, precisa)
		return false
	var n: int = int(batidas.get(casa, 0)) + 1
	if n >= Bater.BATIDAS_PARA_DERRUBAR:
		batidas.erase(casa)
		Bater.parar_tremor(obj)
		limpar(obj)
	else:
		batidas[casa] = n
		Bater.tremer(obj)
	return true


## Lote L1: bateu sem a ferramenta "precisa": o desenho so treme (sem contar batida) e o aviso
## aparece em cima do heroi.
func _sem_ferramenta(obj: Sprite2D, precisa: String) -> void:
	Bater.tremer(obj)
	if heroi != null and not objetos.get_children().any(func(c): return c is Label and c.text == TEXTO_SEM_FERRAMENTA.get(precisa)):
		_mostrar_ganho(heroi.position + Vector2(0, ALTURA_TEXTO_SAQUE), String(TEXTO_SEM_FERRAMENTA.get(precisa, "")))


func construir(tipo: String, canto: Vector2i) -> bool:
	if not super(tipo, canto):
		return false
	_soltar_presos()  # goblin ou moeda embaixo da construcao nova
	return true


# ---------------------------------------------------------------- fogueira (lote F2)

## A fogueira vira o castelo 1 (Jogo.virar_castelo: cobra uma vez so, castelo em obra e torre
## pronta). O no da fogueira sai, o do castelo e o da torre entram, e quem esta no 4x4 do
## castelo ou na casa da torre (heroi, goblins, moedas) vai para a casa livre mais perto fora
## delas. Grava na hora. false se nao virou (sem fogueira, sem recurso, ja virou).
func virar_castelo() -> bool:
	var id = Jogo.fogueira().get("id_unico", -1)
	if not Jogo.virar_castelo():
		return false
	var no_fogueira = construcoes_nos.get(id)
	if no_fogueira != null and is_instance_valid(no_fogueira):
		_tirar_objeto(no_fogueira)
	fogueira = null
	_tirar_terra_fogueira()  # some junto: nada sobra embaixo do castelo
	hud.definir_texto_subir(false)  # o botao e o selo voltam a ser da torre
	for c in Jogo.construcoes:  # o castelo e a torre novos
		if not construcoes_nos.has(c.id_unico) and not Jogo.esta_guardada(c):
			_colocar(c)
	tirar_do_castelo()
	if balao_acao != null:
		balao_acao.esconder()
	atualizar_aviso_patio()
	Save.salvar_agora()  # virar castelo e mudanca importante: grava na hora
	return true


## Camada de desenhos no chao (criada na primeira vez): fica logo depois do Chao e antes dos
## Objetos, entao tudo nela fica embaixo do heroi, dos goblins e das tropas.
func _camada_do_chao() -> Node2D:
	if camada_chao == null or not is_instance_valid(camada_chao):
		camada_chao = Node2D.new()
		camada_chao.name = "CamadaChao"
		add_child(camada_chao)
		move_child(camada_chao, objetos.get_index())
	return camada_chao


## A terra batida da fogueira "n": mesmo encaixe da fogueira (mesma posicao e offset), na camada
## do chao. Uma so: se ja existe, so muda de lugar (a vila montada de novo nao repete a terra).
func _por_terra_fogueira(n: Node2D) -> void:
	if terra_fogueira == null or not is_instance_valid(terra_fogueira):
		terra_fogueira = Sprite2D.new()
		terra_fogueira.name = "TerraFogueira"
		terra_fogueira.texture = TEXTURA_TERRA_FOGUEIRA
		terra_fogueira.centered = false
		_camada_do_chao().add_child(terra_fogueira)
	terra_fogueira.offset = -n.ficha.ponto_apoio
	terra_fogueira.position = n.position


## Tira a terra da fogueira (ao virar castelo).
func _tirar_terra_fogueira() -> void:
	if terra_fogueira != null and is_instance_valid(terra_fogueira):
		terra_fogueira.get_parent().remove_child(terra_fogueira)
		terra_fogueira.free()
	terra_fogueira = null


## Balao da fogueira (toque na visao de cima): "Virar castelo (60 madeira, 30 pedra, 30 s)" e,
## sem recurso, o que falta. Tocar duas vezes cobra uma vez so (Jogo.virar_castelo).
func mostrar_balao_fogueira() -> void:
	if fogueira == null or balao_acao == null:
		return
	var custo := _texto_custo(Jogo.CUSTO_VIRAR_CASTELO)
	balao_acao.mostrar(TEXTO_FOGUEIRA, TEXTO_VIRAR_CASTELO % [custo, Jogo.TEMPO_VIRAR_CASTELO],
		Jogo.motivo_nao_virar_castelo(), fogueira.global_position + Vector2(0, fogueira.topo), virar_castelo)


## Com a fogueira, as casas do 4x4 do castelo e a da torre nao aceitam obra (lote F2).
func motivo_lugar_guardado(casa: Vector2i) -> String:
	if fogueira != null and casas_reservadas().has(casa) and ocupacao.get(casa) != fogueira:
		return MOTIVO_LUGAR_CASTELO
	return ""


## As casas do 4x4 do castelo e a da torre de comando desta vila (casa -> true). Com a
## fogueira elas ficam guardadas para o castelo (sem obra); so o 2x2 da fogueira barra o passo.
func casas_reservadas() -> Dictionary:
	var r := {}
	var canto := MapaBase.no_centro_em(MapaBase.CANTO_CASTELO, Jogo.centro_vila)
	for k in casas_da_area(canto, Jogo.ficha("castelo").tamanho):
		r[k] = true
	r[casa_torre_comando()] = true
	return r


## Heroi, goblins e moedas no 4x4 do castelo ou na casa da torre vao para a casa livre mais
## perto fora delas (ao virar castelo). O heroi grava a posicao nova.
func tirar_do_castelo() -> void:
	if heroi == null:
		return
	var proibidas := casas_reservadas()
	if precisa_sair_do_castelo(heroi.pos_mapa, proibidas):
		var casa := casa_fora_de(heroi.casa_de(heroi.pos_mapa), proibidas)
		heroi.pos_mapa = Vector2(casa)
		heroi.position = heroi.mundo_de(heroi.pos_mapa)
		Jogo.guardar_posicao_heroi(NOME_MUNDO, casa, heroi.direcao)
	if goblins == null:
		return
	for n in goblins.vivos() + goblins.moedas:
		if is_instance_valid(n) and precisa_sair_do_castelo(n.pos_mapa, proibidas):
			n.pos_mapa = Vector2(casa_fora_de(Vector2i(roundi(n.pos_mapa.x), roundi(n.pos_mapa.y)), proibidas))
			n.position = mundo_de(n.pos_mapa)
	for n in goblins.vivos_da_noite():  # lote D5: os da noite tambem saem
		if precisa_sair_do_castelo(n.pos_mapa, proibidas):
			n.pos_mapa = Vector2(casa_fora_de(Vector2i(roundi(n.pos_mapa.x), roundi(n.pos_mapa.y)), proibidas))
			n.position = mundo_de(n.pos_mapa)


## true se quem esta em "pos" tem que sair ao virar castelo: na casa do castelo ou da torre, ou
## so encostando neles (o pe do heroi ja nao cabe ali).
func precisa_sair_do_castelo(pos: Vector2, proibidas: Dictionary) -> bool:
	return proibidas.has(Vector2i(roundi(pos.x), roundi(pos.y))) or not cabe(pos, heroi.RAIO_PE)


## Casa livre (o pe do heroi cabe) mais perto de "casa", fora das "proibidas", ate
## RAIO_FORA_DO_CASTELO casas. Se nada servir, a propria.
func casa_fora_de(casa: Vector2i, proibidas: Dictionary) -> Vector2i:
	var melhor := casa
	var melhor_d := INF
	for dy in range(-RAIO_FORA_DO_CASTELO, RAIO_FORA_DO_CASTELO + 1):
		for dx in range(-RAIO_FORA_DO_CASTELO, RAIO_FORA_DO_CASTELO + 1):
			var c := casa + Vector2i(dx, dy)
			var d := Vector2(dx, dy).length()
			if d < melhor_d and not proibidas.has(c) and cabe(Vector2(c), heroi.RAIO_PE):
				melhor = c
				melhor_d = d
	return melhor


func por_de_volta(id: int, canto: Vector2i) -> bool:
	if not super(id, canto):
		return false
	_soltar_presos()  # goblin ou moeda embaixo da construcao guardada que voltou
	return true


func mover_construcao(n: Node2D, canto: Vector2i) -> bool:
	if not super(n, canto):
		return false
	_soltar_presos()  # goblin ou moeda embaixo da construcao movida
	return true


## Levou dano (goblin): o painel do quartel fecha.
func _ao_levar_dano() -> void:
	hud.painel_quartel.fechar()


## Um pedaco desmontou: o balao de Limpar some (a arvore dele pode ir para a reserva e voltar
## em outra casa).
func _desmontar_linha(p: Vector2i) -> void:
	if balao_acao != null:
		balao_acao.esconder()
	super(p)


# ---------------------------------------------------------------- modo torre (M5f1)

## true se a camera esta no modo torre (so com a vila fundada).
func na_torre() -> bool:
	return Jogo.modo_camera == "torre" and Jogo.vila_fundada()


## Casa da torre de comando desta vila.
func casa_torre_comando() -> Vector2i:
	return MapaBase.no_centro_em(MapaBase.CASA_TORRE_COMANDO, Jogo.centro_vila)


## true se o heroi esta perto da torre de comando (aparece "Subir na torre"). Sem vila ou com a
## fogueira (lote F2: a torre so nasce ao virar castelo): false.
func perto_da_torre() -> bool:
	return Jogo.vila_fundada() and heroi != null and fogueira == null and Jogo.contar("torre_comando") > 0 \
		and VilaNoMapa.perto_da_torre(heroi, casa_torre_comando())


## Lote F2: mostra agora o botao do canto ("Construir" perto da fogueira, "Subir na torre" perto
## da torre) e o texto dele e do selo.
func conferir_botao_subir() -> void:
	_perto_torre = perto_da_torre() or perto_da_fogueira()
	hud.definir_texto_subir(fogueira != null)
	hud.mostrar_subir(_perto_torre)


## Lote F2: true se o heroi esta a ate DISTANCIA_CONSTRUIR_FOGUEIRA casa da borda do 2x2 da
## fogueira (aparece "Construir", que abre a visao de cima como a torre).
func perto_da_fogueira() -> bool:
	if fogueira == null or heroi == null:
		return false
	return VilaNoMapa.perto_da_area(heroi, fogueira.dados_casa(), fogueira.ficha.tamanho, DISTANCIA_CONSTRUIR_FOGUEIRA)


## Retangulo (pixels do mundo) das casas "r".
func _retangulo_das_casas(r: Rect2i) -> Rect2:
	var meio := Vector2(chao.tile_set.tile_size) / 2.0
	var a := Rect2(centro_da_casa(r.position) - meio, Vector2.ZERO)
	return a.expand(centro_da_casa(r.end - Vector2i.ONE) + meio)


## A camera da torre fica presa ao 24x24 da vila (sem vila: o mundo todo).
func _definir_area_camera() -> void:
	if Jogo.vila_fundada():
		camera.definir_area(_retangulo_das_casas(Fundacao.area_base(Jogo.centro_vila)))
	else:
		camera.definir_area(_area_do_mundo())


## Modo "chao": camera do heroi (zoom 2), heroi, joystick e toque andam e atacam, goblins
## soltos. Modo "torre": heroi escondido e parado, joystick e ataque desligados, goblins parados,
## e a camera livre no meio do castelo no zoom 1 quando a janela de 5x5 ficar pronta.
func _aplicar_modo(_modo: String) -> void:
	balao.hide()
	balao_acao.esconder()
	if not na_torre():
		posicionador.cancelar()  # construir e mover so na torre (como na base)
		movedor.cancelar()
	if na_torre():
		fechar_previa()
		heroi.definir_ativo(false)
		joystick.definir_ativo(false)
		entrada_ataque.definir_ativo(false)
		goblins.definir_parados(true)
		camera.position = _meio_do_castelo()
		_pedir_longe("torre")
		return
	if _longe_pedido == "torre":
		_longe_pedido = ""
	camera.definir_livre(false)
	var de_pe: bool = not heroi.desmaiado
	heroi.definir_ativo(de_pe)
	heroi.visible = true
	joystick.definir_ativo(de_pe)
	entrada_ataque.definir_ativo(de_pe and previa == null)
	goblins.definir_parados(false)
	if previa == null:
		janela = JANELA
		heroi.camera.zoom = Vector2.ONE * heroi.ZOOM_CAMERA
	heroi.camera.make_current()
	heroi.camera.reset_smoothing()


## Pede o zoom 1 ("previa" ou "torre"): a janela cresce para 5x5 e o zoom so entra quando ela
## ficar pronta (montada no orcamento de cada quadro).
func _pedir_longe(qual: String) -> void:
	janela = JANELA_LONGE
	_longe_pedido = qual
	_seguir(casa_do_foco())
	if not ha_trabalho():
		_aplicar_longe()


## A janela de 5x5 ficou pronta: entra o zoom 1 pedido.
func _aplicar_longe() -> void:
	var qual := _longe_pedido
	_longe_pedido = ""
	if qual == "previa" and previa != null:
		heroi.camera.zoom = Vector2.ONE * ZOOM_LONGE
	elif qual == "torre" and na_torre():
		heroi.visible = false
		camera.recomecar(_meio_do_castelo())
		camera.make_current()
		camera.definir_livre(true)


## A previa fechou: volta ao zoom 2 e a janela de 3x3 (na torre fica como esta).
func _voltar_de_perto() -> void:
	if _longe_pedido == "previa":
		_longe_pedido = ""
	if na_torre():
		return
	janela = JANELA
	if heroi != null:
		heroi.camera.zoom = Vector2.ONE * heroi.ZOOM_CAMERA


## Na torre a janela segue a camera; no chao, o heroi.
func casa_do_foco() -> Vector2i:
	if na_torre():
		return casa_da_posicao(camera.position)
	return super()


## Toque com a camera da torre (so vale no modo torre): com a previa de construir aberta, ela
## vai para o toque; arvore e pedra mostram Limpar, o muro Remover e o castelo Melhorar (M5f2);
## quem produz coleta, o quartel abre o painel, o resto mostra o nome no balao.
func _ao_tocar_torre(pos_mundo: Vector2) -> void:
	if not na_torre() or hud.painel_aberto():
		return
	if posicionador.ativo:
		posicionador.mover_para_ponto(pos_mundo)  # a previa de construir vai para o toque
		return
	balao.hide()
	balao_acao.esconder()
	var obj: Node = ocupacao.get(casa_tocada(pos_mundo))
	if obj != null and obj == fogueira:
		mostrar_balao_fogueira()
		return
	if _acao_na_torre(obj):
		return  # limpar, remover o muro e melhorar o castelo (mapa_vila)
	if obj == null or VilaNoMapa.tocar_construcao(obj, hud, true):
		return
	var tem_ficha: bool = "ficha" in obj and obj.ficha != null
	var nome: String = obj.ficha.nome if tem_ficha else str(obj.get_meta("nome", ""))
	var ponto: Vector2 = obj.global_position + (Vector2(0, obj.topo) if "topo" in obj else Vector2(0, -44))
	_tween_balao = VilaNoMapa.mostrar_balao(balao, nome, ponto, _tween_balao)


## Antes de o bando nascer: na torre ele ja comeca parado (nao nasce ninguem).
func _preparar_bando(g: Node) -> void:
	g.parados = na_torre()


## Goblin nao nasce no 26x26 da vila (M5g; nem o bando de abertura). Sem vila: em todo lugar.
func nascer_proibido(casa: Vector2i) -> bool:
	return Jogo.vila_fundada() and Fundacao.area(Jogo.centro_vila).has_point(casa)


## true se a casa aparece na tela agora (com FOLGA_VISTA casas a mais): goblin nao nasce ali.
func a_vista(casa: Vector2i) -> bool:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return false
	var tam: Vector2 = get_viewport_rect().size / cam.zoom
	var folga := FOLGA_VISTA * float(chao.tile_set.tile_size.x)
	return Rect2(cam.get_screen_center_position() - tam / 2.0, tam).grow(folga).has_point(centro_da_casa(casa))


# ---------------------------------------------------------------- resto

## Saque (M5g): com a vila, o heroi no 24x24 dela (em qualquer nivel do castelo) leva o saque
## para o ouro, uma vez, com "+N ouro" em cima dele, e grava na hora. Devolve quanto (0 = nada).
## O _process confere a cada quadro e o bando chama logo depois de pegar moeda.
func conferir_saque() -> int:
	if not Jogo.vila_fundada() or Jogo.saque_saida <= 0 or heroi == null or heroi.desmaiado:
		return 0
	if not Fundacao.area_base(Jogo.centro_vila).has_point(heroi.casa_de(heroi.pos_mapa)):
		return 0
	var qtd := Jogo.depositar_saque()
	if qtd > 0:
		_mostrar_ganho(heroi.position + Vector2(0, ALTURA_TEXTO_SAQUE), TEXTO_SAQUE % qtd)
		Save.salvar_agora()  # o saque virou ouro: grava na hora
	return qtd


## Heroi com vida 0: fecha a previa e desmaia como na rua (luta_no_mapa). Com a vila (M5g) o
## saque se perde e o heroi ja acorda ao lado da torre, gravado agora: fechar o app durante o
## desmaio nao devolve o saque.
func _ao_desmaiar() -> void:
	fechar_previa()
	super()
	if Jogo.numero_da_noite() > 0:
		Jogo.resolver_noite(Jogo.numero_da_noite())  # lote D5: o bando da noite nao vem nesta noite
		Save.salvar_agora()
	if Jogo.vila_fundada():
		Jogo.acordar_na_vila()  # antes de trocar a cena (o Telas faz de novo, igual)
		Save.salvar_agora()


## Sem vila: acorda no mesmo lugar. Com a vila: o texto da rua (o saque se perdeu).
func texto_desmaio() -> String:
	return MapaRua.TEXTO_DESMAIO if Jogo.vila_fundada() else TEXTO_DESMAIO_MUNDO


## Abre o mundo de novo pelo Telas, com um bando novo. Sem vila "desmaio_mundo" (mesmo lugar,
## vida cheia, saque guardado); com a vila "desmaio_vila" (ao lado da torre, sem o saque).
func _depois_do_desmaio() -> void:
	Telas.ir_para(NOME_MUNDO, "desmaio_vila" if Jogo.vila_fundada() else "desmaio_mundo")


func nome_cena() -> String:
	return NOME_MUNDO


## Sem fosso no mundo grande (o mar da borda e agua comum).
func no_fosso(_casa: Vector2i) -> bool:
	return false


## Onde o gerador sorteou o nascimento (na faixa seca, perto do centro).
func casa_inicial_heroi() -> Vector2i:
	return mundo.nascimento


func direcao_inicial_heroi() -> String:
	return DIRECAO_NASCIMENTO


## O mundo inteiro, sem margem (MARGEM_CAMERA): a camera para na borda do mundo.
func _area_do_mundo() -> Rect2:
	var r := _casas_do_mundo().grow(MARGEM_CAMERA)
	var meio_tile := Vector2(chao.tile_set.tile_size) / 2.0
	var a := Rect2(chao.to_global(chao.map_to_local(r.position) - meio_tile), Vector2.ZERO)
	return a.expand(chao.to_global(chao.map_to_local(r.end - Vector2i.ONE) + meio_tile))


# ---------------------------------------------------------------- aviso da vila arrumada (M5h2)

## Texto do aviso: com alguma construcao guardada, diz tambem que ela esta na loja, de graca.
static func texto_aviso_reorganizada(construcoes: Array) -> String:
	for c in construcoes:
		if bool(c.get("guardada", false)):
			return "%s\n%s" % [TEXTO_AVISO_REORGANIZADA, TEXTO_AVISO_NA_LOJA]
	return TEXTO_AVISO_REORGANIZADA


## Aviso de uma vez embaixo dos outros avisos do topo; some sozinho depois de um tempo.
func _mostrar_aviso_reorganizada() -> void:
	aviso_reorganizada = Label.new()
	aviso_reorganizada.name = "AvisoReorganizada"
	aviso_reorganizada.text = texto_aviso_reorganizada(Jogo.construcoes)
	aviso_reorganizada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso_reorganizada.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_faixa_no_topo(aviso_reorganizada, Y_AVISO_REORGANIZADA)
	aviso_reorganizada.offset_bottom = Y_AVISO_REORGANIZADA + ALTURA_AVISO * aviso_reorganizada.get_line_count()
	hud.get_node("Raiz").add_child(aviso_reorganizada)
	# some enquanto a loja ou o painel do quartel esta aberto (o tempo para junto)
	for p in [hud.loja, hud.painel_quartel]:
		if p != null:
			p.visibility_changed.connect(_atualizar_aviso_reorganizada)
	var t := aviso_reorganizada.create_tween()
	t.tween_interval(TEMPO_AVISO_REORGANIZADA)
	t.tween_property(aviso_reorganizada, "modulate:a", 0.0, 0.5)
	t.tween_callback(_aviso_reorganizada_visto)
	_tween_aviso = t
	_sem_foco = MapaBase.sem_foco_ao_abrir(OS.has_feature("mobile"), DisplayServer.get_name() == "headless",
		get_window().has_focus())
	_atualizar_aviso_reorganizada()


## Como na base: aparece so sem a loja e o painel do quartel abertos; escondido ou fora da
## janela, o tempo dele para.
func _atualizar_aviso_reorganizada() -> void:
	if aviso_reorganizada == null or not Jogo.avisar_reorganizada:
		return
	var pode: bool = not hud.painel_aberto()
	aviso_reorganizada.visible = pode
	if _tween_aviso != null and _tween_aviso.is_valid():
		if pode and not _sem_foco:
			_tween_aviso.play()
		else:
			_tween_aviso.pause()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT,
			NOTIFICATION_APPLICATION_PAUSED]:
		_sem_foco = true
		_atualizar_aviso_reorganizada()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN,
			NOTIFICATION_APPLICATION_RESUMED]:
		_sem_foco = false
		_atualizar_aviso_reorganizada()


## Lote D2: o escuro da noite (noite/escuro.gd) entre o mundo e o HUD. O HUD do mundo sobe para
## a camada Escuro.CAMADA_HUD (a base e a rua continuam com o HUD na camada de sempre e sem noite).
func _criar_escuro() -> void:
	hud.layer = Escuro.CAMADA_HUD
	camada_escuro = Escuro.new()
	camada_escuro.name = "Escuro"
	add_child(camada_escuro)
	camada_escuro.configurar(self)


## Lote D3: de noite o balao do nome vai para cima do escuro; de dia volta para o lugar dele.
func conferir_balao_noite() -> void:
	var n: bool = camada_escuro != null and camada_escuro.ativo()
	if n == balao_acima or balao == null:
		return
	balao_acima = n
	if n:
		_indice_balao = balao.get_index()
		balao.reparent(camada_escuro.acima, false)  # a camada segue a camera: a posicao e a mesma
	else:
		balao.reparent(self, false)
		move_child(balao, _indice_balao)


## Lote D1: o relogio do dia para com a loja ou o painel do quartel aberto e no desmaio
## (a previa de fundar nao para: o heroi anda com ela).
func relogio_parado() -> bool:
	return (hud != null and hud.painel_aberto()) or tela_desmaio != null or (heroi != null and heroi.desmaiado)


func _sair_do_relogio() -> void:
	if Jogo.mapa_do_dia == self:
		Jogo.mapa_do_dia = null


## O aviso apareceu inteiro: some e nao volta (grava junto com a proxima gravacao).
func _aviso_reorganizada_visto() -> void:
	aviso_reorganizada.hide()
	Jogo.avisar_reorganizada = false
	Jogo.marcar_mudanca()
