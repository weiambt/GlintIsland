"""Run the bundled installer exclusively in disposable Codex homes."""
import json
import os
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory


with TemporaryDirectory() as tmp:
    root = Path(tmp) / "Tester's home"
    contents = root / "GlintIsland.app/Contents"
    shutil.copytree("dist/GlintIsland.app/Contents", contents)
    home = root / "codex"
    config = home / "hooks.json"
    env = dict(os.environ, CODEX_HOME=str(home))

    def run(action, ok=True):
        result = subprocess.run([contents / "Resources/codex-hook.sh", action],
                                env=env, capture_output=True, timeout=10)
        assert (result.returncode == 0) == ok, result.stderr

    run("install")
    original = config.read_bytes()
    run("install")
    assert original == config.read_bytes() and not list(home.glob("*.bak"))
    command = json.loads(original)["hooks"]["Stop"][0]["hooks"][0]["command"]
    assert "--codex-stop" in command
    for payload in ["{}", "broken", '{"hook_event_name":"Start"}']:
        result = subprocess.run(["/bin/sh", "-c", command], input=payload, env=env,
                                capture_output=True, text=True, check=True, timeout=5)
        assert result.stdout == "{}\n" and not result.stderr
    run("remove")
    assert "Stop" not in json.loads(config.read_bytes())["hooks"]
    print("PASS empty home, quoted executable path and harmless invalid input")

    other = {"type": "command", "command": "echo existing"}
    data = {"hooks": {"Stop": [{"hooks": []}, {"hooks": [other]}],
                      "SessionStart": [{"hooks": [other]}]}, "custom": True}
    config.write_text(json.dumps(data))
    config.chmod(0o640)
    before = config.read_bytes()
    run("install")
    first = config.read_bytes()
    assert config.stat().st_mode & 0o777 == 0o640
    parsed = json.loads(first)
    added = parsed["hooks"]["Stop"].pop()
    assert parsed == data and added["hooks"][0]["command"] == command
    backups = list(home.glob("hooks.json.glint-*.bak"))
    assert any(b.read_bytes() == before and b.stat().st_mode & 0o777 == 0o600 for b in backups)
    run("install")
    assert config.read_bytes() == first and len(list(home.glob("*.bak"))) == len(backups)
    run("remove")
    run("remove")
    assert json.loads(config.read_bytes()) == data
    print("PASS preserved existing groups, backup, idempotence and selective removal")

    for bad in ["{", '{"hooks":{"Stop":"invalid"}}']:
        config.write_text(bad)
        run("install", ok=False)
        assert config.read_text() == bad
    config.unlink()
    dest = home / "external"
    dest.write_text("{}")
    config.symlink_to(dest)
    run("install", ok=False)
    assert config.is_symlink() and dest.read_text() == "{}"
    print("PASS invalid configuration and symlink left untouched")
