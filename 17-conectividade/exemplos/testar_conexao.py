#!/usr/bin/env python3
"""
testar_conexao.py — diagnóstico de uma conexão Oracle, passo a passo.

Responde, na ordem em que uma conexão falha:
  1. o nome do host resolve?            (DNS)
  2. a porta responde?                  (rede / firewall / listener no ar)
  3. o listener conhece o serviço?      (ORA-12514)
  4. usuário e senha passam?            (ORA-01017, 28000, 28001, 01045)
  5. que sessão eu ganhei?              (serviço, container, tipo de servidor,
                                         driver, criptografia de rede)

Uso (senha pela variável de ambiente, nunca na linha de comando):
    export ORA_USER=estudo ORA_PASSWORD='Estudo#2026'
    python3 testar_conexao.py localhost:1521/FREEPDB1
    python3 testar_conexao.py "tcp://db.example.com:1521/vendas?connect_timeout=5"

Requer: pip install -r requirements.txt   (python-oracledb, modo thin:
não precisa de Instant Client). Ver ../09-diagnostico-de-conexao.md.
Testado com python-oracledb 26.2 contra Oracle 21c XE e 26ai Free.
"""
from __future__ import annotations

import os
import re
import socket
import sys
import time

import oracledb


def host_e_porta(dsn: str) -> tuple[str, int] | None:
    """Extrai o primeiro host e a porta de um Easy Connect. Alias TNS: None."""
    m = re.match(r"^(?:tcps?://)?/{0,2}([^:/,?]+)(?:[,][^:/?]+)*(?::(\d+))?", dsn)
    if not m or ("/" not in dsn and ":" not in dsn):
        return None
    return m.group(1), int(m.group(2) or 1521)


def passo(n: int, texto: str) -> None:
    print(f"\n[{n}] {texto}")


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    dsn = sys.argv[1]
    usuario = os.environ.get("ORA_USER")
    senha = os.environ.get("ORA_PASSWORD")
    if not usuario or not senha:
        print("Defina ORA_USER e ORA_PASSWORD no ambiente.")
        return 2

    alvo = host_e_porta(dsn)
    if alvo:
        host, porta = alvo
        passo(1, f"Resolvendo o nome {host}")
        try:
            ip = socket.gethostbyname(host)
            print(f"    ok: {host} -> {ip}")
        except socket.gaierror as exc:
            print(f"    FALHA: nome não resolve ({exc}). Clientes antigos mostram ORA-12154; "
                  "os do 23ai, ORA-12262. Conferir DNS / arquivo hosts.")
            return 1

        passo(2, f"Abrindo TCP em {ip}:{porta}")
        t0 = time.time()
        try:
            with socket.create_connection((ip, porta), timeout=5):
                print(f"    ok: porta aberta em {time.time() - t0:.2f}s")
        except ConnectionRefusedError:
            print("    FALHA: recusada. Nada escutando na porta (ORA-12541): banco/listener "
                  "parado, porta errada, container sem a porta publicada.")
            return 1
        except OSError as exc:
            print(f"    FALHA: {exc}. Sem rota ou firewall descartando pacotes (ORA-12170).")
            return 1
    else:
        passo(1, f"'{dsn}' parece um alias TNS; procurando em TNS_ADMIN="
                 f"{os.environ.get('TNS_ADMIN', '(não definido)')}")
        print("    (modo thin lê tnsnames.ora de TNS_ADMIN ou do parâmetro config_dir)")

    passo(3, "Conectando (listener, serviço, autenticação)")
    try:
        conn = oracledb.connect(user=usuario, password=senha, dsn=dsn,
                                config_dir=os.environ.get("TNS_ADMIN"))
    except oracledb.Error as exc:
        texto = str(exc)
        print("    FALHA:", texto.replace("\n", "\n           "))
        dicas = {
            "12514": "serviço desconhecido do listener: nome do serviço errado ou PDB fechado "
                     "(lsnrctl services no servidor)",
            "DPY-6001": "serviço desconhecido do listener (equivale a ORA-12514)",
            "01017": "usuário/senha errados, ou serviço do CDB em vez do PDB",
            "28000": "conta bloqueada (DBA_USERS.ACCOUNT_STATUS)",
            "28001": "senha expirada: trocar a senha",
            "01045": "usuário sem CREATE SESSION",
            "DPY-3001": "o servidor exige criptografia nativa (NNE): use o modo thick "
                        "(oracledb.init_oracle_client) ou TLS",
            "DPY-6000": "listener recusou: em ':pooled', o DRCP não está iniciado "
                        "(equivale a ORA-12520)",
            "12520": "sem handler disponível: DRCP parado ou limite de processos",
            "12519": "sem handler disponível: limite de PROCESSES atingido",
        }
        for chave, dica in dicas.items():
            if chave in texto:
                print("    Provável causa:", dica)
                break
        return 1
    print("    ok: conectado")

    passo(4, "Que sessão eu ganhei")
    sql = """
        SELECT SYS_CONTEXT('USERENV', 'SESSION_USER'),
               SYS_CONTEXT('USERENV', 'SERVICE_NAME'),
               SYS_CONTEXT('USERENV', 'CON_NAME'),
               SYS_CONTEXT('USERENV', 'SID'),
               SYS_CONTEXT('USERENV', 'SERVER_HOST')
          FROM dual"""
    with conn.cursor() as cur:
        usuario_bd, servico, container, sid, servidor = cur.execute(sql).fetchone()
        print(f"    usuário={usuario_bd} serviço={servico} container={container} "
              f"sid={sid} host do banco={servidor}")
        print(f"    versão do banco: {conn.version}; driver: python-oracledb "
              f"{oracledb.__version__} ({'thin' if conn.thin else 'thick'})")
        # Só funciona com privilégio de leitura em V$SESSION / V$SESSION_CONNECT_INFO.
        try:
            cur.execute("""
                SELECT s.server, ci.client_driver, ci.network_service_banner
                  FROM v$session s
                  JOIN v$session_connect_info ci ON ci.sid = s.sid AND ci.serial# = s.serial#
                 WHERE s.sid = SYS_CONTEXT('USERENV', 'SID')""")
            linhas = cur.fetchall()
            print(f"    tipo de servidor: {linhas[0][0]}; client_driver: {linhas[0][1]}")
            cripto = [l[2] for l in linhas if l[2] and re.search(r"AES|DES|SHA|MD5", l[2])]
            print("    criptografia nativa:", "; ".join(cripto) if cripto else
                  "não negociada (a conexão pode estar em TLS, ou sem criptografia)")
        except oracledb.Error:
            print("    (sem privilégio para ler V$SESSION_CONNECT_INFO; ok)")
    conn.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
