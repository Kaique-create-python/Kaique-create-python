"""Lobby de mistério: publica o lobby no Place 122033314086516 pelo Open Cloud (para usar no Termux).

  python LOBBY.py chave      -> confere se a chave aceita publicar neste lugar (não muda nada no jogo)
  python LOBBY.py instalar   -> baixa o lobby.rbxl fixado abaixo, confere o SHA-256 e publica

A chave é pedida na hora (não aparece na tela e não é guardada). Também dá para usar a variável ROBLOX_API_KEY.
Atenção: publicar troca o que estiver no lugar agora (o CyberOutlaw) pelo lobby.
"""
import getpass
import hashlib
import json
import os
import re
import sys
import urllib.error
import urllib.request

UNIVERSE_ID = 10774214423
PLACE_ID = 122033314086516
COMMIT = "5b30a969e0f6832baf9bd52f8206a293542d15d6"
SHA256 = "e731f2ae7e43153a88997bf072b090153a29e6b6cb4cd3c84d5662231bcb474c"
ARQUIVO = f"https://raw.githubusercontent.com/Kaique-create-python/Kaique-create-python/{COMMIT}/mm2lobby/dist/lobby.rbxl"
PUBLICAR = f"https://apis.roblox.com/universes/v1/{UNIVERSE_ID}/places/{PLACE_ID}/versions?versionType=Published"

_COLAGEM = re.compile(r"\x1b?\[20[01]~")
_ROTULO = re.compile(r"^(x-api-key|api[ _-]?key|chave)\s*[:=]\s*", re.IGNORECASE)


def limpar_chave(bruta):
    """Tira marcadores de colagem do Termux, espaços, quebras de linha, aspas e um rótulo colado junto."""
    texto = _COLAGEM.sub("", bruta or "")
    texto = "".join(c for c in texto if c.isascii() and c.isprintable() and not c.isspace())
    texto = _ROTULO.sub("", texto)
    while len(texto) >= 2 and texto[0] == texto[-1] and texto[0] in "'\"`":
        texto = texto[1:-1]
    return texto


def pedir_chave():
    chave = limpar_chave(os.environ.get("ROBLOX_API_KEY") or getpass.getpass("Cole a chave Open Cloud (não aparece): "))
    if len(chave) < 20:
        sys.exit("A chave parece vazia ou cortada. Copie de novo em create.roblox.com > Open Cloud > API Keys.")
    print(f"Chave com {len(chave)} caracteres, começa com {chave[:4]}… e termina com …{chave[-4:]}")
    return chave


def enviar(chave, corpo):
    pedido = urllib.request.Request(PUBLICAR, data=corpo, method="POST",
                                    headers={"x-api-key": chave, "Content-Type": "application/octet-stream"})
    try:
        with urllib.request.urlopen(pedido, timeout=180) as resposta:
            return resposta.status, resposta.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as erro:
        return erro.code, erro.read().decode("utf-8", "replace")


def explicar(codigo, texto):
    dicas = {
        401: "O Roblox não aceitou a chave (401). Confira se copiou a chave inteira e se ela não expirou.",
        403: ("A chave não tem permissão para este lugar (403). Na chave, adicione a API 'universe-places' com a "
              f"permissão Write e o experience {UNIVERSE_ID}, e confira em Security se o IP 0.0.0.0/0 está liberado."),
        404: "O lugar não foi encontrado (404). Confira se a chave é da conta dona do jogo.",
        409: "O Roblox está processando outra publicação (409). Espere um minuto e rode de novo.",
        429: "Muitos pedidos seguidos (429). Espere um minuto e rode de novo.",
    }
    print(dicas.get(codigo, f"O Roblox respondeu {codigo}."))
    if texto:
        print("Resposta:", texto[:300])


def chave_cmd():
    chave = pedir_chave()
    codigo, texto = enviar(chave, b"")
    if codigo == 400:
        print("Chave OK: o Roblox aceitou a chave para este lugar (o teste mandou um arquivo vazio, nada mudou).")
    elif codigo == 200:
        print("Chave OK.")
    else:
        explicar(codigo, texto)
        sys.exit(1)


def instalar_cmd():
    print("Baixando o lobby…")
    with urllib.request.urlopen(ARQUIVO, timeout=120) as resposta:
        dados = resposta.read()
    if hashlib.sha256(dados).hexdigest() != SHA256:
        sys.exit("O arquivo baixado não é o esperado (SHA-256 diferente). Nada foi publicado.")
    print(f"Arquivo conferido ({len(dados) // 1024} KB).")
    chave = pedir_chave()
    print("Publicando no Place", PLACE_ID, "…")
    codigo, texto = enviar(chave, dados)
    if codigo == 200:
        try:
            versao = json.loads(texto).get("versionNumber")
        except ValueError:
            versao = None
        print(f"Publicado! Versão {versao}. Entre no jogo; para ver erros do servidor digite /console no chat.")
    else:
        explicar(codigo, texto)
        sys.exit(1)


if __name__ == "__main__":
    comandos = {"chave": chave_cmd, "instalar": instalar_cmd}
    if len(sys.argv) != 2 or sys.argv[1] not in comandos:
        sys.exit("Uso: python LOBBY.py chave | python LOBBY.py instalar")
    comandos[sys.argv[1]]()
