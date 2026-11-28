-- =============================================================================
-- Kit    : Árvore de dependências — quem depende de um objeto (impacto de uma
--          alteração) e do que ele depende, em todos os níveis
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : ALL_DEPENDENCIES, ALL_SOURCE, ALL_VIEWS, ALL_SCHEDULER_JOBS
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetros:
--   :dono    dono do objeto (padrão: usuário conectado)
--   :objeto  nome do objeto (o padrão PEDIDOS é do schema de exemplo; troque)
--
-- O que ALL_DEPENDENCIES NÃO enxerga: SQL dinâmico (EXECUTE IMMEDIATE, DBMS_SQL),
-- código fora do banco (aplicação Java, BeanShell, relatórios JasperReports,
-- ETL), jobs que chamam o objeto por texto, e acesso por database link a partir
-- de outro banco. A consulta 4 cobre parte disso procurando o nome como texto.
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 200
COLUMN dependente  FORMAT A60
COLUMN referencia  FORMAT A60
COLUMN onde        FORMAT A45
COLUMN trecho      FORMAT A80 TRUNCATED

VARIABLE dono   VARCHAR2(128)
VARIABLE objeto VARCHAR2(128)
EXEC :dono := USER
EXEC :objeto := 'PEDIDOS'

-- 1. Quem depende do objeto, direta e indiretamente (o que pode quebrar ou ficar
-- inválido se ele mudar). A indentação mostra o caminho.
-- Esperado (schema de exemplo, sem objetos de código): vazio ou só views/código
-- criados por você.
SELECT LPAD(' ', 2 * (LEVEL - 1)) || d.owner || '.' || d.name AS dependente,
       d.type,
       LEVEL                                                 AS nivel,
       d.dependency_type
  FROM all_dependencies d
 START WITH d.referenced_owner = NVL(UPPER(:dono), USER)
        AND d.referenced_name  = UPPER(:objeto)
CONNECT BY NOCYCLE PRIOR d.owner = d.referenced_owner
               AND PRIOR d.name  = d.referenced_name
               AND PRIOR d.type  = d.referenced_type
 ORDER SIBLINGS BY d.owner, d.name;

-- 2. Resumo do impacto: quantos objetos de cada tipo e schema seriam afetados.
SELECT owner, type, COUNT(DISTINCT name) AS qtd
  FROM (SELECT d.owner, d.name, d.type
          FROM all_dependencies d
         START WITH d.referenced_owner = NVL(UPPER(:dono), USER)
                AND d.referenced_name  = UPPER(:objeto)
        CONNECT BY NOCYCLE PRIOR d.owner = d.referenced_owner
                       AND PRIOR d.name  = d.referenced_name
                       AND PRIOR d.type  = d.referenced_type)
 GROUP BY owner, type
 ORDER BY owner, type;

-- 3. Do que o objeto depende (o que precisa existir para ele compilar), sem
-- descer nos objetos do dicionário (SYS e PUBLIC).
SELECT LPAD(' ', 2 * (LEVEL - 1)) || d.referenced_owner || '.' || d.referenced_name AS referencia,
       d.referenced_type,
       LEVEL AS nivel,
       d.referenced_link_name AS db_link
  FROM all_dependencies d
 START WITH d.owner = NVL(UPPER(:dono), USER)
        AND d.name  = UPPER(:objeto)
        AND d.referenced_owner NOT IN ('SYS', 'PUBLIC')
CONNECT BY NOCYCLE PRIOR d.referenced_owner = d.owner
               AND PRIOR d.referenced_name  = d.name
               AND PRIOR d.referenced_type  = d.type
               AND d.referenced_owner NOT IN ('SYS', 'PUBLIC')
 ORDER SIBLINGS BY d.referenced_owner, d.referenced_name;

-- 4. Citações por texto: código, views e jobs que mencionam o nome sem dependência
-- registrada (SQL dinâmico, por exemplo). Pode trazer falso positivo (comentário,
-- nome parecido); confira o trecho.
SELECT s.type || ' ' || s.owner || '.' || s.name AS onde,
       s.line,
       TRIM(s.text) AS trecho
  FROM all_source s
 WHERE UPPER(s.text) LIKE '%' || UPPER(:objeto) || '%'
   AND s.owner NOT IN ('SYS', 'SYSTEM', 'PUBLIC')
   AND NOT EXISTS (SELECT 1
                     FROM all_dependencies d
                    WHERE d.owner = s.owner
                      AND d.name  = s.name
                      AND d.type  = s.type
                      AND d.referenced_owner = NVL(UPPER(:dono), USER)
                      AND d.referenced_name  = UPPER(:objeto))
UNION ALL
SELECT 'JOB ' || j.owner || '.' || j.job_name, NULL, SUBSTR(j.job_action, 1, 200)
  FROM all_scheduler_jobs j
 WHERE UPPER(j.job_action) LIKE '%' || UPPER(:objeto) || '%'
 ORDER BY 1, 2;
