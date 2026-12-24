"""Control helper for the Strata Dux shell widget and systemd user unit."""

from __future__ import annotations

import codecs
import fcntl
import json
import os
import pty
import re
import struct
import subprocess
import sys
import tempfile
import termios
import time
import urllib.error
import urllib.request
from pathlib import Path

HOME = Path.home()
STRATA_BIN = HOME / ".local" / "bin" / "strata"
STRATA_DATA = HOME / ".local" / "share" / "strata"
STRATA_STATE = HOME / ".local" / "state" / "strata"
STRATA_CONFIG = HOME / ".config" / "strata"
ACTIVE_PRESET_FILE = STRATA_STATE / "active-preset"
DOWNLOAD_STATUS_FILE = STRATA_STATE / "download-status.json"
DEFAULT_URL = "http://127.0.0.1:8080"


def read_active_preset() -> str:
    try:
        name = ACTIVE_PRESET_FILE.read_text(encoding="utf-8").strip()
        if name:
            return name
    except OSError:
        pass
    presets_dir = STRATA_CONFIG / "launch-presets"
    if presets_dir.is_dir():
        files = sorted(presets_dir.glob("*.json"))
        if files:
            return files[0].stem
    return "qwen4"


def write_active_preset(name: str) -> None:
    STRATA_STATE.mkdir(parents=True, exist_ok=True)
    ACTIVE_PRESET_FILE.write_text(name.strip() + "\n", encoding="utf-8")


def write_json_atomic(path: Path, payload: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=str(path.parent), prefix=".tmp-")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh)
        os.replace(tmp, path)
    except Exception:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def unit_state(unit: str) -> str:
    proc = subprocess.run(
        ["systemctl", "--user", "is-active", unit],
        capture_output=True,
        text=True,
        check=False,
    )
    return proc.stdout.strip() or "inactive"


def http_json(url: str, timeout: float = 0.6) -> dict | None:
    try:
        with urllib.request.urlopen(url, timeout=timeout) as resp:
            if resp.status == 200:
                return json.loads(resp.read().decode("utf-8"))
    except (urllib.error.URLError, TimeoutError, OSError, ValueError):
        return None
    return None


def read_vram_mib() -> tuple[int, int]:
    drm = Path("/sys/class/drm")
    if not drm.is_dir():
        return 0, 0
    for card in sorted(drm.glob("card*/device")):
        used_p = card / "mem_info_vram_used"
        total_p = card / "mem_info_vram_total"
        if used_p.is_file() and total_p.is_file():
            try:
                used = int(used_p.read_text().strip()) // (1024 * 1024)
                total = int(total_p.read_text().strip()) // (1024 * 1024)
                if total > 0:
                    return used, total
            except (OSError, ValueError):
                continue
    return 0, 0


