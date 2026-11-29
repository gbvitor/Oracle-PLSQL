"""Extração pontual do DDL real. Não executa o DDL retornado."""
TIPOS = ("TABLE", "INDEX", "VIEW", "MATERIALIZED_VIEW", "PROCEDURE", "FUNCTION",
         "PACKAGE_SPEC", "PACKAGE_BODY", "TRIGGER", "TYPE_SPEC", "TYPE_BODY",
         "SEQUENCE", "SYNONYM")


def extrair(con, tipo: str, nome: str, schema: str | None = None) -> str:
    if tipo not in TIPOS:
        raise ValueError("tipo de objeto não suportado")
    if not nome or not nome.strip():
        raise ValueError("informe o nome exato do objeto")
    with con.cursor() as cur:
        if schema is None:
            cur.execute("SELECT SYS_CONTEXT('USERENV','SESSION_USER') FROM dual")
            schema = cur.fetchone()[0]
        cur.execute("SELECT SYS.DBMS_METADATA.GET_DDL(:tipo, :nome, :dono) FROM dual",
                    tipo=tipo, nome=nome, dono=schema)
        row = cur.fetchone()
        if not row or row[0] is None:
            raise ValueError("DDL não retornado; verifique nome, tipo e privilégios")
        v = row[0]
        texto = v if isinstance(v, str) else v.read()
        if not isinstance(texto, str) or not texto.strip():
            raise ValueError("DDL vazio ou inválido")
        return texto
