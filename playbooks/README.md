# Playbooks de investigação

Procedimentos para problemas reais em sistemas que rodam sobre Oracle — ERPs, sistemas de gestão, integrações, relatórios. As seções 01 a 16 ensinam a linguagem e o banco; os playbooks ensinam a **investigar**: o que perguntar, que hipóteses testar, que consulta prova cada uma, como corrigir sem criar um problema maior e como impedir que volte.

Para quem já sabe SQL e PL/SQL e precisa resolver um problema agora, ou para quem quer aprender o método antes de precisar dele.

## O método

Todo playbook segue o mesmo ciclo. A regra que vale para todos: **nenhuma conclusão sem evidência, nenhuma correção sem diagnóstico, nenhuma alteração sem caminho de volta.**

```mermaid
flowchart LR
    A[Sintoma] --> B[Descobrir estrutura]
    B --> C[Medir os dados]
    C --> D[Hipóteses]
    D --> E[Testar cada uma<br/>só leitura]
    E -->|refutada| D
    E -->|confirmada| F[Prova da causa]
    F --> G[Correção mínima<br/>com backup e retorno]
    G --> H[Validação]
    H --> I[Registro e<br/>prevenção]
```

1. **Descobrir a estrutura** antes de supor: tabelas, colunas, triggers, código que grava. Nome de coluna não é semântica; `STATUS = 'F'` pode ser qualquer coisa até você ver o código ou o dado ([playbook 01](01-estrutura-desconhecida.md)).
2. **Medir**: contar, somar, agrupar. Quantas linhas têm o problema? Desde quando? Em qual empresa, filial, tipo de documento?
3. **Hipóteses** explícitas, várias, cada uma com o que a provaria e o que a descartaria. A primeira explicação plausível costuma ser só a primeira.
4. **Testar** com consultas de leitura. Diagnóstico não altera dado. Quando precisar reproduzir uma rotina que grava, faça em teste ou dentro de uma transação que termina em `ROLLBACK`.
5. **Provar a causa**: a hipótese confirmada explica **todas** as linhas afetadas (resíduo zero — [playbook 03](03-divergencia-de-dados.md)) e não explica as que estão certas.
6. **Corrigir o mínimo**: backup das linhas que vão mudar, correção a partir da fonte de verdade, validação antes do `COMMIT`, retorno escrito e testado.
7. **Validar** com dado real, nos casos de borda, e de novo alguns dias depois.
8. **Registrar** o que foi visto, concluído e feito ([modelo de registro](modelo-registro.md)), e propor o que impede a recorrência (constraint, teste, monitoramento).

### Grau de certeza

Ao relatar, diga o que é **fato medido** (a consulta X devolveu Y), o que é **inferência** (logo, a rotina Z não atualiza o saldo) e o que é **hipótese não testada**. Quem lê o relatório decide melhor sabendo a diferença.

### Segurança da investigação

- Em produção, comece com filtros estreitos (um documento, um produto, um dia) e só depois amplie.
- Varreduras grandes (todas as colunas, todos os movimentos) em horário de baixo uso ou numa cópia.
- Nunca deixe transação aberta numa ferramenta gráfica durante a investigação: você vira a causa do próximo [bloqueio](09-sessoes-e-bloqueios.md).
- Correção direta em tabelas de sistema de terceiros pode violar suporte, regras fiscais e auditoria: prove a necessidade, prefira a rotina oficial do sistema.

## Formato de um playbook

| Parte | O que responde |
|---|---|
| Sintoma típico | Como o problema chega (a frase do usuário, o erro, o número) |
| Perguntas iniciais | O que saber antes de escrever a primeira consulta |
| Hipóteses comuns | Tabela hipótese × como provar × como descartar |
| Coleta de evidências | Consultas de leitura, parametrizadas por variável de ligação, no script `.sql` |
| Árvore de decisão | Fluxo Mermaid do sintoma à causa |
| Correção mínima e segura | Backup, correção, validação, retorno |
| Validação | Como saber que resolveu |
| Como evitar a recorrência | Constraint, teste, monitoramento, processo |
| Veja também | Tópicos técnicos de apoio |

Os scripts rodam sobre o [schema de exemplo](../00-ambiente/README.md), criam o problema em tabelas `tmp_pbNN_` quando precisam, e removem tudo no fim. Parâmetros vêm em `VARIABLE`/`EXEC`, nunca em `&` interativo: troque os valores e rode.

## Índice

