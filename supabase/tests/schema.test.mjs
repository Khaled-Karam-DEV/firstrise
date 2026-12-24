// Runs the real migration on Postgres in memory.
import { PGlite } from '@electric-sql/pglite'
import assert from 'node:assert/strict'
import { randomUUID as uuid } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { before, beforeEach, test } from 'node:test'
const read = (p) => readFileSync(new URL(p, import.meta.url), 'utf8')
const pg = new PGlite(), [baker, ada, kit, rosa, out, next] = Array.from({ length: 6 }, uuid), X = [[0, 400, 0, -400], [-300, 0, 300, 0]]
const as = (uid, sql, params = []) => pg.transaction(async (tx) => {
  await tx.query(`select set_config('request.jwt.claims', $1, true)`, [uid ? JSON.stringify({ sub: uid }) : '']); await tx.exec(`set local role ${uid ? 'authenticated' : 'anon'}`); return (await tx.query(sql, params)).rows
})
const no = (p, why) => assert.rejects(p, (e) => (assert.match(e.message, why instanceof RegExp ? why : new RegExp(`^${why}$`)), true))
const see = async (u) => (await as(u, 'select my_bakery() b'))[0].b
let day, today
const put = (u, o = {}) => { const l = { id: uuid(), day, kind: 'country', mark: X, ...o }; return as(u, 'select put_loaf($1, $2, $3, $4)', [l.day, l.id, l.kind, JSON.stringify(l.mark)]).then(() => l.id) }
const move = (s, u = baker, d = day) => as(u, 'select move_oven($1, $2)', [d, s]), places = (n, u = baker) => as(u, 'select set_places($1, $2)', [day, n])
const oven = async (u = baker) => (await see(u)).ovens.find((o) => o.day === day)
before(async () => {
  for (const f of ['auth_stub.sql', '../migrations/20261224000000_init.sql', '../seed.sql']) await pg.exec(read(f))
  await pg.exec(`insert into bakeries (name, code_hash) values ('Next door', fingerprint('next'))`)
  for (const u of [baker, ada, kit, rosa, out, next]) await pg.query('insert into auth.users values ($1)', [u])
  for (const [u, n, c] of [[baker, 'Jo', 'marrow-baker-first'], [ada, 'Ada', ' Marrow '], [kit, 'Kit', 'marrow'], [rosa, 'Rosa', 'marrow'], [next, 'Zed', 'next']]) await as(u, 'select join_bakery($1, $2)', [n, c])
})
beforeEach(async () => { await pg.exec(`alter table loaves disable trigger door; delete from loaves; delete from ovens; alter table loaves enable trigger door`); const b = await see(ada); today = b.ovens[0].day; day = b.ovens[2].day })
test('three days of ovens, made once', async () => { await see(kit); const b = await see(baker); assert.deepEqual(b.ovens.map((o) => o.places), [12, 12, 12]); assert.equal(b.ovens[0].stage, 'shut'); assert.equal(b.ovens[2].stage, 'open'); assert.equal((await pg.query('select count(*)::int n from ovens o join bakeries b on b.id = bakery_id where b.name = $1', ['Marrow Lane'])).rows[0].n, 3) })
test('put a loaf in, change it, take it out', async () => { const id = await put(ada); await put(ada, { id, kind: 'rye' }); let l = (await oven(ada)).loaves; assert.deepEqual([l.length, l[0].kind, l[0].mine], [1, 'rye', true]); await as(ada, 'select take_out($1)', [id]); await as(ada, 'select take_out($1)', [id]); assert.equal((await oven(ada)).loaves.length, 0) })
test('never more loaves than places', async () => { await places(2); const r = await Promise.allSettled([ada, kit, rosa].map((u) => put(u))); assert.deepEqual(r.map((x) => x.reason?.message ?? 'in').sort(), ['full', 'in', 'in']); await assert.rejects(pg.query(`insert into loaves select gen_random_uuid(), id, 7, $1, 'rye', '[[0,0,9,9]]' from ovens where day = $2 and bakery_id = (select bakery_id from members where user_id = $1)`, [rosa, day]), /foreign key/) })
test('one each', async () => { await put(ada); await no(put(ada), 'twice') })
test('once the door is shut nothing changes, even for the database owner', async () => {
  const id = await put(ada); await move('shut'); await move('shut'); await no(put(ada, { id, kind: 'rye' }), 'shut'); await no(put(kit), 'shut'); await no(as(ada, 'select take_out($1)', [id]), 'shut'); await no(places(20), 'shut')
  for (const q of [`update loaves set kind = 'rye'`, 'delete from loaves', `update ovens set stage = 'open' where stage = 'shut'`]) await assert.rejects(pg.query(q), /^error: shut|shut/)
})
test('it shuts by itself at the hour', async () => { const id = await put(ada); await pg.query(`update ovens set shuts = now() - interval '1 second' where day = $1`, [day]); await no(put(ada, { id }), 'shut'); await no(put(kit), 'shut'); assert.equal((await oven(ada)).stage, 'shut'); await move('out'); assert.equal((await oven(ada)).stage, 'out') })
test('baked, then handed over once', async () => { const id = await put(ada); await no(as(baker, 'select hand_over($1)', [id]), 'shut'); await no(move('out'), 'shut'); await move('shut'); await no(as(baker, 'select hand_over($1)', [id]), 'shut'); await move('out'); await as(baker, 'select hand_over($1)', [id]); await as(baker, 'select hand_over($1)', [id]); assert.equal((await oven(ada)).loaves[0].collected, true); await no(put(ada, { id }), 'shut') })
test('a place with a loaf on it can’t go', async () => { await put(ada); await put(kit); await no(places(1), 'full'); await places(2); await places(24); assert.equal((await oven()).places, 24); await no(places(25), 'full'); await no(places(0), 'full') })
test('only the baker is told names, and only the baker runs the oven', async () => { const id = await put(ada); assert.equal((await oven(kit)).loaves[0].name, null); assert.equal((await oven(kit)).loaves[0].mine, false); assert.equal((await oven(baker)).loaves[0].name, 'Ada'); await no(move('shut', ada), 'notYours'); await no(places(3, ada), 'notYours'); await no(as(kit, 'select hand_over($1)', [id]), 'notYours'); await no(put(kit, { id }), 'notYours'); await as(kit, 'select take_out($1)', [id]); assert.equal((await oven()).loaves.length, 1) })
test('no silly marks', async () => { for (const m of [[], [[1]], [[0, 0]], ['x'], { a: 1 }, [[0, 0, 5000, 1]], [[0, 0, 'a', 1]], [Array(3000).fill(1)], Array(30).fill([0, 0, 1, 1])]) await no(put(ada, { mark: m }), 'unknown'); await no(put(ada, { kind: 'cake' }), 'unknown') })
test('strangers and the bakery next door see nothing', async () => {
  const id = await put(ada); assert.equal(await see(out), null); assert.equal((await as(out, 'select * from ovens')).length, 0); assert.equal((await as(next, 'select * from ovens where day = $1', [day])).length, 0); await no(put(out), 'notYours'); await no(put(next, { id }), /gone|notYours/); await no(as(out, `select join_bakery('X', 'nope')`), 'gone'); await no(as(out, `select join_bakery('X', 'marrow-baker-first')`), 'gone'); await no(as(ada, `select join_bakery('Ada', 'marrow')`), 'notYours')
  for (const q of ['select * from loaves', 'select * from members', 'update ovens set version = 1', 'delete from places', 'select * from baker_links', `select fingerprint('x')`]) await no(as(ada, q), /permission denied/); await no(as(null, 'select my_bakery()'), /permission denied/)
})
