CREATE TABLE Ventas (
id SERIAL PRIMARY KEY,
idcliente INT NOT NULL,
fecha_venta DATE NOT NULL,
importe NUMERIC(10, 2) NOT NULL,
estado VARCHAR(15) NOT NULL CHECK (estado IN ('Pagada', 'Pendiente')),
ciudad VARCHAR(30) NOT NULL CHECK (ciudad IN ('Culiacan', 'Los Mochis', 'Guasave', 'Guamuchil', 'Mazatlan')));

select * from ventas;

INSERT INTO Ventas (idcliente, fecha_venta, importe, estado, ciudad)
SELECT
floor(random() * 2000 + 1)::INT,
DATE '2025-01-01' + floor(random() * 699)::INT,
round((random() * 14950 + 50)::NUMERIC, 2),
(ARRAY['Pagada', 'Pendiente']) [floor(random() * 2 + 1)::INT],
(ARRAY['Culiacan', 'Los Mochis', 'Guasave', 'Guamuchil', 'Mazatlan'])
[floor(random() * 5 + 1)::INT]
FROM generate_series(1, 50000);

SELECT ciudad, COUNT(*) AS total_ventas FROM ventas GROUP BY ciudad;

INSERT INTO ventas (idcliente, fecha_venta, importe, estado, ciudad) VALUES
(101, DATE '2026-01-10', 850.00, 'Pagada', 'Culiacan'),
(102, DATE '2026-01-11', 320.50, 'Pendiente', 'Mazatlan'),
(101, DATE '2026-02-02', 1200.00, 'Pagada', 'Culiacan');

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM ventas WHERE idcliente = 101;

SELECT datname, xact_commit, xact_rollback, tup_inserted, tup_updated, tup_deleted
FROM pg_stat_database WHERE datname = current_database();

SELECT pid, usename, state, wait_event_type, wait_event, 
query FROM pg_stat_activity WHERE datname = current_database();

SELECT pg_size_pretty(pg_database_size(current_database()));

