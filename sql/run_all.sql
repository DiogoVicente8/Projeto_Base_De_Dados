-- Cria a base de dados do zero, pela ordem certa.
-- Uso (a partir da pasta sql/):
--   psql -U postgres -d Alojamento -f run_all.sql
-- ON_ERROR_STOP e a transação impedem uma recriação parcialmente aplicada.
-- Windows: definir PGCLIENTENCODING=UTF8 antes de correr (ver README).

\set ON_ERROR_STOP on
\encoding UTF8

BEGIN;

\echo '== 1. Apagar tabelas existentes'
\ir drop.sql

\echo '== 2. Tabelas do nucleo (Diogo)'
\ir Table.sql

\echo '== 3. Tabelas de servicos e pagamentos (Joao)'
\ir servicos_pagamentos.sql

\echo '== 4. Vistas'
\ir vistas.sql

\echo '== 5. Dados de povoamento'
\ir ../dados/povoamento_nucleo.sql
\ir ../dados/povoamento_servicos.sql

\echo '== 6. Triggers'
\ir triggers.sql
\ir triggers_vendas.sql

\echo '== 7. Roles'
\ir roles.sql

COMMIT;

\echo '== Base de dados criada.'