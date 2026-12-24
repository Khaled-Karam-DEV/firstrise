-- The invented bakery. Customers join with "marrow". Whoever opens the app first with "marrow-baker-first" becomes the baker, once.
-- Change both before you use this anywhere public.
with b as (insert into bakeries (name, code_hash) values ('Marrow Lane', fingerprint('marrow')) returning id)
insert into baker_links select fingerprint('marrow-baker-first'), id from b;
