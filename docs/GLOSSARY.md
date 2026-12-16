# Glossary

One name for each idea. The identifier is what the code, the files and the English UI use.

| Term | Meaning | Identifier |
| --- | --- | --- |
| Pocket Mind | This browser companion | `pocket-mind` |
| Pretrained brain | The small chat model that runs with WebGPU | `pretrained` |
| Tiny mind | The character network trained in the page | `tiny` |
| Live hidden | How many hidden units are in use; it grows with training | `live` |
| Loss | Training loss in milli-nats | `loss_milli` |
| Memory | One scored note kept from the chat | `memory` |
| Score | How worth keeping a memory is, from 0 to 10000 | `score` |
| Rating | A thumb on a pretrained reply: up, down, or none | `rating` |
| Report | A note that a pretrained reply was wrong, with a short commentary | `report` |
| Prompt weight | Four integers that steer how much memory, recency, the tiny mind and brevity go into the chat prompt | `prompt` |
| Neuralese | A downloaded note of what the run found important | `neuralese` |
| NLSE | The binary latent message, format version 1 from neuralese-ada | `NLSE` |
| PMNE | The text file that wraps one NLSE payload and a gloss | `PMNE` |
| Gloss | The human-readable lines in a PMNE file | `gloss` |
| Auto | Short self-improvement cycles while the tab is open | `auto` |
| Ada checker | The program on his computer that builds one folder with gprbuild | `ada-loop` |
| Overnight | A long run that asks the browser to keep the screen awake | `overnight` |
| Checkpoint | The saved world after a cycle, so a closed tab loses little | `checkpoint` |
| Core state | The fixed-size Ada world, stored as base64 inside an export | `coreB64` |
| Stamp | The version string shared by the page and `version.txt` | `stamp` |
