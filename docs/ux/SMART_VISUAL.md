# Smart Visual — first notebook integration

Goal: students keep writing and exploring instead of navigating away from the notebook.

Flow: Scan ink → select one equation → choose OCR or Type instead → review the exact transcript/alternatives → Preview in notebook. Only a parsed explicit formula can create the first inline preview. Implicit graphs, written word problems and other study types still use their existing full study routes.

The card shows a sampled graph first, the reviewed equation and current result second, a plain-language explanation third, and variable sliders and axis choices afterward. Sample values are not measured quantities. No cloud, paid API or external graph service is used. Explore and save carries the current variables and graph axis into the existing validated full study and save flow.

The preview is temporary, collapsible and dismissible. It does not overwrite ink or recognized notebook text, and is hidden after ink changes or profile changes. It is not automatically pinned. Existing saved formula studies remain unchanged.

Future: persistent inline study blocks, implicit graph previews and other validated model types, adaptive side-by-side layout for wide displays, and optional opt-in recognition after a writing pause. Do not silently accept uncertain OCR, add unsupported mathematical interpretations, or generate arbitrary executable visualization code.