| # | Playbook | Script |
|---|---|---|
| 01 | [Estrutura desconhecida: achar tabela por valor, coluna por comentário, código que grava](01-estrutura-desconhecida.md) | [sql](01-estrutura-desconhecida.sql) |
| 02 | [Objeto, dependências, triggers e versão implantada](02-objeto-dependencias-versao.md) | [sql](02-objeto-dependencias-versao.sql) |
| 03 | [Divergência entre tela, relatório e tabela](03-divergencia-de-dados.md) | [sql](03-divergencia-de-dados.sql) |
| 04 | [Integridade de estoque e movimentações](04-integridade-de-estoque.md) | [sql](04-integridade-de-estoque.sql) |
| 05 | [Operações entre empresas e filiais](05-operacoes-entre-empresas.md) | [sql](05-operacoes-entre-empresas.sql) |
| 06 | [Duplicidades e registros órfãos](06-duplicidades-e-orfaos.md) | [sql](06-duplicidades-e-orfaos.sql) |
| 07 | [Erro em procedure, trigger ou job](07-erro-procedure-trigger-job.md) | [sql](07-erro-procedure-trigger-job.sql) |
| 08 | [Consulta ou processo lento](08-lentidao.md) | [sql](08-lentidao.sql) |
| 09 | [Sessões travadas e bloqueios](09-sessoes-e-bloqueios.md) | [sql](09-sessoes-e-bloqueios.sql) |
| 10 | [Auditoria de usuários e permissões](10-usuarios-e-permissoes.md) | [sql](10-usuarios-e-permissoes.sql) |
| 11 | [Cálculo acumulado ou regra de negócio divergente](11-calculo-divergente.md) | [sql](11-calculo-divergente.sql) |
| 12 | [Comparar teste × produção e implantar com controle](12-teste-producao-implantacao.md) | [sql](12-teste-producao-implantacao.sql) |
| — | [Modelo de registro de investigação](modelo-registro.md) | |

## Índice por sintoma

| Se você ouviu… | Comece por |
|---|---|
| "Em que tabela fica esse campo da tela?" | [01](01-estrutura-desconhecida.md) |
| "Quem grava nesta tabela?" | [01](01-estrutura-desconhecida.md), [02](02-objeto-dependencias-versao.md) |
| "Corrigi e o erro continua" / "o valor muda sozinho" | [02](02-objeto-dependencias-versao.md) |
| "Objeto inválido", ORA-04068, ORA-06508 depois do deploy | [02](02-objeto-dependencias-versao.md) |
| "O relatório não bate com a tela" | [03](03-divergencia-de-dados.md) |
| "A exportação para planilha dá outro total" | [03](03-divergencia-de-dados.md) |
| "O saldo do sistema não é o da prateleira" / "disponível negativo" | [04](04-integridade-de-estoque.md) |
| "Kardex não fecha" | [04](04-integridade-de-estoque.md), [11](11-calculo-divergente.md) |
| "Transferência entre filiais não bate" / "trânsito não zera" | [05](05-operacoes-entre-empresas.md) |
| "Cliente cadastrado duas vezes" / "total dobrado" | [06](06-duplicidades-e-orfaos.md) |
| "A tela quebra ao abrir este registro" (pai inexistente) | [06](06-duplicidades-e-orfaos.md) |
| ORA-01476, ORA-01403, ORA-01422, ORA-06502 com ORA-06512 | [07](07-erro-procedure-trigger-job.md) |
| "O job parou" / "rodou e não fez nada" | [07](07-erro-procedure-trigger-job.md) |
| "Funciona com uma linha, falha na carga" (ORA-04091) | [07](07-erro-procedure-trigger-job.md) |
| "Ficou lento" / "o relatório não termina" | [08](08-lentidao.md) |
| "O sistema travou" / "não consigo salvar" | [09](09-sessoes-e-bloqueios.md) |
| ORA-00054, ORA-00060, ORA-30006 | [09](09-sessoes-e-bloqueios.md) |
| "Quem tem acesso a isto?" / "quem alterou este dado?" | [10](10-usuarios-e-permissoes.md) |
| "A comissão difere em centavos" / "o acumulado não bate" | [11](11-calculo-divergente.md) |
| "Em homologação funciona" / "o deploy quebrou na metade" | [12](12-teste-producao-implantacao.md) |

## Veja também

- [Roteiro de descoberta de schema](../10-dicionario-de-dados/10-roteiro-de-descoberta.md)
- [Erros ORA- mais comuns](../referencias/04-erros-ora.md)
- [Casos de uso](../15-casos-de-uso/README.md)
- [Kit de diagnóstico](../kit/README.md)
- [Engenharia de software aplicada ao banco](../20-engenharia-de-software/README.md)

Continua em [Kit de diagnóstico](../kit/README.md).
