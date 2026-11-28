"""Conexão com o Oracle a partir de variáveis de ambiente (nunca senha no código).

    ORA_USER      usuário            (ex.: estudo)
    ORA_PASSWORD  senha
    ORA_DSN       Easy Connect       (ex.: localhost:1521/FREEPDB1)

python-oracledb roda em modo *thin* por padrão: Python puro, sem Instant Client.
O modo *thick* (oracledb.init_oracle_client()) só é necessário para recursos que
o thin não cobre — veja a tabela de diferenças na documentação do driver.
"""
from __future__ import annotations

import os

import oracledb


def parametros() -> dict[str, str]:
    faltando = [v for v in ("ORA_USER", "ORA_PASSWORD", "ORA_DSN") if not os.environ.get(v)]
    if faltando:
        raise SystemExit(f"defina as variáveis de ambiente: {', '.join(faltando)}")
    return {
        "user": os.environ["ORA_USER"],
        "password": os.environ["ORA_PASSWORD"],
        "dsn": os.environ["ORA_DSN"],
    }


def conectar() -> oracledb.Connection:
    """Uma conexão dedicada. Bom para script e processo em lote."""
    conn = oracledb.connect(**parametros())
    # Identifica a aplicação nas visões V$SESSION (colunas MODULE, ACTION,
    # CLIENT_IDENTIFIER). Custa nada e salva horas de investigação depois.
    conn.module = "lab-integracao-python"
    conn.client_identifier = os.environ.get("USER", "desconhecido")
    return conn


def criar_pool(minimo: int = 1, maximo: int = 4) -> oracledb.ConnectionPool:
    """Pool de conexões. Para serviço web, API ou qualquer processo que atende
    muitas requisições curtas: abrir conexão custa caro (rede, autenticação,
    criação de processo no servidor) e o pool reaproveita."""
    return oracledb.create_pool(**parametros(), min=minimo, max=maximo, increment=1)
