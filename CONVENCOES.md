# Convenções

## Organização

Cada seção é uma pasta numerada com um `README.md` que funciona como índice da seção. Cada tópico dentro dela tem um arquivo `.md` com a explicação e um ou mais scripts `.sql` com o mesmo prefixo numérico:

```
02-clausulas/
├── README.md                  índice da seção
├── 01-select-distinct.md      explicação
├── 01-select-distinct.sql     exemplos executáveis
├── 02-where.md
├── 02-where.sql
└── ...
```

Tópicos curtos podem ficar só no `.md`, com os exemplos em blocos de código. Quando o exemplo for para rodar, ele vai para o `.sql`.

## Estrutura de um tópico (.md)

1. **O que é** — definição curta, em linguagem direta.
2. **Sintaxe** — forma geral, com as partes opcionais entre colchetes.
3. **Exemplos** — do mais simples ao mais completo, sempre sobre o schema de exemplo.
4. **Quando usar e quando evitar** — critério prático de escolha.
5. **Armadilhas** — comportamentos que surpreendem (NULL, conversão implícita, ordem de avaliação etc.).
6. **Versão** — a partir de qual versão existe, quando não for 19c.
7. **Documentação oficial** — link para o capítulo correspondente.

Nem todo tópico precisa de todas as partes; seções vazias são omitidas.

## Padrão dos scripts (.sql)

- Cabeçalho com tópico, objetivo e versão mínima.
- Cada script roda sozinho sobre o schema de exemplo, sem depender de outro script além da carga inicial.
- Script que cria objetos ou altera dados termina com o bloco de limpeza (`ROLLBACK` ou `DROP`), para o schema voltar ao estado original.
- Palavras-chave em maiúsculas, nomes de objetos em minúsculas.
- Comentário antes de cada consulta dizendo o que ela demonstra e, quando útil, o resultado esperado (`-- Esperado: ...`). Nunca comentário depois do `;` na mesma linha, nem `&` dentro de comentário (ver `01-fundamentos/08-comentarios.md`).

- **`ROLLBACK` antes de qualquer DDL que venha depois de DML.** DDL faz commit implícito: se um `UPDATE` que "deveria falhar" passar, o `DROP` seguinte o confirma e contamina o schema de exemplo. O executor de testes detecta isso (impressão digital dos dados antes e depois).
- Erro intencional com código citado antes do comando e contrato explícito no cabeçalho (`-- Erros esperados: ORA-01403`); sem erro, `-- Erros esperados: nenhum`. O contrato exige os códigos declarados. Quando o erro varia por versão, não declare ambos como obrigatórios se apenas um ocorre; registre a diferença e use teste específico, sem flexibilizar globalmente o avaliador.

Cabeçalho padrão:

```sql
-- =============================================================================
-- Tópico : WHERE — filtros básicos
-- Seção  : 02-clausulas
-- Teste  : automatico
-- Erros esperados: nenhum
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente)
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================
```

`Teste` diz ao [executor](testes/README.md) como rodar o script: `automatico` (padrão; sozinho, como o usuário de estudo), `dba — motivo` (como SYSTEM) ou `manual — motivo` (várias sessões, partes como DBA, SQLcl, arquivo no servidor). `Validado` registra onde o script foi executado, ou `não executado — motivo`.

## Evidência

Quando uma afirmação não é trivial, o texto diz de onde ela vem:

| Rótulo | Significa |
|---|---|
| **Documentado** | Está na documentação oficial (com link) |
| **Testado** | Foi executado e observado, com versão e data |
| **Recomendação** | Opinião técnica, com o motivo |
| **Depende do contexto** | A resposta muda conforme algo que o texto nomeia |

Nada de função, parâmetro, view ou resultado inventado: o que não foi confirmado é omitido ou dito como não verificado.

## Ligações entre tópicos

- Links internos sempre relativos e em Markdown; nunca referências textuais sem link (por exemplo, `seção 09, tópico 13`) (`manutencao/converter_referencias.py` converte e acusa).
- Todo tópico novo termina com `## Veja também`, com 3 a 8 links para tópicos, playbooks, kit ou referências relacionados.
- Regenere o catálogo com `python3 manutencao/gerar_catalogo.py` após editar documentação; o CI executa `--verificar`.
- Ao criar um tópico, inclua-o no README da seção e, se couber, em [indices/trilhas.md](indices/trilhas.md) e [indices/por-problema.md](indices/por-problema.md); termo novo vai em `referencias/glossario/*.toml`.

## Marcação de versão

| Marca | Significado |
|---|---|
| (nenhuma) | Alvo documental 19c; execução não comprovada sem evidência |
| `[19.7+]`, `[19.28+]` | RU mínima na linha 19c; disponibilidade nas demais linhas deve ser verificada separadamente |
| `[21c+]` | Exige 21c ou superior |
| `[23ai+]` | Exige 23ai ou superior (inclui 26ai) |
| `[legado]` | Sintaxe antiga, mantida para leitura de código existente; não usar em código novo |

Marcas como `[11g+]`, `[12c+]` e `[18c+]` indicam a origem do recurso, não garantem disponibilidade em toda edição, RU ou configuração. Registre a release completa, edição, limitações e, quando necessário, COMPATIBLE. Não marque como Testado uma inferência documental. Veja [compatibilidade Oracle](referencias/06-compatibilidade-oracle.md).

## Nomenclatura

- Pastas e arquivos: minúsculas, sem acento, palavras separadas por hífen.
- Objetos de banco nos exemplos: português, minúsculas, `snake_case`, sem acento.
- Objetos criados só para um exemplo usam o prefixo `tmp_` e são removidos no fim do script.
- Identificadores PL/SQL com prefixo, para nunca coincidirem com nome de coluna (dentro de SQL, a coluna vence):

| Prefixo | Uso |
|---|---|
| `v_` | Variável local |
| `c_` | Cursor ou constante |
| `p_` | Parâmetro |
| `e_` | Exceção |
| `t_` | Tipo (`TYPE`, `SUBTYPE`) |
| `r_` ou `r` | Record de laço |

## Conteúdo

Repositório público. Todos os dados são fictícios; nenhum exemplo usa estrutura, nome de tabela ou dado de sistema real de empresa.
