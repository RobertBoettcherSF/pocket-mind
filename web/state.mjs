// Full Pocket Mind state as JSON. The Ada world is coreB64, not interpreted here.

export const STATE_KIND = "pocket-mind-state";
export const STATE_VERSION = 1;

export function emptyState(stamp) {
  return {
    kind: STATE_KIND,
    version: STATE_VERSION,
    stamp: stamp || "",
    activeId: null,
    conversations: [],
    coreB64: "",
    settings: { lang: "en-GB", sound: true },
    checkpoint: null,
    errors: [],
  };
}

export function serializeState(state) {
  return JSON.stringify(state);
}

function checkMessage(m) {
  if (!m || (m.role !== "user" && m.role !== "assistant")) {
    throw new Error("bad message role");
  }
  if (typeof m.text !== "string") throw new Error("bad message text");
  if (m.tiny != null && typeof m.tiny !== "string") throw new Error("bad tiny note");
  if (m.rating != null && m.rating !== "up" && m.rating !== "down") {
    throw new Error("bad rating");
  }
  if (m.model != null && typeof m.model !== "boolean") throw new Error("bad model flag");
  if (m.build != null && m.build !== "ok" && m.build !== "fail") throw new Error("bad build");
  if (m.report != null && typeof m.report !== "string") throw new Error("bad report");
  if (typeof m.report === "string" && m.report.length > 500) throw new Error("report too long");
}

function checkConversation(c) {
  if (!c || typeof c.id !== "string" || typeof c.title !== "string") {
    throw new Error("bad conversation");
  }
  if (!Array.isArray(c.messages)) throw new Error("bad messages");
  c.messages.forEach(checkMessage);
}

export function parseState(text) {
  const data = JSON.parse(text);
  if (!data || data.kind !== STATE_KIND || data.version !== STATE_VERSION) {
    throw new Error("not a Pocket Mind state");
  }
  if (!Array.isArray(data.conversations)) throw new Error("conversations");
  data.conversations.forEach(checkConversation);
  if (data.activeId != null && typeof data.activeId !== "string") {
    throw new Error("active");
  }
  if (typeof data.coreB64 !== "string") throw new Error("core");
  if (!data.settings || typeof data.settings.lang !== "string" || typeof data.settings.sound !== "boolean") {
    throw new Error("settings");
  }
  if (!Array.isArray(data.errors)) data.errors = [];
  return data;
}
