// Runs the addon on Blizzard's own bag and bank code, each script in a fresh Lua state (Elune: Lua 5.1 with WoW's taint).
//   node tests/run.js [script.lua ...]
const { run } = require("./elune"), fs = require("fs"), path = require("path");
const files = require("./files");
const globals = {
  ...require("./vendor")(), FILES: files("AdiBags_Camelot.toc"), CONFIG_FILES: files("AdiBags_Config/AdiBags_Config_Camelot.toc"),
  RECORD: process.env.RECORD, WOW: fs.readFileSync(path.join(__dirname, "wow.lua"), "utf8"),
};
const scripts = process.argv.length > 2 ? process.argv.slice(2) : ["bags.lua", "bank.lua", "combat.lua", "professions.lua", "consumables.lua", "boe.lua", "scrap.lua", "iteminfo.lua", "sorting.lua", "layout.lua", "stalebuttons.lua", "titledrop.lua", "blocked.lua", "tooltip.lua", "borders.lua", "themes.lua", "backdrop.lua", "placement.lua", "options.lua"];
for (const script of scripts) {
  run({ script: path.join(__dirname, script), globals });
  if (script === "placement.lua") run({ script: path.join(__dirname, script), globals: { ...globals, FBL: globals.BROKER } });
}