def read_download_status() -> dict | None:
    if not DOWNLOAD_STATUS_FILE.is_file():
        return None
    try:
        data = json.loads(DOWNLOAD_STATUS_FILE.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    if not isinstance(data, dict):
        return None
    if data.get("active"):
        dl_state = unit_state("strata-download.service")
        if dl_state not in ("active", "activating"):
            data["active"] = False
            if not data.get("error"):
                data["error"] = "Download stopped unexpectedly"
            write_json_atomic(DOWNLOAD_STATUS_FILE, data)
    return data


def cmd_status() -> int:
    u_state = unit_state("strata.service")
    unit_active = u_state in ("active", "activating")
    health = http_json(f"{DEFAULT_URL}/health")
    state = "loading" if unit_active else "off"
    model = ""
    max_context = 0
    if health:
        if health.get("loaded"):
            state = "ready"
            model = str(health.get("model") or "")
            max_context = int(health.get("max_context") or 0)
        else:
            state = "loading"

    last_decode = 0.0
    last_prompt = 0.0
    hit_rate = 0.0
    recent_speeds: list[float] = []
    if state == "ready":
        metrics = http_json(f"{DEFAULT_URL}/metrics")
        if metrics and isinstance(metrics.get("requests"), list):
            reqs = metrics["requests"]
            for req in reversed(reqs[:16]):
                tps = req.get("decode_tok_s")
                if isinstance(tps, (int, float)) and tps > 0:
                    recent_speeds.append(round(float(tps), 1))
            if reqs:
                latest = reqs[0]
                if isinstance(latest.get("decode_tok_s"), (int, float)):
                    last_decode = round(float(latest["decode_tok_s"]), 1)
                pm = latest.get("prompt_ms")
                pr = latest.get("prompt_read") or latest.get("prompt_tokens")
                if isinstance(pm, (int, float)) and pm > 0 and isinstance(pr, (int, float)) and pr > 0:
                    last_prompt = round(float(pr) * 1000.0 / float(pm), 1)
                hr = latest.get("hit_rate")
                if isinstance(hr, (int, float)):
                    hit_rate = round(float(hr) * 100.0, 1)

    vram_used, vram_total = read_vram_mib()
    payload = {
        "unitActive": unit_active,
        "state": state,
        "activePreset": read_active_preset(),
        "model": model,
        "maxContext": max_context,
        "vramUsedMib": vram_used,
        "vramTotalMib": vram_total,
        "lastDecodeTps": last_decode,
        "lastPromptTps": last_prompt,
        "hitRate": hit_rate,
        "recentSpeeds": recent_speeds,
        "download": read_download_status(),
    }
    print(json.dumps(payload))
    return 0


def cmd_inventory() -> int:
    # Query Strata's bundled Python so catalog fit verdicts match `strata launch`.
    terminal_dir = STRATA_DATA / "terminal" / "current"
    strata_py = terminal_dir / "python" / "bin" / "python3"
    models: list[dict] = []
    disk_free_gb = 0.0

    if strata_py.is_file():
        probe = r"""
import json, sys
sys.path.insert(0, sys.argv[1])
from strata_cli.launch import catalog
cat = catalog.Catalog()
pc = cat.computer()
rows = []
for r in cat.rows():
    if not r.offered:
        continue
    rows.append({
        "id": str(r.id),
        "family": str(r.family),
        "familyTitle": str(r.family_title),
        "model": str(r.model),
        "title": str(r.title),
        "about": str(r.about or ""),
        "downloadGb": round(float(r.download_gb or 0.0), 1),
        "needVramGb": round(float(r.need_vram_gb or 0.0), 1),
        "needRamGb": round(float(r.need_ram_gb or 0.0), 1),
        "verdict": str(r.verdict or ""),
        "words": str(r.words or ""),
        "installed": bool(r.installed),
        "recommended": bool(r.recommended),
        "images": bool(r.images),
    })
print(json.dumps({"diskFreeGb": round(float(pc.disk_free_gb or 0.0), 1), "models": rows}))
"""
        proc = subprocess.run(
            [str(strata_py), "-c", probe, str(terminal_dir)],
            capture_output=True,
            text=True,
            check=False,
        )
        if proc.returncode == 0 and proc.stdout.strip():
            try:
                parsed = json.loads(proc.stdout)
                models = parsed.get("models") or []
                disk_free_gb = float(parsed.get("diskFreeGb") or 0.0)
            except ValueError:
                pass

    presets: list[dict] = []
    if STRATA_BIN.exists():
        proc = subprocess.run(
            [str(STRATA_BIN), "launch", "--list-presets", "--output", "json"],
            capture_output=True,
            text=True,
            check=False,
        )
        if proc.returncode == 0 and proc.stdout.strip():
            try:
                parsed = json.loads(proc.stdout)
                for p in parsed.get("presets") or []:
                    presets.append(
                        {
                            "name": str(p.get("name") or ""),
                            "family": str(p.get("family") or ""),
                            "model": str(p.get("model") or ""),
                            "context": int(p.get("context") or 0),
                            "vision": str(p.get("vision") or "on"),
                            "port": int(p.get("port") or 8080),
                            "lastUsed": str(p.get("last_used") or ""),
                        }
                    )
            except ValueError:
                pass

    verdict_rank = {"fits": 0, "tight": 1, "slower": 2, "no": 3, "": 4}
    models.sort(
        key=lambda m: (
            0 if m.get("installed") else 1,
            verdict_rank.get(m.get("verdict", ""), 4),
            0 if m.get("recommended") else 1,
            m.get("downloadGb", 0.0),
        )
    )

    payload = {
        "activePreset": read_active_preset(),
        "diskFreeGb": disk_free_gb,
        "presets": presets,
        "models": models,
    }
    print(json.dumps(payload))
    return 0


def cmd_serve() -> int:
    preset = read_active_preset()
    profile = f"launch-{preset}"
    args = [str(STRATA_BIN), "serve", "--profile", profile, "--quiet"]
    os.execv(str(STRATA_BIN), args)
    return 0


def cmd_start(preset: str | None = None) -> int:
    if preset:
        write_active_preset(preset)
    proc = subprocess.run(["systemctl", "--user", "start", "strata.service"], check=False)
    return proc.returncode


def cmd_stop() -> int:
    proc = subprocess.run(["systemctl", "--user", "stop", "strata.service"], check=False)
    if http_json(f"{DEFAULT_URL}/health") is not None and STRATA_BIN.exists():
        subprocess.run([str(STRATA_BIN), "launch", "--stop"], check=False)
    return proc.returncode


def cmd_switch(preset: str) -> int:
    write_active_preset(preset)
    action = "restart" if unit_state("strata.service") in ("active", "activating") else "start"
    proc = subprocess.run(["systemctl", "--user", action, "strata.service"], check=False)
    return proc.returncode


def cmd_delete_preset(name: str) -> int:
    proc = subprocess.run(
        [str(STRATA_BIN), "launch", "--delete-preset", name],
        check=False,
    )
    if proc.returncode == 0 and read_active_preset() == name:
        try:
            ACTIVE_PRESET_FILE.unlink()
        except OSError:
            pass
    return proc.returncode


def slugify_preset(family: str, model: str) -> str:
    short_family = {
        "qwen4-35b-a3b": "qwen4",
        "inkling-2-mini": "inkling",
        "glimmer": "glimmer",
        "ling-3.2-air": "ling",
        "hy4-flash": "hy4",
    }.get(family.lower(), family.lower())
    raw = f"{short_family}-{model.lower()}"
    slug = re.sub(r"[^a-z0-9-]+", "-", raw).strip("-")
    return slug or "model"


def cmd_download(family: str, model: str, context: str) -> int:
    preset = slugify_preset(family, model)
    if unit_state("strata-download.service") in ("active", "activating"):
        print("A Strata download is already running.", file=sys.stderr)
        return 1
    write_json_atomic(
        DOWNLOAD_STATUS_FILE,
        {
            "active": True,
            "family": family,
            "model": model,
            "context": context,
            "preset": preset,
            "phase": "preparing",
            "phaseLabel": "Preparing",
            "percent": None,
            "doneGb": None,
            "totalGb": None,
            "detail": f"Starting {model}...",
            "error": "",
        },
    )
    self_exe = "/run/current-system/sw/bin/strata-ctl"
    if not Path(self_exe).exists():
        self_exe = sys.argv[0]
    proc = subprocess.run(
        [
            "systemd-run",
            "--user",
            "--unit=strata-download",
            "--collect",
            "--property=ExitType=cgroup",
            self_exe,
            "_download-worker",
            family,
            model,
            context,
            preset,
        ],
        check=False,
    )
    return proc.returncode


ANSI_RE = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)")
PCT_RE = re.compile(r"(?:^|\s|\()(\d{1,3})\s*%(?:\)|$|\s)")
TRAILING_PCT_RE = re.compile(r"(?:\s+\d{1,3}%)+$")
SIZE_PROGRESS_RE = re.compile(
    r"(\d+(?:\.\d+)?)\s*(?:of|/)\s*(\d+(?:\.\d+)?)\s*(GB|GiB|MB|MiB)\b",
    re.I,
)
LOADING_RE = re.compile(r"\bloading the model\b")
MONOTONIC_PHASES = {"engine", "download", "pictures", "draft"}


