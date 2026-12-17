# Tropas mini (estilo chibi pequeno)

Copie `assets` e `tools` para dentro de `game/`. Estas tropas substituem o soldado grande antigo.

| Personagem | Quadro | Pé no chão (offset do Sprite2D) |
|---|---|---|
| soldado, arqueiro, mago, goblin, esqueleto | 24x24 | x 11, y 21 |
| ogro | 32x32 | x 15, y 29 |

- Arquivos: `<animacao>_<direcao>.png`, uma tira horizontal de quadros.
  - parado: 2 quadros · andar: 4 · atacar: 3 · morrer: 4
  - direções: sudeste, sudoeste, nordeste, noroeste
- `folha.png` junta tudo de cada personagem.
- Para mudar cores ou criar um personagem novo: edite o dicionário `CH` em `tools/tropas_mini.py` e rode `python tools/tropas_mini.py`.
