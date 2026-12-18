import { readFileSync } from "node:fs";
import { test } from "node:test";
import assert from "node:assert/strict";
import { campaignBoard, FACES_PER_STAGE, friendsCampaignBoard, invalidLookup, invalidProgress, MAX_STARS, progressOf, recordProgress, rowsForRoad, STAGES, stageFaces, stagesForRoad } from "../src/campaign.ts";
import { memoryD1 } from "./memory-d1.ts";

const DAY = new Date("2026-10-03T12:00:00Z");
const later = (minutes: number) => new Date(DAY.getTime() + minutes * 60_000);

/** The real schema, then the migration on top of it, which must be safe to run again. */
async function database(...names: string[]): Promise<D1Database> {
  const db = memoryD1("schema.sql", "migrations/010-campaign.sql");
  for (const name of names) {
    await db.prepare(`INSERT INTO players (id, name, first_seen, last_seen) VALUES (?1, ?2, '2026-10-01', '2026-10-01')`)
      .bind(`G:${name}`, name).run();
  }
  return db;
}

/** Runs a migration into a database already made, a statement at a time. */
async function migrate(db: D1Database, file: string): Promise<void> {
  const sql = readFileSync(new URL(`../${file}`, import.meta.url), "utf8")
    .split("\n").filter((line) => !line.trimStart().startsWith("--")).join("\n");
  for (const statement of sql.split(";").map((part) => part.trim()).filter(Boolean)) {
    await db.prepare(statement).run();
  }
}

async function stagesOf(db: D1Database): Promise<Record<string, number>> {
  const { results } = await db.prepare(`SELECT player_id, stage FROM campaign_progress`).all<{ player_id: string; stage: number }>();
  return Object.fromEntries(results.map((row) => [row.player_id, row.stage]));
}

function progress(stage: number, stars: number, mark: string | null = null) {
  return { stage, stars, mark, livery: null, cornice: null };
}

test("a progress post is a table reached and the stars won before it", () => {
  assert.equal(invalidProgress({ stage: 9, stars: 20, mark: "medalGold", livery: "iride", cornice: null }), null);
  assert.equal(invalidProgress({ stage: 1, stars: 0 }), null);
  assert.equal(invalidProgress(null), "bad body");
  assert.equal(invalidProgress({ stage: 0, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ road: 36, stage: 36, stars: 108 }), null);
  assert.equal(invalidProgress({ road: 36, stage: 37, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ stage: 30, stars: 90 }), null);
  assert.equal(invalidProgress({ stage: 31, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ stage: 30, stars: 91 }), "bad stars");
  assert.equal(invalidProgress({ stage: "9", stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ stage: 4, stars: -1 }), "bad stars");
  assert.equal(invalidProgress({ stage: 4, stars: 2.5 }), "bad stars");
  assert.equal(invalidProgress({ stage: 2, stars: 7 }), "more stars than tables");
  assert.equal(invalidProgress({ stage: 2, stars: 3, mark: "<script>" }), "bad look");
  assert.equal(invalidProgress({ stage: 2, stars: 3, livery: 7 }), "bad look");
  assert.equal(invalidProgress({ stage: 2, stars: 3, cornice: "x".repeat(33) }), "bad look");
});

test("only the known fields are kept", () => {
  assert.deepEqual(progressOf({ stage: 3, stars: 5, mark: "sail", extra: "drop me" }),
    { stage: 3, stars: 5, mark: "sail", livery: null, cornice: null });
});

test("a lookup takes a friend list and a player id, each checked", () => {
  assert.equal(invalidLookup({ player: "G:a", friends: ["G:b"] }, true), null);
  assert.equal(invalidLookup({ player: "G:a" }, false), null);
  assert.equal(invalidLookup({ player: "G:a" }, true), "bad friends");
  assert.equal(invalidLookup({ player: 5, friends: [] }, true), "bad player");
  assert.equal(invalidLookup({ friends: [""] }, false), "bad friend id");
  assert.equal(invalidLookup("nope", false), "bad body");
});