def classify_launch_line(
    cleaned: str,
    cur_phase: str,
    cur_label: str,
) -> tuple[str, str, int | None, float | None, float | None, str]:
    is_warn = cleaned.startswith("[!]")
    text = re.sub(r"^\[[!X]\]\s*", "", cleaned).strip()
    low = text.lower()

    done_gb: float | None = None
    total_gb: float | None = None
    sm = SIZE_PROGRESS_RE.search(text)
    if sm:
        done_val = float(sm.group(1))
        total_val = float(sm.group(2))
        unit = sm.group(3).lower()
        divisor = 1000.0 if unit == "mb" else (1024.0 if unit == "mib" else 1.0)
        done_gb = round(done_val / divisor, 2)
        total_gb = round(total_val / divisor, 2)

    pct: int | None = None
    pm = PCT_RE.search(text)
    if pm:
        pct = min(100, int(pm.group(1)))
    elif done_gb is not None and total_gb is not None and total_gb > 0:
        pct = min(100, int(round(100.0 * done_gb / total_gb)))

    detail = TRAILING_PCT_RE.sub("", text).strip()[:140]

    if is_warn:
        return cur_phase, cur_label, None, None, None, detail

    if LOADING_RE.search(low) or low.startswith("stopping ") or any(
        k in low for k in ("starting the engine", "the model is loaded", "clearing a stopped server")
    ):
        return "loading", "Loading model", None, None, None, detail

    if "tuning" in low or "measuring" in low:
        return "tune", "Tuning", pct, None, None, detail

    if any(k in low for k in ("picture reader", "mmproj", "vision encoder")):
        return "pictures", "Downloading picture reader", pct, done_gb, total_gb, detail

    if any(k in low for k in ("draft layer", "dflash", "drafter")):
        if "download" in low or "updating" in low or total_gb is not None:
            return "draft", "Downloading drafter", pct, done_gb, total_gb, detail
        if "is ready" in low or "new version" in low:
            return "draft", "Drafter ready", 100, done_gb, total_gb, detail
        return "preparing", "Preparing drafter", pct, done_gb, total_gb, detail

    if any(
        k in low
        for k in (
            "checking the files",
            "checking that the model files",
            "already on this computer; checking",
            "sha-256",
        )
    ):
        return "verify", "Checking files", pct, done_gb, total_gb, detail

    if "engine" in low and any(
        k in low
        for k in ("download", "getting the one", "checking the engine", "is installed", "newer one")
    ):
        label = "Downloading engine" if ("download" in low or "getting the one" in low) else "Checking engine"
        return "engine", label, pct, done_gb, total_gb, detail

    if any(k in low for k in ("downloading", "getting the model", "damaged; downloading")):
        return "download", "Downloading model", pct, done_gb, total_gb, detail

    if any(
        k in low
        for k in (
            "preparing",
            "packing",
            "indexing",
            "converting",
            "moved to the main engine",
            "saving the model",
            "setup step",
        )
    ):
        return "preparing", "Preparing model", pct, done_gb, total_gb, detail

    if low.endswith("is ready."):
        return "preparing", "Model ready", 100, done_gb, total_gb, detail

    return cur_phase, cur_label, pct, done_gb, total_gb, detail


