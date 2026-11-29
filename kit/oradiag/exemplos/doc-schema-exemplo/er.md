# Relacionamentos de LAB_KIT

```mermaid
erDiagram
    CATEGORIAS {
        NUMBER id_categoria PK
        VARCHAR2 nome
        NUMBER id_categoria_pai FK
    }
    CLIENTES {
        NUMBER id_cliente PK
        VARCHAR2 nome
        CHAR tipo_pessoa
        VARCHAR2 documento
        VARCHAR2 email
        VARCHAR2 cidade
        CHAR uf
        DATE data_cadastro
        NUMBER limite_credito
        CHAR ativo
    }
    DEPARTAMENTOS {
        NUMBER id_departamento PK
        VARCHAR2 nome
        VARCHAR2 cidade
    }
    FUNCIONARIOS {
        NUMBER id_funcionario PK
        VARCHAR2 nome
        VARCHAR2 email
        VARCHAR2 cargo
        NUMBER salario
        NUMBER pct_comissao
        DATE data_admissao
        NUMBER id_gerente FK
        NUMBER id_departamento FK
    }
    ITENS_PEDIDO {
        NUMBER id_pedido PK,FK
        NUMBER nr_item PK
        NUMBER id_produto FK
        NUMBER quantidade
        NUMBER preco_unitario
        NUMBER pct_desconto
    }
    PEDIDOS {
        NUMBER id_pedido PK
        NUMBER id_cliente FK
        NUMBER id_vendedor FK
        DATE data_pedido
        VARCHAR2 status
        VARCHAR2 observacao
    }
    PRODUTOS {
        NUMBER id_produto PK
        VARCHAR2 nome
        NUMBER id_categoria FK
        VARCHAR2 unidade
        NUMBER preco_unitario
        CHAR ativo
    }
    CATEGORIAS |o--o{ CATEGORIAS : "fk_categorias_pai"}
    DEPARTAMENTOS |o--o{ FUNCIONARIOS : "fk_funcionarios_depto"}
    FUNCIONARIOS |o--o{ FUNCIONARIOS : "fk_funcionarios_gerente"}
    PEDIDOS ||--o{ ITENS_PEDIDO : "fk_itens_pedido_pedido"}
    PRODUTOS ||--o{ ITENS_PEDIDO : "fk_itens_pedido_produto"}
    CLIENTES ||--o{ PEDIDOS : "fk_pedidos_cliente"}
    FUNCIONARIOS |o--o{ PEDIDOS : "fk_pedidos_vendedor"}
    CATEGORIAS ||--o{ PRODUTOS : "fk_produtos_categoria"}
```
