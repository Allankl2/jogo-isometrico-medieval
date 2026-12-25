extends "res://combate/luta_no_mapa.gd"
## A rua: area de luta fora da base. Comeca na outra ponta da ponte, com o fosso atras
## (na borda de x menor). Voltar pela ponte leva para a base (autoload Telas).
## Lote M2 do mapa novo: a rua sai do gerador do mundo por semente (mundo/gerador_mundo.gd),
## com 3x3 pedacos de 16x16 casas. A semente e da partida (Jogo.semente_rua; save antigo:
## 2027). O Telas gera os dados em segundo plano durante o "Carregando..."; a rua so monta
## os pedacos (chao e objetos, com reserva de nos: desmontar e montar nao cria no novo).
## Lote M4: ficam montados os 3x3 pedacos em volta do heroi (perto da borda a janela anda
## para dentro: na rua 3x3 ficam sempre os 9). A janela so muda quando o heroi passa
## FOLGA_PEDACO casas da borda do pedaco; montar e desmontar vao uma linha de casas por vez,
## no maximo ORCAMENTO_US por quadro. Casa ainda nao montada nao deixa andar. No APK de
## teste (marca "medidor") a rua tem LADO_PEDACOS_TESTE pedacos de lado, para medir isso.
## Cada casa tem um nivel de corrupcao (rua/bioma.gd): perto da ponte terra seca,
## longe roxo. O nivel escolhe o chao, o caminho, a agua, a arvore e a pedra
## (tabela em assets/LISTA.md).
## Lote M5f1: os pedacos (mundo/pedacos.gd) e a luta (combate/luta_no_mapa.gd) sairam daqui
## para o mundo grande usar tambem; a rua herda os dois e ficou igual.

const Bioma := preload("res://rua/bioma.gd")
const Gerador := preload("res://mundo/gerador_mundo.gd")

const NOME_CENA := "rua"
const LADO_PEDACOS := 3      ## pedacos de lado (provisorio; o mundo grande vem depois)
const TAMANHO := LADO_PEDACOS * Dados.LADO_PEDACO  ## casas de lado da rua normal (48)
## Rua maior, escondida, so no APK de teste (Allan, 22/12): mede montar e desmontar
## andando. A ponte fica na mesma linha da rua normal. Provisorio.
const LADO_PEDACOS_TESTE := 8
const MARCA_APK_TESTE := "medidor"
## So para testes: > 0 troca o lado da rua (em pedacos).
static var lado_forcado := 0
const LARGURA_FOSSO := Gerador.LARGURA_FOSSO  ## o fosso fica nas colunas x = 0 e 1
const LINHA_PONTE := TAMANHO / 2
## Ponte 2x2: 2 casas de largura (linhas 24 e 25) por 2 de fosso.
const LARGURA_PONTE := 2
const CASAS_PONTE: Array[Vector2i] = [Vector2i(0, LINHA_PONTE), Vector2i(1, LINHA_PONTE),
	Vector2i(0, LINHA_PONTE + 1), Vector2i(1, LINHA_PONTE + 1)]
## Fim da ponte (as 2 casas da ponta): volta para a base.
const CASAS_SAIDA_PONTE: Array[Vector2i] = [Vector2i(0, LINHA_PONTE), Vector2i(0, LINHA_PONTE + 1)]
const CASA_SAIDA_PONTE := Vector2i(0, LINHA_PONTE)
## Onde o heroi aparece ao sair da base: logo depois da ponte, virado para longe dela.
const CASA_CHEGADA_PONTE := Vector2i(LARGURA_FOSSO, LINHA_PONTE)
const DIRECAO_CHEGADA_PONTE := "direita"
## A corrupcao e medida a partir da ponta da ponte do lado da rua.
const ORIGEM_CORRUPCAO := Vector2i(LARGURA_FOSSO - 1, LINHA_PONTE)
const LIVRE_PERTO_DA_PONTE := Gerador.LIVRE_PERTO_DA_PONTE  ## casas sem objeto em volta da chegada

## Desmaio (vida 0 na rua)
const TEXTO_DESMAIO := "Você desmaiou… o saque se perdeu"

var bioma: RefCounted
var seta_ponte: Control      ## ui/seta_borda.gd: aponta a ponte quando ela sai da tela


func _init() -> void:
	tamanho = TAMANHO


func _ready() -> void:
	if Telas.abrir_cena_salva(NOME_CENA):
		return
	semente = Jogo.semente_rua
	usar_mundo(Telas.mundo_da_rua(semente, lado_pedacos()))
	bioma = Bioma.new(semente)
	var salva: Dictionary = Jogo.posicao_heroi(NOME_CENA)
	var onde := casa_inicial_heroi()
	if not salva.is_empty():
		onde = Vector2i(salva.casa[0], salva.casa[1])
	atualizar_pedacos(onde, -1)  # monta a janela inteira ja (atras do "Carregando...")
	trabalho_us = 0  # o medidor mede so a montagem durante o jogo
	_montar_ponte(CASAS_PONTE, CASAS_SAIDA_PONTE, "base")
	_criar_heroi()
	hud.configurar_cena(NOME_CENA)
	if Jogo.modo_camera != "chao":
		Jogo.mudar_modo_camera("chao")  # na rua nao ha torre
	heroi.camera.make_current()
	heroi.camera.reset_smoothing()
	_ligar_luta()  # entrada de ataque, estocada do joystick, desmaio e o bando
	seta_ponte = preload("res://ui/seta_borda.gd").new()
	seta_ponte.name = "SetaPonte"
	hud.get_node("Raiz").add_child(seta_ponte)
	seta_ponte.configurar((centro_da_casa(CASAS_SAIDA_PONTE[0]) + centro_da_casa(CASAS_SAIDA_PONTE[1])) / 2.0,
		"Ponte para a base")


## Vida 0 na rua: o aviso do desmaio e a volta para a base sem o saque.
func texto_desmaio() -> String:
	return TEXTO_DESMAIO


func _depois_do_desmaio() -> void:
	Telas.ir_para("base", "desmaio")


func nome_cena() -> String:
	return NOME_CENA


## true se a casa e do fosso (agua entre a rua e a base).
func no_fosso(casa: Vector2i) -> bool:
	return dentro_do_mapa(casa) and casa.x < LARGURA_FOSSO


func casa_inicial_heroi() -> Vector2i:
	return CASA_CHEGADA_PONTE


func direcao_inicial_heroi() -> String:
	return DIRECAO_CHEGADA_PONTE


## Pedacos de lado da rua: 3; no APK de teste, LADO_PEDACOS_TESTE.
static func lado_pedacos() -> int:
	if lado_forcado > 0:
		return lado_forcado
	return LADO_PEDACOS_TESTE if OS.has_feature(MARCA_APK_TESTE) else LADO_PEDACOS
