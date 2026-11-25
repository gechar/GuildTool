const fs=require('fs'), lp=require('luaparse');
let bad=0;
for (const f of process.argv.slice(2)) {
  try { lp.parse(fs.readFileSync(f,'utf8').replace(/^\uFEFF/,''), {luaVersion:'5.1'}); }
  catch(e){ bad++; console.log('ERREUR', f, e.message); }
}
console.log(bad? 'KO':'syntaxe OK');
