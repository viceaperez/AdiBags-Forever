// The addon's Lua files in toc order, as the packager ships them: [{ name, src }].
const fs = require("fs"), path = require("path");
const root = path.join(__dirname, "..");
const released = (src) => src.replace(/--@(debug|alpha)@[\s\S]*?--@end-\1@/g, (block) => block.replace(/[^\n]/g, ""));
module.exports = (toc) => fs.readFileSync(path.join(root, toc), "utf8").split(/\r?\n/)
  .map((l) => l.trim().replace(/^\.\.\\AdiBags\\/, ""))
  .filter((l) => l && !l.startsWith("#") && !l.startsWith("libs\\"))
  .map((name) => ({ name, src: released(fs.readFileSync(path.join(root, ...name.split("\\")), "utf8")) }));