test("an app without a road counts thirty tables, and its posts move past Piemonte", () => {
  assert.equal(progressOf({ stage: 6, stars: 18 }).stage, 6);
  assert.equal(progressOf({ stage: 7, stars: 18 }).stage, 13);
  assert.equal(progressOf({ stage: 30, stars: 90 }).stage, 36);
  assert.equal(progressOf({ road: 36, stage: 9, stars: 20 }).stage, 9);
});

test("an app without a road reads the board in thirty, Piemonte as Napoli's first", () => {
  const row = (stage: number) => ({ id: `G:${stage}`, name: "x", stage, stars: 0, mark: null, livery: null, cornice: null });
  assert.deepEqual(rowsForRoad([row(4), row(9), row(13), row(36)], 30).map((r) => r.stage), [4, 7, 7, 30]);
  assert.deepEqual(rowsForRoad([row(9)], 36).map((r) => r.stage), [9]);
  const face = (id: string) => ({ id, name: id, mark: null, livery: null, cornice: null, friend: false });
  const folded = stagesForRoad([
    { stage: 8, count: 2, faces: [face("a"), face("b")] },
    { stage: 13, count: 2, faces: [face("c"), face("d")] },
    { stage: 20, count: 1, faces: [face("e")] },
  ], 30);
  assert.deepEqual(folded.map((t) => [t.stage, t.count, t.faces.length]), [[7, 4, FACES_PER_STAGE], [14, 1, 1]]);
});

test("progress only climbs, and the look follows the latest post", async () => {
  const db = await database("anna");
  await recordProgress(db, "G:anna", progress(9, 20, "sail"), DAY);
  await recordProgress(db, "G:anna", progress(4, 8, "crown"), later(5));
  const { top } = await campaignBoard(db, null);
  assert.equal(top[0].stage, 9);
  assert.equal(top[0].stars, 20);
  assert.equal(top[0].mark, "crown");
});

test("the board ranks by stars, then the furthest road, then who got there first", async () => {
  const db = await database("anna", "bruno", "carla", "dario");
  await recordProgress(db, "G:anna", progress(10, 25), DAY);
  await recordProgress(db, "G:bruno", progress(12, 25), later(1));
  await recordProgress(db, "G:carla", progress(10, 25), later(2));
  const place = await recordProgress(db, "G:dario", progress(20, 40), later(3));
  const { top, you } = await campaignBoard(db, "G:carla");
  assert.deepEqual(top.map((row) => row.name), ["dario", "bruno", "anna", "carla"]);
  assert.deepEqual(you, { played: 4, rank: 4, percentile: 0 });
  assert.deepEqual(place, { played: 4, rank: 1, percentile: 100 });
  assert.deepEqual((await campaignBoard(db, "G:nobody")).you, { played: 4, rank: null, percentile: null });
});

test("the friends' board holds the friends and the reader, nobody else", async () => {
  const db = await database("anna", "bruno", "carla");
  await recordProgress(db, "G:anna", progress(5, 10), DAY);
  await recordProgress(db, "G:bruno", progress(8, 20), DAY);
  await recordProgress(db, "G:carla", progress(30, 90), DAY);
  const { top, you } = await friendsCampaignBoard(db, "G:anna", ["G:bruno", "G:stranger"]);
  assert.deepEqual(top.map((row) => row.name), ["bruno", "anna"]);
  assert.deepEqual(you, { played: 2, rank: 2, percentile: null });
});

test("each table shows friends first, then the latest to arrive, and counts the rest", async () => {
  const names = ["me", "f1", "o1", "o2", "o3", "o4", "o5"];
  const db = await database(...names);
  await recordProgress(db, "G:me", progress(6, 12), DAY);
  await recordProgress(db, "G:f1", progress(6, 10), DAY);
  for (const [index, name] of ["o1", "o2", "o3", "o4"].entries()) {
    await recordProgress(db, `G:${name}`, progress(6, 10), later(index + 1));
  }
  await recordProgress(db, "G:o5", progress(2, 3), DAY);
  const stages = await stageFaces(db, "G:me", ["G:f1", "G:me"]);
  assert.deepEqual(stages.map((s) => s.stage), [2, 6]);
  const six = stages[1];
  // The reader is not a face at their own table, nor counted.
  assert.equal(six.count, 5);
  assert.equal(six.faces.length, FACES_PER_STAGE);
  assert.deepEqual(six.faces.map((f) => [f.name, f.friend]), [["f1", true], ["o4", false], ["o3", false]]);
  assert.deepEqual(stages[0].faces.map((f) => f.name), ["o5"]);
});

