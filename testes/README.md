# Testes: execução real dos scripts

`executar_sql.py` roda cada `.sql` do repositório num Oracle de verdade, em container, e confere:

| Verificação | Como |
|---|---|
| Erro inesperado (contrato legado, em migração) | Códigos (em relatórios que declaram `erros como dado`, diagnósticos no início de linha continuam sendo verificados) `ORA-`/`PLS-`/`SP2-` da saída que o script **não cita** (em `-- Esperado:`, `RAISE_APPLICATION_ERROR(-20xxx` ou `EXCEPTION_INIT`). Linhas de detalhe do 23ai (`ORA-03301: (detalhes do erro ...)`) e avisos de compilação não contam |
| Compilação com erro | "criado com erros de compilação" sem o script tratar disso |
| Travamento | Timeout (padrão 180 s): espera por trava ou por entrada |
| Objetos deixados para trás, removidos ou recém-invalidos | Diferença em `USER_OBJECTS` antes/depois; preparações podem criar objetos, limpezas `99-*` podem remover apenas objetos fora do inventário inicial. |
| Dados de exemplo alterados | Impressão digital por tabela (`COUNT` + soma de `ORA_HASH(JSON_OBJECT(*))`) antes/depois |
| Testes de aceite | Linha com `FALHOU` na saída |

A classificação agora reprova retorno não zero, timeout, compilação inesperada, resíduos e dados alterados. O cabeçalho opcional `-- Erros esperados: ORA-00001` (ou `nenhum`) exige os códigos declarados; scripts antigos ainda usam o reconhecimento legado, que pode aceitar códigos mencionados fora de contexto. A migração integral e a reexecução em Oracle permanecem pendentes.

Testes unitários da classificação: `python3 -m unittest discover -s testes -p 'test_avaliacao.py' -v`.

O cabeçalho `-- Teste  :` classifica o script: `automatico` (padrão), `dba` (roda como SYSTEM) ou
`manual — motivo` (não roda: várias sessões, partes como DBA, SQLcl, arquivo no servidor).

## Como rodar

```bash
docker run -d --name ora21 -p 127.0.0.1:1521:1521 -e ORACLE_PASSWORD='<senha>' gvenzl/oracle-xe:21-slim
docker logs -f ora21      # até "DATABASE IS READY TO USE!"
python3 testes/executar_sql.py --container ora21 --pdb XEPDB1 --senha-sys '<senha>' --laboratorio-descartavel
```

- `--laboratorio-descartavel` é obrigatório. Confirma autorização, não certifica tecnicamente o ambiente; nunca execute em banco empresarial. A preparação recusa usuário existente e não mata sessões nem executa DROP USER. Use container novo ou `--sem-preparo` apenas em schema didático já instalado e autorizado.
- `--filtro 09-plsql` roda só os caminhos que contêm o texto; filtros que executam apenas limpeza não podem remover objetos do inventário inicial.
- `--usuario estudo_outro` usa outro usuário de estudo (nem todos os exemplos suportam nomes alternativos; prefira containers separados).
- Oracle 26ai Free: `gvenzl/oracle-free:slim`, `--pdb FREEPDB1`.
- O inventário anterior/posterior exige retorno válido, marcador de fim e as sete impressões digitais do schema didático. Após timeout, inventário inválido, retorno não zero ou resíduo que comprometa o isolamento, os scripts seguintes são registrados como bloqueados (não executados), sem limpeza destrutiva automática. O playbook 10 agora emite marcadores de etapa; o JSON preserva o trecho final da saída, incluindo stderr no timeout. Essas alterações foram exercitadas nas execuções do CI em 21c XE; situações específicas de falha e limpeza ainda precisam de cobertura adicional.
- Testes unitários no CI: `python3 -m unittest discover -s testes -p 'test_*.py' -v`.
- Relatório em Markdown e JSON na pasta `--saida` (padrão `testes/resultados/`).

O CI passa a executar uma matriz 21c XE 21.3.0 e 26ai Free 23.26.4, com relatórios separados e falhas independentes. As tags de versão explícitas reduzem deriva, mas não substituem digests imutáveis. O Oracle Container Registry distribui imagens oficiais 19c Enterprise Edition sujeitas aos termos aplicáveis; a homologação 19c exige infraestrutura descartável autorizada e continua pendente. Veja [compatibilidade Oracle](../referencias/06-compatibilidade-oracle.md). Um script que apenas encerra na guarda de versão (exemplo de VECTOR no 21c) não comprova execução da funcionalidade.

A checagem de status usa [USER_OBJECTS/ALL_OBJECTS](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_OBJECTS.html). Ela detecta remoção e novos estados INVALID no inventário visível, não mudanças de DDL que preservam nome/status nem todos os objetos gerados. Não garante rollback de DDL. Novos testes aguardam CI.

## Resultados registrados

[resultados/](resultados/) guarda os relatórios das execuções completas.
