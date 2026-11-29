-- =============================================================================
-- Tópico : SQL*Loader — remove a tabela de staging de precos.ctl
-- Seção  : 19-automacao-e-dados
-- Versão : 19c
-- Teste  : manual — parte de um roteiro com sqlldr na linha de comando (README.md)
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

DROP TABLE tmp_stg_precos PURGE;
