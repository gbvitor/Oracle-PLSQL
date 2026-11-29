# 00 — Ambiente

Onde rodar os exemplos e como preparar o schema que todo o repositório usa.

## Arquivos

| Arquivo | Para que serve |
|---|---|
| [modelo-de-dados.md](modelo-de-dados.md) | Diagrama, tabelas, regras e casos de borda do schema de exemplo |
| [01-criar-usuario.sql](01-criar-usuario.sql) | Cria o usuário `estudo` (rodar como SYSTEM; não se aplica ao FreeSQL) |
| [02-criar-schema.sql](02-criar-schema.sql) | Cria as sete tabelas, índices e comentários |
| [03-carregar-dados.sql](03-carregar-dados.sql) | Insere os dados fictícios |
| [04-conferir-carga.sql](04-conferir-carga.sql) | Confere contagens e totais; tudo deve sair `OK` |
| [Perfis de acesso](perfis-de-acesso.md) | Papéis opcionais de desenvolvimento, integração, diagnóstico e IA |
| [99-remover-schema.sql](99-remover-schema.sql) | Apaga as tabelas do schema de exemplo |
| [instalar.sql](instalar.sql) | Roda 99, 02, 03 e 04 em sequência (SQL*Plus / SQLcl) |

## Opção 1 — FreeSQL (navegador, sem instalar nada)

