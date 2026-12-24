-- The invented bakery. The last line shows its two codes, new every time. Keep them: only fingerprints are stored.
-- Customers join with the first. Whoever opens the app first with the second becomes the baker, once, within a week.
with c as materialized (select new_code() as customers, new_code() as baker),
b as (insert into bakeries (name, code_hash) select 'Marrow Lane', fingerprint(c.customers) from c returning id),
l as (insert into baker_links select fingerprint(c.baker), b.id from b, c)
select customers as customer_code, baker as baker_code from c;
