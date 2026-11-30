"""Roda um script Luau num servidor de teste do lugar (Open Cloud Luau Execution) e mostra o retorno e os logs.
Não publica nada: roda na versão publicada do lugar, sem salvar mudanças.

  python tools/rodar_luau.py <arquivo.luau> [versão]
"""
import json
import os
import sys
import time
import urllib.error
import urllib.request

UNIVERSO, LUGAR = 10774214423, 122033314086516


def pedir(url, corpo=None, metodo="GET"):
    k = (os.environ.get("ROBLOX_API_KEY") or os.environ.get("API_KEY_ROBLOX") or "").strip()
    dados = json.dumps(corpo).encode() if corpo is not None else None
    req = urllib.request.Request(url, data=dados, headers={"x-api-key": k, "Content-Type": "application/json"}, method=metodo)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit(f"HTTP {e.code} em {url}: {e.read()[:600].decode(errors='replace')}")


def main():
    script = open(sys.argv[1]).read()
    base = f"https://apis.roblox.com/cloud/v2/universes/{UNIVERSO}/places/{LUGAR}"
    if len(sys.argv) > 2:
        base += f"/versions/{sys.argv[2]}"
    tarefa = pedir(base + "/luau-execution-session-tasks", {"script": script, "timeout": "120s"}, "POST")
    caminho = tarefa["path"]
    for _ in range(120):
        if tarefa.get("state") in ("COMPLETE", "FAILED", "CANCELLED"):
            break
        time.sleep(2)
        tarefa = pedir(f"https://apis.roblox.com/cloud/v2/{caminho}")
    print("estado:", tarefa.get("state"))
    if tarefa.get("error"):
        print("erro:", json.dumps(tarefa["error"], ensure_ascii=False))
    for r in (tarefa.get("output") or {}).get("results", []):
        print(r if isinstance(r, str) else json.dumps(r, ensure_ascii=False))
    logs = pedir(f"https://apis.roblox.com/cloud/v2/{caminho}/logs")
    for pagina in logs.get("luauExecutionSessionTaskLogs", []):
        for m in pagina.get("messages", []):
            print("log:", m)


if __name__ == "__main__":
    main()