[FreeSQL](https://freesql.com/) é o ambiente gratuito da Oracle que substituiu o Live SQL. Roda Oracle 26ai.

1. Entre com uma conta Oracle (gratuita). Sem login, só é possível consultar os schemas de amostra; criar tabela exige login.
2. Cole e execute, um de cada vez: `02-criar-schema.sql`, `03-carregar-dados.sql`, `04-conferir-carga.sql`.
3. Para recomeçar do zero, rode `99-remover-schema.sql` e repita o passo 2.

Limitações: não dá para usar comandos de SQL*Plus (`@`, `SPOOL`, `COLUMN`), nem visões de administração (V$, DBA_), nem criar usuários. As seções 10, 11, 12 e 13 rendem mais no ambiente local.

## Opção 2 — Oracle AI Database Free em container (recomendado)

Banco completo na sua máquina, com acesso de administrador. Requer Docker ou Podman.

### Subir o banco

```bash
read -r -s -p 'Senha administrativa do laboratorio: ' ORACLE_PWD; echo
export ORACLE_PWD
docker run -d --name oracle-free \
  -p 127.0.0.1:1521:1521 \
  -e ORACLE_PWD \
  -v oracle-free-data:/opt/oracle/oradata \
  container-registry.oracle.com/database/free:latest
```

- `ORACLE_PWD` define a senha de SYS, SYSTEM e PDBADMIN. Use uma senha exclusiva do laboratório; não reutilize credenciais reais. Após iniciar, execute `unset ORACLE_PWD` no shell. Usuários com acesso ao Docker ainda podem inspecionar variáveis do container.
- O volume `oracle-free-data` mantém os dados quando o container é recriado.
- A primeira inicialização leva alguns minutos. Acompanhe com `docker logs -f oracle-free` até aparecer `DATABASE IS READY TO USE!`.
- Para trocar a senha depois: `docker exec oracle-free /opt/oracle/setPassword.sh <nova_senha>`.

Dados de conexão:

| Item | Valor |
|---|---|
| Host | localhost |
| Porta | 1521 |
| Serviço (PDB) | FREEPDB1 |
| Usuário administrador | system |
| Usuário de estudo | estudo / Estudo#2026 (depois do passo seguinte) |

O CDB raiz (serviço `FREE`) não deve receber objetos de estudo; use sempre o PDB `FREEPDB1`.

### Carregar o schema (usando o SQL*Plus de dentro do container)

```bash
# copia a pasta 00-ambiente para dentro do container
docker cp 00-ambiente oracle-free:/tmp/00-ambiente

# cria o usuário de estudo
docker exec -it oracle-free sqlplus system@FREEPDB1 @/tmp/00-ambiente/01-criar-usuario.sql

# instala o schema como o usuário de estudo
docker exec -it oracle-free sqlplus estudo/'Estudo#2026'@FREEPDB1 @/tmp/00-ambiente/instalar.sql
```

O resultado final deve ser a tabela de conferência com todas as linhas em `OK`. Cada comando deixa o SQL*Plus aberto no prompt; digite `EXIT` para sair.

## Opção 2b — Um comando com `docker compose`

A pasta [compose/](compose/compose.yaml) sobe o Oracle Free (imagem comunitária `gvenzl/oracle-free`, menor e de inicialização mais rápida) e, na primeira inicialização, cria o usuário `estudo` e carrega o schema de exemplo sozinha:

```bash
cd 00-ambiente/compose
read -r -s -p 'Senha administrativa do laboratorio: ' ORACLE_PASSWORD; echo
export ORACLE_PASSWORD
docker compose up -d
docker compose logs -f oracle     # esperar DATABASE IS READY TO USE!, Ctrl+C
unset ORACLE_PASSWORD
```

Conexão: `estudo/Estudo#2026@localhost:1521/FREEPDB1` (outra porta: defina `ORACLE_PORTA=1530` antes de iniciar). **Testado** em 2026-11-28 com o 26ai Free: a conferência da carga sai toda `OK`. A senha de SYSTEM vem da variável obrigatória `ORACLE_PASSWORD` (sem padrão); para o script SQL*Plus use senha forte compatível com o formato de conexão, sem aspas duplas. Em comandos Compose que releem a configuração, informe novamente a variável; não grave credenciais em arquivos versionados. Alterar a variável não troca automaticamente a senha de um banco existente. A porta fica vinculada a 127.0.0.1 e o usuário de estudo ainda tem credencial pública e privilégios elevados por necessidade didática: use somente em laboratório local descartável. Docker Engine anterior ao 28 pode permitir acesso a portas localhost a partir do mesmo segmento L2; atualize e use firewall. Consulte [Port publishing](https://docs.docker.com/engine/network/port-publishing/). O novo padrão de segurança aguarda teste de inicialização completo. Para o 21c XE, o mais próximo do 19c, troque a imagem por `gvenzl/oracle-xe:21-slim` e `PDB` por `XEPDB1`. É a mesma imagem que o [executor de testes](../testes/README.md) e o CI usam.

## Perfis opcionais de acesso

O usuário ESTUDO é o perfil completo para a suíte de laboratório, com senha didática pública e privilégios amplos. Não use esse usuário para agentes, integrações reais ou produção. Para contas novas, consulte [perfis de acesso](perfis-de-acesso.md), que separa os papéis e descreve o roteiro de instalação opcional e validação.

## Opção 3 — Instalação local

A Oracle distribui o Free também como instalador para Windows, RPM para Oracle Linux e VM para VirtualBox, na [página de download](https://www.oracle.com/database/free/get-started/). O usuário e o schema são carregados do mesmo jeito da opção 2, com o SQL*Plus ou SQLcl da máquina.

## Clientes

| Cliente | Tipo | Observação |
|---|---|---|
| SQL*Plus | Linha de comando | Vem com o banco e com o Instant Client; referência para os scripts da [seção 12](../12-sqlplus-sqlcl/README.md) |
| SQLcl | Linha de comando | Gratuito, só precisa de Java; aceita os comandos do SQL*Plus e acrescenta vários ([seção 12](../12-sqlplus-sqlcl/README.md)) |
| SQL Developer | Gráfico | Gratuito; também existe como extensão do VS Code |
| DataGrip / DBeaver | Gráfico | Multibanco; úteis para a [seção 14](../14-sgbds/README.md) |

Conexão no formato EZCONNECT, válida para todos: `estudo/Estudo#2026@localhost:1521/FREEPDB1`.

## Acentuação

Os dados de exemplo não têm acento de propósito. Se for inserir texto acentuado pelo SQL*Plus no Windows, configure a variável `NLS_LANG` do cliente com o mesmo conjunto de caracteres do terminal (por exemplo `BRAZILIAN PORTUGUESE_BRAZIL.WE8MSWIN1252` ou `.AL32UTF8`); caso contrário o texto é gravado com caracteres trocados. SQLcl, SQL Developer e DataGrip não têm esse problema.

## Versão

Os ambientes gratuitos desta página são 26ai ou XE 21c. O 19c é alvo documental, não homologado; a RU, edição e configuração podem limitar recursos. Veja [compatibilidade Oracle](../referencias/06-compatibilidade-oracle.md).
