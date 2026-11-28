# CI/CD para banco de dados

Integração contínua para banco significa: a cada mudança no repositório, **um banco descartável** recebe o código, compila, roda os testes e diz "aprovado" ou "reprovado" antes de alguém revisar. Entrega contínua é levar o mesmo pacote, já validado, pelos ambientes até produção, com o mínimo de passo manual.

Pré-requisito: o banco [versionado em Git](07-versionamento.md). Sem isso, não há o que integrar.

## O pipeline

```mermaid
flowchart LR
    G[push / pull request] --> B[Banco efêmero<br/>container Oracle]
    B --> I[Instalar<br/>install.sql]
    I --> Q[Portão de qualidade<br/>inválidos, PLS-06009]
    Q --> T[Testes<br/>aceite / utPLSQL]
    T --> R[Relatório<br/>artefato, JUnit]
    R -->|aprovado + revisão| P[Pacote de implantação<br/>versão]
    P --> H[Homologação] --> PR[Produção<br/>com checklist e rollback]
```

| Etapa | O que reprova | Como |
|---|---|---|
| **Banco efêmero** | — | Container `gvenzl/oracle-xe:21-slim` como serviço do job; nasce e morre a cada execução. Nada compartilhado entre execuções, nada de "banco de CI" sujo |
| **Instalar** | Qualquer erro de DDL ou compilação | `WHENEVER SQLERROR EXIT FAILURE` no script de instalação ([WHENEVER SQLERROR](../12-sqlplus-sqlcl/07-whenever-sqlerror.md)) |
| **Portão de qualidade** | Objeto inválido; `WHEN OTHERS` sem `RAISE`; outros avisos que a equipe decidir | [08-portao-de-qualidade.sql](08-portao-de-qualidade.sql) |
| **Testes** | Qualquer `FALHOU`; teste utPLSQL falho | Testes sem framework ou [utPLSQL](../09-plsql-avancado/17-utplsql.md) |
| **Relatório** | — | Saídas como artefato; JUnit (utPLSQL) para a aba de testes |

### Por que container e qual versão

- O banco de desenvolvimento compartilhado não serve para CI: tem objetos de outras pessoas, dados mudando, e um teste que passa nele não prova nada.
- Não há imagem pública do **19c**. O **21c XE** é a mais próxima e é o que o [workflow deste repositório](../.github/workflows/validacao.yml) usa. Diferenças 19c × 21c existem (recursos `[21c+]`); se o projeto precisa de garantia de 19c, mantenha um ambiente 19c real no fim do pipeline (homologação). Para validar recursos novos, rode o mesmo job também com `gvenzl/oracle-free:slim` (23ai/26ai).
- O XE tem limites (CPU, memória, tamanho de dados) e não tem opções de Enterprise Edition: teste de desempenho e recursos como particionamento ficam para outro ambiente.

## O portão de qualidade

[08-portao-de-qualidade.sql](08-portao-de-qualidade.sql):

1. Define a política de avisos da sessão: `ALTER SESSION SET PLSQL_WARNINGS = 'ENABLE:ALL', 'DISABLE:05018', 'ERROR:06009'`.
2. Recompila o schema inteiro **com essa política**: `DBMS_UTILITY.COMPILE_SCHEMA(USER, compile_all => TRUE, reuse_settings => FALSE)`. Com `reuse_settings => FALSE`, cada objeto é recompilado com as configurações da sessão, e não com as que tinha (**Testado**: `USER_PLSQL_OBJECT_SETTINGS` mostra a política aplicada).
3. Lista erros e avisos por objeto e os objetos inválidos.
4. Levanta ORA-20900 se houver inválido ou erro; com `WHENEVER SQLERROR EXIT FAILURE`, o SQL*Plus sai com código 1 e o passo do pipeline reprova.

**Testado** no 21c XE: schema limpo → código de saída 0; uma view inválida e uma procedure com `WHEN OTHERS THEN NULL` → `PLS-06009`, `ORA-20900`, código de saída 1; corrigido → 0 de novo.

Um detalhe que aparece ao testar: o PLW-06009 **não** é emitido quando o compilador prova que o handler nunca executa (corpo `NULL;` gera PLW-06002, código inalcançável, em vez do 06009). Teste a política com código realista.

### Lint além do compilador

O compilador com avisos ligados é o lint mais confiável para PL/SQL, porque entende o código de verdade. Ferramentas externas complementam:

