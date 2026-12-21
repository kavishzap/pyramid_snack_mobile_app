-- Open-order modification for Lokal POS.
-- Run in the Supabase SQL editor before using Modify on the tablet.

ALTER TABLE order_lines
  ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'sent';

ALTER TABLE order_lines
  DROP CONSTRAINT IF EXISTS order_lines_status_check;

ALTER TABLE order_lines
  ADD CONSTRAINT order_lines_status_check
  CHECK (status IN ('sent', 'served', 'cancelled'));

ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS kitchen_done boolean NOT NULL DEFAULT false;

NOTIFY pgrst, 'reload schema';
