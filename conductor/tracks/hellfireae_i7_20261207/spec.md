# Windows llama installer: handle broad Tailscale-In firewall rule

Issue: [HellFireAE/HellFireAE#7](https://github.com/HellFireAE/HellFireAE/issues/7)

> Stub scaffolded by track-sync. Run /conductor:conductor-new-track to write the real spec.

## Issue body

## Problem

`config/windows/llama/install-autostart.ps1` stops on a firewall conflict: the existing Tailscale-managed rule `Tailscale-In` allows inbound to the node's tailnet IP from any remote address. Windows Firewall allow rules add up, so the installer's router-only rule (`llama-server tailnet`, RemoteAddress = router) restricts nothing by itself. Any tailnet device can reach `llama-server` on 8081/8082, and llama-server has no authentication.

Codex's local, uncommitted change already filters out rules scoped to unrelated programs or services; it passes the parser and PSScriptAnalyzer. Two remaining flagged rules apply to the Windows System process and are unrelated.

## Decision (from the owner's reviewer)

- Do NOT modify or delete `Tailscale-In`. Tailscale owns it.
- The real access control is a Tailscale ACL (admin console, not editable by the scripts): allow only the router host to reach this node on `tcp:8081,8082`. The firewall rule is defense in depth.
- The installer keeps stopping on a real conflict by default. Add an explicit opt-in switch `-AcceptBroadTailnetRule` that proceeds and logs each conflicting rule's name, so the choice is visible.

## Tasks

1. Branch from `fix/windows-llama-stage1-review` (PR #6) or push onto it. Commit your local conflict-check change.
2. Ignore rules that are not a real conflict: scoped to an unrelated program or service, or to the Windows System process. Keep the existing exclusion of the installer's own rule by name.
3. Add `[switch]$AcceptBroadTailnetRule`. Without it: exit non-zero with a message naming each conflicting rule and pointing to the ACL. With it: print `WARN broad rule accepted: <name>` per rule and continue.
4. README: add a "Tailscale ACL required" section with this example, to be applied by the owner in the admin console:
   `{"action":"accept","src":["<router-host-ip-or-tag>"],"dst":["<this-node>:8081,8082"]}`
5. Follow the repo's PowerShell rules: `Set-StrictMode -Version 3.0` and `$ErrorActionPreference = 'Stop'` after `param`, every parameter and variable typed (including foreach variables), `[CmdletBinding()]` and `[OutputType()]` on every function, PowerShell 5.1 compatible. Run `Invoke-ScriptAnalyzer` and fix every finding.
6. Do not create the scheduled task or firewall rule yet, and do not touch existing firewall rules.

## Acceptance

- Parser check passes on all three scripts.
- `Invoke-ScriptAnalyzer` reports nothing.
- Installer without the switch exits non-zero and names `Tailscale-In`; no task or rule is created.
- Installer with the switch creates the task and exactly one `llama-server tailnet` rule; running it twice still leaves one rule.
- Paste raw output into `config/windows/llama/evidence/stage2.txt` (check 1 evidence) and push. Then wait for review before the remaining Stage 2 checks.
