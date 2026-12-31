#!/usr/bin/env python3
"""个人 AI 配置的导出 / 导入。

导出：把本机 ~/.config/opencode 下的个人规则、Skills、子代理、命令、设置，
以及 ~/.agents 下的脚本与自测，复制进本模块；HOME 路径换成 __HOME__/，
私有值（private.tsv 里列出的）换成 {{PRIVATE:KEY}}；发现疑似个人信息或凭据就失败。

导入：反向渲染后写回目标 HOME；覆盖前备份；ecc-* 由工程增强层生成，这里不碰。
"""

from __future__ import annotations

import argparse
import filecmp
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

MODULE_ROOT = Path(__file__).resolve().parent.parent
REPO_ROOT = MODULE_ROOT.parent.parent

# opencode.json 里这些键由 ai-agent-stack 模板与工程增强层生成，属于机器相关内容，不导出。
MACHINE_KEYS = ("mcp", "instructions", "plugins")
# 由工程增强层（scripts/install-integrations.py）生成的资产前缀。
GENERATED_PREFIX = "ecc-"
SKIP_NAMES = {".DS_Store", "__pycache__", "node_modules", ".git"}
PLACEHOLDER_RE = re.compile(r"\{\{PRIVATE:([A-Z0-9_]+)\}\}")

# 疑似个人信息：公网 IPv4、飞书会话 / 用户 ID、飞书文档链接。命中就要求加进 private.tsv。
LEAK_PATTERNS = [
    ("公网 IPv4", re.compile(r"(?<![\w.])(?!(?:127|10|0)\.)(?!192\.168\.)(?!172\.(?:1[6-9]|2\d|3[01])\.)"
                             r"(?:25[0-5]|2[0-4]\d|1?\d?\d)(?:\.(?:25[0-5]|2[0-4]\d|1?\d?\d)){3}(?![\w.])")),
    ("飞书会话 ID", re.compile(r"\boc_[0-9a-f]{32}\b")),
    ("飞书用户 ID", re.compile(r"\bou_[0-9a-f]{32}\b")),
    ("飞书文档链接", re.compile(r"https://[a-z0-9]{8,}\.feishu\.cn/(?:docx|wiki|drive/folder|base|sheets)/[A-Za-z0-9]{20,}")),
]
# 只对「自己写的」文件做个人信息启发式扫描；第三方 Skills 文档里的示例 ID 不算。
LEAK_SCAN_PARTS = ("opencode/AGENTS.md", "opencode/cli.json", "opencode/settings.json",
                   "opencode/agents", "opencode/commands", "agents-home")


def log(msg: str) -> None:
    print(f"\033[36m›\033[0m {msg}")


def ok(msg: str) -> None:
    print(f"\033[32m✓\033[0m {msg}")


def warn(msg: str) -> None:
    print(f"\033[33m!\033[0m {msg}", file=sys.stderr)


def die(msg: str) -> None:
    print(f"\033[31m✗\033[0m {msg}", file=sys.stderr)
    raise SystemExit(1)


def load_private(path: Path) -> dict[str, str]:
    """读取 KEY<TAB>VALUE；空行与 # 注释忽略。"""
    values: dict[str, str] = {}
    if not path.is_file():
        return values
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if "\t" not in line:
            die(f"{path}:{n} 格式应为 KEY<TAB>VALUE")
        key, value = line.split("\t", 1)
        key, value = key.strip(), value.strip()
        if not re.fullmatch(r"[A-Z0-9_]+", key) or not value:
            die(f"{path}:{n} KEY 只能是大写字母 / 数字 / 下划线，VALUE 不能为空")
        values[key] = value
    return values


def is_text(data: bytes) -> bool:
    if b"\0" in data[:8192]:
        return False
    try:
        data.decode("utf-8")
        return True
    except UnicodeDecodeError:
        return False


def home_prefixes(home: str) -> list[str]:
    """HOME 的字面路径和真实路径（macOS 的 /var → /private/var 这类软链）都要识别。"""
    prefixes = {home.rstrip("/") + "/", os.path.realpath(home).rstrip("/") + "/"}
    return sorted(prefixes, key=len, reverse=True)


def redact(text: str, home: str, private: dict[str, str]) -> str:
    # 长的先换，避免短值把长值切碎
    for key, value in sorted(private.items(), key=lambda kv: -len(kv[1])):
        text = text.replace(value, "{{PRIVATE:%s}}" % key)
    for prefix in home_prefixes(home):
        text = text.replace(prefix, "__HOME__/")
    return text


def restore(text: str, home: str, private: dict[str, str]) -> str:
    text = text.replace("__HOME__/", home.rstrip("/") + "/")
    return PLACEHOLDER_RE.sub(lambda m: private.get(m.group(1), m.group(0)), text)


