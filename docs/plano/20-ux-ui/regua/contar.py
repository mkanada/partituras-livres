#!/usr/bin/env python3
"""Régua do passo 20, parte do app: contar.py SAIDA.json

Lê a saída `flutter test --reporter json` do aceitacao_test.dart e imprime:

compila          1 se o arquivo de testes compilou e rodou; 0 se não
itens_ok         itens (R01 a R18, menos o R04) com todos os testes passando
itens_total      17
itens_feitos     a lista dos itens feitos, separada por vírgula ("-" se nenhum)

Teste pulado (sem VEROVIO_LIBRARY_PATH) conta como falha. Este arquivo é da
régua: não o edite.
"""
import json
import re
import sys

ITENS = [f"R{n:02d}" for n in range(1, 19) if n != 4]


def main(caminho):
    nomes, resultado = {}, {}
    erro_de_carga = False
    with open(caminho, encoding="utf-8") as f:
        for linha in f:
            linha = linha.strip()
            if not linha.startswith("{"):
                continue
            ev = json.loads(linha)
            tipo = ev.get("type")
            if tipo == "testStart":
                nomes[ev["test"]["id"]] = ev["test"]["name"]
            elif tipo == "testDone" and not ev.get("hidden"):
                ok = ev.get("result") == "success" and not ev.get("skipped")
                resultado[ev["testID"]] = ok
            elif tipo == "error" and nomes.get(ev.get("testID"), "").startswith("loading "):
                erro_de_carga = True
    por_item = {}
    for tid, ok in resultado.items():
        m = re.search(r"\b(R\d\d)\b", nomes.get(tid, ""))
        if m:
            por_item.setdefault(m.group(1), []).append(ok)
    feitos = [i for i in ITENS if por_item.get(i) and all(por_item[i])]
    compila = 0 if erro_de_carga or not por_item else 1
    print(f"compila={compila}")
    print(f"itens_ok={len(feitos)}")
    print(f"itens_total={len(ITENS)}")
    print(f"itens_feitos={','.join(feitos) or '-'}")


if __name__ == "__main__":
    main(sys.argv[1])
