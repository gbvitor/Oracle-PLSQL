# Instruções para agentes de IA (e para quem contribui)

Este repositório é uma base de referência pública sobre Oracle Database (SQL, PL/SQL e
ecossistema), em português do Brasil, com **Oracle 19c como referência**. Estas regras valem
para qualquer contribuição, humana ou assistida por IA. Convenções de formato detalhadas:
[CONVENCOES.md](CONVENCOES.md). Estado e próximos passos da evolução: [CONTINUIDADE.md](CONTINUIDADE.md).

## Antes de mudar qualquer coisa

1. Leia o estado vigente em [CONTINUIDADE.md](CONTINUIDADE.md) e o [changelog](CHANGELOG.md); não trate registros históricos como tarefas atuais. Propostas não são decisões sem aprovação do mantenedor.
2. Procure o assunto no repositório (`grep -ri`) e em `referencias/05-glossario.md`: o tópico
   pode já existir. **Aprofunde e linke; não duplique.**
3. Leia um tópico vizinho como referência de estilo.

## Arquitetura (onde cada coisa vai)

| Pasta | Conteúdo | Para |
|---|---|---|
| `00-ambiente` | Laboratório e schema de exemplo | Rodar os exemplos |
| `01`–`16` | Linguagem SQL e PL/SQL, dicionário, performance, ferramentas de linha de comando, administração, comparação com outros SGBDs, casos de uso, mini-projetos | Estudo em ordem |
| `17`–`22` | Conectividade, integrações, automação e dados, engenharia de software, ferramentas, IA aplicada | Estudo por área |
| `playbooks/` | Investigação de problemas por sintoma | Durante o trabalho |
| `kit/` | Scripts de diagnóstico e a ferramenta `oradiag` | Durante o trabalho |
| `referencias/` | Folhas de consulta, máscaras, erros ORA-, glossário (fonte em TOML) | Consulta rápida |
| `testes/`, `manutencao/` | Executor de scripts e verificadores | Qualidade |

Assunto novo: se é sobre a linguagem, vai na seção 01–16 correspondente; se é sobre uma área
do ecossistema, 17–22; se é procedimento para um sintoma, `playbooks/`; se é ferramenta pronta, `kit/`.
Cada assunto precisa ter relação clara com o ecossistema Oracle.

## Regras de conteúdo

- **Não invente.** Funções, parâmetros, views, opções de ferramenta, versões, resultados: só o
  que é documentado ou foi testado. Na dúvida, omita ou escreva que não foi verificado.
- **Marque a evidência** quando a afirmação não for trivial: **Documentado** (com link oficial),
  **Testado** (versão e data), **Recomendação** (com o motivo), **Depende do contexto** (de quê).
- **Versão:** alvo documental 19c, não homologado; marque RU mínima, `[21c+]`, `[23ai+]` etc., sem presumir suporte em releases intermediárias. Consulte [compatibilidade](referencias/06-compatibilidade-oracle.md). Cite licença quando aplicável
  (Enterprise Edition, Diagnostics/Tuning Pack, Partitioning, Advanced Security).
- **Ensine o porquê:** quando usar, quando evitar, alternativas, consequências, exceções.
  Boa prática não é regra absoluta.
- **Links internos relativos**; nunca referências textuais sem link (por exemplo, `seção 09, tópico 13`). Tópico termina com
  `## Veja também`.
- **Confidencialidade:** repositório público. Nada de nomes de clientes, tabelas proprietárias de
  ERPs, endereços internos, credenciais, dados pessoais. Exemplos fictícios sobre o schema de exemplo.
  Somente credenciais fictícias explicitamente destinadas a laboratórios descartáveis podem aparecer nos exemplos e no CI; nunca reutilize credenciais reais. Snapshots, DDL e logs empresariais também são potencialmente confidenciais. Para novos testes de configuração que não dependam de credencial fixa de laboratório, gere valores fictícios em tempo de execução e não os imprima; não grave literais com aparência de senha no código. Exceções históricas de scanner exigem evidência e aprovação individual do mantenedor.

## Regras de scripts `.sql`

- Cabeçalho padrão (CONVENCOES.md) com `-- Teste  : automatico | dba — motivo | manual — motivo`
  e, em script novo, `-- Validado: <versões e data>` ou `-- Validado: não executado — motivo`.
- O script deve deixar o schema **exatamente** como estava: objetos `tmp_` removidos e dados do
  schema de exemplo intactos (`ROLLBACK` — e **`ROLLBACK` antes de qualquer DDL** que venha depois
  de DML, porque DDL faz commit implícito).
- Erro intencional: declare `-- Erros esperados: ORA-01403` no cabeçalho e explique antes do comando. Para script sem erro esperado, declare `-- Erros esperados: nenhum`. O reconhecimento legado de códigos citados no corpo não é evidência suficiente; não o use em scripts novos.

## Validação obrigatória antes de concluir

```bash
python3 manutencao/verificar_links.py          # 0 links quebrados
python3 manutencao/converter_referencias.py    # 0 referências textuais pendentes
python3 manutencao/gerar_glossario.py          # depois de editar referencias/glossario/*.toml
python3 manutencao/gerar_catalogo.py           # depois de editar documentação
python3 manutencao/gerar_catalogo.py --verificar
python3 testes/executar_sql.py --container <c> --pdb <pdb> --senha-sys '<senha>' --laboratorio-descartavel --filtro <pasta>/
```

O executor exige um Oracle em container (ver [testes/README.md](testes/README.md)). Se não for
possível executar, diga isso explicitamente no relatório e no cabeçalho `-- Validado:`.

## Git

- Trabalhe em branch; nunca faça merge na `main` sem revisão humana.
- Commits coerentes por assunto, mensagem em português dizendo o que mudou e por quê.
- Antes do push, procure informação sensível (`grep -rniE "senha|password|@empresa|[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+"`).
- Atualize `CONTINUIDADE.md` ao concluir uma etapa.
