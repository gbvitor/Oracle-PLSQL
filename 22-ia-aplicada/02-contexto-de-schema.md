# Dar contexto ao modelo: o schema, sem os dados

## O que é

A causa nº 1 de SQL errado gerado por IA é o modelo não saber como o seu banco é. A solução não é colar dados: é entregar uma **descrição compacta da estrutura** — tabelas, colunas e tipos, chaves, ligações, domínios declarados e comentários — tirada do dicionário de dados, que não contém nenhuma linha de negócio.

## Como: o script

[02-contexto-de-schema.sql](02-contexto-de-schema.sql) lê só visões `ALL_*` e gera:

- **Markdown**, uma seção por tabela, pronto para colar num prompt:

```text
## CLIENTES (? linhas) — Clientes pessoa fisica (F) e juridica (J)
- `id_cliente` NUMBER(6) obrigatória
- `documento` VARCHAR2(14) obrigatória — CPF (11 digitos) ou CNPJ (14 digitos), so numeros...
- `limite_credito` NUMBER(12,2) — Limite de credito, nulo significa nao analisado
- PK: id_cliente
- CHECK: ativo IN ('S', 'N')
- CHECK: tipo_pessoa IN ('F', 'J')
```

- **JSON**, a mesma informação para ferramentas.

**Testado** em 21c XE e 26ai Free (2026-11-29). O número de linhas e de valores distintos vem das **estatísticas** (`NUM_ROWS`, `NUM_DISTINCT`); aparece `?` quando a tabela nunca foi analisada. Não é contagem, e não lê a tabela.

Para um schema inteiro com diagrama, use [`oradiag doc`](../kit/oradiag/README.md): gera um Markdown por tabela com diagrama Mermaid, a partir de um snapshot JSON que também serve de contexto.

## O que mais vale entregar

| Informação | Por quê |
|---|---|
| Versão do banco (19c) | Evita sintaxe de versão nova |
| `CHECK` e comentários | São a semântica declarada: os valores de `status`, o que significa `NULL` |
| FKs (e as **não declaradas**, se você já sabe) | Muitos sistemas não declaram FK; o modelo não adivinha a junção ([roteiro de descoberta](../10-dicionario-de-dados/10-roteiro-de-descoberta.md)) |
| Regras que você já confirmou ("valor líquido = bruto − desconto") | É o que o dicionário não diz |
| Volume aproximado | Muda a resposta de performance |

**Recomendação:** mande só as tabelas envolvidas na pergunta. Contexto enorme dilui a atenção do modelo e custa mais; a ficha de 5 tabelas certas ajuda mais que o schema de 2.000 tabelas.

## O que nunca enviar

- **Dados de pessoas e clientes:** nomes, documentos, e-mails, endereços, valores financeiros individuais, mesmo "só umas linhas de exemplo".
- **Credenciais e endereços:** strings de conexão, senhas, `tnsnames.ora`, nomes de servidores internos.
- **Valores de bind capturados** (`V$SQL_BIND_CAPTURE`) e planos com predicados literais de produção: podem conter dado pessoal.
- **Código proprietário** que o contrato do sistema não permite compartilhar (customizações de ERP de terceiros).
- **Política da empresa** sobre serviços de IA vale mais que este tópico: confirme quais serviços são permitidos e com que contrato de tratamento de dados.

## Anonimizar quando precisar de exemplo

Quando o problema só aparece com dados (duplicidade, divergência), monte um caso mínimo **fictício** que reproduz o padrão, em vez de anonimizar uma amostra real:

1. Reproduza a estrutura com `CREATE TABLE tmp_... AS SELECT ... WHERE 1 = 0`.
2. Insira 5 a 10 linhas inventadas que mostram o padrão do problema.
3. Confirme que o caso mínimo reproduz o sintoma.
4. Envie o caso mínimo.

Além de proteger os dados, isso costuma resolver o problema antes de perguntar a qualquer um.

## Armadilhas

- **Comentário desatualizado** vira contexto errado com autoridade. Se os comentários do schema são velhos, diga isso no pedido.
- **Nomes de coluna que mentem** (`VALOR` que é bruto, campo reaproveitado): o modelo vai acreditar no nome. Escreva a semântica real.
- **Estatística velha** faz o "12 linhas" ser 12 milhões. Para pergunta de performance, mande a contagem atual ou a data da estatística.

## Veja também

- [Panorama: onde ajuda e onde falha](01-panorama.md)
- [Fluxo verificável e prompts-modelo](03-fluxo-verificavel-e-prompts.md)
- [Dicionário: tabelas e colunas](../10-dicionario-de-dados/02-tabelas-e-colunas.md)
- [Constraints e chaves no dicionário](../10-dicionario-de-dados/03-constraints-e-chaves.md)
- [oradiag: snapshot e documentação](../kit/oradiag/README.md)
