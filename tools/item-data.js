// Writes core/ItemData.lua, from the game's own data:
// - the profession that crafts each trade good or, when none does, the one that uses it most;
// - the kind of each consumable the game files under Other, and which food and drink is a drink.
//   node tools/item-data.js <game build, e.g. 1.60.1.71619>
// The tables come from https://wago.tools (the client's DB2 files). Run it again when a patch adds recipes or items.
// SPDX-License-Identifier: GPL-3.0-or-later
const fs = require("fs"), path = require("path");
const build = process.argv[2];
if (!/^\d+(\.\d+){3}$/.test(build || "")) throw new Error("usage: node tools/item-data.js <game build>");

// Equal counts go to the first of these: what a gathered item is mainly gathered for.
const PROFESSIONS = { 186: "Mining", 129: "First Aid", 171: "Alchemy", 197: "Tailoring", 165: "Leatherworking", 164: "Blacksmithing",
  333: "Enchanting", 202: "Engineering", 185: "Cooking" };
const ORDER = [186, 129, 171, 197, 165, 164, 333, 202, 185];
const TRADE_GOODS = 7, ELEMENTAL = 10, CREATE_ITEM = 24;
// As in core/ItemDatabase.lua: only the items that differ from it are written. Elemental goods belong to every profession.
const BY_SUBCLASS = { 1: 202, 2: 202, 5: 197, 6: 165, 8: 185, 9: 171, 12: 333 };

// Consumables: subclass, spell effects, auras and cooldown categories, as in the game's tables
const CONSUMABLE = 0, FOOD_AND_DRINK = 5, OTHER = 8;
const HEAL_OVER_TIME = "6/8", EATING = "6/84", DRINKING = "6/85", ALCOHOL = "100/0", WEAPON_BUFF = "54/0", POISON = "360/0", SCRIPT = "3/0";
const POTIONS = 4, FOOD = 11, DRINKS = 59, FIRST_AID = 150, ELIXIRS = 2593;
const DRINKS_BY_HAND = [1072, 7676, 17048, 20709, 21114, 21151, 287972]; // Full Moonshine, Thistle Tea, Rumsey Rum

function consumableKind(item, spells, effectsOf) {
  const cats = spells.map(s => +s.SpellCategoryID), effects = spells.flatMap(s => effectsOf(s.SpellID));
  const drink = DRINKS_BY_HAND.includes(+item.ID) || cats.includes(DRINKS) || effects.includes(ALCOHOL)
    || (effects.includes(DRINKING) && !effects.includes(EATING));
  if (+item.SubclassID === FOOD_AND_DRINK) return drink ? "Drink" : null;
  if (+item.SubclassID !== OTHER || !spells.length) return null;
  if (cats.includes(DRINKS)) return "Drink";
  if (cats.includes(FOOD)) return "Food";
  if (cats.includes(FIRST_AID) && effects.includes(HEAL_OVER_TIME)) return "Bandages";
  if (cats.includes(POTIONS)) return "Potions";
  if (cats.includes(ELIXIRS)) return "Elixirs";
  // Runes also apply an enchantment, but teach a spell too
  if (effects.some(e => e === WEAPON_BUFF || e === POISON) && effects.every(e => [WEAPON_BUFF, POISON, SCRIPT].includes(e))) return "Weapon buffs";
  return null;
}

async function table(name) {
  const res = await fetch(`https://wago.tools/db2/${name}/csv?build=${build}`);
  if (!res.ok) throw new Error(`${name}: HTTP ${res.status}`);
  const rows = [], text = await res.text();
  let row = [], cell = "", quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) { if (c !== '"') cell += c; else if (text[i + 1] === '"') { cell += '"'; i++; } else quoted = false; }
    else if (c === '"') quoted = true;
    else if (c === ",") { row.push(cell); cell = ""; }
    else if (c === "\n") { row.push(cell); rows.push(row); row = []; cell = ""; }
    else if (c !== "\r") cell += c;
  }
  const head = rows.shift();
  return rows.map(r => Object.fromEntries(head.map((h, i) => [h, r[i]])));
}

