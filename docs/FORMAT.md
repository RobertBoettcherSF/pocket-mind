# Neuralese files

Pocket Mind writes a **PMNE** file (Pocket Mind Neuralese envelope), version 1. It is UTF-8 text. The latent vectors inside it are an **NLSE** v1 message, the format from [neuralese-ada](https://github.com/RobertBoettcherSF/neuralese-ada/blob/main/docs/FORMAT.md). `neuralese stats` can read that payload after it is extracted.

## PMNE 1

```
PMNE 1
stamp: <the page stamp>
reason: <why this file was written>
gloss:
<one line per fact, ending in LF>
---NLSE---
<base64 of the NLSE bytes, 76 columns>
```

`reason` is one word: `f9`, `auto-stop`, `overnight-stop`, `stall`, `phrase`, or `offered`.

The gloss is plain text. The Ada core writes the training steps, loss in milli-nats, live hidden width, prompt weights, and each memory as a score, an optional mark, a role (`u` user or `a` assistant) and the note. A liked memory is `+`, a disliked memory is `-`, and a reported memory is `!`. An unrated memory has no mark. After those lines, the page may add one `report:` line per commentary, shortened to 180 characters, and at most six of them. Those lines are still part of the gloss, before `---NLSE---`. They are not inside the NLSE payload. Another program can read the gloss without knowing the vectors. The vectors are the memories' hidden states, or the current hidden state when there is no memory yet.

```
- 140 + a: short answers are welcome
- 90 - a: a reply he disliked
- 80 ! a: a reply he reported
- 100 a: an unrated note
report: it ignored the question
```

## NLSE payload

| Field | Value Pocket Mind writes |
| --- | --- |
| magic | `NLSE` |
| version | 1 |
| flags | 0 |
| tag | `pocket-mind` |
| layer | training steps |
| dim | 16 |
| steps | one per memory, or 1 |
| exponent | 8 on every step |
| mantissa | the hidden unit, an integer |
| CRC-32 | zlib CRC of every preceding byte |

An element means `mantissa / 256`. Exponent 8 is the NLSE rule `mantissa × 2^(E − 16)`.

`tests/check_nlse.py` checks the payload. `web/pmne.mjs` builds and reads the envelope. To hand the payload to the neuralese-ada CLI:

```
python3 - << 'PY'
import pathlib, base64, sys
text = pathlib.Path(sys.argv[1]).read_text()
b64 = text.split("---NLSE---", 1)[1]
pathlib.Path("note.nlse").write_bytes(base64.b64decode(b64))
PY
note.pmne
```

Then `neuralese stats note.nlse` from a build of neuralese-ada.
