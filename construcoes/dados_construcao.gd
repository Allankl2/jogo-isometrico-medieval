class_name DadosConstrucao
extends Resource
## Ficha de uma construcao (castelo, serraria...). E SO LEITURA: o jogo nunca altera
## uma ficha em tempo de execucao. O que muda durante a partida (vida atual, obra em
## andamento, producao guardada) fica no no da construcao ou no estado do autoload Jogo.
## Por que: a Godot carrega cada .tres uma vez so e entrega a MESMA copia para todo
## mundo; mudar a ficha de uma serraria mudaria todas.

@export var id := ""                       ## nome tecnico, igual ao nome do arquivo (ex.: "serraria")
@export var nome := ""                     ## nome mostrado ao jogador
@export var custo: Dictionary = {}         ## recurso -> quantidade. Ex.: {"ouro": 50}
@export var tempo_obra := 0                ## segundos de obra
@export var tamanho := Vector2i.ONE        ## casas ocupadas: 1x1, 3x3 ou 4x4 (castelo)
@export var construivel := true            ## false = nao aparece na loja (ex.: castelo, torre de comando)
@export var movivel := true                ## false = nao pode ser movida
@export var maximo_por_base := 0           ## 0 = sem limite (obra em andamento ja conta)
@export var nivel_castelo := 1             ## nivel do castelo que libera esta construcao na loja
## Fileiras da frente (as de baixo, onde fica o pe) que bloqueiam o passo; 0 = a area inteira.
## A area inteira continua ocupada para construir, mover e o toque; so o andar muda.
@export var fileiras_bloqueiam_passo := 0
## true = o jogador pode remover (modo torre, tocar nela), e ela devolve o custo inteiro.
## So o muro (lote C4).
@export var removivel := false
## true = a previa continua depois de construir, para por varias em sequencia sem reabrir a
## loja (o muro). Para quando acaba o recurso.
@export var em_sequencia := false
## false = nao barra quem anda nem conta para fechar a passagem (a tocha, lote F3). A casa
## continua ocupada para construir, mover e o toque.
@export var barra_passo := true

@export_group("Combate")
@export var vida := 0
@export var dano := 0                      ## 0 = nao ataca (o ataque vem numa etapa futura)
@export var alcance := 0.0                 ## em casas
@export var intervalo_ataque := 0.0        ## segundos entre ataques

@export_group("Producao")
@export var producao_tipo := ""            ## recurso produzido ("madeira"); vazio = nao produz
@export var producao_por_minuto := 0.0
@export var capacidade := 0                ## maximo guardado antes de coletar

@export_group("Visual")
## Desenho animado (lote F2, a fogueira): a textura e uma tira de "quadros" quadros lado a lado,
## cada um por ms_quadro milissegundos. 1 = desenho parado (as outras construcoes).
@export var quadros := 1
@export var ms_quadro := 0
@export var textura: Texture2D             ## estagio 1 (a loja sem regra); vazia = sem arte
## Desenho de cada estagio (1 palha, 2 madeira, 3 pedra, 4 fortificado), arte recebida
## pronta (assets/construcoes/topdown). Qual estagio vale: Jogo.estagio_desenho().
@export var texturas_estagio: Array[Texture2D] = []
## Pe no chao, em pixels da imagem: o meio da borda de BAIXO da area (assets/LISTA.md).
## E o mesmo nos 4 estagios.
@export var ponto_apoio := Vector2.ZERO

## Campos com valor provisorio, ainda nao definidos no GDD. Fica na propria ficha (e nao
## num comentario) porque a Godot apaga comentarios quando o editor salva um .tres.
@export var provisorios: PackedStringArray = []


## true se a construcao produz algum recurso.
func produz() -> bool:
	return producao_tipo != "" and producao_por_minuto > 0.0


## Desenho do estagio e (1 a 4; fora disso, o mais perto). Sem a lista, a textura.
func textura_do_estagio(e: int) -> Texture2D:
	if texturas_estagio.is_empty():
		return textura
	return texturas_estagio[clampi(e, 1, texturas_estagio.size()) - 1]


## So o primeiro quadro de "t" quando o desenho e uma fila de quadros (a tocha, 6 lado a lado): a loja
## e a previa mostram uma tocha so (e a conta da transparencia da previa le a textura inteira).
## Sem textura ou com 1 quadro, a propria "t".
func primeiro_quadro(t: Texture2D) -> Texture2D:
	if t == null or quadros <= 1:
		return t
	var a := AtlasTexture.new()
	a.atlas = t
	a.region = Rect2(0, 0, t.get_width() / float(quadros), t.get_height())
	return a