(async () => {
  const [reagents, effects, abilities, lines, items, names, itemEffects, itemEffectLinks] =
    await Promise.all(["SpellReagents", "SpellEffect", "SkillLineAbility", "SkillLine", "Item", "ItemSparse", "ItemEffect", "ItemXItemEffect"].map(table));
  const parent = new Map(lines.map(l => [+l.ID, +l.ParentSkillLineID || +l.ID]));
  const professions = new Map(); // recipe -> professions
  for (const a of abilities) {
    const p = parent.get(+a.SkillLine);
    if (PROFESSIONS[p]) professions.set(+a.Spell, (professions.get(+a.Spell) || new Set()).add(p));
  }
  const count = (map, id, p) => { const u = map.get(id) || {}; u[p] = (u[p] || 0) + 1; map.set(id, u); };
  const uses = new Map(), crafts = new Map(); // item -> { profession: recipes }
  for (const e of effects) if (+e.Effect === CREATE_ITEM && +e.EffectItemType > 0)
    for (const p of professions.get(+e.SpellID) || []) count(crafts, +e.EffectItemType, p);
  for (const r of reagents) for (const p of professions.get(+r.SpellID) || []) for (let i = 0; i < 8; i++) {
    const id = +r[`Reagent_${i}`];
    if (id > 0) count(uses, id, p);
  }
  const name = new Map(names.map(n => [+n.ID, n.Display_lang]));
  const lists = {};
  for (const it of items) {
    const home = BY_SUBCLASS[it.SubclassID], u = crafts.get(+it.ID) || (home ? null : uses.get(+it.ID));
    if (+it.ClassID !== TRADE_GOODS || +it.SubclassID === ELEMENTAL || !u || !name.get(+it.ID)) continue;
    const best = ORDER.reduce((a, b) => (u[b] || 0) > (u[a] || 0) ? b : a);
    if (best !== home) (lists[best] ||= []).push(+it.ID);
  }
  const out = [`-- Generated by tools/item-data.js from game build ${build} (wago.tools). Do not edit.`,
    "-- The profession that crafts each trade good or, when none does, uses it most. Left out: what its subclass already tells.", "", "local _, addon = ...", "",
    "local professions = {}", "for profession, items in pairs({"];
  for (const p of ORDER) if (lists[p]) {
    out.push(`\t[${p}] = { -- ${PROFESSIONS[p]}`);
    const ids = lists[p].sort((a, b) => a - b);
    for (let i = 0; i < ids.length; i += 16) out.push(`\t\t${ids.slice(i, i + 16).join(", ")},`);
    out.push("\t},");
  }
  out.push("}) do", "\tfor _, item in ipairs(items) do professions[item] = profession end", "end", "addon.TRADE_GOOD_PROFESSIONS = professions", "",
    "-- Consumables whose kind differs from the group the game files them under.", "local kinds = {}", "for kind, items in pairs({");
  const spellEffects = new Map(), triggered = new Map(), itemSpells = new Map();
  const push = (map, key, value) => map.has(key) ? map.get(key).push(value) : map.set(key, [value]);
  for (const e of effects) {
    push(spellEffects, e.SpellID, `${e.Effect}/${e.EffectAura}`);
    if (+e.EffectTriggerSpell) push(triggered, e.SpellID, e.EffectTriggerSpell);
  }
  const effectsOf = id => [id, ...(triggered.get(id) || [])].flatMap(s => spellEffects.get(s) || []);
  const effectById = new Map(itemEffects.map(e => [e.ID, e]));
  for (const l of itemEffectLinks) if (effectById.has(l.ItemEffectID)) push(itemSpells, l.ItemID, effectById.get(l.ItemEffectID));
  const kinds = {};
  for (const it of items) {
    const kind = +it.ClassID === CONSUMABLE && name.get(+it.ID) && consumableKind(it, itemSpells.get(it.ID) || [], effectsOf);
    if (kind) (kinds[kind] ||= []).push(+it.ID);
  }
  for (const kind of Object.keys(kinds).sort()) {
    out.push(`\t["${kind}"] = {`);
    const ids = kinds[kind].sort((a, b) => a - b);
    for (let i = 0; i < ids.length; i += 16) out.push(`\t\t${ids.slice(i, i + 16).join(", ")},`);
    out.push("\t},");
  }
  out.push("}) do", "\tfor _, item in ipairs(items) do kinds[item] = kind end", "end", "addon.CONSUMABLE_KINDS = kinds", "");
  fs.writeFileSync(path.join(__dirname, "../core/ItemData.lua"), out.join("\r\n"));
  if (process.argv[3] === "-v") for (const [id, c] of crafts) { const n = Object.keys(c).length; if (n > 1) console.log("crafted by", n, name.get(id), c); }
  for (const k in kinds) console.log(k, kinds[k].length, kinds[k].map(i => name.get(i)).join("; "));
  for (const p of ORDER) console.log(PROFESSIONS[p], (lists[p] || []).length, (lists[p] || []).map(i => name.get(i)).join("; "));
})();
