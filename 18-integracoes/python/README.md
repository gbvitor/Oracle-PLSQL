# Exemplos em Python

Explicação, resultados e armadilhas: [02 — Python com python-oracledb](../02-python.md).

```bash
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt        # + requirements-df.txt para o DataFrame
export ORA_USER=estudo ORA_PASSWORD=... ORA_DSN=localhost:1521/FREEPDB1
python exemplos.py
pytest -v
```

Pré-requisito: schema de exemplo e [00-preparar.sql](../00-preparar.sql) no usuário.
