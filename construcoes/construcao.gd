extends Sprite2D
## Uma construcao no mapa (castelo, torre, serraria...). So mostra: os dados vem de
## Jogo.construcoes (estado que muda) e da ficha DadosConstrucao (so leitura).
## O no fica no pe da construcao: o meio da borda de BAIXO da area (lote C2; centered =
## false, offset = -ponto de apoio), para o y_sort ordenar pela borda de baixo. Ficha sem
## textura (arte que ainda nao existe) nao desenha nada.
## O desenho segue o estagio pela hora (Jogo.estagio_desenho): conferido no tique de 1 s,
## entao a melhoria que termina (ate com o jogo fechado) troca o desenho, e a barra e o
## icone sobem ou descem junto com a altura.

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
## Lote F2: a fogueira sem arte ainda ganha um desenho provisorio feito em codigo.
const DesenhoFogueira := preload("res://fogueira/desenho_provisorio.gd")

var dados: Dictionary   ## a entrada em Jogo.construcoes (a mesma, nao uma copia)
var ficha: DadosConstrucao
var barra: Node2D  ## construcoes/barra_obra.gd: tempo que falta, em cima da arte, so na obra
var icone_cheia: Sprite2D  ## icone do recurso em cima da arte quando a producao encheu
var topo := 0.0   ## y (local) do topo do desenho: barra e icone ficam acima dele
var estagio := 0  ## estagio do desenho mostrado agora (0 = ainda nenhum)
var _tempo_quadro := 0.0  ## lote F2: s do desenho animado (para com o jogo pausado)


## Liga o no a uma construcao do estado e posiciona no mapa.
func configurar(c: Dictionary, f: DadosConstrucao, mapa: Node) -> void:
	dados = c
	ficha = f
	name = f.id.to_pascal_case()
	centered = false
	offset = -f.ponto_apoio
	set_meta("nome", f.nome)
	posicionar(mapa)
	set_meta("id_unico", c.id_unico)
	icone_cheia = Sprite2D.new()
	icone_cheia.name = "IconeCheia"
	icone_cheia.texture = ICONES.get(f.producao_tipo)
	icone_cheia.z_as_relative = false
	icone_cheia.z_index = CAMADA_ICONE
	icone_cheia.hide()
	add_child(icone_cheia)
	barra = BarraObra.new()
	barra.name = "BarraObra"
	add_child(barra)
	_trocar_desenho()
	_atualizar()
	if f.id == Jogo.TIPO_FOGUEIRA and f.textura == null:
		var d: Node2D = DesenhoFogueira.new()
		d.name = "DesenhoProvisorio"
		add_child(d)
	set_process(f.quadros > 1)


## Desenho animado (ficha com quadros > 1, a fogueira): troca o quadro a cada ms_quadro ms, pelo
## tempo do quadro (so desenho, nao e regra de jogo; para com o jogo pausado).
func _process(delta: float) -> void:
	if texture == null or ficha.quadros <= 1 or ficha.ms_quadro <= 0:
		return
	_tempo_quadro += delta
	frame = int(_tempo_quadro * 1000.0 / float(ficha.ms_quadro)) % ficha.quadros


## Poe o desenho do estagio de agora (e a barra e o icone em cima dele), se mudou.
func _trocar_desenho() -> void:
	var e := Jogo.estagio_desenho(dados)
	if e == estagio:
		return
	estagio = e
	texture = ficha.textura_do_estagio(e)
	hframes = maxi(1, ficha.quadros) if texture else 1
	topo = -ficha.ponto_apoio.y
	if texture and texture.get_image():
		topo += texture.get_image().get_used_rect().position.y
	icone_cheia.position = Vector2(0, topo - FOLGA_ICONE - 8.0)
	barra.configurar(dados, ficha, topo)


## Canto (menor x e y) da area, de dados.casa.
func dados_casa() -> Vector2i:
	return Vector2i(dados.casa[0], dados.casa[1])


## Poe o no no pe da area de dados.casa (chamado de novo quando a construcao muda de lugar).
func posicionar(mapa: Node) -> void:
	var canto := dados_casa()
	position = mapa.pe_da_area(canto, ficha.tamanho)
	set_meta("casa", canto + ficha.tamanho - Vector2i.ONE)  # casa mais perto da tela


func _ready() -> void:
	Jogo.segundo_passou.connect(_atualizar)
	set_process(ficha != null and ficha.quadros > 1)  # lote F2: so a construcao animada usa o _process


## Chamado 1 vez por segundo pelo Timer unico do Jogo (nunca em _process).
func _atualizar() -> void:
	_trocar_desenho()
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
