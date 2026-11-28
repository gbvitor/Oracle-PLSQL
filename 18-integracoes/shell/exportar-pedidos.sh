#!/usr/bin/env bash
# =============================================================================
# Exporta os pedidos de um status em CSV, com tratamento de erro pelo código de saída.
#
#   export ORA_USER=estudo ORA_PASSWORD='...' ORA_DSN=localhost:1521/FREEPDB1
#   ./exportar-pedidos.sh ENTREGUE > entregues.csv
#   SQLCLI=sql ./exportar-pedidos.sh ABERTO      # usa SQLcl em vez de SQL*Plus
#
# Padrões mostrados:
#   - senha fora da linha de comando (não aparece no `ps`): /nolog + CONNECT no heredoc
#   - -S (silencioso) e -L (uma tentativa de login só; sem -L, senha errada fica
#     pedindo usuário de novo e o script trava esperando o teclado)
#   - WHENEVER SQLERROR EXIT: erro de SQL vira código de saída diferente de zero
#   - CSV: SET MARKUP CSV ON [12.2+] no SQL*Plus; SET SQLFORMAT CSV no SQLcl
#     (testado: o SQLcl 26.3 ignorou SET MARKUP CSV e manteve o formato de coluna)
#   - parâmetro passado como variável de substituição e usado como bind
# =============================================================================
set -euo pipefail

STATUS="${1:?uso: $0 STATUS}"
SQLCLI="${SQLCLI:-sqlplus}"
: "${ORA_USER:?defina ORA_USER}" "${ORA_PASSWORD:?defina ORA_PASSWORD}" "${ORA_DSN:?defina ORA_DSN}"

# O valor vem de fora: aceite só o formato esperado antes de entregar ao banco.
if [[ ! "$STATUS" =~ ^[A-Z]{1,12}$ ]]; then
    echo "status inválido: $STATUS" >&2
    exit 2
fi

case "$(basename "$SQLCLI")" in
    sql|sql.exe) FORMATO_CSV="SET SQLFORMAT CSV" ;;
    *)           FORMATO_CSV="SET MARKUP CSV ON QUOTE ON" ;;
esac

set +e
"$SQLCLI" -S -L /nolog <<EOF
WHENEVER OSERROR  EXIT 9
WHENEVER SQLERROR EXIT SQL.SQLCODE
CONNECT ${ORA_USER}/"${ORA_PASSWORD}"@${ORA_DSN}
SET FEEDBACK OFF
SET HEADING ON
SET PAGESIZE 0
${FORMATO_CSV}
-- A variável de substituição vira bind: o texto do SQL não muda com o valor.
VARIABLE status VARCHAR2(12)
EXEC :status := '${STATUS}'
SELECT p.id_pedido,
       TO_CHAR(p.data_pedido, 'YYYY-MM-DD"T"HH24:MI:SS') AS data_pedido,
       p.status,
       int_api_pedidos.valor_pedido(p.id_pedido)       AS valor
  FROM pedidos p
 WHERE p.status = :status
 ORDER BY p.id_pedido;
EXIT 0
EOF
rc=$?
set -e

if [[ $rc -ne 0 ]]; then
    # No Unix o código de saída tem 8 bits: ORA-00942 sai como 942 % 256 = 174.
    # Use o código só como "deu erro"; o detalhe está na saída (stdout).
    echo "falha na exportação (código de saída $rc)" >&2
    exit "$rc"
fi