def cmd_download_worker(family: str, model: str, context: str, preset: str) -> int:
    status: dict = {
        "active": True,
        "family": family,
        "model": model,
        "context": context,
        "preset": preset,
        "phase": "preparing",
        "phaseLabel": "Preparing",
        "percent": None,
        "doneGb": None,
        "totalGb": None,
        "detail": f"Preparing {model}...",
        "error": "",
    }
    write_json_atomic(DOWNLOAD_STATUS_FILE, status)

    # Free VRAM before launching/preparing the new model.
    if unit_state("strata.service") in ("active", "activating"):
        subprocess.run(["systemctl", "--user", "stop", "strata.service"], check=False)

    cmd = [
        str(STRATA_BIN),
        "launch",
        "--family",
        family,
        "--model",
        model,
        "--context",
        context,
        "--vram-reserve-mib",
        "1280",
        "--save-preset",
        preset,
        "--yes",
        "--no-tui",
    ]
    # Only PLE-backed model families accept --ple-io.
    if family in ("qwen4-35b-a3b", "qwen", "swift", "coder", "unsloth", "gyro", "nvfp4"):
        cmd += ["--set", "ple-io=mmap"]
    if family == "qwen4-35b-a3b":
        cmd += ["--set", "STRATA_Q8_INPLACE=1"]

    # Attach stdout/stderr to a PTY (with stdin at /dev/null and --no-tui) so
    # Strata's _printer emits per-percent progress and 1 s load ticks instead
    # of 10% non-TTY jumps with no percentage values.
    master_fd, slave_fd = pty.openpty()
    try:
        fcntl.ioctl(slave_fd, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 200, 0, 0))
    except OSError:
        pass

    proc = subprocess.Popen(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=slave_fd,
        stderr=slave_fd,
        close_fds=True,
    )
    os.close(slave_fd)

    decoder = codecs.getincrementaldecoder("utf-8")(errors="replace")
    buf = ""
    last_line = ""
    last_write = 0.0

    def handle_line(raw: str) -> None:
        nonlocal last_line, last_write
        cleaned = ANSI_RE.sub("", raw).strip()
        if not cleaned:
            return
        last_line = cleaned
        phase, label, pct, done_gb, total_gb, detail = classify_launch_line(
            cleaned,
            str(status["phase"]),
            str(status["phaseLabel"]),
        )
        phase_changed = phase != status["phase"]
        status["phase"] = phase
        status["phaseLabel"] = label
        status["detail"] = detail

        if phase_changed:
            status["percent"] = pct
            status["doneGb"] = done_gb
            status["totalGb"] = total_gb
        else:
            if pct is not None:
                if phase in MONOTONIC_PHASES and status["percent"] is not None:
                    status["percent"] = max(int(status["percent"]), pct)
                else:
                    status["percent"] = pct
            if done_gb is not None and total_gb is not None:
                status["doneGb"] = done_gb
                status["totalGb"] = total_gb

        now = time.monotonic()
        if phase_changed or pct == 100 or (now - last_write) >= 0.25:
            write_json_atomic(DOWNLOAD_STATUS_FILE, status)
            last_write = now

    try:
        while True:
            try:
                chunk = os.read(master_fd, 4096)
            except OSError:
                break
            if not chunk:
                break
            text = decoder.decode(chunk, final=False)
            for ch in text:
                if ch in ("\r", "\n"):
                    if buf:
                        handle_line(buf)
                        buf = ""
                else:
                    buf += ch
        tail = decoder.decode(b"", final=True)
        if tail:
            buf += tail
        if buf:
            handle_line(buf)
    finally:
        os.close(master_fd)

    rc = proc.wait()
    if rc != 0:
        status["active"] = False
        status["error"] = last_line or f"strata launch exited with status {rc}"
        write_json_atomic(DOWNLOAD_STATUS_FILE, status)
        return rc

    # Hand ownership of the running model over to strata.service.
    status["phase"] = "starting"
    status["phaseLabel"] = "Starting service"
    status["percent"] = None
    status["doneGb"] = None
    status["totalGb"] = None
    status["detail"] = f"Handing {preset} over to strata.service..."
    write_json_atomic(DOWNLOAD_STATUS_FILE, status)

    subprocess.run([str(STRATA_BIN), "launch", "--stop", "--preset", preset], check=False)
    write_active_preset(preset)
    subprocess.run(["systemctl", "--user", "start", "strata.service"], check=False)
    try:
        DOWNLOAD_STATUS_FILE.unlink()
    except OSError:
        pass
    return 0


