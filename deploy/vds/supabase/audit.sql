-- Records every statement run as postgres or supabase_admin: the roles people
-- use by hand (psql, migrate.sh, backups). The app connects as authenticator
-- and is not recorded. Safe to run again. Takes effect for new sessions.
-- log_min_messages is warning (compose.yml), so the records are warnings too.
alter role postgres set pgaudit.log = 'read, write, ddl, role';
alter role postgres set pgaudit.log_level = 'warning';
alter role postgres set pgaudit.log_relation = 'on';
alter role postgres set pgaudit.log_parameter = 'off';
alter role supabase_admin set pgaudit.log = 'read, write, ddl, role';
alter role supabase_admin set pgaudit.log_level = 'warning';
alter role supabase_admin set pgaudit.log_relation = 'on';
alter role supabase_admin set pgaudit.log_parameter = 'off';
