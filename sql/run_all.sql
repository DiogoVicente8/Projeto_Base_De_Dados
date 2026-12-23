-- Cria a base de dados do zero, pela ordem certa.
-- Uso: psql -U postgres -d hotel -f sql/run_all.sql
-- ON_ERROR_STOP e a transação impedem uma recriação parcialmente aplicada.

\set ON_ERROR_STOP on
\encoding UTF8

BEGIN;

\echo '== 1. Apagar tabelas existentes'
\ir drop.sql

\echo '== 2. Tabelas do núcleo (Diogo)'
\ir Table.sql

\echo '== 3. Tabelas de serviços e pagamentos (João)'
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
