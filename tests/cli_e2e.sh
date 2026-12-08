#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_HOME="$(mktemp -d)"
trap 'rm -rf "$TMP_HOME"' EXIT
export HOME="$TMP_HOME"
CLI=(lua "$ROOT/bin/omarchy-vimified")

# Exercise the installed layout used by install.sh: a standalone CLI in
# ~/.local/bin resolving the plugin under ~/.config/omarchy/plugins.
mkdir -p "$HOME/.config/omarchy/plugins/omarchy-vimified" "$HOME/.local/bin"
cp -R "$ROOT/lua" "$HOME/.config/omarchy/plugins/omarchy-vimified/"
cp "$ROOT/bin/omarchy-vimified" "$HOME/.local/bin/omarchy-vimified"
INSTALLED=(lua "$HOME/.local/bin/omarchy-vimified")
"${INSTALLED[@]}" list System --json | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{if(!JSON.parse(s).actions.some(a=>a.action_id==="Files"))process.exit(1)})'
(cd "$HOME" && "${INSTALLED[@]}" list System --json) | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{if(!JSON.parse(s).actions.some(a=>a.action_id==="Files"))process.exit(1)})'

"${CLI[@]}" list System --json | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const x=JSON.parse(s);if(x.schema_version!==1||!x.actions.some(a=>a.action_id==="Files")||!x.actions.some(a=>a.kind==="imperative"))process.exit(1)})'
"${CLI[@]}" move System Files 1 | lua -e 'local s=io.read("*a"); assert(s:match("\"preview\":true")); assert(s:match("\"to\":\"1\""))'
test ! -e "$HOME/.config/omarchy/omarchy-vimified-overrides.json"
"${INSTALLED[@]}" move System Files 1 --apply | lua -e 'local s=io.read("*a"); assert(s:match("\"preview\":false"))'
OVERRIDES="$HOME/.config/omarchy/omarchy-vimified-overrides.json" CATALOG="$HOME/.config/omarchy/omarchy-vimified-actions.json" lua - "$ROOT" <<'LUA'
local j=dofile(arg[1] .. "/lua/overrides.lua")
local o=assert(j.read(os.getenv("OVERRIDES")))
assert(o["System::Files"]=="1")
local f=assert(io.open(os.getenv("CATALOG"))); local s=f:read("*a"); f:close()
assert(s:match('"id":"Files","key":"1"'))
LUA

if "${CLI[@]}" move System Files s >/dev/null 2>&1; then exit 1; else test "$?" -eq 3; fi
if "${CLI[@]}" move System Files Escape >/dev/null 2>&1; then exit 1; else test "$?" -eq 2; fi
if "${CLI[@]}" move System Files invented >/dev/null 2>&1; then exit 1; else test "$?" -eq 2; fi
if "${CLI[@]}" move Frames Fullscreen x >/dev/null 2>&1; then exit 1; else test "$?" -eq 2; fi