def cmd_cancel_download() -> int:
    subprocess.run(["systemctl", "--user", "stop", "strata-download.service"], check=False)
    try:
        DOWNLOAD_STATUS_FILE.unlink()
    except OSError:
        pass
    return 0


def cmd_clear_download_error() -> int:
    try:
        DOWNLOAD_STATUS_FILE.unlink()
    except OSError:
        pass
    return 0


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print("usage: strata-ctl <status|inventory|serve|start|stop|switch|delete-preset|download|cancel-download|clear-download>", file=sys.stderr)
        return 2
    cmd = argv[1]
    if cmd == "status":
        return cmd_status()
    if cmd == "inventory":
        return cmd_inventory()
    if cmd == "serve":
        return cmd_serve()
    if cmd == "start":
        return cmd_start(argv[2] if len(argv) > 2 else None)
    if cmd == "stop":
        return cmd_stop()
    if cmd == "switch" and len(argv) >= 3:
        return cmd_switch(argv[2])
    if cmd == "delete-preset" and len(argv) >= 3:
        return cmd_delete_preset(argv[2])
    if cmd == "download" and len(argv) >= 4:
        return cmd_download(argv[2], argv[3], argv[4] if len(argv) > 4 else "128k")
    if cmd == "_download-worker" and len(argv) >= 6:
        return cmd_download_worker(argv[2], argv[3], argv[4], argv[5])
    if cmd == "cancel-download":
        return cmd_cancel_download()
    if cmd == "clear-download":
        return cmd_clear_download_error()
    print(f"unknown command: {cmd}", file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
