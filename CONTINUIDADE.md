# Continuidade do trabalho de evolução do repositório

Registro vivo para retomar a evolução do repositório (por pessoa ou agente de IA) sem
repetir investigação. Atualizar a cada etapa concluída. Branch original de expansão: `claude/oracle-plsql-repo-architecture-gbb3yv`.
Branch de estabilização vigente: `review/oracle-plsql-stabilization` — **não fazer merge na `main` sem revisão humana**.

Última atualização: 2026-11-29.

## Estado vigente — leia primeiro

A expansão 00–22, o glossário, os índices, os playbooks e o kit estão implementados. Referência funcional e de segurança aprovada: [validação #40](https://github.com/gbvitor/Oracle-PLSQL/actions/runs/46308644693) e [segurança #5](https://github.com/gbvitor/Oracle-PLSQL/actions/runs/46308644670), commit `6946123`: Oracle 21c XE e 26ai Free, 245 unidades por banco (229 automáticas e 16 manuais), zero falhas, 30 testes do executor, 58 unitários do oradiag e 17 integrações por banco. Oradiag 0.7.0, snapshot formato 4. O CI não certifica integridade total nem compatibilidade em 19c. Os registros antigos abaixo são histórico, não tarefas atuais. A release ainda não foi publicada; consulte [changelog](CHANGELOG.md).

## 1. Diagnóstico da base original (concluído — não refazer)

- 16 seções numeradas (00–16) + `referencias/`, ~420 arquivos, ~95 mil palavras, ~25 mil linhas de SQL.
- **Qualidade do texto: alta.** Voz direta, armadilhas, alternativas, marcação de versão. Decisão:
  **preservar a estrutura 00–16** (renomear quebraria links e histórico sem ganho real).
- Lacunas encontradas:
  1. Cobertura concentrada em linguagem SQL/PL/SQL e administração básica. Faltavam:
     conectividade (Oracle Net, drivers, pools), integrações com outras linguagens e APIs,
     automação/ETL/BI, engenharia de software de banco (versionamento, CI/CD, implantação),
     ferramentas (DataGrip etc.), IA aplicada, playbooks de investigação, kit de diagnóstico.
  2. Referências cruzadas eram texto ("[seção 09, tópico 13](09-plsql-avancado/13-rastreamento-de-erro.md)"), não links; 3 apontavam para
     tópico inexistente (numeração antiga da [seção 05](05-consultas/README.md)).
  3. Nenhuma evidência de execução dos scripts.
  4. Glossário só em português, sem termo original, sem contexto de uso.

## 2. Decisões arquiteturais

| Decisão | Motivo |
|---|---|
| Manter 00–16; acrescentar 17–22 como novas seções numeradas | Continuidade da trilha; novas áreas seguem a mesma convenção |
| 17 conectividade · 18 integrações · 19 automação e dados · 20 engenharia de software · 21 ferramentas · 22 IA aplicada | Áreas ausentes, cada uma ligada ao ecossistema Oracle (não enciclopédia genérica) |
| `playbooks/` (investigação por sintoma) e `kit/` (scripts e ferramenta prontos para uso) fora da numeração | São para consulta durante o trabalho, não para estudo sequencial |
| Validação por execução real em container (21c XE e 26ai Free) com `testes/executar_sql.py` | 21c/26ai são os laboratórios gratuitos; 19c Enterprise tem imagens oficiais sujeitas a termos e não foi homologado |
| Cabeçalho dos scripts ganha `-- Teste  :` (automatico/dba/manual) e `-- Validado:` | Classificação para o executor e evidência explícita de execução |
| Glossário com **fonte única em TOML** (`referencias/glossario/*.toml`), Markdown gerado | `tomllib` é biblioteca padrão; mesmo dado serve a leitura humana, busca e agentes |
| Ferramentas de manutenção em `manutencao/` sem dependências externas | Rodam em qualquer máquina e em CI |
| Níveis de evidência no texto: **Documentado**, **Testado**, **Recomendação**, **Depende do contexto** | Separar fato documentado, comportamento testado e opinião |
| Instruções para agentes em `AGENTS.md` (CLAUDE.md só importa) | Evitar duplicar instruções por ferramenta de IA |

## 3. Etapas históricas iniciais

- [x] Executor de testes `testes/executar_sql.py` (copia o repositório para o container, cria o usuário,
      instala o schema, roda cada script, compara códigos de erro esperados × obtidos, detecta erro de
      compilação, timeout e objetos deixados para trás; `--usuario` permite execuções paralelas).
- [x] Primeira execução completa: **21c XE 21.3 — 184 scripts, 34 falhas** (resultado em
      `testes/resultados/`). Parte das falhas eram limitações do executor, já corrigidas
      (códigos `-20xxx` citados sem `ORA-`, instaladores que deixam objetos de propósito,
      linhas de detalhe `ORA-03301`/`ORA-03302` do 23ai).
- [x] 313 referências textuais convertidas em links; 3 referências quebradas corrigidas
      (`manutencao/converter_referencias.py`); verificador de links e âncoras (`manutencao/verificar_links.py`): 0 quebrados.
- [x] Glossário bilíngue: fonte TOML com ~200 termos (`referencias/glossario/termos-1.toml`, `termos-2.toml`).
      **Falta o gerador** (ver pendências).

## 4. Rascunhos parciais históricos (estado superado pela expansão)

Registro histórico de 2026-11-28, anterior à conclusão da expansão. Não é a lista de tarefas vigente.

| Pasta | Estado |
|---|---|
| `17-conectividade/` | Modelos tnsnames/sqlnet, exemplos Python/Java, 2 scripts; **faltam os tópicos .md e o README** |
| `18-integracoes/` | **Concluído**: 10 tópicos + README; Python, Java, Node/TS, Shell validados nos dois bancos; C#/PowerShell/ORDS/AQ não executados (marcados) |
| `19-automacao-e-dados/` | 3 scripts (scheduler); **faltam tópicos e README** |
| `20-engenharia-de-software/` | Tópicos 01–02 (.md + .sql), script do 03; faltam 03–11 e README |
| `21-ferramentas/`, `22-ia-aplicada/` | Não iniciados |
| `playbooks/` | **Concluído**: README (método, índice por sintoma), modelo de registro, 12 playbooks; 12/12 scripts ok no 21c e no 26ai |
| `kit/` | **Concluído**: 16 scripts (16/16 ok nos dois bancos), `oradiag` snapshot/diff/doc com pytest (subcomando `checar` não feito) |

## 5. Falhas reais na base existente (lista do 21c)

**Corrigidas e revalidadas no 21c (seções 02, 03, 04, 06, 07, 08, 09):** ver commits
"Correções validadas em Oracle real..." e "Seções 06–09". Achados documentados no texto:
`[A-Z]` em REGEXP depende do NLS_SORT (CHECK aceitava minúscula); UPDATE em join sem
key-preservation aceito no 21c/26ai (ORA-01779 só no 19c); MV com SUM sem COUNT fica
DIRLOAD_LIMITEDDML; CTAS não copia DEFAULT; DEFAULT ON EMPTY + outro JSON_VALUE = ORA-01722 no 21c.
Executor agora detecta script que altera os dados de exemplo (impressão digital por tabela).

**Também corrigidas (11–16):** DECODE em PL/SQL (PLS-00204) no caso 15/06 e no mini-projeto 04; funções locais em SQL (PLS-00231) no mini-projeto 03; SET ERRORLOGGING ON IDENTIFIER não cria SPERRORLOG (SP2-1518). Scripts que exigem DBA/várias sessões/SQLcl classificados como manuais.

**Estado:** toda a base 00–16 passa no 21c XE (execução completa sem falhas); no 26ai, só diferenças de versão já citadas nos scripts. A lista abaixo é histórica.

Analisar uma por uma no contexto do script (não é falha do executor):

```
02-clausulas/06-order-by.sql            ORA-12704
02-clausulas/13-sample-e-flashback...   ORA-01466 (flashback logo após DDL)
04-funcoes/03-data-e-hora.sql           ORA-12702
04-funcoes/04-conversao.sql             ORA-01862
04-funcoes/06-agregacao.sql             ORA-00937
04-funcoes/11-json.sql                  ORA-01722
06-dml-e-transacoes/05-merge.sql        ORA-12899
07-ddl-e-objetos/06-materialized-views  ORA-12006
07-ddl-e-objetos/08-synonyms.sql        ORA-01031 (no 23ai: ORA-41900)
07-ddl-e-objetos/10-tabelas-temp...     ORA-00903
08-plsql-fundamentos/09-excecoes.sql    ORA-01400, SP2-0804
08-plsql-fundamentos/10-raise-e-sqlerrm ORA-00984
09-plsql-avancado/02-functions.sql      ORA-06553
09-plsql-avancado/08-bulk-collect...    PLS-00430
09-plsql-avancado/14-authid.sql         precisa de DBA (classificar Teste: manual)
09-plsql-avancado/17-utplsql.sql        utPLSQL não instalado (classificar)
11-performance/05-estatisticas.sql      ORA-20000
11-performance/10-ferramentas.sql       PLS-00201
12-sqlplus-sqlcl/02-relatorio-cliente   ORA-00933 (é chamado por outro script com parâmetro: classificar)
12-sqlplus-sqlcl/07-whenever-sqlerror   SP2-1518
12-sqlplus-sqlcl/10-sqlcl.sql           comandos só do SQLcl (classificar ou rodar com SQLcl)
13-administracao/01-arquitetura.sql     ORA-00060 (?)
13-administracao/03,04,12               precisam de DBA (classificar)
13-administracao/07-locks-e-bloqueios   ORA-01430
13-administracao/09-flashback.sql       ORA-01466
13-administracao/10-data-pump.sql       DIRECTORY inexistente (classificar)
13-administracao/11-parametros-e-nls    ORA-01830
15-casos-de-uso/06-auditoria-com-trigger ORA-04098 (trigger inválido)
16-mini-projetos/03-faturamento         ORA-00904, PLS-00231
16-mini-projetos/04-log-e-auditoria     ORA-04063, PLS-00204
```

Diferenças de versão observadas no 26ai (documentar no conteúdo, não são bugs):
- O 23ai acrescenta linhas de detalhe ao erro (`ORA-03301: (detalhes do erro ORA-00001) a linha com valores ... já existe`) e um link `Ajuda: https://docs.oracle.com/error-help/db/ora-NNNNN/`.
- `FROM tabela AS t` gera ORA-03048 no 23ai (no 21c, ORA-00933).
- Sinônimo público/visões do SYS: ORA-41900 no 23ai onde o 21c dá ORA-01031.

## 5b. Concluído na sessão de 2026-11-28 (continuação)

- Navegação: README por modo de uso; `indices/` (trilhas, por problema, catálogo A–Z + `catalogo.json` gerado).
- `AGENTS.md` (+ `CLAUDE.md` que só importa), `CONVENCOES.md` atualizado, `testes/README.md`.
- CI `.github/workflows/validacao.yml` (documentos + todos os scripts em 21c XE). **O job de documentos fica
  vermelho até existirem os READMEs das seções 17, 19, 20, 21 e 22** (links já apontam para eles).
- `00-ambiente/compose/`: laboratório em um comando, testado (conferência toda OK no 26ai).
- Glossário: 231 termos + 16 armadilhas de tradução, gerado de `referencias/glossario/*.toml`.
- **MkDocs: adiado por decisão.** O GitHub já navega o Markdown; o catálogo cobre a busca rápida. Se quiser
  site com busca: Zensical (sucessor do MkDocs Material, que está em manutenção) lendo um `mkdocs.yml`
  com `docs_dir` numa cópia gerada do repositório.

## 5c. Estado em 2026-11-29 (fim da sessão de evolução)

Todas as seções 00–22, `playbooks/` e `kit/` estão escritas, validadas e commitadas. Revisão técnica
independente feita (14 arquivos, nenhum erro grave, 13 ajustes aplicados).

**Execução completa final** (relatórios em `testes/resultados/`): 245 scripts em cada banco —
21c XE 21.3: 229 ok, 15 manuais, 1 falha · 26ai Free 23.26.4: 229 ok, 15 manuais, 1 falha.

**Falha histórica do playbook 10 (AUD-003):** diagnóstico revisado em 2026-11-29. O CI #20 confirmou timeout na etapa 5b. O Claude reproduziu o problema em Oracle 21c XE e 26ai Free: após COMMIT, espera de 60 s e ADD/DROP CHECK, a consulta Flashback Version Query com SCN MINVALUE não concluiu. A sessão estava ACTIVE, sem bloqueador, em direct path write temp; TEMP chegou a cerca de 2,2 GB em 180 s. Em 21c foram relatados 463 milhões de buffer gets em 222 s. A hipótese de espera por entrada e a interferência necessária da seção de conectividade foram descartadas nos experimentos. A hipótese de expiração do undo não foi validada. Capturar CURRENT_SCN após as DDLs e antes dos UPDATEs do passo 5 resolveu a reprodução nos dois bancos; no 21c, o playbook passou em 0,6 s no estado-gatilho, preservando as duas versões U. Mecanismo interno e ocorrência em 19c não comprovados. Correção incorporada nesta branch; execução integrada após o patch pendente.

**Estabilização independente (branch review/oracle-plsql-stabilization):** primeira revisão do avaliador, com 11 testes unitários locais. A execução Oracle integral, migração dos contratos legados, validação do snapshot do executor e causa raiz do playbook 10 continuam pendentes. Não considerar os relatórios anteriores como nova validação.

**Estabilização, etapa 2 (AUD-002/003/004):** 20 testes unitários locais (11 do avaliador, 9 da coleta de evidências). Coleta do inventário passa a reprovar saídas incompletas; execução interrompe após timeout ou perda de isolamento e identifica scripts bloqueados. Playbook 10 recebe marcadores; CI executa testes unitários e cancela execuções superadas na mesma referência. Não houve novo teste Oracle local. Causa raiz, limpeza verificada, validação completa e regeneração do catálogo permanecem pendentes.

**Estabilização, etapa 4 (AUD-003/005):** CI #21 executou os 245 scripts no 21c XE e reprovou somente kit/sql/10-jobs-e-falhas.sql (códigos históricos classificados como diagnósticos). Playbooks 02 e 10 aprovados. A consulta 3 do kit passa a emitir CSV com aspas e quebras de linha representadas por separadores, sem relaxar o avaliador. Oradiag 0.2.0/formato 2 preserva espaços internos das expressões e texto de fontes/views; formatos mistos são recusados e formato 1 não serve como gate. Novos testes de regressão adicionados; execução CI e validação Oracle após estas alterações pendentes. Ainda não houve homologação em 19c nem reexecução integrada em 26ai após o patch do playbook 10.

**Estabilização, etapa 5 (AUD-006):** CI #22, commit cd63333, aprovado: 245 unidades (230 executadas, 15 manuais), zero falhas; 21 testes do executor, 18 unitários oradiag aprovados, 1 integração ignorada. Oradiag 0.3.0 agora seleciona ALL ou DBA de forma explícita ou automática, registra cobertura e recusa gate com metadados incompletos/legados. Integração real habilitada no CI de 21c. Novos testes aguardam execução. A cobertura DBA não substitui validação de DDL real nem inclui categorias ainda não implementadas.

**Estabilização, etapa 6 (AUD-007, primeira parte):** CI #23 (a4ceb23) aprovado em Oracle 21c XE: 245 unidades, zero falhas; 21 testes do executor, 28 unitários do oradiag e 2 integrações aprovados. Oradiag 0.4.0/formato 3 amplia atributos de colunas, FKs, CHECKs, identity e triggers, com teste de alteração de FK apontando para outra chave da mesma tabela. Teste DDL habilitado exclusivamente no container descartável do CI. As consultas e os novos testes ainda não foram executados nesta versão. DDL integral, dependências, consistência da captura e homologação em 19c permanecem pendentes.

**Estabilização, etapa 7 (AUD-007):** CI #24 (95ec3c3): 245 unidades SQL sem falha, 21 testes do executor e 32 unitários oradiag aprovados; integração 2 aprovados, 1 falha (indicador BEFORE_ROW do trigger simples não marcado). A correção usa TRIGGER_TYPE para triggers simples, preserva indicadores brutos e usa os indicadores para compound triggers. Oradiag 0.5.0/formato 4 registra dependências e FOLLOWS/PRECEDES; novo comando ddl extrai GET_DDL pontual, sem execução. Acrescentados testes unitários e integração Oracle de ordenação, dependência e DDL. Validação desta versão pendente; consistência da captura e comparação automatizada do DDL continuam pendentes. Não houve teste em 19c.

**Estabilização, etapa 8 (AUD-007/008):** CI #25 (d5bd5b5) aprovado: 230 scripts automáticos, 15 manuais, zero falhas; 21 testes do executor, 41 unitários oradiag e 4 integrações aprovados. Oradiag 0.6.0 registra marcos do inventário antes/depois, bloqueia o gate diante de mudança ou ausência da sondagem, sem alegar atomicidade. Teste de DDL de outra sessão no laboratório descartável. Compose restringe porta a localhost e exige senha administrativa explícita; exemplos locais e validação de configuração no CI atualizados. A senha didática fixa continua apenas para o schema de laboratório. Inicialização completa do Compose, novos testes e homologação 19c pendentes. Perfis de privilégios são a próxima frente.

**Estabilização, etapa 9 (AUD-009):** CI #26 (b6aad42) aprovado: 230 automáticos, 15 manuais, zero falhas; 21 testes do executor, 48 unitários oradiag e 5 integrações. Novos papéis opcionais de laboratório para desenvolvimento, jobs, links, diagnóstico e agente; não alteram ESTUDO, que permanece perfil completo de teste. Diagnóstico recebe somente grants das views DBA necessárias (abrangência PDB), agente recebe READ em PRODUTOS fictícia. Teste de integração com SYS apenas no container autorizado, contas novas e negativas de acesso, aguarda CI. Credencial pública de ESTUDO permanece por compatibilidade do laboratório; inicialização completa do Compose e 19c pendentes.

**Estabilização, etapa 10 (AUD-010/011):** CI #27 (255bef8) aprovado, incluindo o teste de privilégios dos perfis opcionais no 21c XE. Revisão documental direcionada identificou IF EXISTS/IF NOT EXISTS na RU 19.28; corrigidos rótulos de versão e afirmação de inexistência de imagem 19c (Oracle distribui Enterprise Edition, sujeita aos termos). Criada matriz documental de compatibilidade/RU e CI com 21.3.0 XE e 23.26.4 Free, tags explícitas, relatórios independentes. Não há certificação 19c; execução da nova matriz, revisão exaustiva dos exemplos e classificação explícita das guardas permanecem pendentes. Licenciamento de código e documentação não foi alterado.

**Estabilização, etapa 11 (AUD-009/011/013):** CI #28: docs, 21 testes do executor, 48 unitários aprovados; ambos os bancos com 245 unidades SQL e zero falhas. 21c: 6 integrações aprovadas; 26ai: 5 aprovadas, teste de segurança falhou por ORA-41900 (SELECT FOR UPDATE negado, código de privilégio novo). Ajuste restrito a códigos de falta de privilégio documentados, sem alterar grants. Novo oradiag 0.7.0 inclui checar offline com regras OBJ/IDX/CON/TRG/TAB, severidades e gate opcional; novos testes e reexecução da matriz pendentes. A análise não certifica saúde integral nem substitui homologação em 19c.

**Estabilização, etapa 12 (AUD-014):** CI #29 (2f2d41d) aprovado em 21c e 26ai: 245 unidades SQL por banco, zero falhas, 21 testes do executor, 58 unitários e 6 integrações oradiag em cada banco. Kit 15 revisado: escopo de uma tabela por padrão, autorização explícita para schema, limite lógico ROWNUM por coluna independente de estatísticas, orçamento de colunas, contadores de omissões e erros, CONTEM literal. Sete testes integrados adicionados (um com DDL exclusivo de laboratório), ainda não executados. A busca não garante custo físico, visibilidade integral ou consistência entre consultas. Kit 05 e demais consultas de diagnóstico ainda precisam de revisão direcionada. 19c pendente.

**Estabilização, etapa 13 (AUD-014):** CI #30 (d5764a8) aprovado nos dois bancos: 245 unidades por banco, 0 falhas; 21 testes do executor, 58 unitários e 13 integrações por banco, incluindo os sete testes do kit 15. Kit 05 revisado para classificar candidatos visíveis, manter FK com pai invisível, distinguir índices particionados/invisíveis/inutilizáveis, não gerar DDL e explicitar escopo ALL_. Três testes integrados adicionados; reexecução pendente. Não comprova locks, planos nem cobertura administrativa. Próximo: isolamento do executor e catálogo. 19c pendente.

**Estabilização, etapa 14 (AUD-001/004/014):** CI #31: SQL aprovado nos dois bancos, 14/16 integrações em cada; dois testes de FK falharam por usar coluna TABELA como chave em vez de FK. Corrigido acesso pelo nome. Executor registra INVALID, compara removidos, protege inventário inicial em limpeza 99-* e interrompe em regressão de isolamento. Preparação não mata sessões nem apaga usuário preexistente; exige laboratório descartável explícito e valida nomes de usuário/container/PDB. Nove testes unitários adicionais; nova matriz pendente. Não garante igualdade de DDL, não homologa 19c. Regeneração de catálogo ainda pendente.

**Estabilização, etapa 15 (AUD-015/016):** CI #32 (c532242) aprovado integralmente, incluindo os três testes do kit 05 e as nove novas verificações do executor. Catálogo atualizado a partir das entradas existentes e documentos alterados; backlinks recalculados e verificação oficial do gerador incluída no CI. Changelog e estado vigente consolidados. Verificação após o commit pendente; nenhuma tag, release ou merge. Licenças existentes preservadas.

**Estabilização, etapa 16:** CI #33 aprovou catálogo (300 documentos), documentação, unitários e 21c. No 26ai, playbook 09 deixou o job TMP_PB09_ESPERA e o executor bloqueou os seguintes. O código anterior dependia de auto_drop e ausência em running_jobs, insuficiente como prova de conclusão. Revisão: auto_drop FALSE, observar lock e espera, exigir recusa de WAIT, comprovar SUCCEEDED dos dois jobs e ausência de execução, remover explicitamente sem força. A causa interna não foi medida; reexecução pendente. Auditoria final de dependências e confidencialidade ainda não encerrada.

**Estabilização, etapa 17:** CI #34: catálogo, documentação, unitários e 21c aprovados; playbook 09 falhou em 26ai com retorno 1 e FALHOU após 21,2 s. A causa interna não foi comprovada. A demonstração Scheduler passa a manual; o teste automatizado substituto usa três conexões, quatro consultas do próprio playbook, bloqueio TX real, WAIT 2, cadeia, objeto, linha e rollback. Sem alteração do avaliador. Novo teste aguarda CI; 245 unidades SQL (229 automáticas, 16 manuais), 17 integrações previstas por banco. Auditoria de dependências/confidencialidade ainda pendente.

**Estabilização, etapa 18:** CI #35 (8bb1eed) integralmente aprovado nos dois bancos: 245 unidades (229 automáticas e 16 manuais), 30 testes do executor, 58 unitários e 17 integrações em cada banco. PB09 validado com três conexões, Scheduler manual. Revisão preliminar dos manifestos e caminhos; nova workflow de segurança com Gitleaks no histórico acessível (sem publicação de valores) e OSV-Scanner nos manifestos, inventário de licenças e política em .github/SECURITY.md. Verificações ainda não executadas; não foi concluída auditoria de confidencialidade, vulnerabilidades ou licenças. 19c, aprovação e release continuam pendentes.

**Estabilização, etapa 19:** CI funcional #36 aprovado (981f1e9). Auditoria #1: Gitleaks apontou um generic-api-key no histórico; classificação pendente, sem exceções. OSV examinou oito manifestos/lockfiles, zero vulnerabilidades conhecidas reportadas e três registros non-standard de licença, ainda sem identificação individual. Revisão adiciona separação histórico/HEAD, filtro diagnóstico SPDX (não política adotada), imagens fixadas pelos digests observados e instruções privadas para triagem. Não publica coordenadas de segredos em logs. Release bloqueada até tratamento e validação; 19c continua pendente.

**Estabilização, etapa 20:** CI #37 (8b65e44) aprovado. Auditoria #2: Gitleaks generic-api-key no histórico e na árvore atual (um por escopo, sem prova de identidade); localização privada pendente. OSV sem vulnerabilidades conhecidas reportadas, três pacotes non-standard identificados: ojdbc11, ucp11 e Oracle.ManagedDataAccess.Core. Evidências oficiais e ressalva da versão exata UCP registradas em .github/SECURITY.md. Recomendação de distribuição somente de fontes e manifestos, sem binários Oracle; não adotada como decisão jurídica. Não suprimir alertas nem reescrever histórico sem triagem e aprovação. Release bloqueada. 19c permanece não homologado.

**Estabilização, etapa 21:** CI funcional #38 (a4e4b1e) aprovado. Relatório local do Claude reproduziu o alerta de Gitleaks e classificou o literal do teste de configuração Compose como fictício; leitura do workflow confirma uso somente em config. Substituído por valor efêmero, sem alterar histórico ou ignorar alertas. UCP na versão exata: POM FUTC e texto distinto embutido no JAR, conforme relatório externo; SHA-1 conferidos pelo auditor, valores não fornecidos. Licenças Oracle ainda exigem aprovação de escopo. Próximo CI deve verificar a árvore atual; histórico e licenças permanecem bloqueantes até decisão do mantenedor. Nenhuma exceção, tag, release ou merge.

**Estabilização, etapa 22 (decisões aprovadas em 29/11/2026):** auditoria #4 confirmou zero achados na árvore atual e um no histórico. Mantenedor aprovou exceção histórica individual Gitleaks, distribuição somente de fontes próprias e manifestos sem binários Oracle, e 19c como alvo documental até homologação. Fingerprint reconstruído a partir dos metadados verificados e do código oficial v8.30.1, correspondência ainda depende do CI. Gate de licenças com exceções exclusivamente para os três pacotes Oracle nas versões identificadas, sem ignorar vulnerabilidades; inventário sem exceções mantido, controle por extensão de binários/compactados versionados. Não há aprovação jurídica de redistribuição de drivers. Merge, tag e publicação continuam não autorizados. Validação funcional #39 ainda em execução na consulta; novo CI pendente.

**Estabilização, etapa 23:** CI funcional #40 e segurança #5 aprovados no commit 6946123. Gitleaks: zero achados não excetuados no histórico, zero na árvore atual; OSV: zero vulnerabilidades reportadas e três licenças Oracle com exceções específicas no gate; zero caminhos de binários/pacotes pelo filtro de extensão. Parecer de candidata à release registrado em `.github/PARECER_RELEASE.md`; comparação de árvores medida, versão proposta (não criada), backlog residual e condições de aprovação. Nenhum merge, tag ou release autorizado. A consulta de tags/releases pelo conector foi recusada; conferir a disponibilidade da versão proposta antes de publicar.

## 6. Próximos passos vigentes

1. Confirmar as workflows do commit documental de parecer; a referência validada anterior é 6946123.
2. Revisar o parecer em `.github/PARECER_RELEASE.md` e decidir se autoriza a abertura de PR para a main. A aprovação das decisões de segurança não autoriza merge ou publicação.
3. Conferir tags/releases existentes e aprovar o versionamento proposto. Somente após autorização específica: integrar PR, verificar CI no SHA resultante e criar tag/release de fontes.
4. Homologação 19c (AUD-012) depende de instância descartável autorizada. Não utilizar TESTE/PRODUÇÃO empresariais. Não promover compatibilidade documental a teste real. Guardas de versão, casos residuais de isolamento, inicialização integral do Compose e cobertura adicional de metadados permanecem no backlog.
5. Novas funcionalidades, portal e distribuição PyPI ficam para ciclos posteriores; não são requisitos automaticamente adotados.

Não executados por falta de infraestrutura: 19c, C#/PowerShell, ORDS, AQ, TLS, LDAP, RAC, JasperReports, e-mail e testes de interface DataGrip/SQL Developer. O kit SQL baseado em ALL_ continua sujeito a visibilidade parcial. O oradiag não garante atomicidade, equivalência integral de DDL ou saúde do banco. O executor conserva reconhecimento legado de alguns códigos de erro, não certifica isolamento integral e é exclusivo de laboratório.

## 7. Como reproduzir o laboratório de validação

```bash
dockerd &                      # se o daemon não estiver rodando (ambiente de nuvem)
docker run -d --name ora21 -p 127.0.0.1:1521:1521 -e ORACLE_PASSWORD='<senha>' gvenzl/oracle-xe:21-slim
docker run -d --name ora23 -p 127.0.0.1:1522:1521 -e ORACLE_PASSWORD='<senha>' gvenzl/oracle-free:slim
docker logs -f ora21           # esperar DATABASE IS READY TO USE!
python3 testes/executar_sql.py --container ora21 --pdb XEPDB1   --senha-sys '<senha>' --laboratorio-descartavel
python3 testes/executar_sql.py --container ora23 --pdb FREEPDB1 --senha-sys '<senha>' --laboratorio-descartavel
python3 manutencao/verificar_links.py
python3 manutencao/converter_referencias.py   # 0 linhas a converter, 0 quebradas
```

SQLcl: `https://download.oracle.com/otn_software/java/sqldeveloper/sqlcl-latest.zip` (acessível no ambiente de nuvem).
Sem acesso a docs.oracle.com e container-registry.oracle.com a partir do ambiente de nuvem usado.
