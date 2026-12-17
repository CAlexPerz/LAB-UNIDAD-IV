--sesion B
BEGIN;
UPDATE ventas SET importe = importe + 1 WHERE id = 1;
ROLLBACK;