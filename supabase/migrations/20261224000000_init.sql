-- Firstrise. Nobody writes to a table directly: every change goes through a function below. The two promises are kept by
-- the tables themselves. An oven's places are rows and a loaf has to sit on one, so there can't be a loaf too many.
-- And once the door is shut, a trigger refuses any change to what's inside, whoever asks.
create table bakeries (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(btrim(name)) between 1 and 60),
  zone text not null default 'Europe/London',
  shuts time not null default '21:00', ready text not null default '7:30',
  places integer not null default 12 check (places between 1 and 24),
  code_hash text not null unique -- printed in the shop, for customers
);
create table members (
  user_id uuid primary key references auth.users on delete cascade,
  bakery_id uuid not null references bakeries on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 30),
  baker boolean not null default false
);
create table baker_links (hash text primary key, bakery_id uuid not null references bakeries on delete cascade, expires_at timestamptz not null default now() + interval '7 days'); -- only fingerprints, and each works once
create table tries (user_id uuid primary key references auth.users on delete cascade, n integer not null default 1, since timestamptz not null default now());
create table ovens (
  id uuid primary key default gen_random_uuid(),
  bakery_id uuid not null references bakeries on delete cascade,
  day date not null,
  shuts timestamptz not null,
  stage text not null default 'open' check (stage in ('open', 'shut', 'out')),
  version integer not null default 0, -- goes up when anything inside changes, which is all the others are told
  unique (bakery_id, day)
);
create table places (oven_id uuid not null references ovens on delete cascade, place integer not null check (place between 0 and 23), primary key (oven_id, place));

create function good_mark(m jsonb) returns boolean language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(m) <> 'array' or length(m::text) > 9000 or jsonb_array_length(m) not between 1 and 24 then false else
    (select bool_and(case when jsonb_typeof(s) <> 'array' then false else jsonb_array_length(s) % 2 = 0 and
      (select coalesce(bool_and(case when jsonb_typeof(n) = 'number' then abs(n::text::numeric) <= 1000 else false end), true) from jsonb_array_elements(s) n) end) from jsonb_array_elements(m) s)
    and (select max(case when jsonb_typeof(s) = 'array' then jsonb_array_length(s) else 0 end) from jsonb_array_elements(m) s) >= 4 end
$$;
create table loaves (
  id uuid primary key,
  oven_id uuid not null, place integer not null,
  owner uuid references members on delete set null, -- nobody, once a customer has been forgotten
  kind text not null check (kind in ('country', 'rye', 'seeded')),
  mark jsonb not null check (good_mark(mark)),
  collected_at timestamptz,
  unique (oven_id, place), unique (oven_id, owner),
  foreign key (oven_id, place) references places on delete restrict
);

create function is_open(o ovens) returns boolean language sql stable set search_path = '' as $$ select o.stage = 'open' and now() < o.shuts $$;
create function door() returns trigger language plpgsql security definer set search_path = '' as $$
declare o public.ovens;
begin
  -- Whoever shuts the door waits for this, and this waits for them.
  select * into o from public.ovens where id = coalesce(new.oven_id, old.oven_id) for update;
  if tg_op = 'UPDATE' and new.oven_id <> old.oven_id then raise exception 'shut'; end if;
  -- Someone who's forgotten leaves their loaf behind, exactly as it was, without a name.
  if tg_op = 'UPDATE' and old.owner is not null and new.owner is null and (new.id, new.place, new.kind, new.mark, new.collected_at) is not distinct from (old.id, old.place, old.kind, old.mark, old.collected_at)
    and not exists (select from public.members where user_id = old.owner) then
    update public.ovens set version = version + 1 where id = o.id;
    return new;
  end if;
  if not public.is_open(o) and not (tg_op = 'UPDATE' and o.stage = 'out' and (new.place, new.owner, new.kind, new.mark) is not distinct from (old.place, old.owner, old.kind, old.mark)) then raise exception 'shut'; end if;
  update public.ovens set version = version + 1 where id = o.id;
  return coalesce(new, old);
end $$;
create trigger door before insert or update or delete on loaves for each row execute function door();
-- Deleting a customer is all it takes to forget them: their loaf comes out of any oven that's still open.
create function leave() returns trigger language plpgsql security definer set search_path = '' as $$
begin delete from public.loaves l using public.ovens o where o.id = l.oven_id and l.owner = old.user_id and public.is_open(o); return old; end $$;
create trigger leave before delete on members for each row execute function leave();
-- And a shut door stays shut.
create function one_way() returns trigger language plpgsql set search_path = '' as $$
begin
  if array_position(array['open', 'shut', 'out'], new.stage) < array_position(array['open', 'shut', 'out'], old.stage) or (old.stage <> 'open' and new.shuts <> old.shuts) then raise exception 'shut'; end if;
  return new;
