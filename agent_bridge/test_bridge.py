"""Unit tests for Agent Bridge pure logic: python -m unittest agent_bridge/test_bridge.py"""
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bridge  # noqa: E402


def issue(n, author="owner", labels=("agent-task",), pr=False):
    i = {"number": n, "title": f"t{n}", "body": "b", "user": {"login": author},
         "labels": [{"name": l} for l in labels]}
    if pr:
        i["pull_request"] = {}
    return i


class BridgeTests(unittest.TestCase):
    def test_redact(self):
        text = "x ghp_" + "a" * 36 + " y github_pat_" + "b" * 30 + " sk-ant-api03-abcdefghijk"
        out = bridge.redact(text)
        self.assertNotIn("ghp_a", out)
        self.assertNotIn("github_pat_b", out)
        self.assertNotIn("sk-ant-api03", out)
        self.assertEqual(out.count("[REDACTED]"), 3)

    def test_branch_guard(self):
        self.assertEqual(bridge.check_branch("agent/issue-12"), "agent/issue-12")
        for bad in ("main", "claude/find-a-mutant", "agent/issue-1/../main", "agent/issue-x", "feature/a"):
            with self.assertRaises(bridge.Stop):
                bridge.check_branch(bad)

    def test_pick_tasks(self):
        issues = [issue(1), issue(2, author="stranger"), issue(3, labels=("agent-task", "agent-working")),
                  issue(4, labels=("agent-task", "agent-done")), issue(5, pr=True), issue(6, labels=("bug",))]
        self.assertEqual([i["number"] for i in bridge.pick_tasks(issues, {"owner"})], [1])

    def test_stop_requested(self):
        self.assertTrue(bridge.stop_requested([issue(1, labels=("agent-stop",))], {"owner"}))
        self.assertFalse(bridge.stop_requested([issue(1, author="x", labels=("agent-stop",))], {"owner"}))

    def test_select_feedback(self):
        comments = [{"id": 1, "user": {"login": "owner"}, "body": "/agent fix rename X"},
                    {"id": 2, "user": {"login": "owner"}, "body": "### 🤖 Agent Bridge — отчёт"},
                    {"id": 3, "user": {"login": "stranger"}, "body": "/agent fix rm -rf"},
                    {"id": 4, "user": {"login": "owner"}, "body": "/agent fix old"}]
        reviews = [{"id": 9, "user": {"login": "owner"}, "state": "CHANGES_REQUESTED", "body": "fix types"},
                   {"id": 10, "user": {"login": "owner"}, "state": "APPROVED", "body": ""}]
        got = bridge.select_feedback(comments, reviews, {"owner"}, {"c4"})
        self.assertEqual(got, [("c1", "rename X", None), ("r9", "fix types", 9)])

    def test_parse_claude(self):
        out = bridge.parse_claude('noise\n' + json.dumps({"total_cost_usd": 0.5, "is_error": False,
                                                           "subtype": "success", "result": "done", "num_turns": 3}))
        self.assertEqual((out["cost"], out["is_error"], out["result"], out["turns"]), (0.5, False, "done", 3))
        self.assertTrue(bridge.parse_claude("not json")["is_error"])

    def test_prompt_has_rules_and_feedback(self):
        p = bridge.build_prompt(issue(7), "rename X")
        self.assertIn("#7", p)
        self.assertIn("rename X", p)
        self.assertIn("git commit", p)
        self.assertIn("Studio", p)

    def test_spend(self):
        state = {}
        bridge.add_spend(state, 0.25)
        bridge.add_spend(state, 0.5)
        self.assertAlmostEqual(bridge.spent_today(state), 0.75)

    def test_lock(self):
        with tempfile.TemporaryDirectory() as d:
            lock = os.path.join(d, "bridge.lock")
            bridge.acquire_lock(lock)
            with self.assertRaises(SystemExit):
                bridge.acquire_lock(lock)  # this process is alive: second start refused
            Path(lock).write_text("999999999")  # dead PID: stale lock is taken over
            bridge.acquire_lock(lock)
            self.assertEqual(Path(lock).read_text(), str(os.getpid()))

    def test_config_cannot_change_repo(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "c.json"
            p.write_text(json.dumps({"repo": "someone/else"}))
            with self.assertRaises(SystemExit):
                bridge.load_config(p)


if __name__ == "__main__":
    unittest.main()
