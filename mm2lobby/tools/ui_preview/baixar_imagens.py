"""Baixa as imagens que as cenas da prévia usam (ícones, studs, raios) pela API pública de miniaturas do Roblox.

Uso: python3 tools/ui_preview/baixar_imagens.py <imagens.json> <pasta img>
Só baixa o que ainda não está na pasta. A API devolve um PNG 420x420 de cada asset aprovado.
"""
import json
import pathlib
import subprocess
import sys

API = "https://thumbnails.roblox.com/v1/assets?assetIds={ids}&size=420x420&format=Png&isCircular=false"


def baixar(ids: list[int], pasta: pathlib.Path) -> list[int]:
    pasta.mkdir(parents=True, exist_ok=True)
    faltam = [i for i in ids if not (pasta / f"{i}.png").exists()]
    falhas = []
    for inicio in range(0, len(faltam), 50):
        lote = faltam[inicio:inicio + 50]
        resposta = subprocess.run(["curl", "-s", "-m", "30", API.format(ids=",".join(map(str, lote)))],
                                  capture_output=True, text=True, check=True)
        for item in json.loads(resposta.stdout).get("data", []):
            destino = pasta / f"{item['targetId']}.png"
            if item.get("state") == "Completed" and item.get("imageUrl"):
                subprocess.run(["curl", "-s", "-m", "60", "-o", str(destino), item["imageUrl"]], check=True)
            else:
                falhas.append(item["targetId"])
    return falhas


if __name__ == "__main__":
    lista = json.loads(pathlib.Path(sys.argv[1]).read_text())
    erros = baixar([int(i) for i in lista], pathlib.Path(sys.argv[2]))
    print("sem imagem:", erros if erros else "nenhuma")