def iter_files(root: Path):
    for dirpath, dirnames, filenames in os.walk(root, followlinks=True):
        dirnames[:] = sorted(d for d in dirnames if d not in SKIP_NAMES)
        for name in sorted(filenames):
            if name not in SKIP_NAMES:
                yield Path(dirpath) / name


def copy_tree_rendered(src: Path, dst: Path, fn) -> None:
    """复制目录（跟随软链），文本文件经过 fn 渲染，保留执行权限。"""
    for f in iter_files(src):
        rel = f.relative_to(src)
        out = dst / rel
        out.parent.mkdir(parents=True, exist_ok=True)
        data = f.read_bytes()
        if is_text(data):
            out.write_text(fn(data.decode("utf-8")), encoding="utf-8")
        else:
            out.write_bytes(data)
        if os.access(f, os.X_OK):
            out.chmod(0o755)


def template_link(target: str, home: str) -> str:
    for prefix in home_prefixes(home):
        if target.startswith(prefix):
            return "__HOME__/" + target[len(prefix):]
    return target


# ───────────────────────────── 导出 ─────────────────────────────

def cmd_export(args: argparse.Namespace) -> None:
    home = str(Path(args.src_home)).rstrip("/")
    oc = Path(home) / ".config/opencode"
    agents_home = Path(home) / ".agents"
    if not (oc / "AGENTS.md").is_file():
        die(f"找不到 {oc}/AGENTS.md")
    private_path = Path(args.private or Path(home) / ".config/ai-workstation/private.tsv")
    private = load_private(private_path)
    if private:
        log(f"私有值：{len(private)} 项（{private_path}）")
    else:
        warn(f"没有 {private_path}；导出时不会替换任何私有值")
    fn = lambda t: redact(t, home, private)  # noqa: E731

    stage = Path(tempfile.mkdtemp(prefix="ai-profile-"))
    try:
        out_oc = stage / "opencode"
        out_oc.mkdir(parents=True)

        # 1) 规则与 CLI 配置
        (out_oc / "AGENTS.md").write_text(fn((oc / "AGENTS.md").read_text(encoding="utf-8")), encoding="utf-8")
        if (oc / "cli.json").is_file():
            (out_oc / "cli.json").write_text(fn((oc / "cli.json").read_text(encoding="utf-8")), encoding="utf-8")

        # 2) 个人设置：opencode.json 去掉机器相关键
        if (oc / "opencode.json").is_file():
            cfg = json.loads((oc / "opencode.json").read_text(encoding="utf-8"))
            settings = {k: v for k, v in cfg.items() if k not in MACHINE_KEYS}
            (out_oc / "settings.json").write_text(
                fn(json.dumps(settings, ensure_ascii=False, indent=2) + "\n"), encoding="utf-8")

        # 3) 子代理 / 命令（跳过 ecc-* 生成物）
        for sub in ("agents", "commands"):
            src = oc / sub
            if not src.is_dir():
                continue
            for f in sorted(src.glob("*.md")):
                if f.name.startswith(GENERATED_PREFIX):
                    continue
                dst = out_oc / sub / f.name
                dst.parent.mkdir(parents=True, exist_ok=True)
                dst.write_text(fn(f.read_text(encoding="utf-8")), encoding="utf-8")

        # 4) Skills：跟随软链复制真实内容；记录软链来源，导入时目标存在就恢复软链
        manifest = {"skills": {}, "links": {}}
        skipped = []
        for d in sorted((oc / "skills").iterdir()) if (oc / "skills").is_dir() else []:
            name = d.name
            if name.startswith(GENERATED_PREFIX) or name in SKIP_NAMES or name.startswith("."):
                continue
            if not d.exists():
                skipped.append(f"{name}（断链）")
                continue
            if not d.is_dir():
                continue
            copy_tree_rendered(d, out_oc / "skills" / name, fn)
            manifest["skills"][name] = sum(1 for _ in iter_files(d))
            if d.is_symlink():
                # 记录软链的直接目标（如 ~/.local/share/ego/ego-skills），不解析到带版本号的最终路径
                target = os.path.normpath(os.path.join(d.parent, os.readlink(d)))
                manifest["links"][name] = template_link(target, home)
        for s in skipped:
            warn(f"跳过 Skill：{s}")

        # 5) ~/.agents 下的脚本与全局上下文自测
        for sub in ("bin", "tests"):
            if (agents_home / sub).is_dir():
                copy_tree_rendered(agents_home / sub, stage / "agents-home" / sub, fn)

        (stage / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
                                             encoding="utf-8")

        # 6) 安全检查：本机 HOME、私有值、疑似个人信息、常见凭据
        problems = scan_stage(stage, home, private)
        if problems:
            for p in problems[:30]:
                print(f"  {p}", file=sys.stderr)
            die("导出结果含本机路径 / 私有值 / 疑似个人信息；把对应值加进 private.tsv 后重新导出（未写入仓库）")
        secrets = subprocess.run(["bash", str(REPO_ROOT / "scripts/check-secrets.sh"), str(stage)],
                                 capture_output=True, text=True)
        if secrets.returncode != 0:
            print(secrets.stderr, file=sys.stderr)
            die("发现疑似凭据，已中止（未写入仓库）")

        # 7) 校验全部通过后才替换模块内容
        out_root = Path(args.out)
        for sub in ("opencode", "agents-home", "manifest.json"):
            target = out_root / sub
            if target.is_dir():
                shutil.rmtree(target)
            elif target.exists():
                target.unlink()
            if (stage / sub).exists():
                shutil.move(str(stage / sub), str(target))
    finally:
        shutil.rmtree(stage, ignore_errors=True)

    ok(f"AGENTS.md / settings / {len(manifest['skills'])} 个 Skills（{len(manifest['links'])} 个来自软链）已导出")


