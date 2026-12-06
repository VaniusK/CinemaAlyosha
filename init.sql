DROP SCHEMA public CASCADE;
CREATE SCHEMA public;

\i scripts/01_schema.sql
\i scripts/02_seed.sql
\i scripts/03_triggers.sql