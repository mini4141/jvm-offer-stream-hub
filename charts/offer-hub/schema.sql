CREATE TABLE IF NOT EXISTS offer (
  id         BIGINT PRIMARY KEY,
  sku        VARCHAR(64) NOT NULL,
  price      NUMERIC(12,2) NOT NULL,
  stock      INTEGER NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL
);
CREATE TABLE IF NOT EXISTS orders (
  id         BIGSERIAL PRIMARY KEY,
  offer_id   BIGINT NOT NULL,
  qty        INTEGER NOT NULL,
  price      NUMERIC(12,2) NOT NULL,
  status     VARCHAR(16) NOT NULL,
  created_at TIMESTAMPTZ NOT NULL
);
