-- =============================================================================
-- Tópico : SQL*Loader — tabela de staging para precos.ctl
-- Seção  : 19-automacao-e-dados
-- Versão : 19c
-- Requer : schema de exemplo
-- Teste  : manual — parte de um roteiro com sqlldr na linha de comando (README.md)
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

CREATE TABLE tmp_stg_precos (
    codigo       NUMBER(6),
    descricao    VARCHAR2(100),
    preco        NUMBER(10,2),
    vigencia     DATE,
    carregado_em DATE
);
