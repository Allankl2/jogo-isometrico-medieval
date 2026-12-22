"""Relatorio do medidor de lag (lote M0): le o registro CSV gravado pelo APK de teste
(user://medidor/lag_*.csv) e mostra o tempo do quadro (comum, 95%, 99%, pior), os
engasgos por minuto, os engasgos na hora de trocar de pedaco e se o resumo da rua bate
com o do PC (medidor/resumo_mapa.gd, RESUMO_RUA_2027; so na semente 2027, a dos saves antigos).

Uso: python tools/relatorio_medidor.py <registro.csv> [mais registros...]
Mesmas contas de medidor/estatistica.gd. O quadro logo depois de voltar ao jogo
(evento foco:dentro) fica de fora: e o tempo em que o app estava em segundo plano.
"""
import csv
import math
import re
import sys
from pathlib import Path

META_MS = 1000.0 / 60.0
ENGASGO_MS = 33.0
ENGASGO_FORTE_MS = 50.0
PERTO_DA_TROCA = 3  # quadros antes e depois de um evento "pedaco:" que contam como troca


def percentil(ordenados, p):
    if not ordenados:
        return 0.0
    i = min(max(math.ceil(p / 100.0 * len(ordenados)) - 1, 0), len(ordenados) - 1)
    return ordenados[i]


def resumo(quadros):
    o = sorted(quadros)
    return {
        "quadros": len(o),
        "p50": percentil(o, 50), "p95": percentil(o, 95), "p99": percentil(o, 99),
        "pior": o[-1] if o else 0.0,
        "acima_meta": sum(q > META_MS for q in o),
        "engasgos": sum(q > ENGASGO_MS for q in o),
        "fortes": sum(q > ENGASGO_FORTE_MS for q in o),
    }


def resumo_pc(nome="RESUMO_RUA_2027"):
    texto = (Path(__file__).resolve().parent.parent / "medidor" / "resumo_mapa.gd").read_text(encoding="utf-8")
    m = re.search(r'const ' + nome + r' := "([0-9a-f]+)"', texto)
    return m.group(1) if m else "?"


MUNDOS_PC = {"3x3": "RESUMO_MUNDO_2027_3X3", "12x12mar": "RESUMO_MUNDO_2027_12X12_MAR"}


def mostrar(nome, linhas):
    q = [l["quadro_ms"] for l in linhas]
    if not q:
        print(f"  {nome}: sem quadros")
        return
    r = resumo(q)
    minutos = max(sum(q) / 60000.0, 1e-9)
    print(f"  {nome}: {r['quadros']} quadros, {sum(q) / 1000.0:.0f} s")
    print(f"    tempo do quadro: comum {r['p50']:.1f} ms | 95% {r['p95']:.1f} | 99% {r['p99']:.1f} | pior {r['pior']:.1f}")
    print(f"    acima de 16,7 ms: {100.0 * r['acima_meta'] / r['quadros']:.1f}% dos quadros (meta: menos de 5%)")
    print(f"    engasgos (>33 ms): {r['engasgos']} ({r['engasgos'] / minutos:.1f} por minuto; meta: no maximo 1)")
    montar = sorted(float(l.get("montar_us") or 0) / 1000.0 for l in linhas)
    if montar and montar[-1] > 0:
        print(f"    montar/desmontar pedacos: 95% {percentil(montar, 95):.2f} ms | pior {montar[-1]:.2f} ms (meta: no maximo 2 ms por quadro)")
    print(f"    engasgos fortes (>50 ms): {r['fortes']} (meta: nenhum)")


def ler(caminho):
    cab = ""
    linhas = []
    with open(caminho, encoding="utf-8") as f:
        dados = []
        for linha in f:
            if linha.startswith("#"):
                cab += linha
            else:
                dados.append(linha)
    for i, d in enumerate(csv.DictReader(dados)):
        d["quadro_ms"] = float(d["quadro_ms"])
        d["i"] = i
        linhas.append(d)
    return cab, linhas


def relatorio(caminho):
    cab, linhas = ler(caminho)
    print(f"== {caminho}")
    print("  " + cab.strip().lstrip("# "))
    trocas = [l["i"] for l in linhas if "pedaco:" in l["evento"]]
    voltas = {l["i"] for l in linhas if "foco:dentro" in l["evento"] or "mundo:" in l["evento"]}
    validas = [l for l in linhas if l["i"] not in voltas]
    semente = None
    for l in linhas:
        for e in l["evento"].split():
            if e.startswith("semente:"):
                semente = e.split(":", 1)[1]
            if e.startswith("mundo:"):
                _, qual, r, ms = e.split(":")
                pc = resumo_pc(MUNDOS_PC.get(qual, "?"))
                print(f"  mundo {qual} (semente 2027): {r} | PC: {pc} | {'IGUAL' if r == pc else 'DIFERENTE (o gerador saiu diferente no celular!)'} | gerou em {ms}")
            if e.startswith("resumo:"):
                r = e.split(":", 1)[1]
                if semente not in (None, "2027"):
                    # partida nova: semente sorteada, sem resumo do PC para comparar
                    print(f"  resumo da rua: {r} (semente {semente}; o PC so tem o da semente 2027)")
                    continue
                pc = resumo_pc()
                print(f"  resumo da rua: {r} | PC: {pc} | {'IGUAL' if r == pc else 'DIFERENTE (o mapa saiu diferente no celular!)'}")
    mostrar("jogo todo", validas)
    passeio = []
    dentro = False
    for l in validas:
        if "passeio:inicio" in l["evento"]:
            dentro = True
        if dentro:
            passeio.append(l)
        if "passeio:fim" in l["evento"]:
            dentro = False
            print("  " + [e for e in l["evento"].split() if e.startswith("passeio:fim")][0])
    if passeio:
        mostrar("so o passeio", passeio)
    perto = {i + d for i in trocas for d in range(-PERTO_DA_TROCA, PERTO_DA_TROCA + 1)}
    na_troca = [l for l in validas if l["i"] in perto and l["quadro_ms"] > ENGASGO_MS]
    print(f"  trocas de pedaco: {len(trocas)} | engasgos perto de uma troca: {len(na_troca)}")
    print(f"  quadros fora da conta (volta ao jogo e geracao dos mundos de prova): {len(voltas)}")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    for c in sys.argv[1:]:
        relatorio(c)
