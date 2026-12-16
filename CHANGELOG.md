# Changelog

## 0.8

The terminal command can fill `~/Desktop/ada-corpus` with short AdaCore Learn examples that compile. Those files stay on the laptop and are not in this repository. Auto may show two or three of them when it asks for named `.adb` and `.gpr` files. Hello World programs from the course are left out.

## 0.7

Auto asks Pocket Mind for named `.adb` and `.gpr` files and keeps the loop going. The model call no longer ends on the assistant placeholder, which had made the next turn fail. Shift+F9, or the Trace button, downloads a text file of the recent replies and the checker status. F9 still downloads Neuralese.

## 0.6

The Ada checker prints each page contact, build, and skip in the terminal. `GOAL.txt`, `PROGRESS.txt`, and `OBSTACLES.txt` are written when it starts. A reply that is not named as a `.adb` and a `.gpr`, including a bare `program HelloGPR;`, is recorded as skipped. The build command for GNAT 12.3 does not need an extra language flag.

## 0.5

Auto can send Ada that Pocket Mind wrote to a checker on his computer. He starts `ada-loop` and chooses the folder. The checker runs gprbuild there and the compiler output comes back into the chat. The folder keeps the goal, the progress, and the obstacles.

## 0.4

Copy on every message, shown on hover and always visible on a phone. Each code block in a reply, including separate named files, has its own copy button.

## 0.3

A Report control on pretrained replies. The commentary says why the answer was wrong. It is kept with the chat, shown to the pretrained model on later turns, and marked in the Neuralese gloss. Auto and Overnight skip that exchange. The tiny character model is not trained on the commentary.

## 0.2

Thumbs on pretrained replies. A like is kept as an example for the next prompt and trained extra by the tiny mind. A dislike is named in the prompt, skipped by later tiny-mind training, and marked in the Neuralese gloss. The pretrained weights are not changed.

## 0.1

First browser build. Chat page, a small WebGPU model, a tiny Ada network that trains in the tab, Auto and Overnight, Neuralese downloads, and IndexedDB with export and import.
