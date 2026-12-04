import importlib.util
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import threading
import unittest


PLUGIN = Path(__file__).resolve().parents[1] / "plugin"
SPEC = importlib.util.spec_from_file_location("extra_context", PLUGIN / "scripts/extra-context.py")
CONTEXT = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CONTEXT)
HERDR_SCRIPT = PLUGIN / "scripts/herdr-session.py"


class HookTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="claude hooks ")
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.cwd = self.home / "projects/app"
        self.cwd.mkdir(parents=True)
        self.env = {k: v for k, v in os.environ.items()
                    if not k.startswith(("CLAUDE", "ORCA", "EXTRA_CONTEXT", "OPENCODE", "XDG_CONFIG"))}
        self.env.update(HOME=str(self.home), CLAUDE_PLUGIN_ROOT=str(PLUGIN),
                        OPENCODE_CONFIG_DIR=str(self.home / "config"))
        self.config = self.home / "config"
        self.config.mkdir()
        self.hooks = json.loads((PLUGIN / "hooks/hooks.json").read_text())["hooks"]

    def context_command(self, event):
        for group in self.hooks[event]:
            for hook in group["hooks"]:
                if "extra-context.py" in hook["command"]:
                    return hook["command"]
        raise AssertionError(f"extra-context is not registered for {event}")

    def run_context(self, event="SessionStart", source="startup"):
        command = self.context_command(event)
        result = subprocess.run(command, shell=True, env=self.env, input=json.dumps({
            "hook_event_name": event, "cwd": str(self.cwd), "source": source,
            "agent_type": "my:worker",
        }), capture_output=True, text=True, timeout=10)
        self.assertEqual(result.returncode, 0, result.stderr)
        if not result.stdout:
            return "", result.stderr
        output = json.loads(result.stdout)["hookSpecificOutput"]
        self.assertEqual(output["hookEventName"], event)
        return output["additionalContext"], result.stderr

    def write_mapping(self, filename="extra-context.json"):
        (self.config / "notes").mkdir(exist_ok=True)
        (self.config / "notes/a.md").write_text("MATCHED_SENTINEL")
        (self.config / "notes/.hidden.md").write_text("HIDDEN_SENTINEL")
        (self.config / "notes/z.md").write_text("LAST_SENTINEL")
        data = {"mappings": [{
            "selector": [str(self.home / "projects/{app,other}")],
            "instructions": ["notes/*.md", "notes/a.md"],
            "mcp": ["never-start-this-server"],
        }], "pi": {"mcpServers": {"never-start-this-server": {"command": "false"}}}}
        path = self.config / filename
        path.write_text(json.dumps(data))
        return path

    def test_no_config_adds_no_context(self):
        text, error = self.run_context()
        self.assertEqual(text, "")
        self.assertEqual(error, "")

    def test_session_and_subagents_receive_selected_context(self):
        self.write_mapping()
        for event, source in [("SessionStart", "startup"), ("SessionStart", "resume"),
                              ("SessionStart", "clear"), ("SessionStart", "compact"),
                              ("SessionStart", "fork"), ("SubagentStart", "startup")]:
            with self.subTest(event=event, source=source):
                text, error = self.run_context(event, source)
                self.assertEqual(text.count("MATCHED_SENTINEL"), 1)
                self.assertIn("HIDDEN_SENTINEL", text)
                self.assertLess(text.index("MATCHED_SENTINEL"), text.index("LAST_SENTINEL"))
                self.assertNotIn("never-start-this-server", text)
                self.assertEqual(error, "")

    def test_nonmatching_path_does_not_leak_context(self):
        self.write_mapping()
        self.cwd = self.home / "projects/unrelated"
        self.cwd.mkdir()
        text, error = self.run_context()
        self.assertNotIn("SENTINEL", text)
        self.assertEqual(error, "")

    def test_explicit_config_overrides_defaults(self):
        self.write_mapping()
        path = self.home / "explicit.json"
        path.write_text('{"mappings": []}')
        self.env["EXTRA_CONTEXT_CONFIG"] = str(path)
        text, _ = self.run_context()
        self.assertNotIn("MATCHED_SENTINEL", text)

    def test_git_root_is_used_from_subdirectories(self):
        self.write_mapping()
        subprocess.run(["git", "init", "-q", str(self.cwd)], check=True, capture_output=True)
        self.cwd = self.cwd / "nested"
        self.cwd.mkdir()
        text, _ = self.run_context()
        self.assertIn("MATCHED_SENTINEL", text)

    def test_invalid_config_warns_user(self):
        for content in ["{", '{"mappings": [{}]}', '{"mappings": [{"selector": "relative", "instructions": []}]}']:
            with self.subTest(content=content):
                (self.config / "extra-context.json").write_text(content)
                text, error = self.run_context()
                self.assertIn("extra-context:", error)
                self.assertIn("could not be loaded", text)

    def test_selectors_observe_directory_boundaries_and_hidden_paths(self):
        cases = [
            ("/work/va-*", "/work/va-web", True),
            ("/work/va-*", "/work/va-web/nested", False),
            ("/work/**/va-*", "/work/va-web", True),
            ("/work/**/va-*", "/work/.hidden/va-web", True),
            ("/work/{a,{b,c}}", "/work/c", True),
            ("/work/app[12]", "/work/app2", True),
            ("/work/app?", "/work/app1", True),
            ("/work/app", "/other/work/app", False),
        ]
        for pattern, value, expected in cases:
            with self.subTest(pattern=pattern, value=value):
                self.assertEqual(CONTEXT.matches(pattern, Path(value)), expected)

    def test_plugin_hooks_register_extra_context_and_herdr(self):
        self.assertEqual(set(self.hooks), {"SessionStart", "SubagentStart"})
        self.assertEqual(len(self.hooks["SessionStart"]), 2)
        self.assertIn("extra-context.py",
                      self.hooks["SessionStart"][0]["hooks"][0]["command"])
        herdr = self.hooks["SessionStart"][1]
        self.assertEqual(herdr["matcher"], "^(startup|resume|clear|compact|fork)$")
        self.assertEqual(len(herdr["hooks"]), 1)
        self.assertIn("herdr-session.py", herdr["hooks"][0]["command"])
        self.assertEqual(len(self.hooks["SubagentStart"]), 1)
        self.assertIn("extra-context.py",
                      self.hooks["SubagentStart"][0]["hooks"][0]["command"])


