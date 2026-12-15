// PMNE v1: a text envelope around one NLSE v1 message.
// The NLSE bytes are the neuralese-ada format. The lines above them are the gloss.

export function bytesToB64(bytes) {
  let bin = "";
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin);
}

export function b64ToBytes(text) {
  const bin = atob(text.replace(/\s+/g, ""));
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function wrap(b64) {
  const lines = [];
  for (let i = 0; i < b64.length; i += 76) lines.push(b64.slice(i, i + 76));
  return lines.join("\n");
}

export function buildPmne({ stamp, reason, gloss, nlse }) {
  if (typeof stamp !== "string" || stamp.length === 0) {
    throw new Error("stamp");
  }
  if (typeof reason !== "string" || reason.length === 0) {
    throw new Error("reason");
  }
  if (typeof gloss !== "string") throw new Error("gloss");
  if (!(nlse instanceof Uint8Array) || nlse.length < 8) throw new Error("nlse");
  const glossBody = gloss.endsWith("\n") ? gloss : gloss + "\n";
  return (
    "PMNE 1\n" +
    "stamp: " + stamp + "\n" +
    "reason: " + reason + "\n" +
    "gloss:\n" +
    glossBody +
    "---NLSE---\n" +
    wrap(bytesToB64(nlse)) +
    "\n"
  );
}

export function parsePmne(text) {
  if (typeof text !== "string" || !text.startsWith("PMNE 1\n")) {
    throw new Error("not a PMNE file");
  }
  const mark = "\n---NLSE---\n";
  const cut = text.indexOf(mark);
  if (cut < 0) throw new Error("missing NLSE payload");
  const head = text.slice(0, cut);
  const b64 = text.slice(cut + mark.length).trim();
  const stampLine = head.match(/^stamp: (.+)$/m);
  const reasonLine = head.match(/^reason: (.+)$/m);
  const glossAt = head.indexOf("\ngloss:\n");
  if (!stampLine || !reasonLine || glossAt < 0) throw new Error("PMNE header");
  let gloss = head.slice(glossAt + "\ngloss:\n".length);
  if (!gloss.endsWith("\n")) gloss += "\n";
  const nlse = b64ToBytes(b64);
  if (nlse.length < 8 || String.fromCharCode(nlse[0], nlse[1], nlse[2], nlse[3]) !== "NLSE") {
    throw new Error("payload is not NLSE");
  }
  return { stamp: stampLine[1], reason: reasonLine[1], gloss, nlse };
}
