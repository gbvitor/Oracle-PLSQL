"""Seleção explícita do dicionário e limites da evidência de comparação."""
import re

from .janela import janela_estavel

SUFIXOS = (
    "TABLES", "TAB_COMMENTS", "TAB_COLS", "COL_COMMENTS", "CONS_COLUMNS",
    "CONSTRAINTS", "IND_COLUMNS", "IND_EXPRESSIONS", "INDEXES", "VIEWS",
    "SOURCE", "TRIGGERS", "SEQUENCES", "SYNONYMS", "OBJECTS", "TAB_PRIVS",
    "TAB_IDENTITY_COLS", "TRIGGER_ORDERING", "DEPENDENCIES",
)
VISOES_DBA = tuple("DBA_" + s for s in SUFIXOS) + (
    "DBA_USERS", "DBA_SYS_PRIVS", "DBA_ROLE_PRIVS",
)
RE_VIEW = re.compile(r"\bALL_(" + "|".join(SUFIXOS) + r")\b", re.I)
CATEGORIAS = ("tabelas", "views", "codigo", "triggers", "dependencias", "sequencias", "sinonimos", "objetos")


def sem_acesso(exc):
    """Somente ausência de objeto/privilégio autoriza fallback de descoberta."""
    return getattr(exc.args[0], "code", None) in (942, 1031, 41900) if exc.args else False


def escolher(cur, pedido):
    if pedido not in ("auto", "all", "dba"):
        raise ValueError("dicionário inválido")
    if pedido == "all":
        return "ALL", []
    faltam = []
    for view in VISOES_DBA:
        try:
            cur.execute("SELECT 1 FROM SYS." + view + " WHERE 1=0")
        except Exception as exc:
            if not sem_acesso(exc):
                raise
            faltam.append(view)
    if faltam and pedido == "dba":
        raise ValueError("visões DBA inacessíveis: " + ", ".join(faltam))
    return ("ALL" if faltam else "DBA"), faltam


def sql_dicionario(sql, modo):
    """Reescreve apenas nomes fixos das views usadas nas consultas internas."""
    if modo not in ("ALL", "DBA"):
        raise ValueError("modo inválido")
    if modo == "DBA" and re.search(r"\bALL_TAB_PRIVS\b", sql, re.I):
        sql = re.sub(r"\btable_schema\b", "owner", sql, flags=re.I)
    return RE_VIEW.sub(lambda m: "SYS." + modo + "_" + m.group(1).upper(), sql)


def motivos_gate(snap):
    """A ausência de evidência nunca significa igualdade estrutural."""
    meta = snap.get("meta", {})
    cobertura = meta.get("cobertura", {})
    motivos = []
    if snap.get("formato") != 4:
        motivos.append("formato legado ou desconhecido")
    if cobertura.get("versao") != 4 or cobertura.get("dicionario") != "DBA":
        motivos.append("visibilidade integral das categorias coletadas não comprovada por DBA")
    if cobertura.get("schema_existe") is not True:
        motivos.append("existência do schema não confirmada")
    if cobertura.get("grants_recebidos") != "coletado":
        motivos.append("grants recebidos não coletados")
    if not janela_estavel(cobertura.get("janela", {})):
        motivos.append("estabilidade temporal não comprovada pela sondagem do inventário")
    if cobertura.get("pendencias") != []:
        motivos.append("atributos estruturais não coletados ou não resolvidos")
    for cat in CATEGORIAS:
        if not isinstance(snap.get(cat), dict):
            motivos.append("categoria ausente ou inválida: " + cat)
    for cat in ("grants_concedidos", "grants_recebidos"):
        if not isinstance(snap.get(cat), list):
            motivos.append("categoria ausente ou inválida: " + cat)
    return motivos