test("without a reader or friends every table still has its faces", async () => {
  const db = await database("anna", "bruno");
  await recordProgress(db, "G:anna", progress(1, 0), DAY);
  await recordProgress(db, "G:bruno", progress(1, 0), later(1));
  const [one] = await stageFaces(db, null, []);
  assert.equal(one.count, 2);
  assert.deepEqual(one.faces.map((f) => f.name), ["bruno", "anna"]);
});

test("012 moves a board from before Piemonte six tables on past Liguria, once", async () => {
  const db = await database("anna", "bruno", "carla", "dario");
  // A board counted in thirty, checks and all, as it stood before Piemonte.
  await db.prepare(`DROP TABLE campaign_road`).run();
  await db.prepare(`DROP TABLE campaign_progress`).run();
  await migrate(db, "migrations/010-campaign.sql");
  await assert.rejects(recordProgress(db, "G:anna", progress(31, 0), DAY));
  await recordProgress(db, "G:anna", progress(4, 9), DAY);
  await recordProgress(db, "G:bruno", progress(6, 18), DAY);
  await recordProgress(db, "G:carla", progress(7, 18), DAY);
  await recordProgress(db, "G:dario", progress(30, 90, "crown"), DAY);
  await migrate(db, "migrations/012-campaign-piemonte.sql");
  await migrate(db, "migrations/012-campaign-piemonte.sql");
  assert.deepEqual(await stagesOf(db), { "G:anna": 4, "G:bruno": 6, "G:carla": 13, "G:dario": 36 });
  const { top } = await campaignBoard(db, null);
  assert.equal(top[0].mark, "crown");
  await recordProgress(db, "G:dario", progress(36, 108), later(1));
  assert.equal((await campaignBoard(db, null)).top[0].stars, 108);
});

test("012 leaves a board already counted in thirty-six alone", async () => {
  const db = await database("anna");
  await recordProgress(db, "G:anna", progress(13, 30), DAY);
  await migrate(db, "migrations/012-campaign-piemonte.sql");
  assert.deepEqual(await stagesOf(db), { "G:anna": 13 });
});

const row = (stage: number) => ({ id: `G:${stage}`, name: "x", stage, stars: 0, mark: null, livery: null, cornice: null });
const face = (id: string) => ({ id, name: id, mark: null, livery: null, cornice: null, friend: false });

test("an app on the second road posts and reads in sixty, every table as it is", () => {
  assert.equal(invalidProgress({ road: 60, stage: 60, stars: 180 }), null);
  assert.equal(invalidProgress({ road: 60, stage: 61, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ road: 60, stage: 60, stars: 181 }), "bad stars");
  assert.equal(invalidProgress({ road: 60, stage: 40, stars: 121 }), "more stars than tables");
  assert.equal(progressOf({ road: 60, stage: 45, stars: 120 }).stage, 45);
  assert.deepEqual(rowsForRoad([row(9), row(45), row(60)], 60).map((r) => r.stage), [9, 45, 60]);
  const tables = [{ stage: 40, count: 2, faces: [face("a"), face("b")] }];
  assert.deepEqual(stagesForRoad(tables, 60), tables);
});

