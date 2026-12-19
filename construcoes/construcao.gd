extends Sprite2D
## Uma construcao no mapa (castelo, torre, serraria...). So mostra: os dados vem de
## Jogo.construcoes (estado que muda) e da ficha DadosConstrucao (so leitura).
## O no fica no pe da construcao (centered = false, offset = -ponto de apoio) para o
## y_sort funcionar. Ficha sem textura (arte que ainda nao existe) nao desenha nada.

const ALFA_EM_OBRA := 0.6  ## enquanto a obra nao termina, a construcao fica meio transparente
const BarraObra := preload("res://construcoes/barra_obra.gd")
const NumeroDano := preload("res://combate/numero_dano.gd")
const ICONES := {
	"ouro": preload("res://assets/ui/icones/ouro.png"),
	"madeira": preload("res://assets/ui/icones/madeira.png"),
	"pedra": preload("res://assets/ui/icones/pedra.png"),
	"comida": preload("res://assets/ui/icones/comida.png"),
}
const CAMADA_ICONE := 40          ## acima de todo o mapa, como a barra da obra
const FOLGA_ICONE := 4.0          ## px entre o topo da arte e o icone
const TEXTO_COLETA := "+%d %s"    ## "+30 madeira"
const TAMANHO_TEXTO_COLETA := 12
const COR_TEXTO_COLETA := Color(1, 0.97, 0.88)
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")

var dados: Dictionary   ## a entrada em Jogo.construcoes (a mesma, nao uma copia)
var ficha: DadosConstrucao
var barra: Node2D  ## construcoes/barra_obra.gd: tempo que falta, em cima da arte, so na obra
var icone_cheia: Sprite2D  ## icone do recurso em cima da arte quando a producao encheu
var topo := 0.0   ## y (local) do topo do desenho: barra e icone ficam acima dele


## Liga o no a uma construcao do estado e posiciona no mapa.
func configurar(c: Dictionary, f: DadosConstrucao, mapa: Node) -> void:
	dados = c
	ficha = f
	name = f.id.to_pascal_case()
	texture = f.textura
	centered = false
	offset = -f.ponto_apoio
	set_meta("nome", f.nome)
	posicionar(mapa)
	set_meta("id_unico", c.id_unico)
	topo = -f.ponto_apoio.y
	if f.textura and f.textura.get_image():
		topo += f.textura.get_image().get_used_rect().position.y
	icone_cheia = Sprite2D.new()
	icone_cheia.name = "IconeCheia"
	icone_cheia.texture = ICONES.get(f.producao_tipo)
	icone_cheia.z_as_relative = false
	icone_cheia.z_index = CAMADA_ICONE
	icone_cheia.position = Vector2(0, topo - FOLGA_ICONE - 8.0)
	icone_cheia.hide()
	add_child(icone_cheia)
	barra = BarraObra.new()
	barra.name = "BarraObra"
	add_child(barra)
	barra.configurar(c, f, topo)
	_atualizar()


## Poe o no no pe da area de dados.casa (chamado de novo quando a construcao muda de lugar).
func posicionar(mapa: Node) -> void:
	var canto := Vector2i(dados.casa[0], dados.casa[1])
	var frente := canto + ficha.tamanho - Vector2i.ONE  # casa mais perto da tela
	position = (mapa.centro_da_casa(canto) + mapa.centro_da_casa(frente)) / 2.0
	set_meta("casa", frente)


func _ready() -> void:
	Jogo.segundo_passou.connect(_atualizar)


## Chamado 1 vez por segundo pelo Timer unico do Jogo (nunca em _process).
func _atualizar() -> void:
	var pronta := Jogo.obra_pronta(dados)
	self_modulate.a = 1.0 if pronta else ALFA_EM_OBRA  # self_: a barra nao fica transparente
	barra.atualizar()
	icone_cheia.visible = cheia()


## true se produz e ja encheu (guardou a capacidade inteira): mostra o icone.
func cheia() -> bool:
	return ficha.produz() and Jogo.producao_acumulada(dados) >= ficha.capacidade


## Toque na construcao: passa o que esta guardado para os recursos (qualquer quantidade,
## nao so cheia), grava na hora (coletar e mudanca importante: fechar logo depois nao
## pode perder a coleta) e mostra "+N recurso" subindo. Devolve quanto coletou (0 = nada).
func coletar() -> int:
	var qtd := Jogo.coletar(dados)
	if qtd > 0:
		Save.salvar_agora()
		var n := NumeroDano.mostrar(get_parent(), global_position + Vector2(0, topo - 4.0), qtd, COR_TEXTO_COLETA)
		n.text = TEXTO_COLETA % [qtd, ficha.producao_tipo]
		n.add_theme_font_override("font", FONTE)
		n.add_theme_font_size_override("font_size", TAMANHO_TEXTO_COLETA)
		n.position = global_position + Vector2(0, topo - 4.0) - n.get_minimum_size() / 2.0
		n.name = "TextoColeta"
	_atualizar()
	return qtd
