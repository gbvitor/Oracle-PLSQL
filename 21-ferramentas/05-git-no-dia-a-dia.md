# Git no dia a dia de quem mexe com banco

## O que é

Como estruturar um repositório de objetos de banco, migrações e pipeline está em [versionamento](../20-engenharia-de-software/07-versionamento.md) e [CI/CD](../20-engenharia-de-software/08-ci-cd.md). Este tópico é sobre o **uso diário**: o fluxo de uma correção, o que nunca versionar, como fazer o diff de PL/SQL ficar legível e uma proteção simples contra senha no commit.

O problema específico do banco: o código "de verdade" mora **dentro** do banco, e qualquer pessoa com privilégio pode compilar uma versão nova sem passar pelo Git. O Git só ajuda se o arquivo versionado for a fonte de verdade, e se houver um jeito de descobrir quando o banco divergiu dele.

## Fluxo de uma correção

```mermaid
flowchart LR
    A[Chamado] --> B[branch correcao/nome-curto]
    B --> C[Extrair do banco a versão ATUAL do objeto]
    C --> D{Igual ao arquivo<br/>no Git?}
    D -->|não| E[Commit separado:<br/>'sincroniza com produção']
    D -->|sim| F[Alterar o arquivo]
    E --> F
    F --> G[Testar em desenvolvimento]
    G --> H[Commit + revisão]
    H --> I[Implantar pelo script versionado]
```

O passo C é o que mais se pula e o que mais evita desastre: se alguém alterou o objeto direto no banco, sua versão "corrigida" a partir do Git **apaga** a alteração dele. Extraia com `DBMS_METADATA.GET_DDL`, `DDL` do SQLcl ([03](03-sqlcl-avancado.md)) ou compare com [`oradiag diff`](../kit/oradiag/README.md).

## O que nunca versionar

O `.gitignore` deste repositório é um modelo: saídas de `SPOOL` (`*.lst`, `*.log`), dumps (`*.dmp`), `tnsnames.ora`, `sqlnet.ora`, wallets, `.env`, `login.sql` pessoal. Motivos: credencial, endereço interno, dado real.

Senha em script é o vazamento mais comum. A forma segura de um script de deploy conectar é por wallet, conexão salva ou variável de ambiente lida pelo processo ([sqlnet.ora, wallet e TLS](../17-conectividade/04-sqlnet-e-seguranca-de-rede.md)).

## Hook de pré-commit

[modelos/pre-commit](modelos/pre-commit) é um hook simples, em bash, que bloqueia o commit quando as linhas **adicionadas** trazem string de conexão com senha (`usuario/senha@banco`), `IDENTIFIED BY` com senha, endereço IP, ou quando o arquivo é wallet, `tnsnames.ora`, `.env` ou dump.

```bash
cp 21-ferramentas/modelos/pre-commit .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
```

**Testado** (2026-11-29, repositório temporário): bloqueou `conn app/Segredo123@db-prod:1521/ERP` e um IP num comentário; deixou passar a senha de laboratório da lista permitida.

Limites: hook é local (cada um instala o seu) e pode ser pulado com `--no-verify`. É rede de proteção, não controle. Para controle, a varredura de segredos tem que rodar também no servidor (no CI ou no recurso de *secret scanning* da plataforma).

## Diff de PL/SQL legível

Por padrão o cabeçalho de cada bloco do `git diff` (`@@ -10,7 +10,7 @@ ...`) mostra uma linha qualquer acima da mudança. Com um driver de diff para PL/SQL, ele mostra a **rotina** onde a mudança está, e o `git log -L` passa a seguir uma procedure pelo nome.

[modelos/gitattributes-plsql](modelos/gitattributes-plsql) tem o trecho do `.gitattributes` e o comando `git config` correspondente. **Testado:**

```text
$ git diff
@@ -10,7 +10,7 @@ PROCEDURE baixar (p_id NUMBER) IS
-        UPDATE pedidos SET status = 1 WHERE id = p_id;
+        UPDATE pedidos SET status = 2 WHERE id = p_id;

$ git log -L :baixar:pkg_vendas.pkb      histórico só da procedure baixar
```

Outras ajudas:

| Comando | Para |
|---|---|
| `git diff --word-diff` | Mudança dentro de uma linha longa (lista de colunas, condição de `WHERE`) |
| `git diff -w` | Ignorar mudança só de espaços (alguém reindentou) |
| `git log -S 'texto' -- caminho` | Em que commit um trecho apareceu ou sumiu ("quando colocaram esse `NVL`?") |
| `git blame -w arquivo` | Quem mudou cada linha, ignorando reindentação |

## Armadilhas

- **Reformatar e alterar no mesmo commit.** O diff fica do tamanho do arquivo e a mudança real some. Formatação vai num commit separado, sozinha.
- **CRLF × LF.** Arquivo editado no Windows e no Linux mostra diff inteiro. Fixe `eol=lf` no `.gitattributes` (o modelo faz isso) e mantenha o `.editorconfig`.
- **Arquivo versionado ≠ objeto no banco.** Só uma verificação periódica pega a divergência: snapshot do schema comparado com o esperado ([comparação de ambientes](../20-engenharia-de-software/10-comparacao-de-ambientes-e-checklist.md)).
- **Script de correção de dados sem registro.** O `UPDATE` que corrigiu produção também é código: versione o script, com o resultado da execução anexado ao chamado.

## Documentação oficial

- [Git — gitattributes (diff driver, xfuncname)](https://git-scm.com/docs/gitattributes)
- [Git — githooks](https://git-scm.com/docs/githooks)
- [Git — git log -L](https://git-scm.com/docs/git-log)

## Veja também

- [Versionamento de objetos](../20-engenharia-de-software/07-versionamento.md)
- [CI/CD](../20-engenharia-de-software/08-ci-cd.md)
- [Implantação e rollback](../20-engenharia-de-software/09-implantacao-e-rollback.md)
- [Playbooks de investigação](../playbooks/README.md)
