#!/usr/bin/env python3
"""全局上下文校验（OpenCode V2 标准）：正例检查真实规则 / 配置，反例证明检查器会失败。"""

import json
import re
import tempfile
import unittest
from pathlib import Path

AGENT_ROOT = Path.home() / ".agents"
OPENCODE_ROOT = Path.home() / ".config" / "opencode"
SRC = OPENCODE_ROOT / "AGENTS.md"          # 唯一真实源：OpenCode
SKILL_SRC = OPENCODE_ROOT / "skills"       # 唯一 Skills 源：OpenCode
CONFIG = OPENCODE_ROOT / "opencode.json"   # 全局配置（V2）
CLI_CONFIG = OPENCODE_ROOT / "cli.json"    # CLI / TUI 配置（V2）
ARCHIVE_ROOT = AGENT_ROOT / "archive"
TEST_SCRIPT = Path(__file__).resolve()

SECTIONS = [
    "交付铁律",
    "OpenCode V2",
    "安全红线",
    "AI 协作准则",
    "Lessons",
    "全局 Skills",
    "全局 MCP",
    "外部规则借鉴",
    "补充护栏",
    "验证与自测",
]
KEYWORD = r"(?:api[_-]?key|token|password|passwd|secret|密码|口令|密钥)"
NOT_LITERAL = r"(?!\{\{|<|\$|(?-i:[A-Z][A-Z0-9_]{3,})\b|true\b|false\b|null\b|none\b|empty\b|example\b|demo\b)"
SECRET_PATTERNS = [
    re.compile(rf"(?i){KEYWORD}\s*[:=]\s*[\"'](?!\{{\{{|<|\$)[^\"']{{4,}}[\"']"),
    re.compile(rf"(?i){KEYWORD}\s*[:=]\s*{NOT_LITERAL}[A-Za-z0-9_\-]{{4,}}"),
    re.compile(r"(?i)--password[= ](?!\{\{|<|\$)([\"']?)[A-Za-z0-9_\-]{4,}\1"),
    re.compile(r"(?i)\bsk-[A-Za-z0-9]{8,}|\bghp_[A-Za-z0-9]{8,}|\bAIza[A-Za-z0-9_\-]{8,}|\bxox[baprs]-[A-Za-z0-9\-]{8,}"),
]

SELFTEST_MARKER = "用例必须先自测通过才算用例"
DELIVERY_MARKERS = [
    "所有我交给你的任务都必须先自测",
    "实际跑出来的结果",
    "交付失败",
]
V1_REMOVAL_MARKERS = [
    "OpenCode V1 已全部移除",
    "mcp.servers",
    "tui.jsonc",
]

HOME = Path.home()
AGENT_RULE_LINKS = [
    HOME / ".agents" / "AGENTS.md",
    HOME / ".kiro" / "steering" / "AGENTS.md",
]

# Skills 目录也应全部软链到 OpenCode 的唯一 Skills 源
AGENT_SKILL_LINKS = [
    HOME / ".agents" / "skills",
    HOME / ".kiro" / "skills",
]


def links_to(path: Path, target: Path) -> bool:
    return path.is_symlink() and path.resolve() == target.resolve()


def links_to_source(path: Path) -> bool:
    return links_to(path, SRC)


def has_selftest_rule(text: str) -> bool:
    return SELFTEST_MARKER in text


def has_delivery_rule(text: str) -> bool:
    return all(marker in text for marker in DELIVERY_MARKERS)


def has_sections(text: str) -> bool:
    return all(section in text for section in SECTIONS)


def has_secret(text: str) -> bool:
    return any(pattern.search(text) for pattern in SECRET_PATTERNS)


def has_v1_removal_statement(text: str) -> bool:
    return all(marker in text for marker in V1_REMOVAL_MARKERS)


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def is_v2_mcp(config: dict) -> bool:
    """V2 形状：mcp.servers 存在，server 用 type / command / url，且不出现 enabled。"""
    mcp = config.get("mcp")
    if not isinstance(mcp, dict):
        return False
    servers = mcp.get("servers")
    if not isinstance(servers, dict) or not servers:
        return False
    for server in servers.values():
        if not isinstance(server, dict):
            return False
        if server.get("type") not in ("local", "remote"):
            return False
        if "enabled" in server:
            return False
        if server["type"] == "local" and "command" not in server:
            return False
        if server["type"] == "remote" and "url" not in server:
            return False
    return True


def has_legacy_mcp(config: dict) -> bool:
    """检出 V1 形状：server 名直接挂在 mcp 下。"""
    mcp = config.get("mcp")
    if not isinstance(mcp, dict):
        return False
    return any(
        key not in ("servers", "timeout")
        and isinstance(value, dict)
        and value.get("type") in ("local", "remote")
        for key, value in mcp.items()
    )


