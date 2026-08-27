-- Order discount support for Lokal POS
-- Run in Supabase SQL editor.

-- 1) Store subtotal (before discount) and discount on each order.
--    total_amount remains the amount collected (subtotal - discount).
ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS subtotal_amount numeric,
  ADD COLUMN IF NOT EXISTS discount_amount numeric NOT NULL DEFAULT 0;

UPDATE orders
SET
  subtotal_amount = COALESCE(subtotal_amount, total_amount, 0),
  discount_amount = COALESCE(discount_amount, 0)
WHERE subtotal_amount IS NULL;

ALTER TABLE orders
  ALTER COLUMN subtotal_amount SET DEFAULT 0,
  ALTER COLUMN subtotal_amount SET NOT NULL;

ALTER TABLE orders
  DROP CONSTRAINT IF EXISTS orders_discount_non_negative;
ALTER TABLE orders
  ADD CONSTRAINT orders_discount_non_negative
  CHECK (discount_amount >= 0);

ALTER TABLE orders
  DROP CONSTRAINT IF EXISTS orders_discount_lte_subtotal;
ALTER TABLE orders
  ADD CONSTRAINT orders_discount_lte_subtotal
  CHECK (discount_amount <= subtotal_amount);

ALTER TABLE orders
  DROP CONSTRAINT IF EXISTS orders_total_matches_discount;
ALTER TABLE orders
  ADD CONSTRAINT orders_total_matches_discount
  CHECK (ABS(total_amount - (subtotal_amount - discount_amount)) < 0.01);

-- 2) Sales discounts GL account (contra-income, same type as 4000 Restaurant sales).
INSERT INTO gl_accounts (
  tenant_id,
  code,
  name,
  account_type,
  is_control,
  is_system,
  is_active
)
SELECT
  t.id,
  '4090',
  'Sales discounts',
  'income',
  FALSE,
  TRUE,
  TRUE
FROM tenants t
WHERE NOT EXISTS (
  SELECT 1
  FROM gl_accounts g
  WHERE g.tenant_id = t.id AND g.code = '4090'
);