def scan_stage(stage: Path, home: str, private: dict[str, str]) -> list[str]:
    problems = []
    for f in iter_files(stage):
        data = f.read_bytes()
        if not is_text(data):
            continue
        text = data.decode("utf-8")
        rel = f.relative_to(stage).as_posix()
        if any(prefix in text for prefix in home_prefixes(home)):
            problems.append(f"{rel}: 含本机 HOME 路径")
        for key, value in private.items():
            if value in text:
                problems.append(f"{rel}: 含私有值 {key}")
        if rel.startswith(LEAK_SCAN_PARTS):
            for label, pat in LEAK_PATTERNS:
                m = pat.search(text)
                if m:
                    problems.append(f"{rel}: 疑似{label} {m.group(0)}")
    return problems


# ───────────────────────────── 导入 ─────────────────────────────

class Installer:
    def __init__(self, target_home: str, private: dict[str, str], backup_dir: Path, dry_run: bool):
        self.home = str(Path(target_home))
        self.private = private
        self.backup_dir = backup_dir
        self.dry_run = dry_run
        self.changed = 0
        self.unresolved: set[str] = set()

    def render(self, text: str) -> str:
        out = restore(text, self.home, self.private)
        self.unresolved.update(PLACEHOLDER_RE.findall(out))
        return out

    def backup(self, path: Path) -> None:
        if not (path.exists() or path.is_symlink()):
            return
        rel = os.path.relpath(path, self.home)
        dest = self.backup_dir / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        if path.is_symlink() or path.is_file():
            shutil.copy2(path, dest, follow_symlinks=False)
        else:
            shutil.copytree(path, dest, symlinks=True, dirs_exist_ok=True)

    def remove(self, path: Path) -> None:
        if path.is_symlink() or path.is_file():
            path.unlink()
        elif path.is_dir():
            shutil.rmtree(path)

    def write_file(self, dst: Path, content: bytes, mode: int | None = None) -> None:
        if dst.is_file() and not dst.is_symlink() and dst.read_bytes() == content:
            return
        self.changed += 1
        if self.dry_run:
            log(f"[dry-run] 写入 {dst}")
            return
        self.backup(dst)
        if dst.is_symlink() or dst.is_dir():
            self.remove(dst)
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.write_bytes(content)
        if mode is not None:
            dst.chmod(mode)

    def render_bytes(self, src: Path) -> bytes:
        data = src.read_bytes()
        return self.render(data.decode("utf-8")).encode("utf-8") if is_text(data) else data

    def install_tree(self, src: Path, dst: Path) -> None:
        """整个目录按渲染后的内容比较；不同就备份后整体替换（目标里多出的旧文件一并清掉）。"""
        stage = Path(tempfile.mkdtemp(prefix="ai-profile-skill-"))
        try:
            staged = stage / dst.name
            copy_tree_rendered(src, staged, self.render)
            if dst.is_dir() and not dst.is_symlink() and same_tree(staged, dst):
                return
            self.changed += 1
            if self.dry_run:
                log(f"[dry-run] 写入 {dst}/")
                return
            self.backup(dst)
            self.remove(dst)
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(staged), str(dst))
        finally:
            shutil.rmtree(stage, ignore_errors=True)

    def link(self, target: Path, dst: Path) -> None:
        if dst.is_symlink() and os.readlink(dst) == str(target):
            return
        self.changed += 1
        if self.dry_run:
            log(f"[dry-run] 软链 {dst} -> {target}")
            return
        self.backup(dst)
        self.remove(dst)
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.symlink_to(target)


def same_tree(a: Path, b: Path) -> bool:
    cmp = filecmp.dircmp(a, b, ignore=list(SKIP_NAMES))
    if cmp.left_only or cmp.right_only or cmp.funny_files:
        return False
    _, mismatch, errors = filecmp.cmpfiles(a, b, cmp.common_files, shallow=False)
    if mismatch or errors:
        return False
    return all(same_tree(a / d, b / d) for d in cmp.common_dirs)


