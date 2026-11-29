# Perfis de acesso — laboratório Oracle

O laboratório completo usa a conta ESTUDO, proprietária dos objetos, com privilégios amplos necessários para executar todos os exemplos. Essa conta **não é um perfil recomendado para produção, integração ou IA**. Os perfis opcionais abaixo não modificam a conta ESTUDO.

| Papel | Finalidade | Limite |
|---|---|---|
| LAB_OPL_DEV | Desenvolvimento no próprio schema | Quota separada; sem catálogo administrativo, jobs ou links por padrão |
| LAB_OPL_JOB | Extensão para Scheduler | CREATE JOB apenas; precisa de conta conectável |
| LAB_OPL_DBLINK | Extensão para conectividade | CREATE DATABASE LINK apenas; credencial remota deve ser controlada |
| LAB_OPL_DIAG | Oradiag no modo DBA | Acesso às views administrativas necessárias, abrangência do PDB inteiro |
| LAB_OPL_AGENTE | Consulta de dados fictícios autorizados | CREATE SESSION e READ em ESTUDO.PRODUTOS |
| Administração | Operações de DBA | Conta administrativa separada; não há papel administrativo criado pelo script |

## Instalação opcional e controlada

1. Use somente o PDB descartável do laboratório, com ESTUDO e o schema de exemplo já instalados. Confirme o container, o usuário conectado e a inexistência dos cinco papéis:

```sql
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       SYS_CONTEXT('USERENV','SESSION_USER') AS usuario FROM dual;
SELECT role FROM dba_roles
 WHERE role IN ('LAB_OPL_DEV','LAB_OPL_JOB','LAB_OPL_DBLINK','LAB_OPL_DIAG','LAB_OPL_AGENTE');
```

2. Se a lista de papéis estiver vazia, execute [05-perfis-laboratorio.sql](05-perfis-laboratorio.sql) em sessão exclusiva como SYS no PDB. Não execute em CDB$ROOT nem em ambiente empresarial. Se falhar, não repita indiscriminadamente: DDL confirma implicitamente.
3. Crie contas novas dedicadas com senhas fortes e exclusivas, por procedimento administrativo autorizado. Conceda apenas o papel necessário à conta escolhida. Exemplo ilustrativo, com contas previamente criadas e auditadas:

```sql
GRANT LAB_OPL_DEV TO lab_desenvolvedor;
GRANT LAB_OPL_JOB TO lab_desenvolvedor; -- somente se necessário
GRANT LAB_OPL_DIAG TO lab_diagnostico;
GRANT LAB_OPL_AGENTE TO lab_agente;
```

Para o desenvolvedor, defina uma quota limitada no tablespace de laboratório. Para diagnóstico e agente, não conceda quota de escrita, CREATE TABLE ou execução de rotinas da aplicação. Não misture os papéis com a conta de estudo.

4. Conecte com cada conta e examine SESSION_PRIVS, SESSION_ROLES, grants diretos e grants herdados de PUBLIC. Para o agente, a consulta em ESTUDO.PRODUTOS deve funcionar, e as tentativas de UPDATE, SELECT FOR UPDATE e leitura de ESTUDO.CLIENTES devem falhar. Use somente dados fictícios e operações sem impacto em laboratório.

## Diagnóstico e extração de DDL são acessos diferentes

O papel LAB_OPL_DIAG lê as views necessárias ao snapshot, inclusive definições de código e grants. Isso pode expor metadados de todos os schemas do PDB. Não conceda a agentes de IA nem a pessoas sem autorização para essa abrangência. Ele não concede SELECT sobre tabelas de negócio nem SELECT_CATALOG_ROLE. A extração de DDL de objetos de outros usuários por DBMS_METADATA tem regras próprias; não presuma que as permissões sobre as views sejam suficientes. O proprietário pode extrair o próprio DDL. Não amplie automaticamente os privilégios para contornar uma falha.

## Segurança do agente

READ é mais restritivo que SELECT: permite consultas, mas não SELECT FOR UPDATE ou LOCK TABLE. A escolha de objetos precisa ser uma lista explícita. Em ambiente real, utilize dados mascarados ou views específicas aprovadas, preferencialmente em ambiente não produtivo. Não use o proprietário do schema, credenciais administrativas, SELECT ANY TABLE ou READ ANY TABLE. Avalie também execução de funções, privilégios de PUBLIC, limites de recursos, auditoria e isolamento de rede; somente leitura não significa ausência de risco.

## Remoção

Antes de remover papéis ou contas, confira grants e dependências; retire somente as concessões e objetos criados para o teste. Não há remoção automática de contas existentes. O teste de integração cria usuários exclusivos com senhas aleatórias e remove somente os usuários e papéis que criou, no container descartável.

## Fontes oficiais

- [Princípio do menor privilégio — Oracle 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/dbseg/guidelines-securing-user-accounts-and-privileges.html)
- [Privilégios de objeto — Oracle 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/dbseg/managing-object-privileges.html)
- [SELECT — Oracle 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/SELECT.html)
- [DBMS_METADATA — Oracle 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_METADATA.html)

CI #27 e #28: perfis aprovados no 21c XE. No 26ai Free, CI #28 observou ORA-41900 no SELECT FOR UPDATE, recusa por falta de privilégio de objeto ([Oracle ORA-41900](https://docs.oracle.com/en/error-help/db/ora-41900/)); o teste esperava ORA-01031/00942 e parou antes das demais negativas. O teste atualizado admite o código documentado em operações sobre objetos e acrescenta LOCK TABLE; CI #29 aprovado nos dois bancos. Nenhum grant foi ampliado. Homologação Oracle 19c ainda não realizada. Veja também [segurança de agentes](../22-ia-aplicada/04-agentes-e-mcp.md) e [oradiag](../kit/oradiag/README.md).
