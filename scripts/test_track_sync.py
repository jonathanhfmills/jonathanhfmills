#!/usr/bin/env python3
"""Stdlib unittest for the track-sync Stop hook (ADR 0010).

Runs with fetch, sync and write_outputs replaced by stubs: no gh calls, no tracked-file writes.
Only the BLOCK_CAP counter file (system temp dir, unique per test) is written and removed.
"""
import importlib.util
import io
import json
import re
import tempfile
import types
import unittest
import uuid
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location("track_sync", HERE / "track-sync.py")
mod = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(mod)


def write_track(tracks_dir, tid, issue_ref, open_line):
    d = tracks_dir / tid
    d.mkdir(parents=True)
    (d / "metadata.json").write_text(json.dumps({"track_id": tid, "issue": issue_ref}) + "\n")
    (d / "spec.md").write_text(f"# {tid}\n")
    (d / "plan.md").write_text(f"# Plan\n\n- [x] Task: set up the track\n- [ ] {open_line}\n")


def make_issue(number, repo="Owner/Repo"):
    return {"repo": repo, "number": number, "title": f"Issue {number}", "state": "OPEN",
            "labels": [{"name": "priority: high"}], "url": f"https://github.com/{repo}/issues/{number}",
            "body": "", "updatedAt": "2026-12-10T00:00:00Z"}


class HookTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        base = Path(tmp.name)
        self.tracks_dir, self.archive_dir = base / "tracks", base / "archive"
        self.tracks_dir.mkdir()
        self.archive_dir.mkdir()
        for name, value in (("TRACKS", self.tracks_dir), ("ARCHIVE", self.archive_dir)):
            p = mock.patch.object(mod, name, value)
            p.start()
            self.addCleanup(p.stop)
        self.sid = f"test-{uuid.uuid4().hex}"
        self.counter = Path(tempfile.gettempdir()) / f"track-sync-{self.sid}.count"
        self.addCleanup(lambda: self.counter.unlink(missing_ok=True))

    def run_hook(self, issues):
        with mock.patch.object(mod, "fetch", return_value=(issues, {})), \
                mock.patch.object(mod, "sync", side_effect=lambda iss, apply: ([], mod.load_tracks())), \
                mock.patch.object(mod, "write_outputs") as write, \
                mock.patch("sys.stdin", io.StringIO(json.dumps({"session_id": self.sid}))), \
                redirect_stdout(io.StringIO()) as out:
            rc = mod.hook()
        self.assertEqual(rc, 0)
        write.assert_called_once()
        return json.loads(out.getvalue())

    def test_block_opens_with_reminder_and_lists_track_paths_and_next(self):
        tid = "demo_i1_20261210"
        write_track(self.tracks_dir, tid, "Owner/Repo#1", "Task: write the spec")
        out = self.run_hook({("Owner/Repo", 1): make_issue(1)})
        self.assertEqual(out["decision"], "block")
        reason = out["reason"]
        self.assertTrue(reason.startswith(mod.REMINDER))
        self.assertIn(f"conductor/tracks/{tid}/plan.md", reason)
        self.assertIn("next: Task: write the spec", reason)

    def test_at_most_five_numbered_steps_with_seven_open_issues(self):
        issues = {}
        for n in range(1, 8):
            write_track(self.tracks_dir, f"demo_i{n}_20261210", f"Owner/Repo#{n}", f"Task: open {n}")
            issues[("Owner/Repo", n)] = make_issue(n)
        out = self.run_hook(issues)
        numbered = re.findall(r"^\d+\. ", out["reason"], re.M)
        self.assertEqual(len(numbered), 5)


class DiscoverOwnersTest(unittest.TestCase):
    def discover(self, origin_url, mounts=None):
        self.gh = mock.Mock(side_effect=RuntimeError("no gh"))
        patches = {
            "MOUNTS": dict(mounts or {}),
            "ERRORS": [],
            "PUBLIC": set(),
            "OWNERS": {mod.ORG},
            "walk_submodules": lambda base, rel="": None,
            "gh": self.gh,
        }
        for name, value in patches.items():
            p = mock.patch.object(mod, name, value)
            p.start()
            self.addCleanup(p.stop)
        run = mock.patch.object(mod.subprocess, "run", return_value=types.SimpleNamespace(stdout=origin_url))
        run.start()
        self.addCleanup(run.stop)
        return mod.discover_repos()

    def view_calls(self):
        return [c.args for c in self.gh.call_args_list if c.args[:2] == ("repo", "view")]

    def test_https_origin_owner_is_added(self):
        repos = self.discover("https://github.com/forkowner/proj.git")
        self.assertIn("forkowner", mod.OWNERS)
        self.assertIn("forkowner/proj", repos)
        self.assertIn("forkowner/proj", [c[2] for c in self.view_calls()])

    def test_ssh_origin_owner_is_added(self):
        repos = self.discover("git@github.com:forkowner/proj.git")
        self.assertIn("forkowner", mod.OWNERS)
        self.assertIn("forkowner/proj", repos)
        self.assertIn("forkowner/proj", [c[2] for c in self.view_calls()])

    def test_unparsable_origin_adds_no_owner(self):
        self.discover("file:///srv/git/proj", mounts={"other/mounted": ["src/x"]})
        self.assertEqual(mod.OWNERS, {mod.ORG})
        self.assertEqual(self.view_calls(), [])

    def test_empty_origin_adds_no_owner(self):
        self.discover("", mounts={"other/mounted": ["src/x"]})
        self.assertEqual(mod.OWNERS, {mod.ORG})
        self.assertEqual(self.view_calls(), [])

    def test_origin_owner_is_not_the_hub_org_lookup(self):
        self.discover("https://github.com/forkowner/proj.git")
        lists = [c for c in self.gh.call_args_list if c.args[:3] == ("repo", "list", mod.ORG)]
        self.assertEqual(len(lists), 1)


if __name__ == "__main__":
    unittest.main()
