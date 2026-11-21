Event streams in the shape `POST /v1/messages` answers with when `"stream": true`, for the API connection's tests.

They are written by hand from the documented event shape (`message_start`, `content_block_start`, `content_block_delta` with `text_delta`, `thinking_delta`, `signature_delta` and `input_json_delta`, `content_block_stop`, `message_delta`, `message_stop`), not recorded: no API key was in the keychain when the connection was written. A stream recorded from a live request can replace any of them unchanged.

- `change.sse` — thinking with its signature, a sentence, and a `replace_in_scene` call whose input arrives in two pieces; it stops for the tool.
- `done.sse` — the closing sentence; it stops at the end of the turn.
- `draw.sse` — a sentence and a `draw_frame` call at 0.5 seconds; it stops for the tool.
- `refusal.sse` — declined before any output, with its category.
