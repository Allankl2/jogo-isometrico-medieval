extends Sprite2D
## Uma construcao no mapa (castelo, torre, serraria...). So mostra: os dados vem de
## Jogo.construcoes (estado que muda) e da ficha DadosConstrucao (so leitura).
## O no fica no pe da construcao (centered = false, offset = -ponto de apoio) para o
## y_sort funcionar. Ficha sem textura (arte que ainda nao existe) nao desenha nada.

const ALFA_EM_OBRA := 0.6  ## enquanto a obra nao termina, a construcao fica meio transparente
const BarraObra := preload("res://construcoes/barra_obra.gd")

var dados: Dictionary   ## a entrada em Jogo.construcoes (a mesma, nao uma copia)
var ficha: DadosConstrucao
var barra: Node2D  ## construcoes/barra_obra.gd: tempo que falta, em cima da arte, so na obra


## Liga o no a uma construcao do estado e posiciona no mapa.
func configurar(c: Dictionary, f: DadosConstrucao, mapa: Node) -> void:
	dados = c
	ficha = f
	name = f.id.to_pascal_case()
	texture = f.textura
	centered = false
	offset = -f.ponto_apoio
	var canto := Vector2i(c.casa[0], c.casa[1])
	var frente := canto + f.tamanho - Vector2i.ONE  # casa mais perto da tela
	position = (mapa.centro_da_casa(canto) + mapa.centro_da_casa(frente)) / 2.0
	set_meta("nome", f.nome)
	set_meta("casa", frente)
	set_meta("id_unico", c.id_unico)
	barra = BarraObra.new()
	barra.name = "BarraObra"
	add_child(barra)
	barra.configurar(c, f)
	_atualizar()


func _ready() -> void:
	Jogo.segundo_passou.connect(_atualizar)


## Chamado 1 vez por segundo pelo Timer unico do Jogo (nunca em _process).
func _atualizar() -> void:
	var pronta := Jogo.obra_pronta(dados)
	self_modulate.a = 1.0 if pronta else ALFA_EM_OBRA  # self_: a barra nao fica transparente
	barra.atualizar()
