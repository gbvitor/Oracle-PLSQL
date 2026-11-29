# Python com python-oracledb

`python-oracledb` é o driver oficial da Oracle para Python, sucessor do `cx_Oracle`. Por padrão roda em modo **thin**: Python puro, conecta direto no listener, sem Instant Client. O modo **thick** (`oracledb.init_oracle_client()`) usa as bibliotecas do Oracle Client e só é necessário para recursos que o thin não cobre — a documentação mantém a tabela de diferenças. Para a maioria das integrações, scripts, ETL e APIs, thin basta.

Código completo e testado: [python/](python/) — [conexao.py](python/conexao.py), [exemplos.py](python/exemplos.py), [test_integracao.py](python/test_integracao.py).

**Testado**: python-oracledb 26.2.0, Python 3.13, contra 21c XE 21.3 e 26ai Free 23.26.4 — 13 testes passando nas duas versões.

## Rodar

```bash
cd 18-integracoes/python
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt            # + requirements-df.txt para o exemplo de DataFrame
export ORA_USER=estudo ORA_PASSWORD='Estudo#2026' ORA_DSN=localhost:1521/FREEPDB1
python exemplos.py
pytest -v
```

Pré-requisito no banco: [schema de exemplo](../00-ambiente/README.md) e [00-preparar.sql](00-preparar.sql).

## Os padrões, no driver

| Necessidade | python-oracledb | No código |
|---|---|---|
| Conexão dedicada | `oracledb.connect(user=, password=, dsn=)` | `conexao.conectar` |
| Pool | `oracledb.create_pool(..., min=, max=, increment=)` e `pool.acquire()` | `conexao.criar_pool` |
| Bind | `cur.execute(sql, status=valor)` ou lista posicional | `pedidos_por_status` |
| Tamanho do fetch | `cur.arraysize` (padrão 100) e `cur.prefetchrows` | `pedidos_por_status` |
| Function | `cur.callfunc(nome, tipo_retorno, [args])` | `valor_pedido` |
| Procedure com OUT | `cur.var(int)` e `cur.callproc(nome, [args])` | `pedidos_do_cliente` |
| REF CURSOR | `cur.var(oracledb.DB_TYPE_CURSOR)`, depois `.getvalue()` | `pedidos_do_cliente` |
| Lote | `cur.executemany(sql, linhas, batcherrors=True)` e `cur.getbatcherrors()` | `carga_em_lote` |
| LOB grande de entrada | `conn.createlob(oracledb.DB_TYPE_CLOB, texto)` | `registrar_evento` |
| Erro | `except oracledb.DatabaseError as e: e.args[0].code` | `pedidos_do_cliente_ou_vazio` |
| DataFrame | `conn.fetch_df_all(statement=...)` (Apache Arrow) | `vendas_por_categoria_df` |
| Identificação | `conn.module`, `conn.action`, `conn.client_identifier` | `conexao.conectar` |

## Resultados que os testes comprovam

- **Autocommit desligado** por padrão (`conn.autocommit is False`). O teste de CLOB grava ~100 KB, faz `rollback` e confere que nada ficou.
- **`executemany` com `batcherrors=True`**: de 5 linhas (uma PK repetida, uma descrição longa demais), entraram 3; voltaram `(2, 'ORA-00001')` e `(3, 'ORA-12899')`. A **ordem da lista de erros não é garantida** — na execução veio primeiro o `ORA-12899`; o exemplo ordena por `offset`.
- **Round-trips**: 500 `execute` = 500 round-trips; `executemany` de 500 = 1. Fetch de 5.000 linhas: 501 round-trips com `arraysize = 10`, 6 com 1.000.
- **NUMBER como float**: `0.1 + 0.2` dos valores buscados ≠ `0.3` calculado no banco. Com `outputtypehandler` devolvendo `cur.var(Decimal, arraysize=...)` (ou `oracledb.defaults.fetch_decimals = True` para tudo), a soma bate. `callfunc(..., Decimal, ...)` já devolve `Decimal('1045.5')`.
- **TIMESTAMP WITH TIME ZONE** chegou como `datetime` sem `tzinfo`, com o horário local do valor e o offset descartado. Converta para UTC no SQL quando o fuso importa.

## Armadilhas

- **Não montar SQL com f-string.** `f"... WHERE status = '{s}'"` é injeção e hard parse. Bind sempre; nomes de objeto só depois de validar (`str.isidentifier()` + lista fechada).
- **`sum()` do Python 3.12+ é compensada.** O exemplo didático `sum([0.1] * 10) != 1.0` deixou de funcionar (dá `1.0`). O problema do float continua; use `0.1 + 0.2` para mostrá-lo. **Testado** no Python 3.13.
- **REF CURSOR sem fechar**: use `with ref.getvalue() as rc:`.
- **String > 32 KB em parâmetro PL/SQL**: passe um LOB temporário (`createlob`) ou declare `cur.setinputsizes(oracledb.DB_TYPE_CLOB)`.
- **LOB lido como objeto**: buscar `CLOB` devolve `LOB`; para receber `str` direto, `oracledb.defaults.fetch_lobs = False` (cuidado com memória em documentos grandes).
- **Pool em processo com fork** (gunicorn, multiprocessing): crie o pool depois do fork, em cada processo.
- **`fetch_df_all`** exige `pyarrow` para converter (`pyarrow.table(odf).to_pandas()`); traz tudo para a memória — para volume grande, `fetch_df_batches`.

## Quando usar Python

Bom para: ETL e conciliação entre sistemas, geração de relatórios e planilhas, automação operacional (inventário de objetos, comparação de ambientes — veja o [kit](../kit/README.md)), protótipos de API, ciência de dados. Menos indicado para regra transacional crítica que vários sistemas precisam respeitar: essa fica melhor perto dos dados ([tópico 10](10-quando-nao-usar-plsql.md)).

## Veja também

- [Princípios de integração](01-principios.md)
- [17 — Conectividade](../17-conectividade/README.md) — DSN, Easy Connect, TNS, wallet
- [19 — Automação e dados](../19-automacao-e-dados/README.md)
- [REF CURSOR](../09-plsql-avancado/10-ref-cursor.md)
- [BULK COLLECT e FORALL](../09-plsql-avancado/08-bulk-collect-forall.md)

## Documentação oficial

- [python-oracledb — documentação](https://python-oracledb.readthedocs.io/en/latest/)
- [python-oracledb — Batch Statement Execution](https://python-oracledb.readthedocs.io/en/latest/user_guide/batch_statement.html)
- [python-oracledb — thin × thick](https://python-oracledb.readthedocs.io/en/latest/user_guide/appendix_a.html)
