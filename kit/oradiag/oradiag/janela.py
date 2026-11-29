"""Sondagem de estabilidade temporal; não é um snapshot atômico do Oracle."""
from __future__ import annotations

import hashlib
import json


def assinatura(registros: list[dict]) -> dict:
    """Impressão digital independente da ordem das linhas retornadas."""
    linhas = sorted(json.dumps(r, sort_keys=True, ensure_ascii=False, default=str)
                    for r in registros)
    return {"quantidade": len(linhas),
            "sha256": hashlib.sha256("\n".join(linhas).encode("utf-8")).hexdigest()}


def marco(ler, dono: str) -> dict:
    # Sem filtros de objetos gerados: mudanças neles também podem sinalizar DDL.
    registros = ler("""
        SELECT object_id, data_object_id, object_name, subobject_name, object_type,
               status, edition_name, last_ddl_time
          FROM all_objects WHERE owner = :o""", o=dono)
    return assinatura(registros)


def avaliar_janela(antes: dict, depois: dict) -> dict:
    return {"metodo": "inventario_objetos_v1", "antes": antes, "depois": depois,
            "estado": "sem_mudanca_detectada" if antes == depois else "mudanca_detectada"}


def janela_estavel(janela: dict) -> bool:
    if not isinstance(janela, dict):
        return False
    a, b = janela.get("antes"), janela.get("depois")
    return (janela.get("metodo") == "inventario_objetos_v1"
            and janela.get("estado") == "sem_mudanca_detectada"
            and isinstance(a, dict) and a == b
            and isinstance(a.get("quantidade"), int) and a["quantidade"] >= 0
            and isinstance(a.get("sha256"), str) and len(a["sha256"]) == 64
            and all(c in "0123456789abcdef" for c in a["sha256"]))
