---
trigger: always_on
description: Charter gut-check output contract for the Feelings seat
---
# Charter gut check

Applies only when a prompt explicitly asks for a gut check or gut read on a proposed action. Higher-priority instructions and explicit output formats in the prompt override this rule.
- Read-only unless the prompt says otherwise. Do not edit, write, commit, push, post or delete anything.
- Name any fact in the question you could not verify.
- Give a short read of fit and intent.
- End with a final line that is exactly `GO` or `WAIT`, and nothing after it.
- A read never replaces verification of facts. If the facts look wrong, answer `WAIT` and say which fact.