| Ferramenta | O que faz | Observação |
|---|---|---|
| `PLSQL_WARNINGS` | Avisos do próprio compilador | Grátis, exato; exige banco |
| Diretrizes Trivadis/Salvisberg (*PL/SQL & SQL Coding Guidelines*) | Regras de estilo e boas práticas, numeradas | Referência para o [checklist de revisão](10-comparacao-de-ambientes-e-checklist.md#checklist-de-revisão-de-código); verificadores comerciais implementam as regras |
| SQLFluff (`--dialect oracle`) | Formatação e estilo de SQL | Cobertura de PL/SQL limitada; útil para SQL puro de relatório. **Não testado** aqui |
| Busca textual no repositório (`grep`) | Padrões proibidos simples: `COMMIT` fora da borda, `DBMS_OUTPUT` em código de produção, senha | Barato e eficaz para regras da casa |

## Entrega: do pacote à produção

| Prática | Por quê |
|---|---|
| **O mesmo pacote** vai para homologação e produção | O que foi testado é o que é implantado. Nada de "gerar o script de produção de novo" |
| Versão no pacote e no banco | Uma tabela de versão (ou o histórico do Flyway/Liquibase) diz o que está instalado onde |
| Implantação **automatizada até homologação**; produção com aprovação humana | Banco de produção tem dados que não se recriam; o gatilho final é uma decisão |
| [Checklist e plano de rollback](09-implantacao-e-rollback.md) a cada implantação | O pipeline prova que o código compila; não prova que a tabela de produção aguenta o `ALTER` no horário de pico |
| [Comparar ambientes](10-comparacao-de-ambientes-e-checklist.md) antes e depois | Detecta a correção manual feita direto em produção que o pacote vai sobrescrever |

## Modelo de workflow

[modelos/ci-banco.yml](modelos/ci-banco.yml) é um modelo comentado para GitHub Actions: serviço Oracle XE com `APP_USER`, cópia do código para o container (o runner não tem SQL*Plus; a imagem tem), instalação, portão, testes, artefato. Pontos que o modelo resolve e que costumam quebrar pipelines feitos às pressas:

- `--health-cmd healthcheck.sh`: o job só começa quando o banco está pronto (a primeira inicialização leva minutos).
- `shell: bash` explícito: no Actions, isso ativa `-eo pipefail`; sem ele, `sqlplus ... | tee log` passa mesmo quando o SQL*Plus falha.
- O contexto `job.services.oracle.id` só existe dentro dos steps, não no `env` do job.

Os passos de instalação, portão e testes seguem o mesmo esquema do workflow que valida este repositório; o passo de utPLSQL é ilustrativo e **não foi executado**.

## Armadilhas

- **Banco de CI persistente**: o primeiro teste que deixa lixo contamina todos os seguintes.
- **Senha real no workflow**: a do modelo é de um container descartável; credenciais de ambientes reais vão em *secrets* do repositório ou do ambiente, nunca no YAML.
- **Pipeline que só compila**: compilar não testa regra. Sem testes, o CI dá falsa segurança.
- **Ignorar o tempo**: um pipeline de 40 minutos deixa de ser rodado. Instale só o necessário; carga de dados de teste pequena.
- **CD direto para produção** de mudança de estrutura em tabela grande: o pacote está certo, o horário não. Ver [implantação](09-implantacao-e-rollback.md).

## Documentação oficial

- [PL/SQL Packages and Types Reference — DBMS_UTILITY.COMPILE_SCHEMA](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_UTILITY.html)
- [Database Reference — PLSQL_WARNINGS](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/PLSQL_WARNINGS.html)
- [GitHub Actions — service containers](https://docs.github.com/en/actions/use-cases-and-examples/using-containerized-services/about-service-containers)
- [Imagens gvenzl/oracle-xe e gvenzl/oracle-free (Docker Hub)](https://hub.docker.com/r/gvenzl/oracle-xe)

## Veja também

- [Versionamento](07-versionamento.md)
- [Testes](05-testes.md)
- [Tratamento de erros (PLW-06009)](02-tratamento-de-erros.md)
- [Implantação controlada e rollback](09-implantacao-e-rollback.md)
- [00 — Ambiente: Oracle em container](../00-ambiente/README.md)
- [WHENEVER SQLERROR](../12-sqlplus-sqlcl/07-whenever-sqlerror.md)
