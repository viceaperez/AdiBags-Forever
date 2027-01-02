// Code the tests run against but the repo doesn't hold: Blizzard's own interface files and the Ace3 libraries, each fetched
// once from a pinned commit into tests/vendor (git-ignored: Blizzard's code is never committed or packaged).
const { execFileSync } = require("child_process"), fs = require("fs"), path = require("path");
const UI = "Gethe/wow-ui-source/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/"; // WoW Forever 1.60.1 (71619)
const ACE = "WoWUIDev/Ace3/10daff5768c546e95b19fbfad8e966ce02fd96b2/";
const LDB = "tekkub/libdatabroker-1-1/1a63ede0248c11aa1ee415187c1f9c9489ce3e02/";
const FBL = "viceaperez/LibFrameBroker/a6381fe3fcd88a581ab7408b43c09320e0cbc862/LibFrameBroker-1.0/"; // 0.4
const PANELS = UI + "Blizzard_UIPanels_Game/";
const BLIZZARD = {
  MIXIN: UI + "Blizzard_SharedXMLBase/Mixin.lua",
  ITEM_LOCATION: UI + "Blizzard_ObjectAPI/Mainline/ItemLocation.lua",
  ITEM_BUTTON_SHARED: UI + "Blizzard_ItemButton/Shared/ItemButtonTemplate.lua",
  ITEM_BUTTON: UI + "Blizzard_ItemButton/Mainline/ItemButtonTemplate.lua",
  CONTAINER: PANELS + "Mainline/ContainerFrame.lua",
  BANK_TEMPLATES: PANELS + "Mainline/BankFrameTemplates.lua",
  BANK: PANELS + "Camelot/BankFrame.lua",
  BACKDROP: UI + "Blizzard_SharedXML/Backdrop.lua",
  BANK_REGISTRATION: PANELS + "BankFrameRegistration.lua",
  INTERACTION: PANELS + "Shared/PlayerInteractionFrameManager.lua",
};
const LIBS = [
  ACE + "LibStub/LibStub.lua",
  ACE + "CallbackHandler-1.0/CallbackHandler-1.0.lua",
  ...["AceAddon-3.0", "AceDB-3.0", "AceHook-3.0", "AceConsole-3.0"].map((n) => `${ACE}${n}/${n}.lua`),
  LDB + "LibDataBroker-1.1.lua",
];
// As another addon brings it (AdiBags doesn't ship it)
const BROKER = [LIBS[0], ...["LibFrameBroker-1.0", "Drag", "Anchor", "Notify", "Window"].map((n) => `${FBL}${n}.lua`)];
const CONFIG_LIBS = [
  ACE + "AceDBOptions-3.0/AceDBOptions-3.0.lua",
  ACE + "AceConfig-3.0/AceConfigRegistry-3.0/AceConfigRegistry-3.0.lua",
];

function get(url) {
  const [, repo, commit, file] = url.match(/^[^/]+\/([^/]+)\/(\w+)\/(.*)$/);
  const at = path.join(__dirname, "vendor", repo + "-" + commit.slice(0, 8), file.replace(/\//g, "_"));
  if (!fs.existsSync(at)) {
    fs.mkdirSync(path.dirname(at), { recursive: true });
    const part = at + "." + process.pid;
    execFileSync("curl", ["-fsSL", "--retry", "3", "-m", "30", "-o", part, "https://raw.githubusercontent.com/" + url], { stdio: "inherit" });
    fs.renameSync(part, at);
  }
  return { name: path.basename(file), src: fs.readFileSync(at, "utf8") };
}
module.exports = () => ({
  BLIZZARD: Object.fromEntries(Object.entries(BLIZZARD).map(([key, url]) => [key, get(url).src])),
  LIBS: LIBS.map(get), CONFIG_LIBS: CONFIG_LIBS.map(get), BROKER: BROKER.map(get),
});
