# Playbook 09 — Sessões travadas e bloqueios

"O sistema travou" muitas vezes não é lentidão: é uma sessão **esperando** outra liberar uma linha. O Oracle não trava leitura (consistência de leitura), mas duas gravações na mesma linha esperam uma pela outra até `COMMIT` ou `ROLLBACK`. Este playbook acha o topo da cadeia, o objeto e a linha, e organiza a decisão de encerrar uma sessão — que é uma decisão de negócio, não só técnica.

Script: [09-sessoes-e-bloqueios.sql](09-sessoes-e-bloqueios.sql) — demonstração manual em laboratório descartável com dois jobs do Scheduler; sua execução depende do agendamento simultâneo. Passo a passo com sessões manuais: [locks e bloqueios](../13-administracao/07-locks-e-bloqueios.md).

## Sintoma típico

- Tela que "congela" ao salvar um registro específico; outras telas funcionam.
- Job que roda há horas sem consumir CPU.
- Faturamento parado no fim do mês; vários usuários reclamando ao mesmo tempo.
- `ORA-00054` (recurso ocupado) em DDL ou em `NOWAIT`; `ORA-00060` (deadlock) no log.

## Perguntas iniciais

1. As sessões que reclamam estão **esperando** (evento `enq: TX - row lock contention`) ou **trabalhando** (CPU, I/O)? Se trabalhando, é o [playbook 08](08-lentidao.md).
2. Quem está no **topo** da cadeia? O topo é quem precisa agir; os do meio só repassam a espera.
3. O topo está fazendo algo útil (processo em lote legítimo) ou parado (`INACTIVE`, transação esquecida)?
4. Quem é o **dono** do topo? Usuário, máquina, programa, módulo — e como falar com ele.
5. O que se perde se a sessão do topo for encerrada? (A transação inteira dela é desfeita.)

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| Transação esquecida aberta numa ferramenta gráfica (DataGrip, SQL Developer em modo manual de commit) | Topo `INACTIVE`, `SQL_ID` nulo, `LAST_CALL_ET` alto, `PROGRAM`/`MODULE` da ferramenta | Topo `ACTIVE` executando |
| Processo em lote longo sem commits intermediários | Topo `ACTIVE`, módulo do job, muitas linhas travadas | Topo parado |
| FK sem índice: DELETE/UPDATE no pai trava a filha inteira | Trava de tabela (`TM`) modo share na filha; FK sem índice ([constraints](../10-dicionario-de-dados/03-constraints-e-chaves.md)) | Toda FK com índice |
| Bitmap index em tabela OLTP | Espera em linhas diferentes que compartilham entrada de bitmap | Sem índices bitmap na tabela |
| Deadlock por ordem de atualização diferente | `ORA-00060` com o trace citado no alert log | Ordem consistente de travas |
| Espera de DDL (`library cache lock`) num deploy | Sessões esperando objeto sendo recompilado | Sem DDL em andamento |

## Coleta de evidências

1. **Quem espera e por quem**: `V$SESSION` com `BLOCKING_SESSION` não nulo; `FINAL_BLOCKING_SESSION` dá o topo direto.
2. **Árvore** a partir de quem não espera ninguém:

   ```
   ARVORE              SID STATUS EVENT                          LAST_CALL_ET
   FERRAMENTA_GUI      314 ACTIVE PL/SQL lock timer                        37
     FATURAMENTO        64 ACTIVE enq: TX - row lock contention            37
   ```

   No laboratório o topo é um job dormindo; numa ferramenta gráfica ele aparece `INACTIVE`, sem SQL, com `LAST_CALL_ET` em minutos ou horas.

3. **Objeto e modo** (`V$LOCKED_OBJECT`) e **a linha exata** que o waiter quer: `ROW_WAIT_OBJ#`, `ROW_WAIT_FILE#`, `ROW_WAIT_BLOCK#`, `ROW_WAIT_ROW#` de `V$SESSION`, montados em ROWID com `DBMS_ROWID.ROWID_CREATE`. Saber que é "o cliente 1" muda a conversa: "alguém está editando o cadastro da Papelaria Central".
4. **Identidade do topo**: `USERNAME`, `OSUSER`, `MACHINE`, `PROGRAM`, `MODULE`, `ACTION`, `CLIENT_IDENTIFIER`, `LOGON_TIME`. Aplicação que preenche `MODULE`/`ACTION` responde sozinha "o que essa sessão estava fazendo" ([pacotes nativos](../09-plsql-avancado/16-pacotes-nativos.md)).
5. **Sem ficar preso investigando**: para testar se a linha está livre, `SELECT ... FOR UPDATE WAIT 2` ou `NOWAIT`, nunca um `UPDATE` comum que entra na fila ([FOR UPDATE](../02-clausulas/11-for-update.md)). **Testado**: com `WAIT 2` expirado, o 21c devolve `ORA-30006`; o 26ai devolve `ORA-00054` seguido de `ORA-40097`, que informa o id da transação que segura a linha. Código que trata o timeout precisa reconhecer os dois.