test("an app counting thirty-six is unchanged, and reads the second road as Trevi", () => {
  assert.equal(invalidProgress({ road: 36, stage: 36, stars: 108 }), null);
  assert.equal(invalidProgress({ road: 36, stage: 37, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ road: 36, stage: 36, stars: 109 }), "bad stars");
  assert.equal(progressOf({ road: 36, stage: 36, stars: 108 }).stage, 36);
  assert.deepEqual(rowsForRoad([row(9), row(36), row(45), row(60), row(114), row(120), row(138)], 36).map((r) => r.stage), [9, 36, 36, 36, 36, 36, 36]);
  const folded = stagesForRoad([
    { stage: 35, count: 1, faces: [face("a")] },
    { stage: 40, count: 2, faces: [face("b"), face("c")] },
    { stage: 52, count: 4, faces: [face("d"), face("e"), face("f")] },
    { stage: 100, count: 1, faces: [face("g")] },
  ], 36);
  assert.deepEqual(folded.map((t) => [t.stage, t.count, t.faces.length]), [[35, 1, 1], [36, 7, FACES_PER_STAGE]]);
});

test("an app without a road reads the second road as its own last table", () => {
  assert.deepEqual(rowsForRoad([row(36), row(45), row(60), row(114), row(120), row(138)], 30).map((r) => r.stage), [30, 30, 30, 30, 30, 30]);
  assert.equal(invalidProgress({ stage: 31, stars: 0 }), "bad stage");
});

test("a fresh board takes the whole road and no further", async () => {
  const db = await database("anna");
  await recordProgress(db, "G:anna", progress(144, 432), DAY);
  assert.deepEqual([(await campaignBoard(db, null)).top[0].stage, (await campaignBoard(db, null)).top[0].stars], [144, 432]);
  await assert.rejects(recordProgress(db, "G:anna", progress(145, 432), later(1)));
  await assert.rejects(recordProgress(db, "G:anna", progress(144, 433), later(1)));
});

test("015 widens a board counted in thirty-six to sixty, every table where it was", async () => {
  const db = await database("anna", "bruno");
  // The board as 012 left it, checks of thirty-six and all.
  await migrate(db, "migrations/012-campaign-piemonte.sql");
  await recordProgress(db, "G:anna", progress(13, 30), DAY);
  await recordProgress(db, "G:bruno", progress(36, 108, "crown"), DAY);
  await assert.rejects(recordProgress(db, "G:bruno", progress(37, 109), later(1)));
  await migrate(db, "migrations/015-campaign-second-road.sql");
  await migrate(db, "migrations/015-campaign-second-road.sql");
  assert.deepEqual(await stagesOf(db), { "G:anna": 13, "G:bruno": 36 });
  assert.equal((await campaignBoard(db, null)).top[0].mark, "crown");
  await recordProgress(db, "G:bruno", progress(52, 150), later(2));
  const { top } = await campaignBoard(db, null);
  assert.deepEqual([top[0].name, top[0].stage, top[0].stars], ["bruno", 52, 150]);
});

test("an app on the third road posts and reads in a hundred and fourteen, every table as it is", () => {
  assert.equal(invalidProgress({ road: 114, stage: 114, stars: 342 }), null);
  assert.equal(invalidProgress({ road: 114, stage: 115, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ road: 114, stage: 114, stars: 343 }), "bad stars");
  assert.equal(invalidProgress({ road: 114, stage: 70, stars: 211 }), "more stars than tables");
  assert.equal(progressOf({ road: 114, stage: 90, stars: 250 }).stage, 90);
  assert.deepEqual(rowsForRoad([row(9), row(60), row(61), row(114)], 114).map((r) => r.stage), [9, 60, 61, 114]);
  const tables = [{ stage: 90, count: 2, faces: [face("a"), face("b")] }];
  assert.deepEqual(stagesForRoad(tables, 114), tables);
});

test("an app on the second road still counts sixty, and reads the third road as its sixtieth", () => {
  assert.equal(invalidProgress({ road: 60, stage: 61, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ road: 60, stage: 60, stars: 181 }), "bad stars");
  assert.equal(progressOf({ road: 60, stage: 60, stars: 180 }).stage, 60);
  assert.deepEqual(rowsForRoad([row(9), row(60), row(61), row(90), row(114), row(120), row(138)], 60).map((r) => r.stage), [9, 60, 60, 60, 60, 60, 60]);
  const folded = stagesForRoad([
    { stage: 59, count: 1, faces: [face("a")] },
    { stage: 60, count: 1, faces: [face("b")] },
    { stage: 61, count: 2, faces: [face("c"), face("d")] },
    { stage: 114, count: 5, faces: [face("e"), face("f"), face("g")] },
  ], 60);
  assert.deepEqual(folded.map((t) => [t.stage, t.count, t.faces.map((f) => f.id)]), [[59, 1, ["a"]], [60, 8, ["b", "c", "d"]]]);
});

