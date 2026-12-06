build:
	PGPASSWORD='admin' psql -h localhost -U postgres -d cinema_db -v ON_ERROR_STOP=1 -f init.sql