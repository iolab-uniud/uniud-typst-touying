-- Un negozio inventato, per gli esempi di `run-box`.
CREATE TABLE product (
  code     TEXT PRIMARY KEY,
  name     TEXT NOT NULL,
  price    REAL NOT NULL,
  in_stock INTEGER CHECK (in_stock >= 0)
) STRICT;

INSERT INTO product VALUES
  ('P-1', 'Lampada',    34.90, 12),
  ('P-2', 'Sedia',     149.00,  0),
  ('P-3', 'Scrivania', 459.00,  2),
  ('P-4', 'Monitor',   229.00,  NULL),
  ('P-5', 'Tastiera',   59.50,  7);
