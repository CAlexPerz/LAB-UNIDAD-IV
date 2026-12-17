BEGIN;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT * FROM ventas WHERE idcliente=101;
COMMIT;

SELECT pid, wait_event_type, wait_event, state, query
FROM pg_stat_activity WHERE wait_event_type='Lock';

SELECT id FROM ventas WHERE id IN (1, 2);
--sesion A
BEGIN;
UPDATE ventas SET importe = importe + 1 WHERE id = 1;
ROLLBACK;

BEGIN;
UPDATE ventas SET importe = importe + 1 WHERE id = 1;