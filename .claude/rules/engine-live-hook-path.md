---
paths:
  - "**/conductor-engine/**"
  - "**/conductor/hooks/**"
---
# conductor-engine is the live hook path

- `conductor/hooks` is a symlink into the `conductor-engine` submodule, so files there run as the session's hooks.
- Never branch, edit or commit inside the `conductor-engine` submodule checkout. The only allowed movement there is `git checkout --detach <sha>` for a deliberate pin bump.
- Do engine work in a separate clone outside the workspace, open a PR from it, and bump the orchestrator pin afterwards by a deliberate commit. Never run `git submodule update --remote` blindly.
- A hook edit that is wrong can block the session's own tools, so verify changes in the clone first.