test("016 widens a board counted in sixty to a hundred and fourteen, every table where it was", async () => {
  const db = await database("anna", "bruno");
  // The board as 015 left it, checks of sixty and all.
  await migrate(db, "migrations/015-campaign-second-road.sql");
  await db.prepare(`DELETE FROM campaign_road WHERE tables IN (114, 120, 138, 144)`).run();
  await recordProgress(db, "G:anna", progress(13, 30), DAY);
  await recordProgress(db, "G:bruno", progress(60, 180, "crown"), DAY);
  await assert.rejects(recordProgress(db, "G:bruno", progress(61, 181), later(1)));
  await migrate(db, "migrations/016-campaign-third-road.sql");
  await migrate(db, "migrations/016-campaign-third-road.sql");
  assert.deepEqual(await stagesOf(db), { "G:anna": 13, "G:bruno": 60 });
  assert.equal((await campaignBoard(db, null)).top[0].mark, "crown");
  await recordProgress(db, "G:bruno", progress(100, 290), later(2));
  const { top } = await campaignBoard(db, null);
  assert.deepEqual([top[0].name, top[0].stage, top[0].stars], ["bruno", 100, 290]);
  const { results } = await db.prepare(`SELECT tables FROM campaign_road ORDER BY tables`).all<{ tables: number }>();
  assert.deepEqual(results.map((road) => road.tables), [36, 60, 114]);
});

test("an app on La Superba posts and reads in a hundred and twenty, every table as it is", () => {
  assert.equal(invalidProgress({ road: 120, stage: 120, stars: 360 }), null);
  assert.equal(invalidProgress({ road: 120, stage: 121, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ road: 120, stage: 120, stars: 361 }), "bad stars");
  assert.equal(invalidProgress({ road: 120, stage: 116, stars: 349 }), "more stars than tables");
  assert.equal(progressOf({ road: 120, stage: 118, stars: 350 }).stage, 118);
  assert.deepEqual(rowsForRoad([row(9), row(114), row(115), row(120)], 120).map((r) => r.stage), [9, 114, 115, 120]);
  const tables = [{ stage: 118, count: 2, faces: [face("a"), face("b")] }];
  assert.deepEqual(stagesForRoad(tables, 120), tables);
});

test("an app on the third road still counts 114, and reads La Superba as its 114th", () => {
  assert.equal(invalidProgress({ road: 114, stage: 115, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ road: 114, stage: 114, stars: 343 }), "bad stars");
  assert.equal(progressOf({ road: 114, stage: 114, stars: 342 }).stage, 114);
  assert.deepEqual(rowsForRoad([row(9), row(113), row(114), row(115), row(120), row(138)], 114).map((r) => r.stage), [9, 113, 114, 114, 114, 114]);
  const folded = stagesForRoad([
    { stage: 113, count: 1, faces: [face("a")] },
    { stage: 114, count: 1, faces: [face("b")] },
    { stage: 115, count: 2, faces: [face("c"), face("d")] },
    { stage: 120, count: 5, faces: [face("e"), face("f"), face("g")] },
  ], 114);
  assert.deepEqual(folded.map((t) => [t.stage, t.count, t.faces.map((f) => f.id)]), [[113, 1, ["a"]], [114, 8, ["b", "c", "d"]]]);
});

