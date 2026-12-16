# Pocket Mind

A chat you run in your own browser: a small pretrained model on WebGPU, and a tiny mind that learns from the conversation. No server and no account. The page is static files. The tiny mind, its memory and the Neuralese writer are plain Ada compiled to WebAssembly.

**Open the page:** https://rawcdn.githack.com/RobertBoettcherSF/pocket-mind/312973508ef816853af401d62ac92da0a4d110cb/index.html

That commit is pinned. The same build on the moving branch is https://raw.githack.com/RobertBoettcherSF/pocket-mind/cursor/pocket-mind-browser-0600/index.html

The stamp on the page is `v0.7 b20261216-1452 c482a58`. It names the source commit. `version.txt` carries the same string.

This page, the Ada, and this README were written by an AI assistant (Grok) for Robert Boettcher. It is not his own wording.

## Use it

Open the link above in Chrome or Edge on a computer with WebGPU. The first time a browser follows a githack HTML link, githack shows a short notice. Choose **Open the page**. The first visit then downloads a small chat model (about 200 MB on a desktop, the 135M model on a narrow screen) and the browser caches it. Later visits start from that cache.

Type in the box at the bottom. Enter sends. The pretrained reply is the main column. The tiny mind's own fragment sits under that reply and in the panel on the right (under the conversation on a phone). Its loss, hidden width, memories and steps update as it trains.

| Control | What it does |
| --- | --- |
| Auto | Short training cycles while the tab is open. Press again to stop and download a Neuralese file. |
| Overnight | A longer run for a laptop you leave on. It asks the browser to keep the screen awake (Wake Lock). Press again to stop and download. Progress is saved after every cycle. |
| Neuralese, or F9 | Download a Neuralese file now. On a phone, use the button. |
| Trace, or Shift+F9 | Download `pocket-mind-trace.txt`: recent replies, skips, builds, and whether the checker answered. |
| Debug | Download a short JSON report: settings, frames per second, errors. |
| Export / Import | Move the whole state (chats, tiny-mind weights, memories) between a laptop and a phone. |
| EN DE ES FR | The chrome language. The chat itself stays in the language you type. |
| Sound | A short tone on send. |
| Thumbs | On a real pretrained reply. Press again to clear. |
| Report | On a real pretrained reply. A short note on why it was wrong. Edit or clear it later. |
| Copy | On every message, on hover. On a phone the button stays visible. Copies that message's text. |
| Code copy | On each code block inside a reply. Copies that block only. |
| Ada checker | On this computer, `ada-loop` builds a folder he chose. Auto feeds the compiler output back. |

If the browser has no WebGPU, the page says so. The tiny mind still learns and the buttons still work.

## Thumbs

A reply that came from the pretrained model has a thumbs up and a thumbs down. The same thumb again clears the rating. The choice sits on that message, so it stays in IndexedDB and in an export file. Notices such as the GPU line and the downloading line are not replies, so they have no thumbs, and they stay in the chat history as before.

The thumbs do not retrain the pretrained model. Up to two liked replies are copied into the next prompt as examples of answers he liked. The latest disliked reply is named there so the model can avoid that kind of answer.

The tiny mind already took one training pass when the reply arrived, and a thumb cannot undo that pass. A like runs two more passes on that exchange. A dislike adds no further training, and Auto and Overnight skip that exchange. A like also raises the memory score, so the note is more likely to be kept.

In a Neuralese gloss, a liked memory is marked `+` and a disliked memory is marked `-`. An unrated memory has no mark.

## Report

Report sits next to the thumbs on a reply that came from the pretrained model. It opens a short box: why this response was wrong. Save keeps that commentary on the message. Report again edits it. Clear removes it. Export and import carry it with the chat. Status lines still have no Report button, and they are still sent back in the history.

A report means he judged that reply wrong. Auto and Overnight do not replay that exchange, the same as a thumbs down, even if the reply also has a thumbs up. The commentary is copied into the next prompt, with the reply, so the pretrained model can avoid that kind of answer. The tiny character model does not read the commentary and is not trained on those words. It only skips the exchange later. The pass it already took when the reply first arrived stays.

The Neuralese gloss marks that memory with `!`. Up to six commentaries are added as `report:` lines in the gloss, each shortened to 180 characters. The NLSE payload is unchanged.

## Copy

Every message has a Copy button. On a wide screen it appears when the pointer is over the message, or when the keyboard focus is inside it. On a phone, and on any screen that does not hover, the button stays visible. It copies the message text, not the tiny-mind line and not a report.

When a reply contains code, each block has its own Copy button. A fenced block (three backticks) is always its own block. If the line after the opening fence is a filename such as `hello.adb`, or a filename sits on the line just above the fence, that name is the label and is not part of the copied text. The same split happens without fences when a line is nothing but a filename (`hello.adb`, `hello.ads`, `hello.gpr`, and the other source suffixes listed in `web/blocks.mjs`) and the following lines look like source. A filename mentioned inside a sentence stays ordinary text, so a paragraph is not turned into code. The page does not write Ada of its own. It only makes copyable whatever text is already in the reply.

## Ada checker

The page cannot run GNAT. On the computer where the sources should be built, start the checker and leave that terminal open:

```
sh tools/fetch-ada-examples.sh "$HOME/Desktop/ada-corpus"; gnatmake -gnata -gnatwa -gnatwe -o ada-loop src/ada_loop.adb && ./ada-loop "$HOME/Desktop/helloWorldADA"
```

