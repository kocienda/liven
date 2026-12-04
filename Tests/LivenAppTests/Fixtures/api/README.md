Event streams in the shape `POST /v1/messages` answers with when `"stream": true`, for the API connection's tests.

They are written by hand from the documented event shape (`message_start`, `content_block_start`, `content_block_delta` with `text_delta`, `thinking_delta`, `signature_delta` and `input_json_delta`, `content_block_stop`, `message_delta`, `message_stop`), not recorded: no API key was in the keychain when the connection was written, nor when its token counts were added. A stream recorded from a live request can replace any of them unchanged.

A request's tokens are in two places, as documented: `message_start`'s `usage` gives its input (`input_tokens`, `cache_creation_input_tokens`, `cache_read_input_tokens`) and the first output token, and `message_delta`'s `usage` gives `output_tokens` for the whole response. The reader takes the first and lays the second over it, so a field in either place counts. The stream carries no times; a turn's times are the app's clock, from the send to the end.

- `change.sse` — thinking with its signature, a sentence, and a `replace_in_scene` call whose input arrives in two pieces; it stops for the tool.
- `done.sse` — the closing sentence; it stops at the end of the turn.
- `draw.sse` — a sentence and a `draw_frame` call at 0.5 seconds; it stops for the tool.
- `refusal.sse` — declined before any output, with its category.
- `compact.sse` — an on-demand compaction's answer, written from the "Compaction on demand" page: one `compaction` block, its `content` and `signature` whole in its `content_block_start` with no delta, a `ping` before it, and `stop_reason` `compaction` with zero top-level usage and the summarizing call under `usage.iterations`.
- `compact-threshold.sse` — a threshold compaction's shape, written from the "Compaction at a token threshold" page: a `compaction` block opened with `content: null` and filled by one `compaction_delta`, then the reply's text.