end $$;
create trigger one_way before update on ovens for each row execute function one_way();

alter table bakeries enable row level security; alter table members enable row level security; alter table baker_links enable row level security; alter table tries enable row level security;
alter table ovens enable row level security; alter table places enable row level security; alter table loaves enable row level security;
revoke all on all tables in schema public from anon, authenticated;
grant select on ovens to authenticated;

create function me() returns members language sql stable security definer set search_path = '' as $$ select m from public.members m where m.user_id = (select auth.uid()) $$;
create policy ours on ovens for select to authenticated using (bakery_id = ((select me())).bakery_id);
create function must_be(baker boolean) returns members language plpgsql stable security definer set search_path = '' as $$
declare m public.members := public.me();
begin if m.user_id is null or (must_be.baker and not m.baker) then raise exception 'notYours'; end if; return m; end $$;

create function ready_ovens(b bakeries) returns void language plpgsql security definer set search_path = '' as $$
declare d date; o uuid;
begin
  for d in select ((now() at time zone b.zone)::date + g) from generate_series(0, 2) g loop
    insert into public.ovens (bakery_id, day, shuts) values (b.id, d, ((d - 1) + b.shuts) at time zone b.zone) on conflict do nothing returning id into o;
    if o is not null then insert into public.places select o, g from generate_series(0, b.places - 1) g; end if;
  end loop;
end $$;
create function my_bakery() returns jsonb language plpgsql security definer set search_path = '' as $$
declare m public.members := public.me(); b public.bakeries;
begin
  if m.user_id is null then return null; end if;
  select * into b from public.bakeries where id = m.bakery_id;
  perform public.ready_ovens(b);
  return jsonb_build_object('now', clock_timestamp(), 'name', b.name, 'ready', b.ready, 'baker', m.baker, 'me', m.name, 'ovens', (
    select jsonb_agg(jsonb_build_object('day', o.day, 'shuts', o.shuts, 'stage', case when o.stage = 'open' and not public.is_open(o) then 'shut' else o.stage end,
      'places', (select count(*) from public.places p where p.oven_id = o.id),
      'loaves', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'place', l.place, 'kind', l.kind, 'mark', l.mark, 'collected', l.collected_at is not null, 'mine', l.owner is not distinct from m.user_id,
        'name', case when m.baker then coalesce(w.name, 'No name') end) order by l.place) from public.loaves l left join public.members w on w.user_id = l.owner where l.oven_id = o.id), '[]')) order by o.day)
    from public.ovens o where o.bakery_id = b.id and o.day between (now() at time zone b.zone)::date and (now() at time zone b.zone)::date + 2));
end $$;

