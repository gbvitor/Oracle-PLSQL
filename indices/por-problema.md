# Índice por problema

Para quando a pergunta é "como eu faço..." ou "por que está acontecendo...". Cada linha leva ao lugar que resolve; investigações completas estão nos [playbooks](../playbooks/README.md).

## Algo está errado

| Situação | Comece por |
|---|---|
| Recebi um erro ORA- | [Erros ORA- mais comuns](../referencias/04-erros-ora.md) → [playbook 07](../playbooks/07-erro-procedure-trigger-job.md) |
| A pilha tem várias linhas `ORA-06512` | [Rastreamento de erro](../09-plsql-avancado/13-rastreamento-de-erro.md) |
| ORA-04091 (tabela mutante) | [Tabela mutante e compound trigger](../09-plsql-avancado/05-tabela-mutante.md) |
| ORA-01722 / ORA-01861 / ORA-01843 | [Conversão implícita](../03-expressoes-e-condicoes/06-conversao-implicita.md), [máscaras](../referencias/03-mascaras-de-formato.md), [NLS](../13-administracao/11-parametros-e-nls.md) |
| ORA-00942 dentro de procedure, mas o SELECT avulso funciona | [AUTHID e roles](../09-plsql-avancado/14-authid.md) |
| ORA-01555 em processo longo | [Consistência de leitura](../06-dml-e-transacoes/07-consistencia-de-leitura.md), [processamento em lote](../15-casos-de-uso/11-processamento-em-lote.md) |
| Não consigo conectar (ORA-12154, 12514, 12541...) | [Conectividade](../17-conectividade/README.md) |
| Objeto INVALID depois de uma alteração | [Dependências](../09-plsql-avancado/15-dependencias.md), [kit: objetos inválidos](../kit/sql/02-objetos-invalidos.sql) |
| Job do scheduler falhou (ou nem sei se falhou) | [kit: jobs e falhas](../kit/sql/10-jobs-e-falhas.sql), [playbook 07](../playbooks/07-erro-procedure-trigger-job.md) |
| Sessão travada, tela congelada | [playbook 09](../playbooks/09-sessoes-e-bloqueios.md), [kit: sessões e bloqueios](../kit/sql/11-sessoes-e-bloqueios.sql) |
| Consulta ou processo lento | [playbook 08](../playbooks/08-lentidao.md), [plano real](../11-performance/03-display-cursor.md) |
| Dois relatórios dão totais diferentes | [playbook 03](../playbooks/03-divergencia-de-dados.md), [comparar tabelas](../15-casos-de-uso/12-comparar-tabelas.md) |
| Saldo de estoque não bate com os movimentos | [playbook 04](../playbooks/04-integridade-de-estoque.md) |
| Saída numa empresa sem entrada na outra | [playbook 05](../playbooks/05-operacoes-entre-empresas.md) |
| Registros duplicados ou órfãos | [playbook 06](../playbooks/06-duplicidades-e-orfaos.md), [duplicidades](../05-consultas/08-duplicidades.md), [anti-join](../15-casos-de-uso/05-anti-join.md) |
| Cálculo acumulado ou regra de negócio diverge | [playbook 11](../playbooks/11-calculo-divergente.md), [janelas analíticas](../04-funcoes/09-analiticas-janelas.md) |
| `NOT IN` não devolve nada | [IN e NOT IN](../03-expressoes-e-condicoes/09-in-not-in.md) |
| Regra de CHECK aceita dado inválido conforme a ferramenta | [REGEXP_LIKE: faixa `[A-Z]` e NLS_SORT](../03-expressoes-e-condicoes/13-regexp-like.md#faixa-a-z-depende-do-idioma-da-sessão) |
| Texto acentuado gravado errado / ORA-12899 | [Ambiente: acentuação](../00-ambiente/README.md#acentuação), [tipos de dados](../01-fundamentos/03-tipos-de-dados.md) |

## Preciso descobrir

| Pergunta | Comece por |
|---|---|
| O que existe neste schema que não conheço? | [Roteiro de descoberta](../10-dicionario-de-dados/10-roteiro-de-descoberta.md), [playbook 01](../playbooks/01-estrutura-desconhecida.md), [oradiag doc](../kit/oradiag/README.md) |
| Em que tabela está o valor que vejo na tela? | [playbook 01](../playbooks/01-estrutura-desconhecida.md), [kit: buscar valor](../kit/sql/15-buscar-valor.sql) |
| Quem grava nesta tabela? Que triggers disparam? | [playbook 02](../playbooks/02-objeto-dependencias-versao.md), [kit: mapa de triggers](../kit/sql/04-mapa-triggers.sql), [buscar texto no código](../kit/sql/08-buscar-texto-no-codigo.sql) |
| A versão do código no banco é a do repositório? | [playbook 02](../playbooks/02-objeto-dependencias-versao.md), [oradiag diff](../kit/oradiag/README.md) |
| O que difere entre teste e produção? | [playbook 12](../playbooks/12-teste-producao-implantacao.md), [oradiag diff](../kit/oradiag/README.md) |
| Quem pode fazer o quê? | [playbook 10](../playbooks/10-usuarios-e-permissoes.md), [kit: privilégios](../kit/sql/12-privilegios-de-usuario.sql) |
| Quem alterou este dado, e quando? | [playbook 10](../playbooks/10-usuarios-e-permissoes.md), [flashback](../13-administracao/09-flashback.md), [auditoria](../13-administracao/12-auditoria.md) |
| Quais FKs não têm índice? Tabelas sem PK? | [kit: FKs sem índice](../kit/sql/05-fks-sem-indice.sql), [tabelas sem PK](../kit/sql/06-tabelas-sem-pk.sql) |

## Preciso fazer

| Tarefa | Onde |
|---|---|
| Último registro / top-N por grupo | [Último e top-N por grupo](../05-consultas/07-ultimo-e-top-n-por-grupo.md), [caso de uso](../15-casos-de-uso/01-ultimo-registro-por-grupo.md) |
| Acumulado mensal, ranking, curva ABC | [Acumulado](../15-casos-de-uso/02-acumulado-mensal.md), [ranking](../15-casos-de-uso/03-ranking-com-empate.md), [curva ABC](../15-casos-de-uso/04-curva-abc.md) |
| Sequências com buracos, períodos contínuos | [Gaps and islands](../05-consultas/09-gaps-and-islands.md) |
| Paginar resultado | [FETCH e OFFSET](../02-clausulas/07-fetch-offset.md) |
| Hierarquia (estrutura de produto, organograma) | [CONNECT BY](../02-clausulas/09-connect-by.md), [WITH recursivo](../02-clausulas/08-with.md) |
| Carga incremental | [MERGE](../06-dml-e-transacoes/05-merge.md), [carga com MERGE](../15-casos-de-uso/07-carga-incremental-merge.md), [automação e dados](../19-automacao-e-dados/README.md) |
| Processar milhões de linhas | [Processamento em lote](../15-casos-de-uso/11-processamento-em-lote.md), [BULK/FORALL](../09-plsql-avancado/08-bulk-collect-forall.md), [DML error logging](../06-dml-e-transacoes/10-dml-error-logging.md) |
| Auditar alterações | [Auditoria com trigger](../15-casos-de-uso/06-auditoria-com-trigger.md), [mini-projeto 04](../16-mini-projetos/04-log-e-auditoria/README.md), [auditoria unificada](../13-administracao/12-auditoria.md) |
| Exportar CSV | [Exportar CSV](../15-casos-de-uso/10-exportar-csv.md), [SPOOL](../12-sqlplus-sqlcl/06-spool.md) |
| Validar CPF/CNPJ | [CPF e CNPJ](../15-casos-de-uso/09-cpf-cnpj.md) |
| Quebrar texto delimitado | [Texto delimitado](../15-casos-de-uso/13-texto-delimitado.md) |
| Gerar e ler JSON | [JSON](../04-funcoes/11-json.md), [integrações](../18-integracoes/README.md) |
| Agendar uma rotina | [DBMS_SCHEDULER](../13-administracao/08-dbms-scheduler.md), [automação e dados](../19-automacao-e-dados/README.md) |
| Chamar o banco de Python, Java, Node.js ou Shell | [Integrações](../18-integracoes/README.md) |
| Implantar uma alteração com volta segura | [playbook 12](../playbooks/12-teste-producao-implantacao.md), [engenharia de software](../20-engenharia-de-software/README.md) |
| Escrever testes de PL/SQL | [utPLSQL](../09-plsql-avancado/17-utplsql.md), [mini-projeto 05](../16-mini-projetos/05-api-com-utplsql/README.md) |
| Usar IA sem expor dados e sem aceitar SQL inventado | [IA aplicada](../22-ia-aplicada/README.md) |

## Veja também

- [Trilhas de aprendizado](trilhas.md) · [catálogo A–Z](catalogo.md) · [glossário](../referencias/05-glossario.md)
