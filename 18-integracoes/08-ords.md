# ORDS — Oracle REST Data Services

ORDS é a aplicação Java da Oracle que fica **entre o cliente HTTP e o banco**: recebe a requisição REST, executa SQL ou PL/SQL num pool de conexões e devolve JSON. É o caminho para expor tabelas, consultas e packages como API sem escrever um servidor em Node, Python ou Java. Gratuito (incluído no licenciamento do banco), roda standalone (Jetty embutido) ou em Tomcat/WebLogic, e é a base do APEX e do Database Actions (o antigo SQL Developer Web).

**Validado: não executado.** O laboratório não tem ORDS (a imagem oficial fica no Oracle Container Registry, inacessível daqui). O conteúdo abaixo segue a documentação do ORDS; os nomes de procedures e parâmetros estão restritos aos que a documentação mantém há várias versões. Teste no seu ambiente antes de copiar.

## Arquitetura

```mermaid
flowchart LR
    C[Cliente HTTP<br/>app, BI, parceiro] -->|HTTPS + OAuth2| O[ORDS<br/>pool JDBC]
    O -->|SQL / PL/SQL<br/>como o schema habilitado| DB[(Oracle)]
    DB --- M[Metadados REST<br/>módulos, templates, handlers<br/>ficam no banco]
```

- O ORDS conecta com um usuário próprio (`ORDS_PUBLIC_USER`) e executa como o **schema habilitado** para REST, por proxy.
- As definições REST (módulos, templates, handlers, privilégios) são guardadas **no banco**, pelo package `ORDS`. Versionar a API = versionar os scripts que chamam `ORDS.DEFINE_*` ([20 — Engenharia de software](../20-engenharia-de-software/README.md)).

## Três formas de expor dados

### 1. AutoREST: uma tabela ou view vira CRUD

```sql
BEGIN
    ORDS.ENABLE_SCHEMA(p_enabled => TRUE, p_schema => 'ESTUDO',
                       p_url_mapping_type => 'BASE_PATH', p_url_mapping_pattern => 'estudo',
                       p_auto_rest_auth => TRUE);
    ORDS.ENABLE_OBJECT(p_enabled => TRUE, p_schema => 'ESTUDO',
                       p_object => 'PRODUTOS', p_object_type => 'TABLE',
                       p_object_alias => 'produtos', p_auto_rest_auth => TRUE);
    COMMIT;
END;
/
-- GET    https://host/ords/estudo/produtos/        lista paginada
-- GET    https://host/ords/estudo/produtos/7       por chave
-- POST / PUT / DELETE                             inclusão, alteração, exclusão
```

Rápido para protótipo e leitura interna. **Recomendação**: não exponha AutoREST de tabela em produção para terceiros — o contrato da API vira o desenho físico da tabela; qualquer `ALTER TABLE` muda a API. Prefira uma view (contrato estável) ou módulos explícitos.

### 2. Módulos: a API é desenhada, não derivada

```sql
BEGIN
    ORDS.DEFINE_MODULE(p_module_name => 'vendas.v1', p_base_path => '/vendas/v1/');

    ORDS.DEFINE_TEMPLATE(p_module_name => 'vendas.v1', p_pattern => 'pedidos/:id');

    -- GET: consulta de uma linha, devolvida como objeto JSON
    ORDS.DEFINE_HANDLER(
        p_module_name => 'vendas.v1',
        p_pattern     => 'pedidos/:id',
        p_method      => 'GET',
        p_source_type => ORDS.source_type_collection_item,
        p_source      => 'SELECT id_pedido, status, int_api_pedidos.valor_pedido(id_pedido) AS valor
                            FROM pedidos WHERE id_pedido = :id');
    COMMIT;
END;
/
```

- `:id` do padrão da URL chega como bind; parâmetros de query string também.
- `source_type_collection_feed` devolve coleção paginada; `source_type_collection_item`, um item; `source_type_plsql` executa um bloco — onde se chama a package de API.
- Num handler PL/SQL, o corpo da requisição chega pelos binds implícitos `:body` (BLOB) e `:body_text` (CLOB); o status HTTP da resposta é definido em `:status_code`. Confira a lista de *implicit parameters* da sua versão.
- **Versione no caminho** (`/vendas/v1/`): quando o contrato mudar de forma incompatível, crie `v2` e mantenha a `v1` até os clientes migrarem.
- Erros de negócio da package (`ORA-20001`) devem virar status HTTP coerentes (404, 422) no handler, não um 500 genérico.

### 3. REST-Enabled SQL

Um endpoint (`/ords/<schema>/_/sql`) que recebe **SQL arbitrário** por POST e devolve o resultado em JSON. Vem desligado e é ligado na configuração do ORDS. Útil para ferramentas e automação interna; **Recomendação**: nunca exponha para fora da rede administrativa — é um console SQL por HTTP.

## Segurança

- **Privilégios ORDS** (`ORDS.DEFINE_PRIVILEGE` / `ORDS.CREATE_PRIVILEGE`, conforme a versão) protegem padrões de URL; sem privilégio, o endpoint é público.
- **OAuth2 client credentials** para integração sistema-a-sistema: registra-se um cliente com o privilégio, o sistema obtém token em `/ords/<schema>/oauth/token` e manda `Authorization: Bearer`. O registro de clientes era feito pelo package `OAUTH`; versões recentes do ORDS introduziram o package `ORDS_SECURITY` — **não verificado no laboratório**; use o que a documentação da sua versão indicar.
- O schema habilitado deve ter **privilégio mínimo**: crie um schema de API que só tem `EXECUTE` nas packages e `SELECT` nas views do contrato, em vez de habilitar o dono das tabelas.
- TLS no ORDS ou no proxy reverso à frente dele.

## Quando usar ORDS e quando escrever o serviço

| ORDS | Serviço próprio (Java, Node, Python, .NET) |
|---|---|
| API é projeção do banco: consulta, chamada de package | Orquestra vários sistemas, filas, arquivos |
| Time forte em SQL/PL/SQL | Time forte na linguagem, com pipeline de testes dela |
| Muitos endpoints simples de leitura | Regras de autenticação/autorização fora do padrão OAuth2 do ORDS |
| Já existe ORDS (APEX, Database Actions) | Necessidade de bibliotecas do ecossistema (PDF, imagem, SDKs de nuvem) |

Webhooks **recebidos** (o parceiro chama você) são um caso natural de handler `POST` no ORDS gravando numa tabela de entrada com a chave da mensagem — o processamento pesado fica para um job ([padrões de integração](09-padroes-de-integracao.md)).

## Veja também

- [Padrões de integração](09-padroes-de-integracao.md)
- [JSON e XML na fronteira](06-json-e-xml-na-fronteira.md)
- [Princípios de integração](01-principios.md) — erros pelo código, transação
- [Privilégios e roles](../13-administracao/04-privilegios-e-roles.md)
- [AUTHID](../09-plsql-avancado/14-authid.md)

## Documentação oficial

- [Oracle REST Data Services — documentação](https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/)
- ORDS Developer's Guide: capítulos "Developing Oracle REST Data Services Applications" e "ORDS PL/SQL Package Reference" (na documentação da versão instalada)
