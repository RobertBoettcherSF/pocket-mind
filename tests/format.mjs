import fs from "fs";
import { buildPmne, parsePmne } from "../web/pmne.mjs";
import { emptyState, parseState, serializeState } from "../web/state.mjs";

const nlse = fs.readFileSync(process.argv[2] || "obj/sample.nlse");
const text = buildPmne({
  stamp: "v0.1 btest",
  reason: "f9",
  gloss: "steps=1\nloss_milli=2\n",
  nlse,
});
if (!text.startsWith("PMNE 1\n")) throw new Error("header");
const back = parsePmne(text);
if (back.reason !== "f9" || back.stamp !== "v0.1 btest") throw new Error("fields");
if (back.gloss !== "steps=1\nloss_milli=2\n") throw new Error("gloss");
if (back.nlse.length !== nlse.length) throw new Error("length");
for (let i = 0; i < nlse.length; i++) {
  if (back.nlse[i] !== nlse[i]) throw new Error("byte " + i);
}
parsePmne(text + "\n");

const state = emptyState("v0.1");
state.activeId = "c1";
state.conversations.push({
  id: "c1",
  title: "Hello",
  messages: [
    { role: "user", text: "hi", at: 1 },
    { role: "assistant", text: "hello", tiny: "?", at: 2, model: true, rating: "up", report: "too vague", build: "ok" },
  ],
});
state.coreB64 = "YQ==";
const again = parseState(serializeState(state));
if (again.conversations[0].messages[1].tiny !== "?") throw new Error("roundtrip");
if (again.conversations[0].messages[1].rating !== "up") throw new Error("rating");
if (again.conversations[0].messages[1].model !== true) throw new Error("model flag");
if (again.conversations[0].messages[1].report !== "too vague") throw new Error("report");
if (again.conversations[0].messages[1].build !== "ok") throw new Error("build");
let badRating = false;
try {
  const broken = JSON.parse(serializeState(state));
  broken.conversations[0].messages[1].rating = "maybe";
  parseState(JSON.stringify(broken));
} catch (e) {
  badRating = true;
}
if (!badRating) throw new Error("bad rating accepted");
let badBuild = false;
try {
  const broken = JSON.parse(serializeState(state));
  broken.conversations[0].messages[1].build = "star";
  parseState(JSON.stringify(broken));
} catch (e) {
  badBuild = true;
}
if (!badBuild) throw new Error("bad build accepted");
if (again.coreB64 !== "YQ==") throw new Error("core");
let threw = false;
try {
  parseState('{"kind":"nope"}');
} catch (e) {
  threw = true;
}
if (!threw) throw new Error("bad file accepted");
console.log("format ok");
