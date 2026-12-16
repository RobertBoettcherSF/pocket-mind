import { splitMessage } from "../web/blocks.mjs";

function codes(text) {
  return splitMessage(text).filter((p) => p.kind === "code");
}

const fenced = [
  "Here are the files.",
  "",
  "```hello.adb",
  "procedure Hello is",
  "begin",
  "   null;",
  "end Hello;",
  "```",
  "",
  "```hello.ads",
  "package Hello is",
  "end Hello;",
  "```",
  "",
  "```hello.gpr",
  "project Hello is",
  "end Hello;",
  "```",
].join("\n");
const fencedCodes = codes(fenced);
if (fencedCodes.length !== 3) throw new Error("fenced count " + fencedCodes.length);
if (fencedCodes[0].label !== "hello.adb" || !fencedCodes[0].text.includes("procedure Hello")) {
  throw new Error("fenced adb");
}
if (fencedCodes[1].label !== "hello.ads" || fencedCodes[2].label !== "hello.gpr") {
  throw new Error("fenced names");
}
if (fencedCodes[0].text.includes("```")) throw new Error("fence leaked");

const named = "hello.adb\n```ada\nprocedure Hello is\nbegin\n   null;\nend Hello;\n```\n";
const namedCodes = codes(named);
if (namedCodes.length !== 1 || namedCodes[0].label !== "hello.adb") throw new Error("name before fence");
if (splitMessage(named).some((p) => p.kind === "text" && p.text.includes("hello.adb"))) {
  throw new Error("filename left in prose");
}

const bare = [
  "Three files follow.",
  "",
  "hello.adb",
  "with Ada.Text_IO;",
  "procedure Hello is",
  "begin",
  "   Ada.Text_IO.Put_Line (\"Hi\");",
  "end Hello;",
  "",
  "hello.ads",
  "package Hello is",
  "end Hello;",
  "",
  "hello.gpr",
  "project Hello is",
  "   for Main use (\"hello.adb\");",
  "end Hello;",
  "",
  "That is the whole program.",
].join("\n");
const bareCodes = codes(bare);
if (bareCodes.length !== 3) throw new Error("bare count " + bareCodes.length);
if (bareCodes.map((c) => c.label).join(",") !== "hello.adb,hello.ads,hello.gpr") {
  throw new Error("bare labels " + bareCodes.map((c) => c.label).join(","));
}
const tail = splitMessage(bare).filter((p) => p.kind === "text").map((p) => p.text).join("\n");
if (!tail.includes("Three files follow.") || !tail.includes("That is the whole program.")) {
  throw new Error("prose dropped");
}
if (bareCodes[0].text.includes("That is the whole")) throw new Error("prose inside code");

const mention = "Please look at hello.adb when you have a moment.";
const mentionParts = splitMessage(mention);
if (mentionParts.length !== 1 || mentionParts[0].kind !== "text") throw new Error("mention split");

const sentence = "I like short answers, and I will say so again.";
if (codes(sentence).length !== 0) throw new Error("sentence became code");

console.log("blocks ok");
