"""Offline tests for scripts/environment_libraries_sync.py (no calls to Fabric/OneLake)."""
from __future__ import annotations

import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))

import environment_libraries_sync as s  # noqa: E402

WHEELS = {
    "custom_monitoring-1.5.2-py3-none-any.whl",
    "data_lineage_framework-3.3.14-py3-none-any.whl",
    "dq_framework-2.0.1b1-py3-none-any.whl",
    "functional_testing-0.0.1b91-py3-none-any.whl",
    "medallion_framework-1.0.11b14-py3-none-any.whl",
    "workerFactory-0.2.4b20-py3-none-any.whl",
}
ENV_YML = "dependencies:\n  - pip:\n    - great_expectations==0.18.19\n"


class FakeSource:
    def __init__(self, wheels: set[str], yml: str = ENV_YML) -> None:
        self.files = {w: w.encode() for w in wheels}
        self.files["PublicLibraries/environment.yml"] = yml.encode()

    def list_entries(self):
        return [(w, False) for w in self.files if "/" not in w] + [
            ("PublicLibraries", True),
            ("sparksettings.json", False),
        ]

    def read(self, path: str) -> bytes:
        return self.files[path]


class FakeEnv:
    def __init__(self, staged=(), published=(), yml=None, states=("Success",)) -> None:
        self.staged = set(staged)
        self.published = set(published)
        self.yml = yml
        self.states = list(states)
        self.calls: list[tuple[str, str]] = []

    def publish_state(self):
        return self.states.pop(0) if len(self.states) > 1 else self.states[0]

    def staged_custom(self):
        return set(self.staged)

    def published_custom(self):
        return set(self.published)

    def staged_external_yaml(self):
        return self.yml

    def upload_custom(self, name, content):
        self.calls.append(("upload", name))
        self.staged.add(name)

    def delete_custom(self, name):
        self.calls.append(("delete", name))
        self.staged.discard(name)

    def import_external(self, content):
        self.calls.append(("import", content.decode()))
        self.yml = content.decode()

    def publish(self):
        self.calls.append(("publish", ""))
        self.published = set(self.staged)


def run(source, env, **kw):
    return s.sync(source, env, "PublicLibraries/environment.yml", sleep=lambda _: None, out=lambda _: None, **kw)


def test_select_wheels_ignores_folders_and_other_files():
    entries = [("a.whl", False), ("B.WHL", False), ("sparksettings.json", False), ("PublicLibraries", True)]
    assert s.select_wheels(entries) == {"a.whl", "B.WHL"}


def test_normalize_yaml_ignores_comments_blank_lines_and_crlf():
    assert s.normalize_yaml("a:\r\n\r\n  - b  # c\r\n") == s.normalize_yaml("a:\n  - b\n")
    assert s.normalize_yaml(None) == ""


def test_build_plan_prune_only_wheels():
    plan = s.build_plan({"new.whl"}, {"old.whl", "keep.jar"}, None, None, prune=True)
    assert plan.to_upload == ("new.whl",)
    assert plan.to_delete == ("old.whl",)
    assert not plan.import_external


def test_build_plan_without_prune_keeps_extra_wheels():
    assert s.build_plan({"a.whl"}, {"a.whl", "old.whl"}, None, None, prune=False).to_delete == ()


def test_first_run_uploads_all_imports_yaml_and_publishes():
    env = FakeEnv()
    result = run(FakeSource(WHEELS), env)
    assert {n for op, n in env.calls if op == "upload"} == WHEELS
    assert ("import", ENV_YML) in env.calls
    assert env.calls[-1] == ("publish", "")
    assert result.published and result.final_state == "Success"


def test_second_run_is_a_noop():
    env = FakeEnv(staged=WHEELS, published=WHEELS, yml=ENV_YML)
    result = run(FakeSource(WHEELS), env)
    assert env.calls == []
    assert not result.published


def test_version_bump_replaces_only_that_wheel():
    old = "dq_framework-2.0.1b1-py3-none-any.whl"
    new = "dq_framework-2.0.2-py3-none-any.whl"
    env = FakeEnv(staged=WHEELS, published=WHEELS, yml=ENV_YML)
    run(FakeSource((WHEELS - {old}) | {new}), env)
    assert env.calls == [("upload", new), ("delete", old), ("publish", "")]


def test_republishes_when_staging_ok_but_published_differs():
    env = FakeEnv(staged=WHEELS, published=set(), yml=ENV_YML)
    assert run(FakeSource(WHEELS), env).published
    assert env.calls == [("publish", "")]


def test_republishes_after_failed_publish():
    env = FakeEnv(staged=WHEELS, published=WHEELS, yml=ENV_YML, states=("Failed", "Success"))
    assert run(FakeSource(WHEELS), env).published


def test_dry_run_changes_nothing():
    env = FakeEnv()
    result = run(FakeSource(WHEELS), env, dry_run=True)
    assert env.calls == []
    assert len(result.plan.to_upload) == len(WHEELS)


def test_waits_for_ongoing_publish_before_changing():
    env = FakeEnv(states=("Running", "Running", "Success"))
    run(FakeSource(WHEELS), env)
    assert env.calls  # proceeded once idle


def test_empty_source_refuses_to_prune_everything():
    with pytest.raises(s.SyncError):
        run(FakeSource(set()), FakeEnv(staged=WHEELS))


def test_failed_publish_raises():
    class FailingEnv(FakeEnv):
        def publish(self):
            super().publish()
            self.states = ["Failed"]

    with pytest.raises(s.SyncError, match="Failed"):
        run(FakeSource(WHEELS), FailingEnv())


def test_publish_timeout_raises(monkeypatch):
    clock = iter(range(0, 10_000, 100))
    monkeypatch.setattr(s.time, "monotonic", lambda: next(clock))
    with pytest.raises(s.SyncError, match="still 'Running'"):
        s.wait_publish_idle(FakeEnv(states=("Running",)), timeout_s=150, poll_s=1, sleep=lambda _: None)
