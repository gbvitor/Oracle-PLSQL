# Compatibilidade Oracle: versão, RU, edição e evidência

Oracle 19c é a referência documental do projeto. A versão principal não basta para afirmar compatibilidade: Release Update (RU), edição, COMPATIBLE, privilégios e licenciamento podem influenciar a disponibilidade de um recurso. Não confunda documentação com teste real.

## Estado da validação em 2026-11-29

| Ambiente | Evidência |
|---|---|
| 19c | Alvo documental. Nenhuma execução real comprovada neste repositório. |
| 21c XE 21.3 | CI #28 aprovado (245 unidades, 0 falhas; 6 integrações). |
| 26ai Free 23.26.4 | CI #28: 245 unidades, 0 falhas; 5 integrações aprovadas, 1 falha na expectativa do código de erro ORA-41900 (negação de privilégio). Nova execução pendente. |

Os números de unidades do executor incluem scripts manuais e exemplos que apenas verificam a guarda de versão. Uma guarda aprovada em release antiga não testa a funcionalidade nova.

## Recursos que merecem atenção

| Recurso | Disponibilidade documentada | Observação |
|---|---|---|
| LISTAGG(DISTINCT ...) | 19c | Documentado na SQL Language Reference 19c |
| JSON_OBJECT(*) | 19c | Wildcard documentado na SQL Language Reference 19c |
| SQL table macros | 19c RU 19.7 | Não generalizar para scalar macros |
| IF EXISTS / IF NOT EXISTS em DDL | 19c RU 19.28 e linha 23ai | Ver lista de comandos suportados; não presumir no 21c |
| SELECT sem FROM | Linha 23ai/26ai | Para 19c, usar FROM dual quando aplicável |
| BOOLEAN no SQL | Linha 23ai/26ai | BOOLEAN de PL/SQL já existia; não confundir |
| VECTOR | Linha 23ai/26ai | Recurso moderno; consulte edição e configuração |

A documentação 19c online é atualizada ao longo das RUs. Um recurso nela descrito pode não existir na instalação 19.3 inicial. A tabela é uma revisão direcionada, não auditoria exaustiva de todos os scripts.

## Descoberta somente leitura no ambiente alvo

```sql
-- Identificação da release/edição e do container conectado.
SELECT banner_full FROM v$version;
SELECT version_full FROM product_component_version;
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS container_atual FROM dual;

-- Consultas administrativas: execute apenas se autorizado.
SELECT name, value FROM v$parameter WHERE name = 'compatible';
SELECT patch_id, action, status, action_time, description
  FROM dba_registry_sqlpatch
 ORDER BY action_time DESC;
```

Se uma visão não estiver acessível, registre a falta de evidência; não substitua a RU por uma suposição. O inventário SQLPATCH ajuda a conferir a aplicação dos patches SQL; não substitui a verificação do software instalado e do estado do ambiente.

## Homologação real em 19c (pendente)

- O Oracle Container Registry oferece imagens Enterprise Edition 19c; acesso, download, uso e redistribuição estão sujeitos aos termos aplicáveis. Não é uma edição gratuita XE/Free.
- Use somente uma instância descartável e autorizada, PDB próprio, sem dados empresariais. Não execute o executor em bancos reais: ele pode matar sessões e recriar o usuário de estudo com DROP USER CASCADE.
- Registre versão completa, edição, COMPATIBLE, patches, imagem/digest e SHA do repositório.
- Execute a suíte SQL, diferencie guardas de versão e testes manuais e execute a integração do oradiag. Registre falhas e recursos não aplicáveis, sem classificá-los como aprovados.
- Não use um CI verde em 21c/26ai como substituto de evidência 19c.

## Fontes oficiais

- [Oracle 19c — mudanças na SQL Language Reference](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/Changes-in-This-Release-for-Oracle-Database-SQL-Language-Reference.html)
- [Oracle 19c — mudanças na PL/SQL Language Reference](https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/release-changes.html)
- [Oracle 19c — JSON_OBJECT](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/JSON_OBJECT.html)
- [Oracle 19c — LISTAGG](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/LISTAGG.html)
- [Oracle 23ai — novos recursos SQL](https://docs.oracle.com/en/learn/db23ai-sql-features/)
- [Oracle Container Registry](https://container-registry.oracle.com/)
- [Oracle — exemplo de imagem Enterprise 19c](https://docs.oracle.com/cd/G46981_01/books/DeployCont/c-Setting-Up-Oracle-Database.html)

## Veja também

- [Ambiente](../00-ambiente/README.md)
- [Executor de testes](../testes/README.md)
- [Convenções](../CONVENCOES.md)
- [Oradiag](../kit/oradiag/README.md)
