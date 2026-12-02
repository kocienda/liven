# tug/lovely-halo

tug · 2026-12-01 · turns #6

## Claude

## How Tug plans and builds complex work

```tugdiagram
{"tugdiagram": 1, "form": "states", "orient": "vertical",
 "title": "Tug settles the work in writing, then hands each stage to a fresh reader",
 "start": "sketch",
 "states": [
  {"id": "sketch", "name": "sketch", "sub": "the agreed shape", "key": 1, "what": "The shape you and the model converge on in conversation, kept as numbered versions.", "where": "tugrust/crates/tugarc-core/src/sketch.rs"},
  {"id": "brief", "name": "brief", "sub": "what was decided", "key": 2, "what": "A formal record of findings and decisions, committed and placed on its cycle.", "where": "tugplug/skills/brief/SKILL.md"},
  {"id": "devise", "name": "devise", "sub": "writes the plan", "key": 3, "what": "A fresh session turns the brief into a step-by-step plan that must lint.", "where": "tugplug/skills/arc-devise/SKILL.md"},
  {"id": "review", "name": "review", "sub": "reads the plan cold", "key": 4, "what": "A session that did not write the plan checks it against the code and stamps it.", "where": "tugplug/skills/arc-review/SKILL.md"},
  {"id": "implement", "name": "implement", "sub": "one step a turn", "key": 5, "what": "Walks the plan on an isolated worktree, one committed round per step.", "where": "tugplug/skills/arc-implement/SKILL.md"},
  {"id": "audit", "name": "audit", "sub": "reads the diff cold", "key": 6, "what": "A session that never saw the run reads the whole diff, fixes it, and writes the join message.", "where": "tugplug/skills/arc-audit/SKILL.md"},
  {"id": "joined", "name": "joined", "sub": "landed on the base", "tone": "good", "end": true},
  {"id": "waiting", "name": "waiting", "sub": "on another entry", "tone": "caution", "under": "brief", "key": 7, "what": "Work that depends on other work waits until every arc it names has landed.", "where": "tugrust/crates/tugarc-core/src/cycle.rs"},
  {"id": "stopped", "name": "stopped", "sub": "a named reason", "tone": "caution", "under": "review", "key": 8, "what": "Any stage can stop for a reason from a fixed list, and every stop can be resumed.", "where": "tugrust/crates/tugarc-core/src/arc.rs"},
  {"id": "discarded", "name": "discarded", "sub": "the brief is kept", "tone": "bad", "under": "implement"},
  {"id": "stale", "name": "audit-stale", "sub": "head or base moved", "tone": "caution", "under": "audit"}
 ],
 "transitions": [
  {"from": "sketch", "to": "brief", "label": "brief it"},
  {"from": "brief", "to": "devise", "label": "planned arc"},
  {"from": "devise", "to": "review", "label": "plan written"},
  {"from": "review", "to": "implement", "label": "stamped"},
  {"from": "implement", "to": "audit", "label": "last step closed"},
  {"from": "audit", "to": "joined", "label": "/arc-join", "tone": "good"},
  {"from": "brief", "to": "implement", "label": "direct: a task list"},
  {"from": "brief", "to": "waiting", "label": "waits", "dashed": true},
  {"from": "waiting", "to": "brief", "label": "it joins"},
  {"from": "review", "to": "stopped", "label": "stops", "dashed": true},
  {"from": "stopped", "to": "review", "label": "Resume"},
  {"from": "implement", "to": "discarded", "label": "discard", "tone": "bad", "dashed": true},
  {"from": "discarded", "to": "brief", "label": "/arc again"},
  {"from": "audit", "to": "stale", "label": "tips move", "dashed": true},
  {"from": "stale", "to": "audit", "label": "re-audit"}
 ]}
```

Read it top to bottom. The center column is the path when all goes well, and the lane on the left is the shortcut for work that doesn't need a plan. The states on the right are detours: amber ones recover on their own or with one click, and red is the one way out short of landing.

**Decide first, in writing.** Work in Tug starts as a conversation. When you and the model agree on what to build, that shape is kept as a **sketch**. The findings and decisions behind it are then written up as a **brief**: a committed document that records what was decided, before anyone writes code. Related briefs are grouped on a **cycle**, so a brief can wait on another one, and its work won't start until that other work has landed.

**Match the planning to the work.** Each brief is carried out as an **arc**: work done on its own branch and worktree, away from the main checkout. Tug chooses one of two kinds:
- **A direct arc** is for small work whose decisions are already made. It goes straight to implementation from a task list.
- **A planned arc** is for work whose order of steps, or whose decisions, are the hard part. It first writes a step-by-step plan (**devise**). A separate session then checks that plan against the real code before any step runs (**review**).

**Every stage gets a fresh reader.** Each stage runs in a new AI session that reads the documents cold. The session that wrote the plan never reviews it, and the session that wrote the code never audits it, because the author is the weakest reader of their own work. **Implement** takes one plan step per turn and commits each step separately. **Audit** reads the whole diff from scratch, fixes what doesn't match the plan, and writes the commit message for the landing.

**Nothing fails silently.** Any stage can stop, and every stop gives its reason and can be resumed with one click. If the main branch moves after the audit, the audit goes stale and must be redone before the work can land. A discarded arc keeps its brief, so the work can be started again from the same decisions.

**People land the work.** The AI drafts, plans, builds and audits, but only a person joins the finished arc into the main branch.
