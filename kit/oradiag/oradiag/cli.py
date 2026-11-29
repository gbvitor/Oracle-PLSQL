"""Linha de comando do oradiag.

    python -m oradiag snapshot --schema VENDAS -o vendas-prod.json [--com-fonte]
    python -m oradiag diff vendas-hml.json vendas-prod.json -o diferencas.md [--falhar-se-diferente]
    python -m oradiag doc vendas-prod.json -o docs/vendas

Conexão (snapshot e ddl conectam): ORA_USER, ORA_PASSWORD, ORA_DSN, ou --usuario/--dsn.
Sem ORA_PASSWORD, a senha é pedida no terminal. Nunca grave a senha em arquivo.
"""
from __future__ import annotations

import argparse
import getpass
import json
import os
import sys
from pathlib import Path

from . import __version__


def _conectar(args):
    import oracledb  # importado só aqui: diff e doc funcionam sem o driver

    usuario = args.usuario or os.environ.get("ORA_USER")
    dsn = args.dsn or os.environ.get("ORA_DSN")
    if not usuario or not dsn:
        sys.exit("informe usuário e DSN (ORA_USER/ORA_DSN ou --usuario/--dsn)")
    senha = os.environ.get("ORA_PASSWORD") or getpass.getpass(f"Senha de {usuario}: ")
    return oracledb.connect(user=usuario, password=senha, dsn=dsn)


def _salvar(texto: str, destino: str | None) -> None:
    if destino:
        Path(destino).write_text(texto, encoding="utf-8")
        print(f"gravado: {destino}", file=sys.stderr)
    else:
        sys.stdout.write(texto)


def cmd_snapshot(args) -> int:
    from .snapshot import capturar

    with _conectar(args) as con:
        schema = args.schema or con.username
        try:
            snap = capturar(con, schema, com_fonte=args.com_fonte, dicionario=args.dicionario)
        except ValueError as exc:
            print(f'erro: {exc}', file=sys.stderr)
            return 2
    _salvar(json.dumps(snap, ensure_ascii=False, indent=1, sort_keys=True) + "\n", args.saida)
    for aviso in snap["meta"]["avisos"]:
        print(f"aviso: {aviso}", file=sys.stderr)
    return 0


def _ler(caminho: str) -> dict:
    return json.loads(Path(caminho).read_text(encoding="utf-8"))


def cmd_diff(args) -> int:
    from .diff import comparar, ha_diferenca, relatorio
    from .cobertura import motivos_gate

    a, b = _ler(args.a), _ler(args.b)
    try:
        res = comparar(a, b)
    except ValueError as exc:
        print(f'erro: {exc}', file=sys.stderr)
        return 2
    _salvar(relatorio(a, b, res), args.saida)
    if args.falhar_se_diferente:
        motivos = [f'{rot}: {m}' for snap, rot in ((a, 'A'), (b, 'B')) for m in motivos_gate(snap)]
        if motivos:
            print('erro: cobertura insuficiente para gate: ' + '; '.join(motivos), file=sys.stderr)
            return 2
    return 1 if args.falhar_se_diferente and ha_diferenca(res) else 0


def cmd_ddl(args) -> int:
    from .ddl import extrair

    try:
        with _conectar(args) as con:
            texto = extrair(con, args.tipo, args.nome, args.schema)
        if args.saida:
            # Não sobrescrever evidência anterior por acidente.
            with Path(args.saida).open("x", encoding="utf-8", newline="") as arq:
                arq.write(texto)
        else:
            sys.stdout.write(texto)
    except (ValueError, FileExistsError) as exc:
        print(f"erro: {exc}", file=sys.stderr)
        return 2
    return 0


def cmd_checar(args) -> int:
    from .checar import checar, codigo_saida, relatorio
    try:
        res = checar(_ler(args.snapshot))
    except (ValueError, OSError) as exc:
        print(f"erro: {exc}", file=sys.stderr)
        return 2
    texto = json.dumps(res, ensure_ascii=False, indent=2) + "\n" if args.json else relatorio(res)
    _salvar(texto, args.saida)
    return codigo_saida(res, args.falhar_se_erros)


def cmd_doc(args) -> int:
    from .doc import gerar

    escritos = gerar(_ler(args.snapshot), Path(args.saida))
    print(f"{len(escritos)} arquivos em {args.saida}", file=sys.stderr)
    return 0


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(prog="oradiag", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--version", action="version", version=f"oradiag {__version__}")
    sub = ap.add_subparsers(dest="comando", required=True)

    s = sub.add_parser("snapshot", help="lê o dicionário e grava JSON")
    s.add_argument("--schema", help="schema a capturar (padrão: o usuário conectado)")
    s.add_argument("--usuario")
    s.add_argument("--dicionario", choices=("auto", "all", "dba"), default="auto",
                   help="auto detecta views DBA; all limita visibilidade; dba exige acesso")
    s.add_argument("--dsn", help="ex.: localhost:1521/XEPDB1")
    s.add_argument("--com-fonte", action="store_true", help="inclui o fonte PL/SQL (para diff linha a linha)")
    s.add_argument("-o", "--saida", help="arquivo JSON (padrão: saída padrão)")
    s.set_defaults(func=cmd_snapshot)

    d = sub.add_parser("diff", help="compara dois snapshots e gera Markdown")
    d.add_argument("a")
    d.add_argument("b")
    d.add_argument("-o", "--saida")
    d.add_argument("--falhar-se-diferente", action="store_true", help="código de saída 1 se houver diferença")
    d.set_defaults(func=cmd_diff)

    g = sub.add_parser("doc", help="gera documentação Markdown a partir de um snapshot")
    g.add_argument("snapshot")
    g.add_argument("-o", "--saida", required=True, help="pasta de destino")
    g.set_defaults(func=cmd_doc)

    c = sub.add_parser("checar", help="avalia regras objetivas em snapshot local")
    c.add_argument("snapshot")
    c.add_argument("--json", action="store_true", help="relatório JSON")
    c.add_argument("-o", "--saida", help="arquivo de relatório (padrão: stdout)")
    c.add_argument("--falhar-se-erros", action="store_true",
                   help="1 para erros, 2 para cobertura insuficiente; avisos não bloqueiam")
    c.set_defaults(func=cmd_checar)

    from .ddl import TIPOS
    ddl = sub.add_parser("ddl", help="extrai o DDL real de um objeto (somente leitura)")
    ddl.add_argument("--tipo", required=True, choices=TIPOS)
    ddl.add_argument("--nome", required=True, help="nome exato no dicionário, inclusive caixa")
    ddl.add_argument("--schema", help="nome exato no dicionário; padrão: SESSION_USER")
    ddl.add_argument("--usuario")
    ddl.add_argument("--dsn")
    ddl.add_argument("-o", "--saida", help="arquivo novo; não sobrescreve (padrão: stdout)")
    ddl.set_defaults(func=cmd_ddl)

    args = ap.parse_args(argv)
    return args.func(args)
