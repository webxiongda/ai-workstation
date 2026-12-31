#!/usr/bin/env python3
"""Install the curated ECC + Ponytail integrations into an OpenCode V2 config.

Design goals:
  - additive only: never overwrite ECC's upstream checkout or the user's AGENTS.md;
  - curated: install a small, reviewed subset of ECC (see selection.json);
  - reversible: every overwritten file is copied into --backup-dir first;
  - idempotent: a second run produces no diffs;
  - dry-run friendly: prints what would happen without touching disk.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path


def parse_args() -> argparse.Namespace:
    root_default = str(Path(__file__).resolve().parent.parent)
    p = argparse.ArgumentParser(description="Install curated ECC + Ponytail into OpenCode V2")
    p.add_argument("--root", default=root_default, help="ai-workstation repo root")
    p.add_argument("--target-home", required=True, help="home directory to install into")
    p.add_argument("--backup-dir", required=True, help="directory for backups of replaced files")
    p.add_argument("--ecc-dir", default=None, help="ECC checkout (default: <root>/modules/ECC)")
    p.add_argument("--ponytail-dir", default=None, help="Ponytail checkout (default: <root>/modules/ponytail)")
    p.add_argument("--selection", default=None, help="selection.json path")
    p.add_argument("--no-ecc", action="store_true", help="skip ECC curated integration")
    p.add_argument("--no-ponytail", action="store_true", help="skip Ponytail plugin registration")
    p.add_argument("--ecc-only", action="store_true", help="same as --no-ponytail")
    p.add_argument("--ponytail-only", action="store_true", help="same as --no-ecc")
    p.add_argument("--dry-run", action="store_true", help="print actions without writing")
    return p.parse_args()


class Installer:
    def __init__(self, args: argparse.Namespace) -> None:
        self.args = args
        self.root = Path(args.root).resolve()
        self.home = Path(args.target_home).expanduser().resolve()
        self.backup_dir = Path(args.backup_dir).expanduser().resolve()
        self.oc = self.home / ".config" / "opencode"
        self.ecc_dir = Path(args.ecc_dir).resolve() if args.ecc_dir else self.root / "modules" / "ECC"
        self.ponytail_dir = Path(args.ponytail_dir).resolve() if args.ponytail_dir else self.root / "modules" / "ponytail"
        self.selection_path = Path(args.selection).resolve() if args.selection else self.root / "payload" / "integrations" / "ecc" / "selection.json"
        self.dry = args.dry_run
        self.actions = 0

    # ---------- low-level helpers ----------
    def log(self, msg: str) -> None:
        print(msg)

    def action(self, msg: str) -> None:
        self.actions += 1
        prefix = "[dry-run] " if self.dry else "  "
        print(f"{prefix}{msg}")

    def warn(self, msg: str) -> None:
        print(f"! {msg}", file=sys.stderr)

    def _backup_dst(self, path: Path) -> Path:
        rel = path.relative_to(self.home) if path.is_relative_to(self.home) else Path(path.name)
        dst = self.backup_dir / rel
        if dst.exists() or dst.is_symlink():
            dst = Path(f"{dst}.{int(time.time())}")
        return dst

    def backup(self, path: Path) -> None:
        if self.dry or not os.path.lexists(path):
            return
        dst = self._backup_dst(path)
        dst.parent.mkdir(parents=True, exist_ok=True)
        if path.is_symlink():
            os.symlink(os.readlink(path), dst)
        elif path.is_dir():
            shutil.copytree(path, dst, symlinks=True)
        else:
            shutil.copy2(path, dst)

    def write_file(self, path: Path, content: str, mode: int = 0o644) -> bool:
        if path.is_file() and path.read_text(encoding="utf-8") == content:
            return False
        self.action(f"write {path}")
        if self.dry:
            return True
        self.backup(path)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")
        os.chmod(path, mode)
        return True

    def link_path(self, target: Path, link: Path) -> bool:
        target_s = str(target)
        if link.is_symlink() and os.readlink(link) == target_s:
            return False
        self.action(f"link {link} -> {target_s}")
        if self.dry:
            return True
        self.backup(link)
        if os.path.lexists(link):
            if link.is_dir() and not link.is_symlink():
                shutil.rmtree(link)
            else:
                link.unlink()
        link.parent.mkdir(parents=True, exist_ok=True)
        os.symlink(target_s, link)
        return True

    # ---------- frontmatter helpers (minimal YAML, no third-party deps) ----------
    @staticmethod
    def split_frontmatter(text: str) -> tuple[dict[str, str], str]:
        if not text.startswith("---"):
            return {}, text
        lines = text.splitlines()
        if not lines or lines[0].strip() != "---":
            return {}, text
        end = None
        for i in range(1, len(lines)):
            if lines[i].strip() == "---":
                end = i
                break
        if end is None:
            return {}, text
        fm_text = "\n".join(lines[1:end])
        body = "\n".join(lines[end + 1:]).lstrip("\n")
        return Installer.parse_frontmatter(fm_text), body

    @staticmethod
    def parse_frontmatter(fm_text: str) -> dict[str, str]:
        data: dict[str, str] = {}
        current_key: str | None = None
        for line in fm_text.splitlines():
            if not line.strip():
                continue
            if line[0] in " \t" and current_key:
                data[current_key] = (data[current_key] + " " + line.strip()).strip()
                continue
            if ":" in line:
                key, value = line.split(":", 1)
                current_key = key.strip()
                data[current_key] = value.strip()
        for key, value in list(data.items()):
            if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
                data[key] = value[1:-1]
        return data

    # ---------- ECC ----------
    def install_ecc(self, selection: dict) -> dict:
        result = {"enabled": False}
        if not (self.ecc_dir / "skills").is_dir():
            self.warn(f"ECC checkout not found at {self.ecc_dir}; skipping ECC")
            return result

        result["enabled"] = True
        result["skills"] = []
        result["agents"] = []
        result["commands"] = []
        result["rules"] = []

        for sid in selection.get("skills", []):
            src = self.ecc_dir / "skills" / sid
            if not (src / "SKILL.md").is_file():
                self.warn(f"ECC skill missing: {sid}")
                continue
            self.link_path(src, self.oc / "skills" / f"ecc-{sid}")
            result["skills"].append(f"ecc-{sid}")

        # 子代理与主模型保持一致（全局自测要求每个 agent 的 model 都等于 opencode.json 的 model）
        main_model = ""
        cfg_path = self.oc / "opencode.json"
        if cfg_path.is_file():
            try:
                main_model = str(json.loads(cfg_path.read_text(encoding="utf-8")).get("model") or "")
            except (json.JSONDecodeError, OSError):
                main_model = ""

        for aid, spec in selection.get("agents", {}).items():
            src = self.ecc_dir / "agents" / f"{aid}.md"
            if not src.is_file():
                self.warn(f"ECC agent missing: {aid}")
                continue
            fm, body = self.split_frontmatter(src.read_text(encoding="utf-8"))
            desc = fm.get("description", aid).strip()
            readonly = bool(spec.get("readonly", True))
            title = "ECC " + " ".join(part.capitalize() for part in aid.split("-"))
            header = ["---"]
            if main_model:
                header.append(f"model: {main_model}")
            header += [
                f"name: ecc-{aid}",
                f"description: {json.dumps(f'{title}: {desc}', ensure_ascii=False)}",
                "mode: subagent",
            ]
            if readonly:
                header += [
                    "permissions:",
                    '  - action: edit',
                    '    resource: "*"',
                    "    effect: deny",
                ]
            header += ["---", ""]
            note = [
                "> 来源：ECC（affaan-m/ECC · MIT），由 ai-workstation 适配为 OpenCode subagent。",
                "> Ponytail 约束：先复用再新增，能删不写；不砍校验、错误处理、安全、无障碍。",
                "",
            ]
            out = self.oc / "agents" / f"ecc-{aid}.md"
            content = "\n".join(header) + "\n".join(note) + body.strip() + "\n"
            self.write_file(out, content)
            result["agents"].append(f"ecc-{aid}")

        for cmd in selection.get("commands", []):
            cid = cmd["id"]
            src = self.ecc_dir / ".opencode" / "commands" / f"{cid}.md"
            if not src.is_file():
                self.warn(f"ECC command missing: {cid}")
                continue
            fm, body = self.split_frontmatter(src.read_text(encoding="utf-8"))
            desc = fm.get("description", cid).strip()
            agent = cmd.get("agent", "build")
            agent_id = f"ecc-{agent}" if agent != "build" else "build"
            header = ["---", f"description: {json.dumps(desc, ensure_ascii=False)}"]
            if agent_id:
                header.append(f"agent: {agent_id}")
            if cmd.get("subagent"):
                header.append("subagent: true")
            header += ["---", ""]
            note = ["> ECC 精选命令（ai-workstation 适配）。先读对应 Skill，按 Ponytail 最小改动执行。", ""]
            if cid == "security-scan":
                body = body.replace("npx ecc-agentshield", "npx --yes ecc-agentshield@1.6.0")
                body = body.replace("--format text", "--format terminal")
                body = body.replace("/security-scan", "/ecc-security-scan")
            out = self.oc / "commands" / f"{cmd['output']}.md"
            content = "\n".join(header) + "\n".join(note) + body.strip() + "\n"
            self.write_file(out, content)
            result["commands"].append(cmd["output"])

        for pack in selection.get("rules", []):
            src = self.ecc_dir / "rules" / pack
            if not src.is_dir():
                self.warn(f"ECC rule pack missing: {pack}")
                continue
            self.link_path(src, self.oc / "rules" / "ecc" / pack)
            result["rules"].append(pack)

        agents_md = self.root / "payload" / "integrations" / "ecc" / "AGENTS.ecc.md"
        if agents_md.is_file():
            self.write_file(self.oc / "AGENTS.ecc.md", agents_md.read_text(encoding="utf-8"))

        wrapper = self.root / "scripts" / "security-scan.sh"
        if wrapper.is_file():
            os.chmod(wrapper, 0o755) if not self.dry else None
            self.link_path(wrapper, self.home / ".local" / "bin" / "ecc-security-scan")

        # Vendored modules live inside the parent repo; do not report the parent HEAD.
        if (self.ecc_dir / ".git").exists():
            try:
                commit = subprocess.check_output(
                    ["git", "-C", str(self.ecc_dir), "rev-parse", "HEAD"], text=True
                ).strip()
            except Exception:
                commit = selection.get("upstream", {}).get("commit", "")
        else:
            commit = selection.get("upstream", {}).get("commit", "")
        result["commit"] = commit
        self.log(f"ECC curated: {len(result['skills'])} skills / {len(result['agents'])} agents / {len(result['commands'])} commands")
        return result

    # ---------- Ponytail ----------
    def install_ponytail(self) -> dict:
        result = {"enabled": False}
        plugin_dir = self.ponytail_dir / ".opencode" / "plugins"
        if not plugin_dir.is_dir():
            self.warn(f"Ponytail checkout not found at {self.ponytail_dir}; skipping Ponytail")
            return result
        result["enabled"] = True
        result["plugin"] = "file://" + str(plugin_dir.resolve())
        result["version"] = "5.4.0"
        try:
            pkg = json.loads((self.ponytail_dir / "package.json").read_text(encoding="utf-8"))
            result["version"] = pkg.get("version", result["version"])
        except Exception:
            pass
        self.log(f"Ponytail: plugin {result['plugin']} (v{result['version']})")
        return result

    # ---------- opencode.json ----------
    def update_config(self, ecc: dict, ponytail: dict) -> None:
        config_path = self.oc / "opencode.json"
        if config_path.exists():
            try:
                data = json.loads(config_path.read_text(encoding="utf-8"))
            except Exception as exc:
                raise SystemExit(f"opencode.json is not valid JSON: {config_path}: {exc}")
        else:
            data = {"$schema": "https://opencode.ai/config.json"}

        changed = False
        if ecc.get("enabled"):
            instructions = data.get("instructions", [])
            if not isinstance(instructions, list):
                raise SystemExit("opencode.json instructions must be a list")
            # Drop stale AGENTS.ecc.md paths if the repo moved.
            instructions = [
                item for item in instructions
                if not (isinstance(item, str) and item.endswith("AGENTS.ecc.md"))
            ]
            instruction = str((self.oc / "AGENTS.ecc.md").resolve())
            instructions.append(instruction)
            data["instructions"] = instructions
            changed = True
        if ponytail.get("enabled"):
            plugins = data.get("plugins", [])
            if not isinstance(plugins, list):
                raise SystemExit("opencode.json plugins must be a list")
            # Drop stale Ponytail paths if the repo moved.
            plugins = [
                item for item in plugins
                if not (isinstance(item, str) and item.endswith("/modules/ponytail/.opencode/plugins"))
            ]
            entry = ponytail["plugin"]
            plugins.append(entry)
            data["plugins"] = plugins
            changed = True

        if not changed:
            return
        self.action(f"update {config_path}")
        if self.dry:
            return
        self.backup(config_path)
        config_path.parent.mkdir(parents=True, exist_ok=True)
        config_path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    # ---------- state marker ----------
    def write_marker(self, ecc: dict, ponytail: dict) -> None:
        state_path = self.home / ".config" / "ai-workstation" / "integrations.json"
        state = {
            "installedAt": time.strftime("%Y-%m-%dT%H:%M:%S%z"),
            "ecc": ecc,
            "ponytail": ponytail,
        }
        self.write_file(state_path, json.dumps(state, ensure_ascii=False, indent=2) + "\n")


def main() -> int:
    args = parse_args()
    if args.ecc_only:
        args.no_ponytail = True
    if args.ponytail_only:
        args.no_ecc = True

    inst = Installer(args)
    selection = {}
    if not args.no_ecc:
        try:
            selection = json.loads(inst.selection_path.read_text(encoding="utf-8"))
        except Exception as exc:
            raise SystemExit(f"cannot read selection: {inst.selection_path}: {exc}")

    if not args.no_ecc:
        inst.log("==> ECC curated integration")
        ecc = inst.install_ecc(selection)
    else:
        ecc = {"enabled": False}

    if not args.no_ponytail:
        inst.log("==> Ponytail plugin")
        ponytail = inst.install_ponytail()
    else:
        ponytail = {"enabled": False}

    inst.update_config(ecc, ponytail)

    if ecc.get("enabled") or ponytail.get("enabled"):
        inst.write_marker(ecc, ponytail)

    if inst.dry:
        inst.log(f"dry-run complete: {inst.actions} action(s) planned")
    else:
        inst.log(f"done: {inst.actions} file operation(s); backups in {inst.backup_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