test("017 widens a board counted in 114 to a hundred and twenty, every table where it was", async () => {
  const db = await database("anna", "bruno");
  // The board as 016 left it, checks of 114 and all.
  await migrate(db, "migrations/016-campaign-third-road.sql");
  await db.prepare(`DELETE FROM campaign_road WHERE tables IN (120, 138, 144)`).run();
  await recordProgress(db, "G:anna", progress(13, 30), DAY);
  await recordProgress(db, "G:bruno", progress(114, 342, "crown"), DAY);
  await assert.rejects(recordProgress(db, "G:bruno", progress(115, 343), later(1)));
  await migrate(db, "migrations/017-campaign-superba.sql");
  await migrate(db, "migrations/017-campaign-superba.sql");
  assert.deepEqual(await stagesOf(db), { "G:anna": 13, "G:bruno": 114 });
  assert.equal((await campaignBoard(db, null)).top[0].mark, "crown");
  await recordProgress(db, "G:bruno", progress(118, 350), later(2));
  const { top } = await campaignBoard(db, null);
  assert.deepEqual([top[0].name, top[0].stage, top[0].stars], ["bruno", 118, 350]);
  const { results } = await db.prepare(`SELECT tables FROM campaign_road ORDER BY tables`).all<{ tables: number }>();
  assert.deepEqual(results.map((road) => road.tables), [36, 60, 114, 120]);
});

test("an app on the fourth road posts and reads in a hundred and thirty-eight, every table as it is", () => {
  assert.equal(invalidProgress({ road: 138, stage: 138, stars: 414 }), null);
  assert.equal(invalidProgress({ road: 138, stage: 139, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ road: 138, stage: 138, stars: 415 }), "bad stars");
  assert.equal(invalidProgress({ road: 138, stage: 125, stars: 376 }), "more stars than tables");
  assert.equal(progressOf({ road: 138, stage: 130, stars: 380 }).stage, 130);
  assert.deepEqual(rowsForRoad([row(9), row(120), row(121), row(138)], 138).map((r) => r.stage), [9, 120, 121, 138]);
  const tables = [{ stage: 130, count: 2, faces: [face("a"), face("b")] }];
  assert.deepEqual(stagesForRoad(tables, 138), tables);
});

test("an app on La Superba still counts a hundred and twenty, and reads the fourth road as its 120th", () => {
  assert.equal(invalidProgress({ road: 120, stage: 120, stars: 360 }), null);
  assert.equal(invalidProgress({ road: 120, stage: 121, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ road: 120, stage: 120, stars: 361 }), "bad stars");
  assert.equal(progressOf({ road: 120, stage: 120, stars: 360 }).stage, 120);
  assert.deepEqual(rowsForRoad([row(9), row(119), row(120), row(121), row(138)], 120).map((r) => r.stage), [9, 119, 120, 120, 120]);
  const folded = stagesForRoad([
    { stage: 119, count: 1, faces: [face("a")] },
    { stage: 120, count: 1, faces: [face("b")] },
    { stage: 121, count: 2, faces: [face("c"), face("d")] },
    { stage: 138, count: 5, faces: [face("e"), face("f"), face("g")] },
  ], 120);
  assert.deepEqual(folded.map((t) => [t.stage, t.count, t.faces.map((f) => f.id)]), [[119, 1, ["a"]], [120, 8, ["b", "c", "d"]]]);
});

test("018 widens a board counted in a hundred and twenty to a hundred and thirty-eight, every table where it was", async () => {
  const db = await database("anna", "bruno");
  // The board as 017 left it, checks of 120 and all.
  await migrate(db, "migrations/017-campaign-superba.sql");
  await db.prepare(`DELETE FROM campaign_road WHERE tables IN (138, 144)`).run();
  await recordProgress(db, "G:anna", progress(13, 30), DAY);
  await recordProgress(db, "G:bruno", progress(120, 360, "crown"), DAY);
  await assert.rejects(recordProgress(db, "G:bruno", progress(121, 361), later(1)));
  await migrate(db, "migrations/018-campaign-fourth-road.sql");
  await migrate(db, "migrations/018-campaign-fourth-road.sql");
  assert.deepEqual(await stagesOf(db), { "G:anna": 13, "G:bruno": 120 });
  assert.equal((await campaignBoard(db, null)).top[0].mark, "crown");
  await recordProgress(db, "G:bruno", progress(138, 414), later(2));
  const { top } = await campaignBoard(db, null);
  assert.deepEqual([top[0].name, top[0].stage, top[0].stars], ["bruno", 138, 414]);
  const { results } = await db.prepare(`SELECT tables FROM campaign_road ORDER BY tables`).all<{ tables: number }>();
  assert.deepEqual(results.map((road) => road.tables), [36, 60, 114, 120, 138]);
});

