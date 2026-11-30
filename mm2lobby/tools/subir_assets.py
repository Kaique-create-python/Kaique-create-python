"""Sobe arquivos para a conta do dono do jogo pela Open Cloud (Assets API) e guarda os ids em assets/ids.json.

  python tools/subir_assets.py <nome> <arquivo> <Model|Audio|Decal> "<título>" ["descrição"]

A chave vem de ROBLOX_API_KEY ou API_KEY_ROBLOX (precisa de asset:read e asset:write). Nunca é impressa.
"""
import json
import mimetypes
import os
import sys
import time
import urllib.error
import urllib.request
import uuid

DONO = 1357078972  # usuário dono do universo 10774214423 (games.roblox.com)
TIPOS = {".glb": "model/gltf-binary", ".fbx": "model/fbx", ".mp3": "audio/mpeg", ".ogg": "audio/ogg", ".png": "image/png", ".jpg": "image/jpeg"}
IDS = os.path.join(os.path.dirname(__file__), "..", "assets", "ids.json")


def chave():
    k = (os.environ.get("ROBLOX_API_KEY") or os.environ.get("API_KEY_ROBLOX") or "").strip()
    if not k:
        sys.exit("sem chave (ROBLOX_API_KEY ou API_KEY_ROBLOX)")
    return k


def pedir(url, dados=None, cabecalhos=None, metodo="GET"):
    req = urllib.request.Request(url, data=dados, headers={"x-api-key": chave(), **(cabecalhos or {})}, method=metodo)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit(f"HTTP {e.code} em {url}: {e.read()[:400].decode(errors='replace')}")


def subir(arquivo, tipo, titulo, descricao):
    limite = "----lobby" + uuid.uuid4().hex
    pedido = {"assetType": tipo, "displayName": titulo, "description": descricao, "creationContext": {"creator": {"userId": str(DONO)}}}
    ext = os.path.splitext(arquivo)[1].lower()
    conteudo = open(arquivo, "rb").read()
    corpo = b"".join([
        f"--{limite}\r\nContent-Disposition: form-data; name=\"request\"\r\nContent-Type: application/json\r\n\r\n".encode(),
        json.dumps(pedido).encode(), b"\r\n",
        f"--{limite}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{os.path.basename(arquivo)}\"\r\n"
        f"Content-Type: {TIPOS.get(ext) or mimetypes.guess_type(arquivo)[0]}\r\n\r\n".encode(),
        conteudo, f"\r\n--{limite}--\r\n".encode(),
    ])
    op = pedir("https://apis.roblox.com/assets/v1/assets", corpo, {"Content-Type": f"multipart/form-data; boundary={limite}"}, "POST")
    caminho = op.get("path") or op.get("operationId")
    for _ in range(60):
        if op.get("done"):
            break
        time.sleep(2)
        op = pedir(f"https://apis.roblox.com/assets/v1/{caminho}")
    if not op.get("done"):
        sys.exit(f"a operação {caminho} não terminou")
    if "error" in op:
        sys.exit(f"falhou: {op['error']}")
    return op["response"]


def main():
    if len(sys.argv) < 5:
        print(__doc__)
        return 1
    nome, arquivo, tipo, titulo = sys.argv[1:5]
    descricao = sys.argv[5] if len(sys.argv) > 5 else ""
    resposta = subir(arquivo, tipo, titulo, descricao)
    ids = json.load(open(IDS)) if os.path.exists(IDS) else {}
    ids[nome] = {"id": int(resposta["assetId"]), "tipo": tipo, "moderacao": resposta.get("moderationResult", {}).get("moderationState")}
    with open(IDS, "w") as f:
        json.dump(ids, f, indent=2, ensure_ascii=False)
    print(nome, ids[nome])
    return 0


if __name__ == "__main__":
    sys.exit(main())