Run that in the extracted folder. It is the command for GNAT 12.3. It does not need an extra language flag. The first part downloads AdaCore Learn course text into `~/Desktop/ada-corpus` and keeps only short examples that compile. Those copies stay on this computer. They are not in this repository, and they are not under the MIT license. The folder's `NOTICE.txt` says the course text is kept as CC BY-SA 4.0. Hello World programs from the course are left out. If the download fails, the command still builds and starts the checker, and Auto continues with no examples.

The folder is the one he names. As soon as `ada-loop` starts, before the page has sent anything, that folder contains `GOAL.txt`, `PROGRESS.txt`, and `OBSTACLES.txt`. The terminal prints that it is listening, the folder path, whether `gprbuild` was found, and `waiting for the page`. Each time the page asks, the terminal prints `page asked for status`. A build, a refusal, or a skip is printed when it happens.

The checker listens only on `127.0.0.1:8766`. It accepts Ada bodies, specs, and one project file, writes them into that folder, and runs `gprbuild` on the project. It does not open a shell, and it will not run a command named by the model. A project that changes the compiler driver, or that points outside the folder, is refused and that refusal is written down.

Then open this page in desktop Chrome and press Auto. He does not type a setup prompt. While Auto is on and the checker is connected, the chat model is also told to answer with a named `.gpr` and a named `.adb`. The sentence about a Neuralese note when the conversation is going nowhere is unchanged. When Auto asks for those names, it may include two or three verified examples from `~/Desktop/ada-corpus` so the model can see the shape. The Ada in the reply still has to come from Pocket Mind.

If the latest reply is not those named files, including a bare `program HelloGPR;` or an explanation, Auto writes a skip, asks Pocket Mind for the named files, and continues. When a reply has one `.gpr` and at least one `.adb`, Auto builds them and feeds the compiler output back. A build that fails is not trained again by the tiny mind. A build that succeeds is trained two extra passes, the same as a liked reply, and the loop stops for that reply. After six builds Auto waits until he presses Auto again.

F9 still downloads Neuralese. Shift+F9, or the Trace button, downloads `pocket-mind-trace.txt` with the recent replies and the checker status.

The folder holds:

| File | What it is |
| --- | --- |
| `GOAL.txt` | Written at startup as waiting, then replaced by the request from the chat. |
| `PROGRESS.txt` | One line when the checker starts, one when the page connects, then one per attempt: time, ok or fail or refused or skipped. |
| `OBSTACLES.txt` | Written at startup. Then the latest compiler output, the skip reason, or the reason the project was refused. `none` when the build succeeded. |
| `hello.adb`, `hello.gpr`, and any other source names Pocket Mind used | The text from the reply, unchanged. These appear only after a build is attempted. |
| `build/` | Object files and the raw `gprbuild` log, after a build is attempted. |

He still starts the checker himself, and he still chooses the folder. Chrome may ask before the page may talk to a program on this computer; allow that. A phone can open the page, but the build runs only on the computer where `ada-loop` is running. SPARK is not required. The checker compiles. It does not run `gnatprove`.

The tiny mind may offer a Neuralese file when a message says the chat is stuck (`stuck`, `nowhere`, `confused`, `huh`) or when its loss stops falling during Auto or Overnight. Stopping Auto or Overnight always downloads one.

Chats, weights and the last cycle are kept in IndexedDB on this browser. Export writes `pocket-mind-state.json` for the other device. Import replaces the state here.

## Neuralese

The download is a PMNE file: a short gloss a person can read, then a base64 NLSE v1 message. NLSE is the format from [neuralese-ada](https://github.com/RobertBoettcherSF/neuralese-ada). Details and how to extract the payload for `neuralese stats` are in [docs/FORMAT.md](docs/FORMAT.md).

## Build and test

From a fresh clone, with GNAT 12.3 (`gnatmake` or `gnatmake-12`) on `PATH`:

```
./run-tests.sh
```

That compiles the native smoke with checks and warnings as errors, checks the NLSE sample, checks the PMNE and state files, and checks that the committed WebAssembly hash matches the native hash. The last line is `smoke ok`.

The WebAssembly build needs AdaWebPack 24 once, and only if you want to rebuild the page. `build.sh` does not download it.

```
sh tools/get-toolchain.sh
./build.sh
```

`tools/get-toolchain.sh` is the opt-in download into `~/toolchains/adawebpack-24`. The page instantiates the wasm module from bytes inside `index.html`, so a host that serves `.wasm` as `application/octet-stream` (githack often does) still runs it.

## Limits

- The pretrained brain is SmolLM2-360M on a wide screen and SmolLM2-135M on a narrow one, via [WebLLM](https://github.com/mlc-ai/web-llm) 0.2.89 from jsDelivr. It needs WebGPU. If the device has WebGPU but no f16 shaders, the page says so and loads the f32 build of the same model. This repository does not contain the weights. A software WebGPU device can load the model and still be too slow to emit a token; Stop ends that attempt.
- The tiny mind is a character network with 16 hidden units. It grows from 4 units as it trains. It is not a chat model. Early on, its line is fragments, and the loss number falling is the sign that it is learning.
- Overnight keeps the screen on only when the browser allows Wake Lock. A sleeping laptop still pauses the tab. The last finished cycle is in IndexedDB.
- GNAT 14 and GNAT 12 cannot both be installed from Ubuntu packages at once. This tree was checked with GNAT 12.4 (`gnatmake-12`) and with AdaWebPack's llvm-gcc 14 for the wasm object. Robert's laptop GNAT 12.3 is the run that counts.
- There is no account, no server, and no key in this repo. The Ada checker is a program he starts. It listens on this computer only and builds only the folder he named.

MIT License, © 2026 Sternenfisch.
