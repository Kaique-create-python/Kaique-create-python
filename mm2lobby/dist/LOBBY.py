"""Lobby de mistério: publica o lobby no Place 122033314086516 pelo Open Cloud (para usar no Termux).

  python LOBBY.py chave      -> confere se a chave aceita publicar neste lugar (não muda nada no jogo)
  python LOBBY.py instalar   -> baixa o lobby.rbxl fixado abaixo, confere o SHA-256, publica e reinicia os servidores
  python LOBBY.py reiniciar  -> leva quem está em servidor de versão velha para a versão nova (sem expulsar)

A chave é pedida na hora (não aparece na tela). Se a colagem falhar, salve a chave num arquivo chave.txt na mesma
pasta. O comando chave pergunta ao Roblox o que a chave pode fazer e diz o que arrumar; se der certo, pode guardar
a chave no celular (~/.lobby_chave) para o instalar.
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
COMMIT = "8e6f7094b962c6a915e4e582be4eec877332ab32"
SHA256 = "92c7bee9d3f21e44ae50b0c6fc58c49ea3c0702df4493a1f19066a7240af14ae"
ARQUIVO = f"https://raw.githubusercontent.com/Kaique-create-python/Kaique-create-python/{COMMIT}/mm2lobby/dist/lobby.rbxl"
PUBLICAR = f"https://apis.roblox.com/universes/v1/{UNIVERSE_ID}/places/{PLACE_ID}/versions?versionType=Published"

_COLAGEM = re.compile(r"\x1b?\[20[01]~")
_ROTULO = re.compile(r"^\s*(?:(?:x-api-key|api[ _-]?key|chave)\s*[:=]\s*|bearer\s+)", re.IGNORECASE)
_PERMITIDOS = re.compile(r"[A-Za-z0-9+/=._-]")
GUARDADA = os.path.join(os.path.expanduser("~"), ".lobby_chave")
INSPECIONAR = "https://apis.roblox.com/api-keys/v1/introspect"
MENSAGEM = f"https://apis.roblox.com/messaging-service/v1/universes/{UNIVERSE_ID}/topics/LobbyAtualizar"
VERSAO_SALVA = os.path.join(os.path.expanduser("~"), ".lobby_versao")


def limpar_chave(bruta):
    """Devolve (chave, avisos). Tira marcadores de colagem do Termux, espaços, quebras de linha, aspas,
    rótulos colados junto ("x-api-key:", "Bearer") e a chave colada duas vezes seguidas."""
    avisos = []
    texto = bruta or ""
    if _COLAGEM.search(texto):
        texto = _COLAGEM.sub("", texto)
        avisos.append("tirei os marcadores de colagem do Termux ([200~ e [201~)")
    while True:
        rotulo = _ROTULO.match(texto)
        if not rotulo:
            break
        texto = texto[rotulo.end():]
        avisos.append("tirei um rótulo colado antes da chave")
    sem_espaco = "".join(c for c in texto if c.isascii() and c.isprintable() and not c.isspace())
    if len(sem_espaco) != len(texto.strip()):
        avisos.append("tirei espaços, quebras de linha ou caracteres invisíveis")
    texto = sem_espaco
    while len(texto) >= 2 and texto[0] == texto[-1] and texto[0] in "'\"`":
        texto = texto[1:-1]
        avisos.append("tirei as aspas em volta da chave")
    metade = len(texto) // 2
    if len(texto) % 2 == 0 and metade >= 20 and texto[:metade] == texto[metade:]:
        texto = texto[:metade]
        avisos.append("a chave estava colada duas vezes seguidas; usei uma só")
    estranhos = sorted({c for c in texto if not _PERMITIDOS.fullmatch(c)})
    if estranhos:
        avisos.append("a chave tem caracteres que chaves do Roblox não têm: " + " ".join(estranhos)
                      + " (confira se não colou texto a mais)")
    return texto, avisos


def resumo(chave):
    return f"{len(chave)} caracteres, começa com {chave[:4]}… e termina com …{chave[-4:]}"


def pedir_chave(perguntar_guardada=True):
    bruta = os.environ.get("ROBLOX_API_KEY")
    if not bruta and perguntar_guardada and os.path.exists(GUARDADA):
        with open(GUARDADA, encoding="utf-8") as f:
            bruta = f.read()
        print("Usando a chave guardada neste celular (apague com: rm ~/.lobby_chave).")
    if not bruta:
        arquivo = os.path.join(os.path.dirname(os.path.abspath(__file__)), "chave.txt")
        if os.path.exists(arquivo):
            with open(arquivo, encoding="utf-8") as f:
                bruta = f.read()
            print("Lendo a chave do arquivo chave.txt.")
        else:
            bruta = getpass.getpass("Cole a chave Open Cloud e aperte Enter (ela não aparece): ")
    chave, avisos = limpar_chave(bruta)
    for aviso in avisos:
        print(" -", aviso)
    if len(chave) < 20:
        sys.exit("A chave parece vazia ou cortada. Copie de novo em create.roblox.com > Open Cloud > API Keys "
                 "(botão Copy Key) e cole de uma vez só.")
    print("Chave:", resumo(chave))
    return chave


def pedido(url, chave, corpo, tipo):
    cabecalhos = {"Content-Type": tipo}
    if chave is not None:
        cabecalhos["x-api-key"] = chave
    req = urllib.request.Request(url, data=corpo, method="POST", headers=cabecalhos)
    try:
        with urllib.request.urlopen(req, timeout=180) as resposta:
            return resposta.status, resposta.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as erro:
        return erro.code, erro.read().decode("utf-8", "replace")
    except urllib.error.URLError as erro:
        sys.exit(f"Sem conexão com o Roblox ({erro.reason}). Confira a internet e tente de novo.")


def enviar(chave, corpo):
    return pedido(PUBLICAR, chave, corpo, "application/octet-stream")


def inspecionar(chave):
    """Pergunta ao Roblox o que a chave pode fazer (não muda nada). Devolve True se ela pode publicar aqui."""
    codigo, texto = pedido(INSPECIONAR, None, json.dumps({"apiKey": chave}).encode(), "application/json")
    try:
        dados = json.loads(texto)
    except ValueError:
        dados = {}
    if codigo != 200:
        mensagem = dados.get("message") or texto[:200]
        print(f"O Roblox não reconheceu a chave ({codigo}: {mensagem}).")
        if "format" in str(mensagem).lower():
            print("A chave chegou incompleta ou com letras trocadas. No site, use o botão Copy Key e cole de uma vez.\n"
                  "Se o Termux cortar a colagem, salve a chave num arquivo chave.txt na mesma pasta do LOBBY.py.")
        else:
            print("Essa chave não existe mais (foi apagada ou gerada de novo). Gere uma nova e copie de novo.")
        return False
    print("O Roblox reconhece a chave:", dados.get("name") or "(sem nome)")
    pode = True
    if dados.get("enabled") is False:
        print(" ✗ A chave está DESATIVADA. No site, abra a chave e ative (Enable).")
        pode = False
    if dados.get("expired") is True:
        print(" ✗ A chave EXPIROU. Edite a chave e troque a data de validade (ou deixe sem validade).")
        pode = False
    escopos = dados.get("scopes") or []
    publica = False
    for escopo in escopos:
        nome = str(escopo.get("name", ""))
        operacoes = [str(o) for o in escopo.get("operations", [])]
        alvos = [str(a) for a in (escopo.get("targetParts") or escopo.get("universeIds") or [])]
        print(f"   permissão: {nome} {', '.join(operacoes)} {('em ' + ', '.join(alvos)) if alvos else ''}")
        if "place" in nome.lower() and any("write" in o.lower() for o in operacoes):
            if not alvos or "*" in alvos or str(UNIVERSE_ID) in alvos:
                publica = True
    if escopos and not any("messaging" in str(e.get("name", "")).lower() for e in escopos):
        print(" ! Para o comando reiniciar, a chave também precisa de universe-messaging-service > Publish "
              f"no experience {UNIVERSE_ID} (o instalar funciona sem isso).")
    if escopos and not publica:
        print(f" ✗ A chave não tem a permissão de publicar neste jogo. Edite a chave > Add API System > "
              f"universe-places > Write, e escolha o experience {UNIVERSE_ID}.")
        pode = False
    return pode


def explicar(codigo, texto):
    try:
        mensagem = json.dumps(json.loads(texto), ensure_ascii=False)[:300]
    except ValueError:
        mensagem = texto[:300]
    baixo = mensagem.lower()
    if codigo == 401:
        print("O Roblox recusou a chave (401): ela está errada, apagada ou foi gerada de novo depois de copiada.")
    elif codigo == 403 and ("ip" in baixo or "cidr" in baixo):
        print("O Roblox bloqueou pelo IP (403). Edite a chave > Security > Accepted IP Addresses e adicione 0.0.0.0/0.")
    elif codigo == 403:
        print(f"A chave não pode publicar neste lugar (403). Edite a chave > Add API System > universe-places > Write "
              f"e escolha o experience {UNIVERSE_ID}. Confira também em Security se o IP 0.0.0.0/0 está liberado.")
    elif codigo == 404:
        print("Lugar não encontrado (404). A chave precisa ser da conta (ou grupo) dona do jogo.")
    elif codigo in (409, 429):
        print(f"O Roblox pediu para esperar ({codigo}). Espere um minuto e rode de novo.")
    elif codigo >= 500:
        print(f"O servidor do Roblox falhou ({codigo}). Não é a chave: espere um pouco e rode de novo.")
    else:
        print(f"O Roblox respondeu {codigo}.")
    print("Resposta:", mensagem)


def chave_cmd():
    chave = pedir_chave(perguntar_guardada=False)
    # A inspeção do Roblox diz se a chave existe, está ativa e pode publicar aqui, sem mudar nada no jogo.
    if not inspecionar(chave):
        sys.exit(1)
    print("✓ Chave OK: ela pode publicar neste jogo. Agora rode: python LOBBY.py instalar")
    if input("Guardar a chave neste celular para o 'instalar' não pedir de novo? (s/n) ").strip().lower().startswith("s"):
        with open(GUARDADA, "w", encoding="utf-8") as f:
            f.write(chave)
        os.chmod(GUARDADA, 0o600)
        print("Guardada em ~/.lobby_chave (só você lê).")


def reiniciar(chave, versao):
    """Manda os servidores abertos com versão mais velha levarem os jogadores para a versão nova."""
    corpo = json.dumps({"message": str(versao)}).encode()
    codigo, texto = pedido(MENSAGEM, chave, corpo, "application/json")
    if codigo == 200:
        print(f"✓ Servidores avisados: quem estiver numa versão anterior à {versao} vai para a nova em ~5 segundos.")
        return True
    if codigo == 401:
        print("O Roblox recusou a chave (401). Rode python LOBBY.py chave para ver o que há de errado.")
    elif codigo == 403:
        print(f"A chave não pode mandar o aviso para os servidores ({codigo}). Edite a chave > Add API System > "
              f"universe-messaging-service > Publish, escolha o experience {UNIVERSE_ID} e rode: python LOBBY.py reiniciar")
    else:
        explicar(codigo, texto)
    print("Outra saída: no site create.roblox.com, no menu (…) do lugar, use 'Restart Servers'.")
    return False


def reiniciar_cmd(argumentos):
    versao = argumentos[0] if argumentos else None
    if versao is None and os.path.exists(VERSAO_SALVA):
        with open(VERSAO_SALVA, encoding="utf-8") as f:
            versao = f.read().strip()
    if not versao or not str(versao).isdigit():
        sys.exit("Diga a versão publicada: python LOBBY.py reiniciar 12 (o número aparece no fim do instalar).")
    if not reiniciar(pedir_chave(), int(versao)):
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
        print(f"Publicado! Versão {versao}. Para ver erros do servidor, digite /console no chat do jogo.")
        if isinstance(versao, int):
            with open(VERSAO_SALVA, "w", encoding="utf-8") as f:
                f.write(str(versao))
            print("Avisando os servidores abertos para irem para a versão nova…")
            reiniciar(chave, versao)
    else:
        explicar(codigo, texto)
        if codigo in (401, 403):
            print("\nConferindo a chave com o Roblox…")
            inspecionar(chave)
        sys.exit(1)


if __name__ == "__main__":
    comandos = {"chave": chave_cmd, "instalar": instalar_cmd}
    if len(sys.argv) >= 2 and sys.argv[1] == "reiniciar":
        reiniciar_cmd(sys.argv[2:])
    elif len(sys.argv) == 2 and sys.argv[1] in comandos:
        comandos[sys.argv[1]]()
    else:
        sys.exit("Uso: python LOBBY.py chave | python LOBBY.py instalar | python LOBBY.py reiniciar [versão]")
