// Same calls as tests/smoke.adb up to the hash line. Prints the unsigned hash.
import fs from "fs";

const path = process.argv[2] || "web/pocket.wasm";
const bytes = fs.readFileSync(path);
const { instance } = await WebAssembly.instantiate(bytes, {});
const ada = instance.exports;
const mem = () => new Uint8Array(ada.memory.buffer);

function load(s) {
  const p = ada.pm_text_ptr();
  const m = mem();
  for (let i = 0; i < s.length; i++) m[p + i] = s.charCodeAt(i);
}

const sample = "banana banana banana banana";
ada.pm_init(1);
if (ada.pm_ready() !== 1) throw new Error("not ready");
load(sample);
if (ada.pm_observe(sample.length) !== 0) throw new Error("observe");
if (ada.pm_note(sample.length, 0) !== 0) throw new Error("note");
const loss1 = ada.pm_train(sample.length);
load(sample);
if (ada.pm_observe(sample.length) !== 0) throw new Error("observe");
if (ada.pm_note(sample.length, 0) !== 0) throw new Error("note");
const loss2 = ada.pm_train(sample.length);
if (!(loss1 > 0 && loss2 > 0 && loss2 < loss1)) {
  throw new Error("loss did not fall: " + loss1 + " " + loss2);
}
if (ada.pm_consolidate() !== 0) throw new Error("consolidate");
for (let n = 0; n < 6; n++) {
  load(sample);
  if (ada.pm_observe(sample.length) !== 0) throw new Error("observe");
  if (ada.pm_train(sample.length) <= 0) throw new Error("train");
}
if (ada.pm_query(2) <= 4) throw new Error("hidden did not grow");
if (ada.pm_query(3) < 1) throw new Error("no memory");
const hash = ada.pm_hash() >>> 0;
const nlseLen = ada.pm_write_nlse();
if (nlseLen < 40) throw new Error("nlse");
const base = ada.pm_nlse_ptr();
const nlse = mem().slice(base, base + nlseLen);
if (String.fromCharCode(nlse[0], nlse[1], nlse[2], nlse[3]) !== "NLSE") {
  throw new Error("magic");
}
if (ada.pm_nlse_check() !== 0) throw new Error("nlse check");
const stateLen = ada.pm_export_state();
const saved = mem().slice(ada.pm_state_ptr(), ada.pm_state_ptr() + stateLen);
ada.pm_init(9);
mem().set(saved, ada.pm_state_ptr());
if (ada.pm_import_state() !== 0) throw new Error("import");
if ((ada.pm_hash() >>> 0) !== hash) throw new Error("hash roundtrip");
process.stdout.write(String(hash) + "\n");