def cmd_install(args: argparse.Namespace) -> None:
    module = Path(args.module)
    src_oc = module / "opencode"
    if not (src_oc / "AGENTS.md").is_file():
        die(f"模块里没有 {src_oc}/AGENTS.md，先在旧机器上运行 export.sh")
    home = str(Path(args.target_home))
    private_path = Path(args.private or Path(home) / ".config/ai-workstation/private.tsv")
    private = load_private(private_path)
    stamp = time.strftime("%Y%m%d-%H%M%S")
    backup_dir = Path(args.backup_dir or Path(home) / ".ai-workstation/backups" / stamp / "ai-profile")
    inst = Installer(home, private, backup_dir, args.dry_run)
    oc = Path(home) / ".config/opencode"
    manifest = json.loads((module / "manifest.json").read_text(encoding="utf-8")) \
        if (module / "manifest.json").is_file() else {"links": {}}

    # 1) 规则与 CLI 配置
    inst.write_file(oc / "AGENTS.md", inst.render_bytes(src_oc / "AGENTS.md"), 0o644)
    if (src_oc / "cli.json").is_file():
        inst.write_file(oc / "cli.json", inst.render_bytes(src_oc / "cli.json"), 0o644)

    # 2) 个人设置合并进 opencode.json；mcp / instructions / plugins 保持目标机器上的值
    if (src_oc / "settings.json").is_file():
        settings = json.loads(inst.render_bytes(src_oc / "settings.json").decode("utf-8"))
        cfg_path = oc / "opencode.json"
        cfg = json.loads(cfg_path.read_text(encoding="utf-8")) if cfg_path.is_file() else {}
        merged = dict(cfg)
        for k, v in settings.items():
            if k not in MACHINE_KEYS:
                merged[k] = v
        inst.write_file(cfg_path, (json.dumps(merged, ensure_ascii=False, indent=2) + "\n").encode("utf-8"), 0o644)

    # 3) 子代理 / 命令
    for sub in ("agents", "commands"):
        for f in sorted((src_oc / sub).glob("*.md")) if (src_oc / sub).is_dir() else []:
            inst.write_file(oc / sub / f.name, inst.render_bytes(f), 0o644)

    # 4) Skills：原来是软链且目标在新机器上存在 → 恢复软链；否则复制仓库里的内容
    n_link = n_copy = 0
    for d in sorted((src_oc / "skills").iterdir()) if (src_oc / "skills").is_dir() else []:
        if not d.is_dir() or d.name.startswith(GENERATED_PREFIX):
            continue
        dst = oc / "skills" / d.name
        link_src = manifest.get("links", {}).get(d.name)
        if link_src:
            target = Path(restore(link_src, home, private))
            if target.is_dir():
                inst.link(target, dst)
                n_link += 1
                continue
        inst.install_tree(d, dst)
        n_copy += 1

    # 5) ~/.agents 下的脚本与自测
    agents_src = module / "agents-home"
    for f in iter_files(agents_src) if agents_src.is_dir() else []:
        rel = f.relative_to(agents_src)
        mode = 0o755 if os.access(f, os.X_OK) else 0o644
        inst.write_file(Path(home) / ".agents" / rel, inst.render_bytes(f), mode)

    prefix = "[dry-run] " if args.dry_run else ""
    ok(f"{prefix}个人 AI 配置：{n_copy + n_link} 个 Skills（{n_link} 个恢复为软链），变更 {inst.changed} 处")
    if inst.changed and not args.dry_run and backup_dir.exists():
        log(f"覆盖前的文件已备份到 {backup_dir}")
    if inst.unresolved:
        warn("以下私有值未还原（占位符 {{PRIVATE:KEY}} 原样保留）："
             + ", ".join(sorted(inst.unresolved)))
        warn(f"把旧机器的 private.tsv 复制到 {private_path} 后重跑：./bootstrap.sh --personal-only --config-only --yes")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = p.add_subparsers(dest="cmd", required=True)
    e = sub.add_parser("export")
    e.add_argument("--src-home", default=os.environ.get("AI_PROFILE_HOME", str(Path.home())))
    e.add_argument("--out", default=str(MODULE_ROOT))
    e.add_argument("--private")
    i = sub.add_parser("install")
    i.add_argument("--module", default=str(MODULE_ROOT))
    i.add_argument("--target-home", default=os.environ.get("AI_PROFILE_HOME", str(Path.home())))
    i.add_argument("--private")
    i.add_argument("--backup-dir")
    i.add_argument("--dry-run", action="store_true")
    args = p.parse_args()
    {"export": cmd_export, "install": cmd_install}[args.cmd](args)


if __name__ == "__main__":
    main()
