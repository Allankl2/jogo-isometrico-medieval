extends Sprite2D
## Um muro 1x1 da base (lote C4). Leve de proposito: um Sprite2D so, sem Timer, barra de
## obra nem icone, para muitos muros nao pesarem no celular (meta 60 FPS). O muro fica
## pronto na hora (tempo_obra 0 na ficha).
## A peca sai dos 4 vizinhos (outros muros), pela regra do COMO_USAR.md (secao Muralha), e o
## estagio do desenho segue o nivel do castelo (Jogo.estagio_desenho). Quem chama mostrar() e
## o mapa: quando um muro entra ou sai do lado e quando o nivel do castelo muda.
## O no fica no pe da casa (meio da borda de baixo), como as outras construcoes: y_sort,
## transparencia (C3) e toque funcionam igual. O desenho com poste e meia peca e uma imagem
## so, montada uma vez por combinacao e estagio e guardada para todos os muros.

const PASTA := "res://assets/construcoes/topdown/muralha/"
const POSTE := "poste"
const HORIZONTAL := "horizontal"
const VERTICAL := "vertical"
const MEIO_DIREITA := "meio_direita"
const MEIO_ESQUERDA := "meio_esquerda"
## Pe de cada peca, em px da imagem (COMO_USAR.md). O vertical e a casa inteira (32x32): o
## pe e o meio da borda de baixo dela, como nas outras construcoes 1x1.
const PE := {"poste": Vector2(32, 88), "horizontal": Vector2(16, 56), "vertical": Vector2(16, 32)}
const TAMANHO_POSTE := Vector2i(64, 96)
## Onde a meia peca (32x64, pe 16, 56) entra na imagem do poste: o pe dela no pe do poste.
const CANTO_MEIA := Vector2i(16, 32)

var dados: Dictionary   ## a entrada em Jogo.construcoes (a mesma, nao uma copia)
var ficha: DadosConstrucao
var estagio := 0        ## estagio do desenho mostrado agora (0 = ainda nenhum)
var peca := {}          ## {"base": poste/horizontal/vertical, "meia": ""/meio_.../horizontal}
var topo := 0.0         ## y (local) do topo do desenho: o balao de remover fica acima dele

static var _texturas := {}  ## "base/meia/estagio" -> Texture2D (montada uma vez)
static var _topos := {}     ## a mesma chave -> y do primeiro pixel pintado


## A peca pelos vizinhos (true = ha muro na casa do lado). Regra do COMO_USAR.md:
## - so esquerda e direita: muro_horizontal (repete para os lados);
## - so cima e baixo: muro_vertical (repete para cima e para baixo);
## - o resto (sozinho, ponta, canto, T, cruz): poste. Por baixo dele, na mesma casa, a meia
##   peca do lado para onde o muro segue: muro_meio_direita, muro_meio_esquerda, ou o
##   muro_horizontal inteiro se segue para os dois lados; nada se nao segue para os lados.
static func peca_por_vizinhos(cima: bool, baixo: bool, esquerda: bool, direita: bool) -> Dictionary:
	if esquerda and direita and not cima and not baixo:
		return {"base": HORIZONTAL, "meia": ""}
	if cima and baixo and not esquerda and not direita:
		return {"base": VERTICAL, "meia": ""}
	var meia := ""
	if esquerda and direita:
		meia = HORIZONTAL
	elif direita:
		meia = MEIO_DIREITA
	elif esquerda:
		meia = MEIO_ESQUERDA
	return {"base": POSTE, "meia": meia}


## Desenho da peca no estagio e (1 a 4). Poste com meia peca: as duas numa imagem so (a meia
## por baixo), montada na primeira vez e guardada.
static func textura_da_peca(p: Dictionary, e: int) -> Texture2D:
	var chave := _chave(p, e)
	if _texturas.has(chave):
		return _texturas[chave]
	var tex: Texture2D = arquivo(p.base, e)
	if p.base == POSTE and p.meia != "":
		var img := Image.create_empty(TAMANHO_POSTE.x, TAMANHO_POSTE.y, false, Image.FORMAT_RGBA8)
		var meia := arquivo(p.meia, e).get_image()
		meia.convert(Image.FORMAT_RGBA8)
		img.blend_rect(meia, Rect2i(Vector2i.ZERO, meia.get_size()), CANTO_MEIA)
		var poste := tex.get_image()
		poste.convert(Image.FORMAT_RGBA8)
		img.blend_rect(poste, Rect2i(Vector2i.ZERO, poste.get_size()), Vector2i.ZERO)
		tex = ImageTexture.create_from_image(img)
	_texturas[chave] = tex
	var img_topo := tex.get_image()
	_topos[chave] = float(img_topo.get_used_rect().position.y) if img_topo else 0.0
	return tex


## O PNG de uma peca no estagio e (fora de 1 a 4: o mais perto).
static func arquivo(nome: String, e: int) -> Texture2D:
	return load(PASTA + "muro_%s_estagio%d.png" % [nome, clampi(e, 1, 4)])


static func _chave(p: Dictionary, e: int) -> String:
	return "%s/%s/%d" % [p.base, p.meia, e]


## Liga o no a um muro do estado e posiciona no mapa (mesma assinatura da construcao).
func configurar(c: Dictionary, f: DadosConstrucao, mapa: Node) -> void:
	dados = c
	ficha = f
	name = "Muro%d" % int(c.id_unico)
	centered = false
	set_meta("nome", f.nome)
	set_meta("id_unico", c.id_unico)
	posicionar(mapa)


## Casa do muro (de dados.casa).
func dados_casa() -> Vector2i:
	return Vector2i(dados.casa[0], dados.casa[1])


## Poe o no no pe da casa.
func posicionar(mapa: Node) -> void:
	position = mapa.pe_da_area(dados_casa(), Vector2i.ONE)
	set_meta("casa", dados_casa())


## Mostra a peca dos vizinhos no estagio e. So troca a textura se algo mudou.
func mostrar(cima: bool, baixo: bool, esquerda: bool, direita: bool, e: int) -> void:
	var p := peca_por_vizinhos(cima, baixo, esquerda, direita)
	if p == peca and e == estagio:
		return
	peca = p
	estagio = e
	texture = textura_da_peca(p, e)
	offset = -PE[p.base]
	topo = offset.y + _topos.get(_chave(p, e), 0.0)


## O muro nao tem nada que mude com o tempo (sem obra, sem producao): so para quem chama
## _atualizar() em qualquer construcao.
func _atualizar() -> void:
	pass