def has_legacy_provider(config: dict) -> bool:
    return "provider" in config and "providers" not in config


def automations_disabled(config: dict) -> bool:
    """automations 默认 true，只有显式 false 才算关掉定时 / 事件任务能力。"""
    return config.get("automations") is False


def skill_dirs(root: Path) -> int:
    if not root.is_dir():
        return 0
    return sum(1 for child in root.iterdir() if child.is_dir() or child.is_symlink())


class GlobalContextTests(unittest.TestCase):
    def setUp(self):
        self.assertTrue(SRC.is_file(), f"缺少全局规则文件: {SRC}")
        self.text = SRC.read_text(encoding="utf-8")

    def test_01_required_sections_present(self):
        self.assertTrue(has_sections(self.text), "AGENTS.md 缺少必备章节")

    def test_02_no_plaintext_credentials(self):
        self.assertFalse(has_secret(self.text), "AGENTS.md 含疑似明文凭据")

    def test_03_referenced_paths_exist(self):
        for path in (
            AGENT_ROOT / "skills",
            TEST_SCRIPT,
            Path.home() / ".config" / "magpie" / "library" / "skills",
            CONFIG,
            CLI_CONFIG,
            ARCHIVE_ROOT,
        ):
            self.assertTrue(path.exists(), f"规则引用的路径不存在: {path}")

    def test_04_check_command_documented(self):
        self.assertIn("global-context", self.text)
        self.assertIn("unittest", self.text)

    def test_05_negative_fixture_missing_sections_fails(self):
        with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False, encoding="utf-8") as handle:
            handle.write("# 空规则\n没有章节。\n")
            path = Path(handle.name)
        try:
            self.assertFalse(has_sections(path.read_text(encoding="utf-8")))
        finally:
            path.unlink()

    def test_06_negative_fixture_secret_is_detected(self):
        self.assertTrue(has_secret('token = "sk-abcdefghijklmnop"\n'), "凭据检测器漏报，正例通过无意义")

    def test_08_placeholders_are_not_credentials(self):
        for sample in (
            'token = "{{占位符}}"',
            "token = $MY_TOKEN",
            "密码: " + chr(123) * 2 + "hunter2" + chr(125) * 2,
            "DB_PASSWORD= JWT_SECRET=<至少32位> mvn spring-boot:run",
        ):
            self.assertFalse(has_secret(sample), f"占位符被误判为凭据: {sample}")

    def test_09_chinese_labeled_secret_is_detected(self):
        self.assertTrue(has_secret("密码: hunter2"))

    def test_10_short_secret_is_detected(self):
        self.assertTrue(has_secret("token = abc12"))
        self.assertTrue(has_secret('token = "abc12"'))

    def test_07_negative_fixture_valid_rules_pass(self):
        self.assertTrue(has_sections("\n".join(f"## {section}" for section in SECTIONS)), "章节检测器误报")

    def test_11_selftest_rule_documented(self):
        self.assertTrue(has_selftest_rule(self.text), "AGENTS.md 缺少「用例必须先自测通过才算用例」规则")

    def test_12_negative_fixture_missing_selftest_rule_fails(self):
        self.assertFalse(has_selftest_rule("## Lessons\n- When 随便写点用例。\n"), "规则检测器误报：缺规则的样本应判 FAIL")

    def test_13_agent_rule_files_link_to_source(self):
        bad = [str(p) for p in AGENT_RULE_LINKS if p.parent.exists() and not links_to_source(p)]
        self.assertEqual(bad, [], f"以下 Agent 规则文件没有软链到 {SRC}: {bad}")

    def test_14_negative_fixture_plain_file_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            plain = Path(tmp) / "AGENTS.md"
            plain.write_text("# 一份私自复制的规则\n", encoding="utf-8")
            self.assertFalse(links_to_source(plain), "软链检测器误报：普通文件应判 FAIL")

    def test_15_opencode_is_canonical_source(self):
        self.assertTrue(SRC.is_file() and not SRC.is_symlink(), f"规则源应是 OpenCode 目录里的真实文件: {SRC}")
        self.assertTrue(SKILL_SRC.is_dir() and not SKILL_SRC.is_symlink(), f"Skills 源应是 OpenCode 目录里的真实目录: {SKILL_SRC}")

    def test_16_agent_skills_link_to_opencode(self):
        bad = [str(p) for p in AGENT_SKILL_LINKS if p.parent.exists() and not links_to(p, SKILL_SRC)]
        self.assertEqual(bad, [], f"以下 Agent 的 skills 没软链到 OpenCode: {bad}")

    def test_17_negative_fixture_wrong_skills_link_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            wrong = Path(tmp) / "skills"
            wrong.mkdir()
            self.assertFalse(links_to(wrong, SKILL_SRC), "软链检测器误报：真实目录应判 FAIL")

    def test_18_delivery_rule_documented(self):
        self.assertTrue(has_delivery_rule(self.text), "AGENTS.md 缺少「先自测再交付，否则交付失败」铁律")

    def test_19_negative_fixture_missing_delivery_rule_fails(self):
        sample = "## 交付铁律\n- 尽量测试一下。\n"
        self.assertFalse(has_delivery_rule(sample), "交付规则检测器误报：缺关键约束的样本应判 FAIL")

    def test_20_config_is_v2_mcp_shape(self):
        config = load_json(CONFIG)
        self.assertTrue(is_v2_mcp(config), f"全局 MCP 不是 V2 形状（应为 mcp.servers）: {CONFIG}")
        self.assertFalse(has_legacy_mcp(config), "全局 MCP 仍含 V1 形状：server 名直接挂在 mcp 下")
        self.assertFalse(has_legacy_provider(config), "全局配置仍含 V1 顶层 provider")

    def test_21_negative_fixture_v1_mcp_shape_is_rejected(self):
        v1 = {"mcp": {"context7": {"type": "remote", "url": "https://example.com/mcp", "enabled": True}}}
        self.assertFalse(is_v2_mcp(v1), "V2 形状检测器误报：V1 样本应判 FAIL")
        self.assertTrue(has_legacy_mcp(v1), "V1 形状检测器漏报")
        v2 = {"mcp": {"servers": {"context7": {"type": "remote", "url": "https://example.com/mcp"}}}}
        self.assertTrue(is_v2_mcp(v2), "V2 形状检测器误报：合规样本应 PASS")

    def test_22_mcp_servers_documented(self):
        config = load_json(CONFIG)
        for name in config.get("mcp", {}).get("servers", {}):
            self.assertIn(f"`{name}`", self.text, f"全局 MCP `{name}` 未写进 AGENTS.md 清单")

    def test_23_v1_removed(self):
        self.assertFalse((OPENCODE_ROOT / "tui.jsonc").exists(), "V1 文件 tui.jsonc 仍存在")
        self.assertFalse((OPENCODE_ROOT / "memory").exists(), "V1 目录 memory/ 仍存在")
        self.assertEqual(list(OPENCODE_ROOT.glob("opencode.json.bak*")), [], "配置目录仍残留 V1 备份")
        self.assertEqual(list(OPENCODE_ROOT.glob("agents.bak-*")), [], "配置目录仍残留 V1 agents 备份")
        self.assertTrue(ARCHIVE_ROOT.is_dir(), "缺少 V1 归档目录")
        self.assertTrue(has_v1_removal_statement(self.text), "AGENTS.md 缺少 V1 移除声明")

    def test_24_negative_fixture_missing_v1_statement_fails(self):
        self.assertFalse(has_v1_removal_statement("## 规则\nOpenCode 配置。\n"), "V1 声明检测器误报")

    def test_25_cli_config_is_v2_with_tui_plugin(self):
        cli = load_json(CLI_CONFIG)
        self.assertIn("/v2/", cli.get("$schema", ""), "cli.json 不是 V2 schema")
        plugins = cli.get("plugins", [])
        self.assertTrue(any("orca-opencode-status-tui" in item for item in plugins), "cli.json 缺少 Orca TUI 插件")
        self.assertNotIn("plugin", cli, "cli.json 不应使用 V1 的 plugin 键")

    def test_26_negative_fixture_missing_skills_source_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.assertEqual(skill_dirs(Path(tmp) / "skills"), 0, "skills 检测器误报：空目录应判 0")
        self.assertGreater(skill_dirs(SKILL_SRC), 0, f"Skills 源没有任何 skill: {SKILL_SRC}")

    def test_27_automations_are_disabled(self):
        config = load_json(CONFIG)
        self.assertTrue(automations_disabled(config), "全局配置未关闭 automations（应显式 false）")

    def test_28_negative_fixture_automation_enabled_fails(self):
        for sample in ({}, {"automations": True}, {"automations": "false"}):
            self.assertFalse(
                automations_disabled(sample), f"关闭检测器漏报：{sample} 应判未关闭"
            )
        self.assertTrue(automations_disabled({"automations": False}))


if __name__ == "__main__":
    unittest.main(verbosity=2)