class FakeHerdr:
    def __init__(self, path, replies=None):
        self.path = path
        self.replies = list(replies or [])
        self.requests = []
        try:
            path.unlink()
        except FileNotFoundError:
            pass
        self.socket = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.socket.bind(str(path))
        self.socket.listen(8)
        self.socket.settimeout(0.5)
        self.thread = threading.Thread(target=self.serve, daemon=True)
        self.thread.start()

    def serve(self):
        while True:
            try:
                connection, _ = self.socket.accept()
            except OSError:
                return
            with connection:
                data = b""
                while not data.endswith(b"\n"):
                    chunk = connection.recv(4096)
                    if not chunk:
                        break
                    data += chunk
                if data:
                    self.requests.append(json.loads(data.decode()))
                reply = (self.replies.pop(0) if self.replies
                         else {"id": "test", "result": {"ok": True}})
                connection.sendall((json.dumps(reply) + "\n").encode())

    def close(self):
        try:
            self.socket.close()
        except OSError:
            pass
        self.thread.join(timeout=2)
        try:
            self.path.unlink()
        except FileNotFoundError:
            pass


class HerdrSessionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="herdr-hook-")
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.config = self.home / ".claude-profiles/work"
        self.config.mkdir(parents=True)

    def env(self, **overrides):
        environment = {key: value for key, value in os.environ.items()
                       if not key.startswith(("HERDR_", "CLAUDE_"))}
        environment.update(HOME=str(self.home))
        environment.update(overrides)
        return environment

    def run_hook(self, payload, **overrides):
        values = {
            "HERDR_ENV": "1",
            "HERDR_PANE_ID": "w1:p2",
            "HERDR_SOCKET_PATH": str(self.home / "herdr.sock"),
            "CLAUDE_CONFIG_DIR": str(self.config),
        }
        values.update(overrides)
        environment = self.env(**values)
        return subprocess.run([sys.executable, str(HERDR_SCRIPT)],
                              input=json.dumps(payload), env=environment,
                              capture_output=True, text=True, timeout=10)

    def test_reports_profile_resume_command(self):
        server = FakeHerdr(self.home / "herdr.sock")
        self.addCleanup(server.close)
        payload = {"hook_event_name": "SessionStart", "source": "startup",
                   "session_id": "session-123"}
        result = self.run_hook(payload)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, "")
        self.assertEqual(len(server.requests), 1)
        request = server.requests[0]
        self.assertEqual(request["method"], "pane.report_agent_session")
        params = request["params"]
        self.assertEqual(params["pane_id"], "w1:p2")
        self.assertEqual(params["source"], "herdr:claude")
        self.assertEqual(params["agent"], "claude")
        self.assertEqual(params["agent_session_id"], "session-123")
        self.assertEqual(params["session_start_source"], "startup")
        self.assertEqual(params["resume_argv"], [
            "ca",
            "work",
            "claude",
            "--resume",
            "session-123",
        ])

    def test_falls_back_to_env_outside_the_profiles_root(self):
        for config in [self.home / "elsewhere",
                       self.home / ".claude-profiles/bad name"]:
            with self.subTest(config=config):
                config.mkdir(parents=True, exist_ok=True)
                server = FakeHerdr(self.home / "herdr.sock")
                result = self.run_hook(
                    {"hook_event_name": "SessionStart", "source": "startup",
                     "session_id": "session-123"},
                    CLAUDE_CONFIG_DIR=str(config),
                )
                server.close()
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(len(server.requests), 1)
                self.assertEqual(server.requests[0]["params"]["resume_argv"], [
                    "env",
                    f"CLAUDE_CONFIG_DIR={config}",
                    "claude",
                    "--resume",
                    "session-123",
                ])

    def test_retries_until_herdr_detects_claude(self):
        server = FakeHerdr(self.home / "herdr.sock", [
            {"id": "first", "error": {"code": "resume_not_accepted", "message": "wait"}},
            {"id": "second", "result": {"ok": True}},
        ])
        self.addCleanup(server.close)
        result = self.run_hook({"hook_event_name": "SessionStart", "source": "startup",
                                "session_id": "session-123"})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(server.requests), 2)
        self.assertLess(server.requests[0]["params"]["seq"],
                        server.requests[1]["params"]["seq"])

    def test_skips_outside_herdr_or_primary_profile(self):
        cases = [
            {"HERDR_ENV": ""},
            {"CLAUDE_CONFIG_DIR": str(self.home / ".claude")},
            {"CLAUDE_CONFIG_DIR": ""},
            {"HERDR_PANE_ID": ""},
        ]
        payload = {"hook_event_name": "SessionStart", "source": "startup",
                   "session_id": "session-123"}
        for overrides in cases:
            with self.subTest(overrides=overrides):
                server = FakeHerdr(self.home / "herdr.sock")
                result = self.run_hook(payload, **overrides)
                server.close()
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(server.requests, [])

    def test_skips_non_session_and_subagent_payloads(self):
        payloads = [
            {"hook_event_name": "SubagentStart", "source": "startup",
             "session_id": "session-123"},
            {"hook_event_name": "SessionStart", "source": "startup",
             "session_id": "session-123", "agent_id": "agent-1"},
            {"hook_event_name": "SessionStart", "source": "load",
             "session_id": "session-123"},
            {"hook_event_name": "SessionStart", "source": "startup"},
        ]
        for payload in payloads:
            with self.subTest(payload=payload):
                server = FakeHerdr(self.home / "herdr.sock")
                result = self.run_hook(payload)
                server.close()
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(server.requests, [])


if __name__ == "__main__":
    unittest.main()
