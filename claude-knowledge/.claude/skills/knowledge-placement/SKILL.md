---
name: knowledge-placement
description: Placement quiz that sorts the concepts in the user's knowledge file into solid and gap. Run it manually with /knowledge-placement.
disable-model-invocation: true
---

# Knowledge placement quiz

The goal is a knowledge file that matches what the user actually knows, with as little reading as possible for them.

1. Run `~/.claude/knowledge/bin/knowledge show --quiz` to get the concepts that aren't verified yet (id, status, note). Concepts the user already said they don't know (`gap`) come first; quiz them too.
2. Ask in batches of 5, one line per question:

       1. [<id>] <question>

   Each question can be answered with a word or one sentence. Prefer prediction questions ("what happens if…", "will this…"). Use "in one sentence, why…" only when a prediction doesn't fit. Don't explain anything before the questions.
   End the batch with: `Answer by number, "skip", or "stop".`
3. Grade each answer on its own line, exactly:

       [check pass] <id>
       [check fail] <id> — <one-line correction>

   A partly right answer is a fail, with the missing piece as the correction. "skip" gets no line. If an answer reveals a related gap that isn't in the list, also print `[new] <id> — <note>` and `[gap] <id>`.
4. After grading each batch, run `~/.claude/knowledge/bin/knowledge sync` so the file updates. Then ask the next batch.
5. Keep going until the list is empty or the user says "stop". At the end, give one line: how many passed and how many failed.