Em RAC, use `GV$SESSION` e o par `(INST_ID, SID)`; `BLOCKING_INSTANCE` diz em qual nó está o bloqueador.

## Árvore de decisão

```mermaid
flowchart TD
    A[Usuários travados] --> B{Sessões em enq: TX?}
    B -->|não| C[Playbook 08: lentidão]
    B -->|sim| D[Achar o topo: FINAL_BLOCKING_SESSION]
    D --> E{Topo INACTIVE, sem SQL?}
    E -->|sim| F[Transação esquecida: contatar o dono para COMMIT/ROLLBACK]
    E -->|não| G{Processo legítimo em andamento?}
    G -->|sim| H[Esperar ou negociar janela; avaliar commits por lote]
    G -->|não| I[Sessão presa ou travada em loop]
    F --> J{Dono não responde e o impacto é alto?}
    I --> J
    J -->|sim| K[Encerrar a sessão: decisão registrada]
    J -->|não| L[Aguardar]
```

## Correção mínima e segura

**Encerrar sessão** (`ALTER SYSTEM KILL SESSION 'sid,serial#'`, privilégio de DBA) desfaz **toda** a transação dela — inclusive o trabalho legítimo que talvez tenha levado uma hora. O rollback de uma transação grande pode demorar tanto quanto ela levou para gravar, e as travas continuam até ele terminar. Antes:

1. Confirme `SID` **e** `SERIAL#` no momento do comando (o SID é reaproveitado por outra sessão quando a primeira sai).
2. Tente falar com o dono: um `COMMIT` ou `ROLLBACK` na ferramenta dele resolve sem perda.
3. Registre quem decidiu, quando e por quê ([modelo de registro](modelo-registro.md)).

Prefira `ALTER SYSTEM CANCEL SQL` `[18c+]` quando o problema é um comando em execução e não a transação inteira ([sessões](../13-administracao/06-sessoes.md)).

## Validação

A demonstração com Scheduler exige observar o lock e a espera e confirmar SUCCEEDED dos dois jobs antes da remoção explícita. O CI #33 observou resíduo de job no 26ai; no #34, uma asserção falhou nessa versão, mas o 21c passou. A causa interna não foi comprovada. A demonstração passa a ser manual; não está integralmente homologada no 26ai. A validação automatizada é substituída por test_pb09.py, que mantém o bloqueador aberto até a observação do waiter, usa as quatro consultas deste script, exige recusa de FOR UPDATE WAIT 2, confirma objeto, cadeia, linha e rollback e usa três conexões reais. Não testa o agendamento simultâneo de jobs. Novo teste ainda aguarda CI. A contagem do executor passa a 229 unidades automáticas e 16 manuais.

- `V$SESSION` sem waiters em `enq: TX` para o objeto.
- O processo que esperava terminou (ou foi reexecutado) com sucesso.
- Os dados da transação encerrada conferidos: o que precisa ser refeito?

## Como evitar a recorrência

- Ferramentas gráficas em produção com **autocommit** ou com política clara de "não deixar transação aberta"; perfil com `IDLE_TIME` para sessões ociosas ([usuários e perfis](../13-administracao/03-usuarios-e-perfis.md); DataGrip e SQL Developer em [ferramentas](../21-ferramentas/README.md)).
- Rotinas de gravação curtas, com trava na ordem consistente e `FOR UPDATE WAIT n` onde esperar indefinidamente não é aceitável.
- Índice em toda FK.
- Processo em lote com commits por bloco **reiniciáveis** ([processamento em lote](../15-casos-de-uso/11-processamento-em-lote.md)).
- Monitoramento: alerta quando uma espera por `enq: TX` passar de N segundos ([kit de diagnóstico](../kit/README.md)).

## Veja também

- [Locks: TX, TM, deadlock](../06-dml-e-transacoes/08-locks.md)
- [Consistência de leitura](../06-dml-e-transacoes/07-consistencia-de-leitura.md)
- [Diagnóstico de bloqueio (sessões manuais)](../13-administracao/07-locks-e-bloqueios.md)
- [Sessões](../13-administracao/06-sessoes.md)
- [Visões V$](../10-dicionario-de-dados/09-visoes-v.md)
- [Playbook 08 — Lentidão](08-lentidao.md)
