// Split a chat message into prose and copyable code.
// Fenced blocks are always code. An unfenced file is code only when a line
// is nothing but a filename and the lines after it look like source, not a
// sentence. A filename mentioned inside a sentence stays prose.

const SOURCE = "adb|ads|gpr|adc|md|txt|sh|py|html|js|mjs|json|yaml|yml|toml|c|h|cpp|hpp|rs|go";
const FILE_RE = new RegExp("^[A-Za-z0-9_][A-Za-z0-9_./-]*\\.(" + SOURCE + ")$", "i");
const CODE_RE = /^(with|use|package|procedure|function|begin|end|type|subtype|pragma|project|for|is|null|limited|private|generic|task|protected|renames|return|if|then|else|elsif|loop|while|case|when|declare|exception|others|constant|aliased|access|array|record|of|new|in|out)\b/i;

export function isFileName(line) {
  return FILE_RE.test(String(line || "").trim()) && String(line).trim() === line;
}

function looksLikeCode(line) {
  if (!line || line.trim() === "") return false;
  if (/^\s+\S/.test(line)) return true;
  const s = line.trim();
  if (CODE_RE.test(s)) return true;
  if (/;\s*(--.*)?$/.test(s) && s.split(/\s+/).length <= 14) return true;
  return false;
}

function looksLikeProse(line) {
  const s = line.trim();
  if (!s || isFileName(s)) return false;
  if (looksLikeCode(line)) return false;
  return /\s/.test(s) && /[A-Za-z]/.test(s);
}

function takeUnfenced(lines, start) {
  const body = [];
  let i = start + 1;
  while (i < lines.length) {
    const raw = lines[i];
    if (isFileName(raw.trim()) && raw.trim() === raw) break;
    if (raw.trim() === "") {
      let j = i + 1;
      while (j < lines.length && lines[j].trim() === "") j++;
      if (j >= lines.length) break;
      if (isFileName(lines[j].trim()) && lines[j].trim() === lines[j]) break;
      if (looksLikeProse(lines[j])) break;
      body.push(raw);
      i++;
      continue;
    }
    if (looksLikeProse(raw) && body.length > 0) break;
    body.push(raw);
    i++;
  }
  while (body.length && body[body.length - 1].trim() === "") body.pop();
  if (!body.some(looksLikeCode)) return null;
  return { text: body.join("\n"), next: i };
}

function peelFileLabel(buf, info) {
  let label = info || "";
  if (!buf.length) return label;
  const raw = buf[buf.length - 1];
  const last = raw.trim();
  if (raw !== last || !FILE_RE.test(last)) return isFileName(info) ? info : label;
  if (!info || !FILE_RE.test(info)) label = last;
  buf.pop();
  while (buf.length && buf[buf.length - 1].trim() === "") buf.pop();
  return label;
}

export function splitMessage(text) {
  const lines = String(text || "").replace(/\r\n/g, "\n").split("\n");
  const parts = [];
  const buf = [];
  const flush = () => {
    if (!buf.length) return;
    const chunk = buf.join("\n");
    if (chunk.trim()) parts.push({ kind: "text", text: chunk });
    buf.length = 0;
  };
  let i = 0;
  while (i < lines.length) {
    const fence = lines[i].match(/^(`{3,})([^`]*)$/);
    if (fence) {
      const open = fence[1].length;
      const info = fence[2].trim();
      const body = [];
      let j = i + 1;
      let closed = false;
      const close = new RegExp("^`{" + open + ",}\\s*$");
      while (j < lines.length) {
        if (close.test(lines[j])) {
          closed = true;
          break;
        }
        body.push(lines[j]);
        j++;
      }
      if (closed) {
        const label = peelFileLabel(buf, info);
        flush();
        parts.push({ kind: "code", text: body.join("\n"), label });
        i = j + 1;
        continue;
      }
    }
    if (isFileName(lines[i])) {
      const taken = takeUnfenced(lines, i);
      if (taken) {
        flush();
        parts.push({ kind: "code", text: taken.text, label: lines[i] });
        i = taken.next;
        continue;
      }
    }
    buf.push(lines[i]);
    i++;
  }
  flush();
  if (!parts.length) parts.push({ kind: "text", text: String(text || "") });
  return parts;
}
