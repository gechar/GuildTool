// Compte les upvalues de chaque fonction d'un fichier Lua 5.1 (limite : 60).
// Usage : node upvalues.js fichier.lua [seuil]
const fs = require('fs'), lp = require('luaparse');
const src = fs.readFileSync(process.argv[2], 'utf8').replace(/^﻿/, '');
const limit = Number(process.argv[3] || 40);
const ast = lp.parse(src, { luaVersion: '5.1', locations: true });

const funcs = []; // { line, name, ups: Set }
// scope = { vars: Set, fn: funcRecord|null (null = chunk) }
function walk(node, scopes, fnStack) {
  if (!node || typeof node !== 'object') return;
  if (Array.isArray(node)) { node.forEach(n => walk(n, scopes, fnStack)); return; }
  const top = scopes[scopes.length - 1];
  const declare = id => top.vars.add(id.name);
  const newScope = fn => ({ vars: new Set(), fn: fn === undefined ? top.fn : fn });

  switch (node.type) {
    case 'LocalStatement':
      walk(node.init, scopes, fnStack);
      node.variables.forEach(declare);
      return;
    case 'FunctionDeclaration': {
      let name = '(anon)';
      if (node.identifier) {
        if (node.isLocal) { declare(node.identifier); name = node.identifier.name; }
        else { walk(node.identifier, scopes, fnStack); name = src.slice(node.identifier.range ? node.identifier.range[0] : 0, node.identifier.range ? node.identifier.range[1] : 0) || 'fn'; }
      }
      const rec = { line: node.loc.start.line, name, ups: new Set() };
      funcs.push(rec);
      const s = newScope(rec);
      node.parameters.forEach(p => { if (p.type === 'Identifier') s.vars.add(p.name); });
      walk(node.body, scopes.concat([s]), fnStack.concat([rec]));
      return;
    }
    case 'Identifier': {
      // cherche la déclaration la plus proche
      for (let i = scopes.length - 1; i >= 0; i--) {
        if (scopes[i].vars.has(node.name)) {
          const declFn = scopes[i].fn;
          // upvalue pour chaque fonction entre la déclaration et l'usage
          for (let j = fnStack.length - 1; j >= 0 && fnStack[j] !== declFn; j--) fnStack[j].ups.add(node.name);
          return;
        }
      }
      return; // global
    }
    case 'ForNumericStatement': {
      walk([node.start, node.end, node.step], scopes, fnStack);
      const s = newScope(); s.vars.add(node.variable.name);
      walk(node.body, scopes.concat([s]), fnStack); return;
    }
    case 'ForGenericStatement': {
      walk(node.iterators, scopes, fnStack);
      const s = newScope(); node.variables.forEach(v => s.vars.add(v.name));
      walk(node.body, scopes.concat([s]), fnStack); return;
    }
    case 'DoStatement': case 'WhileStatement':
      walk(node.condition, scopes, fnStack);
      walk(node.body, scopes.concat([newScope()]), fnStack); return;
    case 'RepeatStatement': {
      const s = newScope();
      walk(node.body, scopes.concat([s]), fnStack);
      walk(node.condition, scopes.concat([s]), fnStack); return;
    }
    case 'IfClause': case 'ElseifClause': case 'ElseClause':
      walk(node.condition, scopes, fnStack);
      walk(node.body, scopes.concat([newScope()]), fnStack); return;
    case 'MemberExpression':
      walk(node.base, scopes, fnStack); return; // .champ n'est pas une variable
    case 'TableKeyString':
      walk(node.value, scopes, fnStack); return;
  }
  for (const k in node) {
    if (k === 'loc' || k === 'range' || k === 'type') continue;
    walk(node[k], scopes, fnStack);
  }
}
walk(ast.body, [{ vars: new Set(), fn: null }], []);
funcs.sort((a, b) => b.ups.size - a.ups.size);
const max = funcs.length ? funcs[0].ups.size : 0;
console.log('max upvalues:', max, '(Lua 5.1 limit: 60)');
funcs.filter(f => f.ups.size >= limit).forEach(f => console.log(`  line ${f.line} ${f.name}: ${f.ups.size}`));
