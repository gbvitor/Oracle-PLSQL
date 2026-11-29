# Modelo de registro de investigação

Copie este modelo para cada investigação (num chamado, numa wiki, num arquivo do repositório interno). Um bom registro serve para três pessoas: quem decide a correção hoje, quem revisa depois, e você mesmo daqui a seis meses, quando o problema voltar.

Mantenha separados **fato**, **inferência** e **hipótese**. "A consulta devolveu 3 linhas" é fato; "logo, a rotina X não atualiza o saldo" é inferência; "talvez seja a integração" é hipótese até ser testada.

Não coloque dados pessoais, senhas, nomes de servidores internos nem dados de clientes no registro: identifique linhas por id técnico.

---

```markdown
# [Título curto: sintoma + objeto] — AAAA-MM-DD

## 1. Sintoma
- Relatado por / em: (chamado, área, data e hora)
- Descrição na palavra de quem relatou:
- Mensagem de erro completa (com a pilha ORA-06512, se houver):
- Ambiente: (produção / homologação; banco, schema, versão)
- Desde quando: (primeira ocorrência conhecida)
- Alcance: (um registro / um cliente / uma filial / todos)

## 2. Estrutura envolvida
| Objeto | Tipo | Papel no problema | Como foi identificado |
|---|---|---|---|
| | | | |

## 3. Hipóteses
| # | Hipótese | Teste (consulta/arquivo) | Resultado | Situação |
|---|---|---|---|---|
| H1 | | | | confirmada / refutada / aberta |
| H2 | | | | |

## 4. Evidências
Para cada evidência: o SQL (ou referência ao arquivo), quando rodou, onde, e o resultado
resumido. Anexe saídas longas em arquivo.

## 5. Causa
- Causa provada:
- Linhas afetadas: (quantidade, critério que as identifica)
- Resíduo não explicado: (deve ser zero; se não for, a investigação não terminou)
- Grau de certeza: (provado / provável / hipótese) e por quê

## 6. Correção
- O que será alterado (objetos, linhas):
- Backup: (tabela/arquivo, data)
- Script de correção: (arquivo, versão)
- Retorno: (script, testado em ___ em AAAA-MM-DD)
- Aprovado por: (nome/área, data)
- Executado por / quando:

## 7. Validação
- Verificações feitas depois da correção e resultado:
- Reverificação após N dias:

## 8. Prevenção
- O que impede a recorrência (constraint, teste, monitoramento, mudança de processo):
- Responsável e prazo:

## 9. Aprendizado
- O que tornaria esta investigação mais rápida da próxima vez:
- Conhecimento a registrar (semântica de campo, regra de negócio, armadilha):
```

---

## Exemplo resumido

> **Saldo divergente do produto 1 no depósito 1 — 2026-03-12**
>
> **Sintoma.** Almoxarifado relata 10 unidades na prateleira; tela mostra 15. Reclamação sobre um produto, um depósito.
>
> **Hipóteses.** H1 saldo gravado ≠ soma dos movimentos — *confirmada* (15 × 10). H2 movimento faltando — *refutada* (físico = soma dos movimentos). H3 reserva presa — *refutada* (nenhuma reserva ativa). H4 *lost update* entre duas saídas — *refutada* (nenhuma saída concorrente no período).
>
> **Evidências.** Consulta 1 do [playbook 04](04-integridade-de-estoque.md): divergência de 5. Kardex recalculado: a divergência é exatamente o movimento de ajuste de −5 lançado em 10/03 pela importação do inventário; antes dele, saldo gravado e soma batiam (conferido pela foto do saldo de 09/03).
>
> **Causa (provada).** A rotina de importação de inventário grava o movimento e não atualiza o saldo. Reproduzido em homologação com um ajuste fictício: movimento gravado, saldo inalterado. Outros 14 produtos importados no mesmo lote têm a mesma divergência (consulta 1 sem filtro).
>
> **Correção.** Saldo dos 15 produtos recalculado pelos movimentos, com backup `saldos_bkp_20260312`; retorno testado em homologação. Prevenção: a importação passa a usar a mesma rotina de movimento das telas (chamado de desenvolvimento aberto) e um job diário compara saldo × movimentos.

## Veja também

- [Playbooks de investigação](README.md)
- [Playbook 12 — Implantação controlada](12-teste-producao-implantacao.md)
