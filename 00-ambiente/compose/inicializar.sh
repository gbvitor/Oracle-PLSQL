#!/bin/bash
# Executado uma vez pela imagem gvenzl, na criação do banco.
# Cria o usuário de estudo e carrega o schema de exemplo no PDB.
set -e
cd /lab/00-ambiente
sqlplus -s -L "system/\"${ORACLE_PASSWORD}\"@localhost/${PDB}" @01-criar-usuario.sql < /dev/null
sqlplus -s -L "estudo/Estudo#2026@localhost/${PDB}" @instalar.sql < /dev/null