create function put_loaf(on_day date, loaf uuid, kind text, mark jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare m public.members := public.must_be(false); o public.ovens; had public.loaves; free integer;
begin
  select * into o from public.ovens where bakery_id = m.bakery_id and day = on_day for update;
  if o.id is null then raise exception 'gone'; end if;
  if not public.is_open(o) then raise exception 'shut'; end if;
  select * into had from public.loaves where id = loaf;
  if had.id is not null then
    if had.owner is distinct from m.user_id or had.oven_id <> o.id then raise exception 'notYours'; end if;
    update public.loaves l set kind = put_loaf.kind, mark = put_loaf.mark where l.id = loaf;
    return;
  end if;
  if exists (select from public.loaves l where l.oven_id = o.id and l.owner = m.user_id) then raise exception 'twice'; end if;
  select p.place into free from public.places p where p.oven_id = o.id and not exists (select from public.loaves l where l.oven_id = o.id and l.place = p.place) order by p.place limit 1;
  if free is null then raise exception 'full'; end if;
  insert into public.loaves (id, oven_id, place, owner, kind, mark) values (loaf, o.id, free, m.user_id, put_loaf.kind, put_loaf.mark);
exception when check_violation or not_null_violation then raise exception 'unknown'; end $$;
create function take_out(loaf uuid) returns void language plpgsql security definer set search_path = '' as $$
declare m public.members := public.must_be(false);
begin delete from public.loaves where id = loaf and owner = m.user_id; end $$; -- the trigger says no once it's shut
create function remove_loaf(loaf uuid) returns void language plpgsql security definer set search_path = '' as $$
declare m public.members := public.must_be(true);
begin
  delete from public.loaves l using public.ovens o where l.id = loaf and o.id = l.oven_id and o.bakery_id = m.bakery_id;
  if not found then raise exception 'gone'; end if;
end $$; -- the same trigger, so only while it's open
create function move_oven(on_day date, to_stage text) returns void language plpgsql security definer set search_path = '' as $$
declare m public.members := public.must_be(true); o public.ovens; was text;
begin
  select * into o from public.ovens where bakery_id = m.bakery_id and day = on_day for update;
  was := case when o.stage = 'open' and not public.is_open(o) then 'shut' else o.stage end;
  if was = to_stage and o.stage = to_stage then return; end if;
  if not ((was, to_stage) in (('open', 'shut'), ('shut', 'shut'), ('shut', 'out'))) then raise exception 'shut'; end if;
  update public.ovens set stage = to_stage, version = version + 1 where id = o.id;
end $$;
create function hand_over(loaf uuid) returns void language plpgsql security definer set search_path = '' as $$
declare m public.members := public.must_be(true);
begin
  if not exists (select from public.loaves l join public.ovens o on o.id = l.oven_id where l.id = loaf and o.bakery_id = m.bakery_id) then raise exception 'gone'; end if;
  if exists (select from public.loaves l join public.ovens o on o.id = l.oven_id where l.id = loaf and o.stage <> 'out') then raise exception 'shut'; end if;
  update public.loaves set collected_at = coalesce(collected_at, now()) where id = loaf;
end $$;
create function set_places(on_day date, n integer) returns void language plpgsql security definer set search_path = '' as $$
declare m public.members := public.must_be(true); o public.ovens;
begin
  select * into o from public.ovens where bakery_id = m.bakery_id and day = on_day for update;
  if o.id is null then raise exception 'gone'; end if;
  if not public.is_open(o) then raise exception 'shut'; end if;
  if n not between 1 and 24 then raise exception 'full'; end if;
  delete from public.places where oven_id = o.id and place >= n; -- a place with a loaf on it can't go
  insert into public.places select o.id, g from generate_series(0, n - 1) g on conflict do nothing;
  update public.ovens set version = version + 1 where id = o.id;
exception when foreign_key_violation or restrict_violation then raise exception 'full'; end $$;

create function fingerprint(code text) returns text language sql immutable set search_path = '' as $$ select encode(sha256(convert_to(regexp_replace(lower(code), '[^a-z0-9]', '', 'g'), 'UTF8')), 'hex') $$;
create function new_code() returns text language sql volatile set search_path = '' as $$ select regexp_replace(right(replace(gen_random_uuid()::text, '-', ''), 16), '(....)(?=.)', '\1-', 'g') $$;
-- Says why a code didn't work, or nothing when it did. It doesn't raise, because that would also undo the counting.
-- Five wrong codes, then a quarter of an hour's wait. A new sign-in starts a new count, so the codes themselves are long.
create function join_bakery(called text, code text) returns text language plpgsql security definer set search_path = '' as $$
declare b uuid; l public.baker_links; tried integer;
begin
  if auth.uid() is null or exists (select from public.members where user_id = auth.uid()) then raise exception 'notYours'; end if;
  insert into public.tries as t (user_id) values (auth.uid()) on conflict (user_id) do update set
    n = case when t.since < now() - interval '15 minutes' then 1 else t.n + 1 end,
    since = case when t.since < now() - interval '15 minutes' then now() else t.since end
    returning n into tried;
  if tried > 5 then return 'wait'; end if;
  delete from public.baker_links where hash = public.fingerprint(join_bakery.code) and expires_at > now() returning * into l;
  select id into b from public.bakeries where code_hash = public.fingerprint(join_bakery.code);
  if coalesce(l.bakery_id, b) is null then return 'gone'; end if;
  insert into public.members values (auth.uid(), coalesce(l.bakery_id, b), btrim(called), l.hash is not null);
  delete from public.tries where user_id = auth.uid();
  return null;
exception when check_violation or not_null_violation then raise exception 'unknown'; end $$;

revoke all on all functions in schema public from public, anon, authenticated;
grant execute on function me, my_bakery, put_loaf, take_out, remove_loaf, move_oven, hand_over, set_places, join_bakery to authenticated;
alter publication supabase_realtime add table ovens;
