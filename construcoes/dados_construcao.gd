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
@export var tamanho := Vector2i.ONE        ## casas ocupadas: 1x1 ou 2x2
@export var construivel := true            ## false = nao aparece na loja (ex.: castelo, torre de comando)
@export var movivel := true                ## false = nao pode ser movida
@export var maximo_por_base := 0           ## 0 = sem limite (obra em andamento ja conta)
@export var nivel_castelo := 1             ## nivel do castelo que libera esta construcao na loja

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
@export var textura: Texture2D             ## vazia enquanto a arte nao existe (nada e desenhado)
@export var ponto_apoio := Vector2.ZERO    ## pe no chao, em pixels da imagem (ver assets/LISTA.md)

## Campos com valor provisorio, ainda nao definidos no GDD. Fica na propria ficha (e nao
## num comentario) porque a Godot apaga comentarios quando o editor salva um .tres.
@export var provisorios: PackedStringArray = []


## true se a construcao produz algum recurso.
func produz() -> bool:
	return producao_tipo != "" and producao_por_minuto > 0.0
