// Banc de test de l'addon hors du jeu : API WoW simulée (wow.lua), fichiers de l'addon (ordre donné), puis un
// scénario (test_*.lua), dans fengari (Lua 5.3 écrit en JavaScript).
//   npm install --prefix %TEMP%\gtsim fengari luaparse   (une fois, HORS du dossier du jeu : Battle.net vérifie ses fichiers)
//   set NODE_PATH=%TEMP%\gtsim\node_modules               (bash : export NODE_PATH="$TEMP/gtsim/node_modules")
//   cd tools/wowsim
//   node run.js test_noexe.lua Data.lua TalentRef.lua Locale.lua Core.lua Autofill.lua Comm.lua Identity.lua UI.lua UI_List.lua UI_Members.lua
//   node run.js test_ui.lua <tous les .lua du .toc, dans l'ordre>     (écrans : fenêtre, Members, Loots…)
//   node luacheck.js ../../*.lua   (syntaxe)   ·   node upvalues.js ../../Fichier.lua   (limite de 60 upvalues)
// Différences avec le jeu : Lua 5.3 (string.format("%d") refuse les nombres à virgule), API simulée minimale.
const fs = require("fs"), path = require("path");
const { lua, lauxlib, lualib, to_luastring } = require("fengari");
const ADDON = path.resolve(__dirname, "..", "..");
const [, , scenario, ...files] = process.argv;
const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
function run(src, name) {
  if (lauxlib.luaL_loadbuffer(L, to_luastring(src), null, to_luastring("@" + name)) !== lua.LUA_OK
      || lua.lua_pcall(L, 0, 0, 0) !== lua.LUA_OK) {
    console.log("ERREUR", name, lua.lua_tojsstring(L, -1));
    process.exit(1);
  }
}
run(fs.readFileSync(path.join(__dirname, "wow.lua"), "utf8"), "wow.lua");
lua.lua_newtable(L);
for (const f of files.filter(f => !f.startsWith("@"))) {
  lua.lua_pushstring(L, to_luastring(fs.readFileSync(path.join(ADDON, f), "utf8").replace(/^\uFEFF/, "")));
  lua.lua_setfield(L, -2, to_luastring(f));
}
lua.lua_setglobal(L, to_luastring("FILES"));
// « @NomAddon » dans la liste : les fichiers suivants forment un autre addon (son propre espace de noms, NS[nom])
run(`ns = {} NS = {}
local cur, curName = ns, ${JSON.stringify(process.env.ADDON_NAME || "GuildTool")}
NS[curName] = ns
for _, n in ipairs({ ${files.map(f => JSON.stringify(f)).join(", ")} }) do
  if n:sub(1, 1) == "@" then
    curName, cur = n:sub(2), {}
    NS[curName] = cur
  else
    local f = assert(load(FILES[n], "@" .. n))
    f(curName, cur)
  end
end`, "loader");
run(fs.readFileSync(scenario, "utf8"), path.basename(scenario));
