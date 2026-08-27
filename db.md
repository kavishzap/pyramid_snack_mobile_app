## Table `tenants`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `owner_id` | `uuid` |  Unique |
| `slug` | `text` |  Unique |
| `name` | `text` |  |
| `address` | `text` |  |
| `phone` | `text` |  |
| `email` | `text` |  |
| `brn` | `text` |  |
| `vat_registered` | `bool` |  |
| `vat_number` | `text` |  |
| `logo_url` | `text` |  |
| `currency_code` | `bpchar` |  |
| `vat_rate` | `numeric` |  |
| `corporate_tax_rate` | `numeric` |  |
| `is_active` | `bool` |  |
| `created_at` | `timestamptz` |  |
| `updated_at` | `timestamptz` |  |

## Table `categories`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `tenant_id` | `uuid` |  |
| `name` | `text` |  |
| `description` | `text` |  |
| `sort_order` | `int4` |  |
| `created_at` | `timestamptz` |  |
| `updated_at` | `timestamptz` |  |

## Table `menu_items`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `tenant_id` | `uuid` |  |
| `category_id` | `uuid` |  Nullable |
| `name` | `text` |  |
| `description` | `text` |  |
| `allow_add_on` | `bool` |  |
| `selling_price` | `numeric` |  |
| `manufactured_price` | `numeric` |  |
| `available_day` | `bool` |  |
| `available_night` | `bool` |  |
| `available_happy_hour` | `bool` |  |
| `is_active` | `bool` |  |
| `created_at` | `timestamptz` |  |
| `updated_at` | `timestamptz` |  |

## Table `dining_tables`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `tenant_id` | `uuid` |  |
| `table_number` | `int4` |  |
| `capacity` | `int4` |  |
| `is_active` | `bool` |  |
| `created_at` | `timestamptz` |  |
| `updated_at` | `timestamptz` |  |

## Table `orders`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `tenant_id` | `uuid` |  |
| `order_number` | `text` |  |
| `client_name` | `text` |  |
| `table_number` | `int4` |  |
| `dining_table_id` | `uuid` |  Nullable |
| `status` | `order_status` |  |
| `order_date` | `date` |  |
| `order_time` | `time` |  |
| `total_amount` | `numeric` |  |
| `notes` | `text` |  |
| `created_by` | `uuid` |  Nullable |
| `created_at` | `timestamptz` |  |
| `updated_at` | `timestamptz` |  |

## Table `order_lines`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `tenant_id` | `uuid` |  |
| `order_id` | `uuid` |  |
| `menu_item_id` | `uuid` |  Nullable |
| `name` | `text` |  |
| `qty` | `numeric` |  |
| `unit_price` | `numeric` |  |
| `line_total` | `numeric` |  |
| `sort_order` | `int4` |  |
| `created_at` | `timestamptz` |  |

## Table `order_line_addons`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `tenant_id` | `uuid` |  |
| `order_line_id` | `uuid` |  |
| `menu_item_id` | `uuid` |  Nullable |
| `name` | `text` |  |
| `price` | `numeric` |  |
| `created_at` | `timestamptz` |  |

## Table `expense_categories`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `tenant_id` | `uuid` |  Nullable |
| `name` | `text` |  |
| `bucket` | `expense_bucket` |  |
| `is_active` | `bool` |  |
| `created_at` | `timestamptz` |  |

## Table `expenses`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `tenant_id` | `uuid` |  |
| `expense_date` | `date` |  |
| `category_id` | `uuid` |  |
| `notes` | `text` |  |
| `total_amount` | `numeric` |  |
| `created_by` | `uuid` |  Nullable |
| `created_at` | `timestamptz` |  |
| `updated_at` | `timestamptz` |  |

## Table `expense_lines`

### Columns

| Name | Type | Constraints |
|------|------|-------------|
| `id` | `uuid` | Primary |
| `tenant_id` | `uuid` |  |
| `expense_id` | `uuid` |  |
| `description` | `text` |  |
| `qty` | `numeric` |  |
| `unit_amount` | `numeric` |  |
| `line_total` | `numeric` |  Nullable |
| `sort_order` | `int4` |  |
| `created_at` | `timestamptz` |  |

## Custom Types / Enums

### `expense_bucket`

`cogs` | `distribution` | `admin` | `other`

### `order_status`

`new` | `completed` | `cancelled`

## RLS Policies

### `tenants`

| Policy | Command | Roles | Action | USING | WITH CHECK |
|--------|---------|-------|--------|-------|------------|
| `tenants_select` | SELECT | public | PERMISSIVE | `(owner_id = auth.uid())` | — |
| `tenants_update` | UPDATE | public | PERMISSIVE | `(owner_id = auth.uid())` | — |

### `categories`

| Policy | Command | Roles | Action | USING | WITH CHECK |
|--------|---------|-------|--------|-------|------------|
| `categories_all` | ALL | public | PERMISSIVE | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` |

### `menu_items`

| Policy | Command | Roles | Action | USING | WITH CHECK |
|--------|---------|-------|--------|-------|------------|
| `menu_items_all` | ALL | public | PERMISSIVE | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` |

### `dining_tables`

| Policy | Command | Roles | Action | USING | WITH CHECK |
|--------|---------|-------|--------|-------|------------|
| `dining_tables_all` | ALL | public | PERMISSIVE | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` |

### `orders`

| Policy | Command | Roles | Action | USING | WITH CHECK |
|--------|---------|-------|--------|-------|------------|
| `orders_all` | ALL | public | PERMISSIVE | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` |

### `order_lines`

| Policy | Command | Roles | Action | USING | WITH CHECK |
|--------|---------|-------|--------|-------|------------|
| `order_lines_all` | ALL | public | PERMISSIVE | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` |

### `order_line_addons`

| Policy | Command | Roles | Action | USING | WITH CHECK |
|--------|---------|-------|--------|-------|------------|
| `order_line_addons_all` | ALL | public | PERMISSIVE | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` |

### `expense_categories`

| Policy | Command | Roles | Action | USING | WITH CHECK |
|--------|---------|-------|--------|-------|------------|
| `expense_categories_select` | SELECT | public | PERMISSIVE | `((tenant_id IS NULL) OR (tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids)))` | — |
| `expense_categories_write` | ALL | public | PERMISSIVE | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` |

### `expenses`

| Policy | Command | Roles | Action | USING | WITH CHECK |
|--------|---------|-------|--------|-------|------------|
| `expenses_all` | ALL | public | PERMISSIVE | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` |

### `expense_lines`

| Policy | Command | Roles | Action | USING | WITH CHECK |
|--------|---------|-------|--------|-------|------------|
| `expense_lines_all` | ALL | public | PERMISSIVE | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` | `(tenant_id IN ( SELECT user_tenant_ids() AS user_tenant_ids))` |

