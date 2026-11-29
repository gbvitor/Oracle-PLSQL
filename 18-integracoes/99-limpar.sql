-- =============================================================================
-- Tópico : Limpeza da seção 18 — remove os objetos int_ criados por 00-preparar.sql
-- Seção  : 18-integracoes
-- Versão : 19c
-- Requer : 00-preparar.sql executado antes (sem ele, os DROP só avisam)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

BEGIN
    FOR o IN (SELECT object_type, object_name
                FROM user_objects
               WHERE object_name IN ('INT_API_PEDIDOS', 'INT_EVENTOS')
                 AND object_type IN ('PACKAGE', 'TABLE'))
    LOOP
        EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name ||
                          CASE o.object_type WHEN 'TABLE' THEN ' PURGE' END;
    END LOOP;
END;
/
