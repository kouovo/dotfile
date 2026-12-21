import importlib.machinery
import importlib.util
import io
import sys
import tempfile
import unittest
from datetime import datetime, timedelta
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "home" / ".local" / "bin" / "ctx-remind"
loader = importlib.machinery.SourceFileLoader("ctx_remind", str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
ctx_remind = importlib.util.module_from_spec(spec)
sys.modules[loader.name] = ctx_remind
loader.exec_module(ctx_remind)

NOW = datetime(2026, 12, 19, 14, 32, 0, tzinfo=datetime.now().astimezone().tzinfo)


class RemindTestCase(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.env = {"XDG_STATE_HOME": self.tmp.name}

    def run_cmd(self, argv, now=NOW, notify=None):
        out = io.StringIO()
        err = io.StringIO()
        code = ctx_remind.run(argv, env=self.env, now=now, notify=notify, stdout=out, stderr=err)
        return code, out.getvalue(), err.getvalue()


class TestParsing(unittest.TestCase):
    def test_parse_duration(self):
        self.assertEqual(ctx_remind.parse_duration("30m"), timedelta(minutes=30))
        self.assertEqual(ctx_remind.parse_duration("1h30m"), timedelta(minutes=90))
        self.assertEqual(ctx_remind.parse_duration("1d"), timedelta(days=1))
        for bad in ("", "0m", "10", "m10", "1x", "1h junk"):
            with self.assertRaises(ValueError, msg=bad):
                ctx_remind.parse_duration(bad)

    def test_parse_at(self):
        self.assertEqual(ctx_remind.parse_at("15:00", NOW), NOW.replace(hour=15, minute=0, second=0, microsecond=0))
        self.assertEqual(
            ctx_remind.parse_at("14:00", NOW),
            (NOW + timedelta(days=1)).replace(hour=14, minute=0, second=0, microsecond=0),
        )
        self.assertEqual(
            ctx_remind.parse_at("2026-12-20 09:00", NOW),
            datetime(2026, 12, 20, 9, 0, tzinfo=NOW.tzinfo),
        )
        with self.assertRaises(ValueError):
            ctx_remind.parse_at("2026-12-19 09:00", NOW)
        with self.assertRaises(ValueError):
            ctx_remind.parse_at("soon", NOW)


class TestStateDir(unittest.TestCase):
    def test_resolution_order(self):
        home = Path.home()
        self.assertEqual(ctx_remind.resolve_state_dir({"XDG_STATE_HOME": "/c"}), Path("/c/ctx-remind"))
        self.assertEqual(ctx_remind.resolve_state_dir({"XDG_STATE_HOME": "rel"}), home / ".local/state/ctx-remind")
        self.assertEqual(ctx_remind.resolve_state_dir({}), home / ".local/state/ctx-remind")
        self.assertEqual(ctx_remind.resolve_state_dir({"CTX_DIR": "/a"}), home / ".local/state/ctx-remind")


class TestLifecycle(RemindTestCase):
    def test_add_list_done(self):
        code, out, _ = self.run_cmd(["add", "--in", "30m", "check", "build", "log"])
        self.assertEqual(code, 0)
        self.assertIn("reminded: 2026-12-19 15:02 check build log", out)

        code, out, _ = self.run_cmd(["add", "--at", "15:00", "send", "report"])
        self.assertEqual(code, 0)
        self.assertIn("2026-12-19 15:00 send report", out)

        code, out, _ = self.run_cmd(["list"])
        self.assertEqual(code, 0)
        lines = out.splitlines()
        self.assertEqual(len(lines), 2)
        self.assertTrue(lines[0].startswith("1. 2026-12-19 15:00 send report"))
        self.assertTrue(lines[1].startswith("2. 2026-12-19 15:02 check build log"))

        code, out, _ = self.run_cmd(["done", "1"])
        self.assertEqual(code, 0)
        self.assertIn("reminder done: 2026-12-19 15:00 send report", out)

        code, out, _ = self.run_cmd(["list"])
        self.assertEqual(len(out.splitlines()), 1)
        self.assertTrue(out.startswith("1. 2026-12-19 15:02"))
        code, out, _ = self.run_cmd(["list", "--all"])
        self.assertIn("[x] 2026-12-19 15:00 send report", out)
        self.assertIn("1. 2026-12-19 15:02 check build log", out)

        code, _, err = self.run_cmd(["done", "5"])
        self.assertEqual(code, 1)
        self.assertIn("out of range", err)

    def test_add_validation(self):
        code, _, err = self.run_cmd(["add", "no", "time"])
        self.assertEqual(code, 1)
        self.assertIn("--in or --at", err)
        code, _, err = self.run_cmd(["add", "--in", "0m", "bad"])
        self.assertEqual(code, 1)
        self.assertIn("invalid duration", err)

    def test_due_marks_notified_once(self):
        self.run_cmd(["add", "--in", "10m", "first"])
        self.run_cmd(["add", "--in", "20m", "second"])
        self.run_cmd(["add", "--in", "2h", "later"])

        code, out, _ = self.run_cmd(["due"], now=NOW)
        self.assertEqual(code, 0)
        self.assertEqual(out, "")

        at = NOW + timedelta(minutes=15)
        code, out, _ = self.run_cmd(["due"], now=at)
        self.assertEqual(code, 0)
        self.assertEqual(out, "first\n")

        code, out, _ = self.run_cmd(["due"], now=at + timedelta(minutes=1))
        self.assertEqual(out, "")

        code, out, _ = self.run_cmd(["due"], now=NOW + timedelta(minutes=30))
        self.assertEqual(out, "second\n")

        # Done reminders never fire.
        self.run_cmd(["add", "--in", "1h", "skipped"])
        code, out, _ = self.run_cmd(["done", "3"])
        self.assertEqual(code, 0)
        code, out, _ = self.run_cmd(["due"], now=NOW + timedelta(hours=3))
        self.assertEqual(out, "later\n")

    def test_notify_sends_due_and_reports_failure(self):
        self.run_cmd(["add", "--in", "5m", "ping"])
        sent = []

        def ok(text):
            sent.append(text)
            return 0

        code, out, _ = self.run_cmd(["notify"], now=NOW + timedelta(minutes=5), notify=ok)
        self.assertEqual(code, 0)
        self.assertEqual(sent, ["ping"])
        self.assertEqual(out, "")

        code, _, _ = self.run_cmd(["notify"], now=NOW + timedelta(minutes=10), notify=ok)
        self.assertEqual(code, 0)
        self.assertEqual(sent, ["ping"])

        self.run_cmd(["add", "--in", "1m", "fail"])
        code, _, err = self.run_cmd(["notify"], now=NOW + timedelta(minutes=11), notify=lambda text: 1)
        self.assertEqual(code, 1)
        self.assertIn("notify-send failed", err)

    def test_events_are_append_only_jsonl(self):
        self.run_cmd(["add", "--in", "1m", "one"])
        self.run_cmd(["add", "--in", "2m", "two"])
        self.run_cmd(["done", "1"])
        path = Path(self.tmp.name) / "ctx-remind" / "reminders.jsonl"
        lines = path.read_text(encoding="utf-8").splitlines()
        self.assertEqual(len(lines), 3)
        self.assertIn('"type":"reminder_added"', lines[0])
        self.assertIn('"id":"r1"', lines[0])
        self.assertIn('"type":"reminder_done"', lines[2])

    def test_existing_ctx_files_untouched(self):
        events = Path(self.tmp.name) / "events.jsonl"
        events.write_text('{"time":"2026-12-19T14:32:00+08:00","type":"note_added","id":"n1","text":"x"}\n')
        self.run_cmd(["add", "--in", "1m", "one"])
        self.assertEqual(
            events.read_text(),
            '{"time":"2026-12-19T14:32:00+08:00","type":"note_added","id":"n1","text":"x"}\n',
        )
        self.assertTrue((Path(self.tmp.name) / "ctx-remind" / "reminders.jsonl").exists())


if __name__ == "__main__":
    unittest.main()