lua - "$ROOT" <<'LUA'
local root = arg[1]
local binds, commands = {}, {}
_G.hl = {
  unbind=function() end, bind=function(key, cb, opts) binds[key] = {cb=cb, opts=opts} end,
  exec_cmd=function(command) commands[#commands+1]=command end, dispatch=function() end,
  config=function() end, get_config=function() return 1 end,
  define_submap=function(_, cb) cb() end,
  dsp={submap=function() return {} end, focus=function() return {} end, layout=function() return {} end,
    window={swap=function() return {} end, resize=function() return {} end, move=function() return {} end}}
}
_G.o={bind=function() end,rebind=function() end}
local runtime=dofile(root .. "/lua/init.lua")
assert(binds["1"] and binds["1"].opts.description=="Files")
binds["1"].cb()
assert(commands[#commands]=="xdg-open '" .. os.getenv("HOME") .. "'")
assert(not binds.f or not binds.f.opts or binds.f.opts.description~="Files")
LUA
if "${CLI[@]}" move System Zoom\ Cursor h >/dev/null 2>&1; then exit 1; else test "$?" -eq 2; fi
# An actual overlay FileView callback updates the action model and preserves
# static direct-binding help while reflecting the CLI's real move and restore.
node - "$ROOT" "$HOME/.config/omarchy/omarchy-vimified-actions.json" <<'NODE'
const fs=require('fs'), vm=require('vm');
const root=process.argv[2], catalog=process.argv[3];
const model=fs.readFileSync(root+'/SubmapsModel.js','utf8').replace('.pragma library','');
const qml=fs.readFileSync(root+'/VimifiedOverlay.qml','utf8');
const match=qml.match(/property FileView actionCatalogFile: FileView \{([\s\S]*?)\n  \}/);
if (!match) throw new Error('action catalog FileView not found');
const onLoaded=match[1].match(/onLoaded:\s*\{([\s\S]*?)\n    \}/);
if (!onLoaded) throw new Error('action catalog FileView callback not found');
vm.createContext({});
let filePayload=fs.readFileSync(catalog,'utf8');
const context=vm.createContext({console:{warn:()=>{}}, text:()=>filePayload,
  root:{opened:true,currentSubmapName:'System',currentSubmap:null}});
context.root.root=context.root;
vm.runInContext(model,context);
context.root.SubmapsModel=context;
context.root.refresh=new Function('SubmapsModel','text','root',onLoaded[1]).bind(null,context,()=>filePayload,context.root);
context.root.refresh();
const entries=Array.from(context.getSubmap('System').entries, e=>Array.from(e));
const files=entries.find(([,label])=>label==='Files (default app)');
if (!files || files[0]!=='1') throw new Error('Files label/key was not preserved on move');
if (!entries.some(([key,label])=>key==='v' && label==='+Volume Control...')) throw new Error('direct-binding help was lost');
filePayload=fs.readFileSync(catalog,'utf8');
context.root.refresh();
if (Array.from(context.getSubmap('System').entries,e=>Array.from(e)).find(([,label])=>label==='Files (default app)')[0]!=='1') throw new Error('real move catalog was not reflected');
NODE

"${INSTALLED[@]}" restore System Files --apply >/dev/null
node - "$ROOT" "$HOME/.config/omarchy/omarchy-vimified-actions.json" <<'NODE'
const fs=require('fs'), vm=require('vm');
const root=process.argv[2], catalog=process.argv[3];
const model=fs.readFileSync(root+'/SubmapsModel.js','utf8').replace('.pragma library','');
const qml=fs.readFileSync(root+'/VimifiedOverlay.qml','utf8');
const match=qml.match(/property FileView actionCatalogFile: FileView \{([\s\S]*?)\n  \}/);
if (!match) throw new Error('action catalog FileView not found');
const onLoaded=match[1].match(/onLoaded:\s*\{([\s\S]*?)\n    \}/);
if (!onLoaded) throw new Error('action catalog FileView callback not found');
let filePayload=fs.readFileSync(catalog,'utf8');
const context=vm.createContext({console:{warn:()=>{}}, text:()=>filePayload,
  root:{opened:true,currentSubmapName:'System',currentSubmap:null}});
context.root.root=context.root;
vm.runInContext(model,context);
context.root.SubmapsModel=context;
context.root.refresh=new Function('SubmapsModel','text','root',onLoaded[1]).bind(null,context,()=>filePayload,context.root);
context.root.refresh();
const files=Array.from(context.getSubmap('System').entries,e=>Array.from(e)).find(([,label])=>label==='Files (default app)');
if (!files || files[0]!=='f') throw new Error('Files restore was not reflected from real catalog');
if (!Array.from(context.getSubmap('System').entries,e=>Array.from(e)).some(([key,label])=>key==='v' && label==='+Volume Control...')) throw new Error('direct-binding help was lost after restore');
NODE

OVERRIDES="$HOME/.config/omarchy/omarchy-vimified-overrides.json" lua - "$ROOT" <<'LUA'
local j=dofile(arg[1] .. "/lua/overrides.lua")
local o=assert(j.read(os.getenv("OVERRIDES")))
assert(o["System::Files"]==nil)
LUA
mkdir "$HOME/.config/omarchy/omarchy-vimified-overrides.json.lock"
if "${INSTALLED[@]}" move System Files 1 --apply >/dev/null 2>&1; then exit 1; else test "$?" -eq 4; fi
rmdir "$HOME/.config/omarchy/omarchy-vimified-overrides.json.lock"
CATALOG="$HOME/.config/omarchy/omarchy-vimified-actions.json" lua - "$ROOT" <<'LUA'
local root=arg[1]
local f=assert(io.open(os.getenv("CATALOG"))); local s=f:read("*a"); f:close()
assert(s:match('"submap":"System","id":"Files","key":"f"'))
LUA
echo "CLI end-to-end passed"
