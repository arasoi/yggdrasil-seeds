#!/usr/bin/env node
// Builds seeds/dune-awakening/configs/market-plan.csv, the Dune seed's market
// price list, from RedBlink's self-hosting console (MIT licence): its bundled
// runtime/data/market-seed-plan.json and runtime/data/augment-compatibility.json.
//
//   node scripts/dune-market-plan.mjs <path to a checkout of that console>
//
// Each row is one item at one grade, as the console's Market Bot lists it by
// default: its unsafe templates left out, the Polar Cap (1.6.0) rows kept, the
// exchange category corrected by the console's own code, augments pinned to the
// bottom of their stat rolls and priced at half their schematic ("discounted",
// the console's default), and the price at the console's default multiplier.
// The seed's market applies its own multiplier and rounding on top.
//
// Only the console's two data files are read; the few rules taken from its
// code are restated here rather than imported.
import { readFileSync, writeFileSync } from "node:fs";
import { resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const root = process.argv[2];
if (!root) {
  console.error("usage: node scripts/dune-market-plan.mjs <console checkout>");
  process.exit(2);
}

// The console's exchange category correction (exchangeCategoryMask.js). A
// mask packs the menu index at each depth into its top three bytes. Guns the
// plan files as depth-2 types move to their folder under Ranged Weapons,
// ammunition to its own folder, and Treadwheel parts from Sandcrawler to the
// one-man groundcar folder.
const RANGED_FOLDER = new Map([[2, 0], [3, 5], [4, 7], [5, 3], [6, 4], [7, 2], [8, 1], [9, 6], [10, 8], [11, 9], [12, 10], [13, 11]]);
const pack = (a, b = 0, c = 0, d = 0) => ((a & 0xff) << 24) | ((b & 0xff) << 16) | ((c & 0xff) << 8) | (d & 0xff);
function applyExchangeCategoryToSeedRow(row) {
  const mask = row.category_mask >>> 0;
  const depth = row.category_depth;
  const [d1, d2, d3, d4] = [(mask >>> 24) & 0xff, (mask >>> 16) & 0xff, (mask >>> 8) & 0xff, mask & 0xff];
  const kind = row.kind.toLowerCase();
  const keep = { ...row, category_mask: mask, category_depth: depth };
  if (d1 === 2) {
    if (!/^Treadwheel/i.test(row.template_id)) return keep;
    if (kind === "equippable" && d2 === 5) return { ...keep, category_mask: pack(2, 0, d3, d4) };
    if (kind === "schematic" && d2 === 6 && d3 === 5) return { ...keep, category_mask: pack(2, 6, 0) };
    return keep;
  }
  if (d1 !== 1) return keep;
  if (kind === "ammunition" || (depth === 2 && d2 === 14 && d3 === 0)) return { ...keep, category_mask: pack(1, 2), category_depth: 2 };
  if (depth >= 3) return keep;
  if (kind === "equippable" && depth === 2 && d3 === 0 && RANGED_FOLDER.has(d2)) {
    return { ...keep, category_mask: pack(1, 1, RANGED_FOLDER.get(d2)), category_depth: 3 };
  }
  return keep;
}

const plan = JSON.parse(readFileSync(resolve(root, "runtime/data/market-seed-plan.json"), "utf8"));
const augments = JSON.parse(readFileSync(resolve(root, "runtime/data/augment-compatibility.json"), "utf8")).augments || {};
const unsafe = new Set((plan.unsafe_template_ids || []).map(String));
const AUGMENT = /^T\d+_Augment_/i;

// The console's augmentStatRollCounts: an explicit roll count, else the widest
// grade's effect list, else the effect summary's parts, else one.
function rollCount(templateId) {
  const e = augments[templateId];
  if (!e) return 1;
  const explicit = Number(e.rollCount ?? e.statRollCount);
  if (Number.isFinite(explicit) && explicit > 0) return Math.trunc(explicit);
  const counts = Object.values(e.gradeEffects || {}).filter(Array.isArray).map((x) => x.length).filter((n) => n > 0);
  if (counts.length) return Math.max(...counts);
  if (typeof e.effectSummary === "string" && e.effectSummary.trim()) {
    return Math.max(1, e.effectSummary.split(";").map((s) => s.trim()).filter(Boolean).length);
  }
  return 1;
}

const clamp = (v, fallback, min, max) => (Number.isInteger(Number(v)) && Number(v) >= min && Number(v) <= max ? Number(v) : fallback);
const isSchematic = (r) => r.kind === "schematic" || r.template_id.endsWith("_Schematic");
const schematicPrice = new Map(
  plan.rows.filter((r) => isSchematic(r) && AUGMENT.test(r.template_id)).map((r) => [`${r.template_id}:${r.quality_level}`, r.price]),
);

const out = ["template_id,name,kind,stack_size,price,category_mask,category_depth,quality_level,listings,item_stats"];
const csv = (v) => {
  const s = String(v ?? "");
  return /[",\n]/.test(s) ? `"${s.replaceAll('"', '""')}"` : s;
};
let kept = 0;
for (const row of plan.rows) {
  const id = String(row.template_id || "").trim();
  if (!id || unsafe.has(id) || !(Number(row.price) > 0)) continue;
  const kind = String(row.kind || "equippable");
  const cat = applyExchangeCategoryToSeedRow({
    template_id: id,
    kind,
    category_mask: Math.trunc(Number(row.category_mask) || 0),
    category_depth: clamp(row.category_depth, 1, 0, 4),
  });
  const durMax = clamp(row.durability_max ?? row.durability_cur ?? 100, 100, 100, 200);
  const durCur = Math.min(clamp(row.durability_cur ?? durMax, durMax, 100, 200), durMax);
  const stats = { FItemStackAndDurabilityStats: [[], { CurrentDurability: durCur, MaxDurability: durMax, DecayedMaxDurability: durMax }] };
  let price = Number(row.price);
  if (!isSchematic(row) && AUGMENT.test(id)) {
    stats.FAugmentItemStats = [[], { StatRolls: Array(rollCount(id)).fill(0.2), AppliedEffectIndices: [] }];
    const s = schematicPrice.get(`${id}_Schematic:${row.quality_level}`);
    price = s ? s / 2 : price / 20;
  }
  out.push([
    id,
    row.display_name || id,
    kind,
    Math.max(1, Math.trunc(Number(row.stack_size) || 1)),
    Math.round(price * 100) / 100,
    cat.category_mask,
    cat.category_depth,
    clamp(row.quality_level, 0, 0, 5),
    Math.max(1, Math.trunc(Number(row.listings) || 1)),
    JSON.stringify(stats),
  ].map(csv).join(","));
  kept++;
}
const dest = resolve(dirname(fileURLToPath(import.meta.url)), "../seeds/dune-awakening/configs/market-plan.csv");
const text = out.join("\n") + "\n";
if (text.includes("{{") || text.includes("}}")) throw new Error("the plan would read as a template");
writeFileSync(dest, text);
console.log(`${kept} rows written to ${dest}`);
