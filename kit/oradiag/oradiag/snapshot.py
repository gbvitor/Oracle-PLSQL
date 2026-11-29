"""Leitura do dicionário de dados de um schema para um dicionário Python serializável.

Consultas às visões ALL_ ou DBA_, conforme a cobertura e os privilégios.
Nada é alterado no banco.
"""
from __future__ import annotations

import datetime as _dt
import json
from collections import defaultdict
from typing import Any

from . import FORMATO, __version__
from .normalizar import fonte, linhas, sha256, valor
from .cobertura import escolher, sql_dicionario, sem_acesso
from .janela import marco, avaliar_janela

TIPOS_CODIGO = ("PACKAGE", "PACKAGE BODY", "PROCEDURE", "FUNCTION", "TRIGGER", "TYPE", "TYPE BODY")


def _linhas(cur, sql: str, **binds) -> list[dict[str, Any]]:
    cur.execute(sql, binds)
    nomes = [d[0].lower() for d in cur.description]
    return [dict(zip(nomes, r)) for r in cur.fetchall()]


def tipo_coluna(c: dict[str, Any]) -> str:
    """Tipo legível: VARCHAR2(60 CHAR), NUMBER(10,2), DATE, TIMESTAMP(6)..."""
    t = c["data_type"]
    if t in ("VARCHAR2", "NVARCHAR2", "CHAR", "NCHAR"):
        sem = c.get("char_used")
        if t in ("VARCHAR2", "CHAR") and sem == "B":
            return f"{t}({c['data_length']} BYTE)"
        sufixo = " CHAR" if t in ("VARCHAR2", "CHAR") and sem == "C" else ""
        return f"{t}({c['char_length']}{sufixo})"
    if t == "RAW":
        return f"RAW({c['data_length']})"
    if t == "NUMBER":
        p, s = c.get("data_precision"), c.get("data_scale")
        if p is None:
            return "NUMBER" if s is None else f"NUMBER(*,{s})"
        return f"NUMBER({p})" if not s else f"NUMBER({p},{s})"
    if t == "FLOAT":
        return f"FLOAT({c['data_precision']})"
    return t


SECOES = ("before_statement", "before_row", "after_row", "after_statement", "instead_of_row")
MOMENTOS = {"BEFORE STATEMENT": "before_statement", "BEFORE EACH ROW": "before_row",
            "AFTER STATEMENT": "after_statement", "AFTER EACH ROW": "after_row",
            "INSTEAD OF": "instead_of_row"}


def secoes_trigger(t: dict) -> list[str]:
    """Triggers simples: TRIGGER_TYPE; compostos: indicadores de seções."""
    if t["trigger_type"] == "COMPOUND":
        return [sec for sec in SECOES if t.get(sec) == "YES"]
    if t["base_object_type"] in ("TABLE", "VIEW"):
        momento = MOMENTOS.get(t["trigger_type"])
        return [momento] if momento else []
    return []