test("an app on the road's end posts and reads in a hundred and forty-four, every table as it is", () => {
  assert.deepEqual([STAGES, MAX_STARS], [144, 432]);
  assert.equal(invalidProgress({ road: 144, stage: 144, stars: 432 }), null);
  assert.equal(invalidProgress({ road: 144, stage: 145, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ road: 144, stage: 144, stars: 433 }), "bad stars");
  assert.equal(invalidProgress({ road: 144, stage: 140, stars: 421 }), "more stars than tables");
  assert.equal(progressOf({ road: 144, stage: 141, stars: 400 }).stage, 141);
  assert.deepEqual(rowsForRoad([row(9), row(138), row(139), row(144)], 144).map((r) => r.stage), [9, 138, 139, 144]);
  const tables = [{ stage: 141, count: 2, faces: [face("a"), face("b")] }];
  assert.deepEqual(stagesForRoad(tables, 144), tables);
});

test("an app on the fourth road still counts a hundred and thirty-eight, and reads Le Feste as its 138th", () => {
  assert.equal(invalidProgress({ road: 138, stage: 138, stars: 414 }), null);
  assert.equal(invalidProgress({ road: 138, stage: 139, stars: 0 }), "bad stage");
  assert.equal(invalidProgress({ road: 138, stage: 138, stars: 415 }), "bad stars");
  assert.equal(progressOf({ road: 138, stage: 138, stars: 414 }).stage, 138);
  assert.deepEqual(rowsForRoad([row(9), row(137), row(138), row(139), row(144)], 138).map((r) => r.stage), [9, 137, 138, 138, 138]);
  const folded = stagesForRoad([
    { stage: 137, count: 1, faces: [face("a")] },
    { stage: 138, count: 1, faces: [face("b")] },
    { stage: 139, count: 2, faces: [face("c"), face("d")] },
    { stage: 144, count: 5, faces: [face("e"), face("f"), face("g")] },
  ], 138);
  assert.deepEqual(folded.map((t) => [t.stage, t.count, t.faces.map((f) => f.id)]), [[137, 1, ["a"]], [138, 8, ["b", "c", "d"]]]);
});

test("019 widens a board counted in a hundred and thirty-eight to a hundred and forty-four, every table where it was", async () => {
  const db = await database("anna", "bruno");
  // The board as 018 left it, checks of 138 and all.
  await migrate(db, "migrations/018-campaign-fourth-road.sql");
  await db.prepare(`DELETE FROM campaign_road WHERE tables = 144`).run();
  await recordProgress(db, "G:anna", progress(13, 30), DAY);
  await recordProgress(db, "G:bruno", progress(138, 414, "crown"), DAY);
  await assert.rejects(recordProgress(db, "G:bruno", progress(139, 415), later(1)));
  await migrate(db, "migrations/019-campaign-feste.sql");
  await migrate(db, "migrations/019-campaign-feste.sql");
  assert.deepEqual(await stagesOf(db), { "G:anna": 13, "G:bruno": 138 });
  assert.equal((await campaignBoard(db, null)).top[0].mark, "crown");
  await recordProgress(db, "G:bruno", progress(144, 432), later(2));
  const { top } = await campaignBoard(db, null);
  assert.deepEqual([top[0].name, top[0].stage, top[0].stars], ["bruno", 144, 432]);
  const { results } = await db.prepare(`SELECT tables FROM campaign_road ORDER BY tables`).all<{ tables: number }>();
  assert.deepEqual(results.map((road) => road.tables), [36, 60, 114, 120, 138, 144]);
});
