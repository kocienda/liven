<!-- tug-brief: 82b9d85b -->
# Compacting the assistant's context

**Purpose:** The sidebar's CONTEXT cell only climbs (474.6K of 1M in a long session) and Liven has no way to compact a conversation. The user asked how the message pane should compact the AI context, and said the feature is needed.

---

## Purpose {#purpose}

"How should the Liven message pane compact the AI context? We need this feature." Today a long conversation about a movie keeps every turn in the model's context until it runs into the model's window. The user can see the count climbing in the status bar's CONTEXT cell and cannot do anything about it, short of Clear Transcript, which throws the conversation away.

---

## Evidence {#evidence}

**[F01] Liven has no compaction of any kind.** A search for `compact` across `Sources/LivenAppCore`, `Sources/LivenApp` and `Sources/Underling` finds only Swift's `compactMap`. **(verified)**

**[F02] The two connections hold their history in different places.** The Claude Code connection runs `claude -p` once per prompt and resumes the movie's session by id (`ClaudeCode.arguments`, `Sources/LivenAppCore/ClaudeCode.swift:126`–`147`), so the history lives in Claude Code's own session file. The API connection keeps the history itself in `ToolLoop.history` (`Sources/LivenAppCore/AnthropicAPI.swift:1081`), saved by `TranscriptStore` as `apiHistory`. **(verified)**

**[F03] Every API user turn carries the whole movie file and the canvas frame.** `AnthropicAPI.userTurn` (`AnthropicAPI.swift:451`–`470`) puts the canvas picture first and then a text block holding the movie file in full. After twenty turns the model holds twenty copies of the file and twenty frames, though only the newest matters. This is likely the largest share of an API conversation's growth. That it is the largest share is inferred from the code, not measured; a token count of a long saved `apiHistory`, split by block kind, would confirm it.

**[F04] The API stream reader keeps only the block kinds it knows.** `content_block_start` in `AnthropicAPI.swift:528`–`545` handles `thinking`, `redacted_thinking`, `text` and `tool_use`. A `compaction` block would not be carried into `turn`, and so would not be saved into `history` or `apiHistory`. **(verified by reading; the reader's handling of an unknown block kind was not run.)**

**[F05] The API offers server-side compaction.** In beta `compact-2026-01-12`, a `context_management` edit of type `compact_20260112` summarizes earlier context once input reaches a trigger. The API returns a `compaction` block that must be sent back as part of the assistant's content, or the compaction is lost. Beta `compact-2026-09-04` adds an on-demand `compaction` parameter. Both take an `instructions` prompt for the summarizer. Threshold compaction with custom `instructions` summarizes from the visible conversation only, so the instructions must say what to keep. Source: the Claude API reference carried by the `claude-api` skill. **(read, not exercised against the API.)**

**[F06] Claude Code compacts its own session.** Sent as a prompt, `/compact [focus]` compacts the resumed session, and Claude Code reports it with a `system` message of subtype `compact_boundary` carrying the token count from before. Claude Code also compacts automatically near the window's end. This is from knowledge of Claude Code, not from a run under Liven; the message's name and fields have to be confirmed against a real run.

**[F07] Liven already knows each model's window.** `ModelWindows.window(for:)` (`Sources/LivenAppCore/ModelWindows.swift:29`) gives the context window the status bar's CONTEXT cell divides by. **(verified)**

---

## Decisions {#decisions}

**[B01] One command, Compact Conversation, reached three ways.** It sits in the Edit menu, beside What Next?. Typing `/compact` in the prompt runs it, optionally followed by a focus (`/compact keep the cast decisions`). A click on the CONTEXT cell runs it too. One command for both connections means the user never has to know which connection the movie is on.

**[B02] Under the Claude Code connection, Liven sends `/compact <focus>` as the prompt on the resumed session.** It reads the `compact_boundary` message to update CONTEXT and to draw the divider of [B07]. Claude Code owns that history, so Liven does nothing to it. Confirming the message's name and fields is the first thing the work does ([F06]).

**[B03] Under the API connection, Liven uses server-side compaction, not a summary of its own making.** Server-side compaction leaves the history append-only, which keeps the prompt cache and the newer models' preserved-thinking check intact. A summary Liven wrote and swapped in would break both unless every earlier turn were dropped.

**[B04] The automatic trigger is 60% of the model's window, read from `ModelWindows`.** That leaves room for a large prompt with pictures and a long tool loop after the trigger, and follows the model when the user changes it. The menu command, the prompt's `/compact` and the CONTEXT click compact on demand through the `compaction` parameter ([F05]). (Settled with the user.)

**[B05] The summarizer gets Liven's own `instructions`.** The summary keeps:
- the movie's path;
- the decisions the user made;
- the cast members written beside the movie;
- the narration's and the shots' state;
- any proposal still waiting on the user.

It may drop old copies of the movie file and old canvas frames, since the next turn carries the current ones. A user's focus from `/compact <focus>` is added to these instructions.

**[B06] The stream reader keeps `compaction` blocks.** They are carried into `turn`, appended to `history` with the rest of the assistant's content and saved in `apiHistory`, so a compaction survives a relaunch ([F04]).

**[B07] The sidebar's transcript stays whole.** Compaction changes only what the model sees. The transcript keeps every turn and adds one divider row where the compaction happened, saying the counts before and after, e.g. "Compacted · 474.6K → 41K", in the style of the end line. The row is saved with the transcript.

**[B08] CONTEXT takes the caution tone past 80% of the window.** It warns before Claude Code's own automatic compaction, and before an API conversation nears its window if compaction is off or failing. (Settled with the user.)

**[B09] An API turn stops sending the movie file and the canvas frame in full where an earlier turn already sent them unchanged.** The newest turn carries the current file and frame. This is decided when each turn is built, never by editing turns already sent. Editing earlier messages would break the prompt cache and the preserved-thinking check, so the reduction comes only from not sending the copy in the first place ([F03]).

---

## Open Questions {#open-questions}

- **What does a turn whose file has not changed say instead?** [B09] needs a short line in place of the file, such as "the movie file is unchanged since the last turn". Its exact wording, and whether the frame is still sent when only the file changed or the reverse, are details for the work. Either choice keeps the history append-only.

---

## Non-goals {#non-goals}

- **A summary written by Liven and swapped into the API history.** Rejected for [B03]'s reason: it breaks the prompt cache and the preserved-thinking check, unless every earlier turn is dropped.
- **Trimming the sidebar's transcript.** What the user sees is a record, and compaction is about the model's context alone ([B07]). Clear Transcript stays the way to throw a conversation away.
- **Context editing that clears old tool results.** It is a different feature, and it does not reach the old movie copies, which sit in user turns rather than tool results. [B09] is the fix for those.
- **Changing Claude Code's own automatic compaction threshold.** Claude Code owns it. [B08]'s caution tone is Liven's part.

---

## Exit {#exit}

An arc. A likely first shape:

1. Confirm `compact_boundary` against a real Claude Code run, and the `compaction` block's stream events against a real API run.
2. Keep `compaction` blocks in the reader and in `apiHistory` ([B06]).
3. Turn on the API's compaction, with the 60% trigger and Liven's instructions ([B03]–[B05]).
4. Add the one command and its three ways in, for both connections ([B01], [B02]).
5. Add the divider row and CONTEXT's caution tone ([B07], [B08]).
6. Stop resending unchanged files and frames ([B09]). This can land on its own, before or after the rest.

The logic belongs in LivenAppCore with tests: the trigger and caution thresholds, the reader keeping the block, and turn building under [B09].