def capturar(con, schema: str, com_fonte: bool = False, dicionario: str = 'auto') -> dict[str, Any]:
    o = schema.upper()
    cur = con.cursor()
    cur.arraysize = 1000
    avisos: list[str] = []
    modo, faltam = escolher(cur, dicionario)
    def ler(sql, **binds):
        return _linhas(cur, sql_dicionario(sql, modo), **binds)

    # ALL_USERS lista apenas os usuários visíveis; vazio não prova inexistência.
    visao = 'SYS.DBA_USERS' if modo == 'DBA' else 'SYS.ALL_USERS'
    encontrado = bool(_linhas(cur, 'SELECT username FROM ' + visao + ' WHERE username = :o', o=o))
    if modo == 'DBA' and not encontrado:
        raise ValueError('schema inexistente no container conectado: ' + o)
    if modo == 'ALL':
        avisos.append('Escopo ALL: ausência de um objeto não prova inexistência; cobertura limitada.')
        if faltam:
            avisos.append('Fallback para ALL; views DBA inacessíveis: ' + ', '.join(faltam))
        if not encontrado:
            avisos.append('Existência do schema não confirmada pelas visões disponíveis.')
    pendencias: list[str] = []
    cobertura = {'versao': 4, 'dicionario': modo, 'pedido': dicionario,
                 'pendencias': pendencias,
                 'schema_existe': True if encontrado else None,
                 'grants_recebidos': 'nao_coletado', 'dba_inacessiveis': faltam}

    try:
        versao = _linhas(cur, "SELECT banner_full AS v FROM v$version")[0]["v"]
    except Exception:  # sem acesso a V$VERSION
        versao = _linhas(cur, "SELECT version_full AS v FROM product_component_version")[0]["v"]

    snap: dict[str, Any] = {
        "formato": FORMATO,
        "schema": o,
        "meta": {
            "capturado_em": _dt.datetime.now(_dt.timezone.utc).isoformat(timespec="seconds"),
            "banco": " ".join(str(versao).split()),
            "servico": _linhas(cur, "SELECT SYS_CONTEXT('USERENV','SERVICE_NAME') AS s FROM dual")[0]["s"],
            "ferramenta": f"oradiag {__version__}",
            "com_fonte": com_fonte,
            "avisos": avisos,
            "cobertura": cobertura,
        },
        "estatisticas": {},
        "tabelas": {},
        "views": {},
        "codigo": {},
        "triggers": {},
        "dependencias": {},
        "sequencias": {},
        "sinonimos": {},
        "objetos": {},
        "grants_concedidos": [],
        "grants_recebidos": [],
    }

    inicio_janela = _dt.datetime.now(_dt.timezone.utc).isoformat(timespec='seconds')
    antes = marco(ler, o)

    # Tabelas -------------------------------------------------------------------
    for t in ler("""
            SELECT t.table_name, t.temporary, t.partitioned, t.iot_type, t.num_rows,
                   TO_CHAR(t.last_analyzed, 'YYYY-MM-DD"T"HH24:MI:SS') AS last_analyzed,
                   c.comments
              FROM all_tables t
              LEFT JOIN all_tab_comments c ON c.owner = t.owner AND c.table_name = t.table_name
             WHERE t.owner = :o AND t.nested = 'NO' AND t.dropped = 'NO'
               AND t.table_name NOT LIKE 'MLOG$%' AND t.table_name NOT LIKE 'RUPD$%'""", o=o):
        snap["tabelas"][t["table_name"]] = {
            "comentario": t["comments"],
            "temporaria": t["temporary"] == "Y",
            "particionada": t["partitioned"] == "YES",
            "iot": t["iot_type"],
            "colunas": {}, "constraints": {}, "indices": {},
        }
        snap["estatisticas"][t["table_name"]] = {"linhas": t["num_rows"], "analisada": t["last_analyzed"]}
    tabelas = snap["tabelas"]

    for c in ler("""
            SELECT c.table_name, c.column_name, c.column_id, c.data_type, c.data_length,
                   c.char_length, c.char_used, c.data_precision, c.data_scale, c.nullable,
                   c.data_default, c.virtual_column, c.identity_column, cc.comments,
                   c.default_on_null, c.hidden_column, c.char_col_decl_length,
                   c.data_type_owner, c.collation
              FROM all_tab_cols c
              LEFT JOIN all_col_comments cc
                ON cc.owner = c.owner AND cc.table_name = c.table_name AND cc.column_name = c.column_name
             WHERE c.owner = :o AND (c.hidden_column = 'NO' OR c.user_generated = 'YES')""", o=o):
        if c["table_name"] not in tabelas:
            continue  # coluna de view ou de tabela excluída
        tabelas[c["table_name"]]["colunas"][c["column_name"]] = {
            "posicao": c["column_id"],
            "tipo": tipo_coluna(c),
            "dono_tipo": "(schema)" if c["data_type_owner"] == o else c["data_type_owner"],
            "semantica": c["char_used"],
            "bytes_max": c["data_length"] if c["char_used"] in ("B", "C") else None,
            "caracteres_max": c["char_length"] if c["char_used"] in ("B", "C") else None,
            "comprimento_declarado": c["char_col_decl_length"] if c["char_used"] in ("B", "C") else None,
            "collation": c["collation"],
            "invisivel": c["hidden_column"] == "YES",
            "default_on_null": c["default_on_null"] == "YES",
            "nulo": c["nullable"] == "Y",
            "default": None if c["identity_column"] == "YES" else valor(c["data_default"]),
            "virtual": c["virtual_column"] == "YES",
            "identity": c["identity_column"] == "YES",
            "comentario": c["comments"],
        }

    # O nome da sequence interna é gerado e não é comparado; opções e modo são.
    for ident in ler("""
            SELECT table_name, column_name, generation_type, identity_options
              FROM all_tab_identity_cols WHERE owner = :o""", o=o):
        coluna = tabelas.get(ident["table_name"], {}).get("colunas", {}).get(ident["column_name"])
        if coluna is not None:
            coluna["identity_geracao"] = ident["generation_type"]
            coluna["identity_opcoes"] = ident["identity_options"]
    for tab, t in tabelas.items():
        for nome, c in t["colunas"].items():
            if c["identity"] and not c.get("identity_geracao"):
                pendencias.append(f"identity sem metadados: {tab}.{nome}")

    # LONG deve ser lido diretamente: SEARCH_CONDITION_VC pode truncar.
    condicoes = {r["constraint_name"]: valor(r["search_condition"])
                 for r in ler("""
                     SELECT constraint_name, search_condition
                       FROM all_constraints
                      WHERE owner = :o AND constraint_type = 'C'""", o=o)}
    # A chave pai pode estar em outro schema e pode ser UNIQUE, não só PK.
    cols_pai: dict[str, list[str]] = defaultdict(list)
    for r in ler("""
            SELECT k.constraint_name, c.column_name
              FROM all_constraints k
              JOIN all_cons_columns c ON c.owner = k.r_owner
                                     AND c.constraint_name = k.r_constraint_name
             WHERE k.owner = :o AND k.constraint_type = 'R'
             ORDER BY k.constraint_name, c.position""", o=o):
        cols_pai[r["constraint_name"]].append(r["column_name"])

    cols_cons: dict[str, list[str]] = defaultdict(list)
    for r in ler("""
            SELECT constraint_name, column_name FROM all_cons_columns
             WHERE owner = :o ORDER BY constraint_name, position""", o=o):
        cols_cons[r["constraint_name"]].append(r["column_name"])

    for k in ler("""
            SELECT k.constraint_name, k.constraint_type, k.table_name,
                   k.r_owner, k.r_constraint_name, r.table_name AS r_table,
                   r.generated AS r_generated, r.constraint_type AS r_tipo,
                   k.delete_rule, k.status, k.validated, k.deferrable, k.generated,
                   k.deferred, k.rely
              FROM all_constraints k
              LEFT JOIN all_constraints r ON r.owner = k.r_owner AND r.constraint_name = k.r_constraint_name
             WHERE k.owner = :o AND k.constraint_type IN ('P', 'U', 'R', 'C')""", o=o):
        if k["table_name"] not in tabelas:
            continue
        cond = condicoes.get(k["constraint_name"])
        if k["constraint_type"] == "C" and cond is None:
            pendencias.append("CHECK sem condição: " + k["constraint_name"])
        if k["constraint_type"] == "R" and (not k["r_table"] or not cols_pai.get(k["constraint_name"])):
            pendencias.append("FK com referência não resolvida: " + k["constraint_name"])
        gerado = k["generated"] == "GENERATED NAME"
        cols = cols_cons.get(k["constraint_name"], [])
        # Só omite NOT NULL gerado e simples, já refletido no atributo nulo.
        if k["constraint_type"] == "C" and gerado and cond and len(cols) == 1:
            citado = '"' + cols[0].replace('"', '""') + '"'
            col = tabelas[k["table_name"]]["colunas"].get(cols[0], {})
            if (cond == citado + " IS NOT NULL" and col.get("nulo") is False
                    and k["status"] == "ENABLED" and k["validated"] == "VALIDATED"
                    and k["deferrable"] == "NOT DEFERRABLE"):
                continue
        # Nome gerado (SYS_C...) muda de um ambiente para outro: a chave vira a assinatura.
        chave = (f"(gerado) {k['constraint_type']} {','.join(cols)} {cond or ''}".strip()
                 if gerado else k["constraint_name"])
        tabelas[k["table_name"]]["constraints"][chave] = {
            "tipo": k["constraint_type"],
            "colunas": cols,
            "condicao": cond,
            "referencia": (f"{k['r_owner']}.{k['r_table']}" if k["r_owner"] and k["r_owner"] != o
                           else k["r_table"]),
            "referencia_dono": "(schema)" if k["r_owner"] == o else k["r_owner"],
            "referencia_colunas": cols_pai.get(k["constraint_name"]) if k["constraint_type"] == "R" else None,
            "referencia_tipo": k["r_tipo"],
            "referencia_constraint": k["r_constraint_name"] if k["r_generated"] == "USER NAME" else None,
            "on_delete": k["delete_rule"] if k["constraint_type"] == "R" else None,
            "inicialmente_deferred": k["deferred"] == "DEFERRED",
            "rely": k["rely"] if k["validated"] != "VALIDATED" else None,
            "status": k["status"],
            "validada": k["validated"] == "VALIDATED",
            "deferrable": k["deferrable"] == "DEFERRABLE",
        }

    cols_ind: dict[str, list[str]] = defaultdict(list)
    for r in ler("""
            SELECT ic.index_name, ic.column_name, ic.descend, ie.column_expression
              FROM all_ind_columns ic
              LEFT JOIN all_ind_expressions ie
                ON ie.index_owner = ic.index_owner AND ie.index_name = ic.index_name
               AND ie.column_position = ic.column_position
             WHERE ic.index_owner = :o ORDER BY ic.index_name, ic.column_position""", o=o):
        nome = valor(r["column_expression"]) or r["column_name"]
        cols_ind[r["index_name"]].append(nome + (" DESC" if r["descend"] == "DESC" and not
                                                  r["column_expression"] else ""))

    for i in ler("""
            SELECT index_name, table_name, index_type, uniqueness, status, generated, partitioned
              FROM all_indexes
             WHERE owner = :o AND table_owner = :o AND index_type <> 'LOB'""", o=o):
        if i["table_name"] not in tabelas:
            continue
        cols = cols_ind.get(i["index_name"], [])
        chave = f"(gerado) {','.join(cols)}" if i["generated"] == "Y" else i["index_name"]
        tabelas[i["table_name"]]["indices"][chave] = {
            "tipo": i["index_type"],
            "unico": i["uniqueness"] == "UNIQUE",
            "colunas": cols,
            "status": i["status"],
            "particionado": i["partitioned"] == "YES",
        }

    # Views ---------------------------------------------------------------------
    for v in ler("SELECT view_name, text FROM all_views WHERE owner = :o", o=o):
        ls = linhas(v["text"])
        snap["views"][v["view_name"]] = {"hash": sha256(ls), "texto": ls}

    # Código armazenado -----------------------------------------------------------
    fontes: dict[str, list[str]] = defaultdict(list)
    cur.execute(sql_dicionario("""SELECT type, name, text FROM all_source
                    WHERE owner = :o AND type IN ('PACKAGE','PACKAGE BODY','PROCEDURE','FUNCTION',
                                                  'TRIGGER','TYPE','TYPE BODY')
                    ORDER BY type, name, line""", modo), o=o)
    for tipo, nome, texto in cur:
        fontes[f"{tipo} {nome}"].append((texto or "").rstrip("\n"))
    for chave, ls in fontes.items():
        norm = fonte("\n".join(ls))
        item = {"hash": sha256(norm), "linhas": len(norm)}
        if com_fonte:
            item["fonte"] = norm
        snap["codigo"][chave] = item

    for t in ler("""
            SELECT trigger_name, table_name, trigger_type, triggering_event, base_object_type,
                   status, when_clause, table_owner, action_type, referencing_names,
                   crossedition, before_statement, before_row, after_row, after_statement,
                   instead_of_row, fire_once, apply_server_only
              FROM all_triggers WHERE owner = :o""", o=o):
        snap["triggers"][t["trigger_name"]] = {
            "tabela": t["table_name"], "momento": t["trigger_type"],
            "evento": t["triggering_event"], "objeto_base": t["base_object_type"],
            "status": t["status"], "when": valor(t["when_clause"]),
            "dono_tabela": "(schema)" if t["table_owner"] == o else t["table_owner"],
            "acao": t["action_type"], "referencing": t["referencing_names"],
            "crossedition": t["crossedition"],
            "secoes": secoes_trigger(t),
            "indicadores_secoes": {sec: t[sec] for sec in SECOES},
            "ordenacao": [],
            "fire_once": t["fire_once"], "apply_server_only": t["apply_server_only"],
        }

    # FOLLOWS/PRECEDES declarados, não uma ordem global de execução.
    for r in ler("""
            SELECT trigger_name, referenced_trigger_owner, referenced_trigger_name, ordering_type
              FROM all_trigger_ordering WHERE trigger_owner = :o""", o=o):
        t = snap["triggers"].get(r["trigger_name"])
        if t is None:
            pendencias.append("ordenação sem trigger visível: " + r["trigger_name"])
            continue
        t["ordenacao"].append({
            "dono": "(schema)" if r["referenced_trigger_owner"] == o else r["referenced_trigger_owner"],
            "trigger": r["referenced_trigger_name"], "tipo": r["ordering_type"],
        })
    for t in snap["triggers"].values():
        t["ordenacao"].sort(key=lambda x: json.dumps(x, sort_keys=True))

    # Dependências registradas pelo Oracle; SQL dinâmico pode não aparecer.
    for r in ler("""
            SELECT name, type, referenced_owner, referenced_name, referenced_type,
                   referenced_link_name, dependency_type
              FROM all_dependencies WHERE owner = :o""", o=o):
        chave = f"{r['type']} {r['name']}"
        dono = r["referenced_owner"]
        if dono == o and not r["referenced_link_name"]:
            dono = "(schema)"
        snap["dependencias"].setdefault(chave, {"referencias": []})["referencias"].append({
            "dono": dono, "nome": r["referenced_name"], "tipo": r["referenced_type"],
            "link": r["referenced_link_name"], "dependencia": r["dependency_type"],
        })
    for d in snap["dependencias"].values():
        d["referencias"].sort(key=lambda x: json.dumps(x, sort_keys=True))

    for s in ler("""
            SELECT sequence_name, increment_by, min_value, max_value, cache_size, cycle_flag, order_flag
              FROM all_sequences
             WHERE sequence_owner = :o AND sequence_name NOT LIKE 'ISEQ$$%'""", o=o):
        snap["sequencias"][s["sequence_name"]] = {
            "incremento": int(s["increment_by"]), "minimo": str(s["min_value"]),
            "maximo": str(s["max_value"]), "cache": int(s["cache_size"]),
            "ciclo": s["cycle_flag"] == "Y", "ordem": s["order_flag"] == "Y",
        }

    for s in ler("""SELECT synonym_name, table_owner, table_name, db_link
                               FROM all_synonyms WHERE owner = :o""", o=o):
        snap["sinonimos"][s["synonym_name"]] = {
            "alvo": f"{s['table_owner']}.{s['table_name']}" + (f"@{s['db_link']}" if s["db_link"] else "")}

    for ob in ler(r"""
            SELECT object_type, object_name, status FROM all_objects
             WHERE owner = :o AND object_name NOT LIKE 'BIN$%'
               AND object_name NOT LIKE 'SYS\_%' ESCAPE '\' AND object_name NOT LIKE 'ISEQ$$%'
               AND object_type NOT IN ('LOB', 'LOB PARTITION', 'INDEX PARTITION', 'TABLE PARTITION',
                                       'TABLE SUBPARTITION', 'INDEX SUBPARTITION')""", o=o):
        snap["objetos"][f"{ob['object_type']} {ob['object_name']}"] = ob["status"]

    # Grants ----------------------------------------------------------------------
    snap["grants_concedidos"] = sorted(
        # O objeto pode ser o próprio usuário (INHERIT PRIVILEGES): normaliza o nome
        # para não acusar diferença entre schemas de nomes diferentes.
        f"{g['privilege']} ON {'(o próprio usuário)' if g['table_name'] == o else g['table_name']}"
        f" TO {g['grantee']}"
        + (" WITH GRANT OPTION" if g["grantable"] == "YES" else "")
        for g in ler("""SELECT grantee, table_name, privilege, grantable FROM all_tab_privs
                                  WHERE table_schema = :o AND grantee <> :o""", o=o))
    try:
        recebidos = [f"{g['privilege']} ON {g['owner']}.{g['table_name']}" for g in _linhas(
            cur, "SELECT owner, table_name, privilege FROM SYS.DBA_TAB_PRIVS WHERE grantee = :o", o=o)]
        recebidos += [f"{g['privilege']} (sistema)" for g in _linhas(
            cur, "SELECT privilege FROM SYS.DBA_SYS_PRIVS WHERE grantee = :o", o=o)]
        recebidos += [f"{g['granted_role']} (role)" for g in _linhas(
            cur, "SELECT granted_role FROM SYS.DBA_ROLE_PRIVS WHERE grantee = :o", o=o)]
    except Exception as exc:  # sem SELECT nas DBA_
        if not sem_acesso(exc) or modo == "DBA":
            raise
        recebidos = []
        avisos.append(f"grants recebidos não capturados (sem acesso às visões DBA_): {exc}".split("\n")[0])
    else:
        cobertura["grants_recebidos"] = "coletado"
    snap["grants_recebidos"] = sorted(recebidos)
    depois = marco(ler, o)
    janela = avaliar_janela(antes, depois)
    janela["inicio_utc"] = inicio_janela
    janela["fim_utc"] = _dt.datetime.now(_dt.timezone.utc).isoformat(timespec="seconds")
    cobertura["janela"] = janela
    if janela["estado"] == "mudanca_detectada":
        avisos.append("Inventário mudou durante a captura; não use este snapshot para homologação. Recapture em janela sem alterações.")
    return snap
