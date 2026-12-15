# claude-knowledge

A stow package that tells Claude Code where the edge of your knowledge is. Claude explains only your gaps, marks them in code with `LEARN(id)`, and asks short check questions at the end of each task. A background curator keeps the file accurate. You never log anything by hand.

## Setup

1. Put this folder in your dotfiles as a package and run `stow claude-knowledge`. That links `~/.claude/knowledge/`, `~/.claude/output-styles/gap-first.md`, `~/.claude/skills/knowledge-placement/` and `~/.config/git/hooks/`.
2. Keep the table private. It's gitignored here, so it never lands in your public dotfiles. It lives in a private repo, linked into place:

   ```sh
   gh repo create knowledge --private --clone ~/knowledge   # once, on the first machine
   cp knowledge.md ~/knowledge/ && git -C ~/knowledge add knowledge.md && git -C ~/knowledge commit -m "Seed knowledge table" && git -C ~/knowledge push
   ln -s ~/knowledge/knowledge.md ~/dotfiles/claude-knowledge/.claude/knowledge/knowledge.md
   ```

   On other machines: clone `knowledge` to `~/knowledge` and run the `ln -s` line. Writes go through the link into the private repo. Commit and push it whenever you like.
3. Merge this into `~/.claude/settings.json`:

   ```json
   {
     "outputStyle": "gap-first",
     "permissions": {
       "allow": [
         "Bash(~/.claude/knowledge/bin/knowledge sync)",
         "Bash(~/.claude/knowledge/bin/knowledge show:*)"
       ]
     },
     "hooks": {
       "SessionStart": [
         { "hooks": [{ "type": "command", "command": "$HOME/.claude/knowledge/bin/knowledge hook-session-start" }] }
       ],
       "UserPromptSubmit": [
         { "hooks": [{ "type": "command", "command": "$HOME/.claude/knowledge/bin/knowledge hook-prompt" }] }
       ],
       "PostToolUse": [
         { "matcher": "Edit|Write|MultiEdit", "hooks": [{ "type": "command", "command": "$HOME/.claude/knowledge/bin/knowledge hook-post-tool" }] }
       ]
     }
   }
   ```

4. `git config --global core.hooksPath ~/.config/git/hooks` (or set the same thing in home-manager). Each repo's own `.git/hooks` keep running, because the dispatcher calls them first. A repo that sets its own `core.hooksPath` (husky, for example) bypasses this one, so markers won't be blocked there.
5. Start Claude Code and run `/knowledge-placement`. It quizzes you in batches of 5 over the 44 seeded concepts.

Requires `python3` and `claude` on your PATH. There are no other dependencies.

## How it works

| Piece | What it does |
|---|---|
| `knowledge.md` | The table: id, status (`gap` / `unknown` / `shaky` / `solid`), evidence, dates. Lives in your private `~/knowledge` repo, so every change shows up as a git diff there. |
| `SessionStart` hook | Injects a compact view of the table into every session. If enough new conversation has piled up, it also starts the curator in the background. |
| `gap-first` output style | The rules: skip `solid`, explain gaps in 3 lines or fewer, at most 3 `LEARN` markers per task, up to 5 one-line checks at the end, exact tag lines such as `[check pass] id`. |
| `UserPromptSubmit` hook | Remembers which transcript belongs to the session, so the curator can read it later. |
| `sync` | Reads the tag lines out of transcripts. This part needs no LLM. |
| Curator (`claude -p`, background) | Reads new conversation and records what the tags missed: confusion, explain-backs, new concepts, duplicate ids. It can only run `knowledge event`. Acknowledgments like "ok nice" are ignored by design. |
| `PostToolUse` hook | Records every `LEARN` marker Claude writes. Markers Claude removes itself are dropped without counting as seen. |
| git `pre-commit` | Blocks a commit whose staged changes contain `LEARN(` and lists where they are. Nothing gets committed, so nothing has to be undone. |
| git `post-commit` | Every recorded marker you removed counts as `seen`. |

Only `knowledge apply` writes the table. Everything else appends to `~/.local/state/claude-knowledge/events.jsonl`.

What changes a status:

- `check` or `explain` pass → `solid`
- fail, or confusion → `gap`
- `claim` → `shaky`
- `solid` with no check for 90 days → `shaky`

## Commands

- `knowledge show` prints the table. `--quiz` lists unverified ids; `--context` prints what a session sees.
- `knowledge event <kind> <id> [pass|fail]` changes a row by hand. For example, `knowledge event drop some.bad-id` removes one.
- `knowledge sync` applies tags right away instead of waiting for the next session start.
- The curator's log is at `~/.local/state/claude-knowledge/curator.log`.

Settings (environment variables): `KNOWLEDGE_DECAY_DAYS` (default 90), `KNOWLEDGE_CURATOR_MODEL` (default: your default model), `KNOWLEDGE_CURATE_MIN_BYTES` (default 4000; how much new transcript triggers a curator run).

## Known limits

- The event log is per machine. The table syncs through git, so two machines curating at once can produce merge conflicts in `knowledge.md`.
- Claude follows the output style most of the time, not every time. Missed tags get caught by the curator.
- Tested here with a stand-in `claude` binary. The real `claude -p` curator run and the hooks inside Claude Code haven't been run yet.
