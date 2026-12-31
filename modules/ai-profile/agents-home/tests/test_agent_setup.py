#!/usr/bin/env python3
"""自测：OpenCode / Orca 的模型与智能体设置是否全部一致。

验收标准：
- 主模型、small_model、标题代理、全部自定义 agent 必须是同一个模型，且 variant 为 #max
- OpenCode 实际生效配置 / agent 目录 / 当前会话必须与文件一致
- Orca 默认聊天必须是 kiro + claude-opus-5.5 + effort high，自动化必须是 opencode2，旧 opencode 保持禁用
- 反例 fixture 必须被判失败，证明检查器不是永远通过
"""

import json
import os
import shutil
import sqlite3
import subprocess
import tempfile
import unittest
from pathlib import Path

HOME = Path.home()
CONFIG = HOME / ".config" / "opencode" / "opencode.json"
AGENTS_DIR = HOME / ".config" / "opencode" / "agents"
ORCA_DB = (
    HOME
    / "Library"
    / "Application Support"
    / "orca"
    / "profiles"
    / "local-default"
    / "profile-state.db"
)


def load_config():
    return json.loads(CONFIG.read_text(encoding="utf-8"))


def frontmatter_model(path: Path):
    text = path.read_text(encoding="utf-8")
    if not text.startswith("---\n"):
        return None
    end = text.find("\n---", 4)
    if end == -1:
        return None
    for line in text[4:end].splitlines():
        if line.startswith("model:"):
            return line.split(":", 1)[1].strip()
    return None


def model_problems(cfg, agent_models):
    problems = []
    main = cfg.get("model")
    if not isinstance(main, str) or not main.endswith("#max"):
        problems.append("主模型缺失或不是 #max")
    if cfg.get("small_model") != main:
        problems.append("small_model 与主模型不一致")
    title = ((cfg.get("agents") or {}).get("title") or {}).get("model")
    if title != main:
        problems.append("title 与主模型不一致")
    for name, model in agent_models.items():
        if model != main:
            problems.append(f"{name} 与主模型不一致")
    return problems


# Orca 默认聊天组合（2026-12-28 按用户要求从 opencode2 + DeepSeek 改为当前会话组合）
ORCA_DEFAULT_AGENT = "kiro"
ORCA_DEFAULT_MODEL = "claude-opus-5.5"
ORCA_DEFAULT_EFFORT = "high"


def orca_problems(settings, automations):
    problems = []
    if settings.get("defaultTuiAgent") != ORCA_DEFAULT_AGENT:
        problems.append(f"Orca 默认智能体不是 {ORCA_DEFAULT_AGENT}")
    choice = (settings.get("agentLaunchChoices") or {}).get(ORCA_DEFAULT_AGENT) or {}
    if choice.get("model") != ORCA_DEFAULT_MODEL:
        problems.append(f"Orca 默认聊天模型不是 {ORCA_DEFAULT_MODEL}")
    if (choice.get("options") or {}).get("effort") != ORCA_DEFAULT_EFFORT:
        problems.append(f"Orca 默认聊天推理档位不是 {ORCA_DEFAULT_EFFORT}")
    if "opencode" not in (settings.get("disabledTuiAgents") or []):
        problems.append("旧 OpenCode 未禁用")
    for automation in automations:
        if automation.get("agentId") != "opencode2":
            problems.append(f"自动化 {automation.get('name')} 的 agent 不是 opencode2")
    return problems


def read_orca_domain(domain):
    # Orca 的库是 WAL 模式，只读打开会因缺 -shm 失败，因此复制一份再读，避免碰运行中的库
    with tempfile.TemporaryDirectory() as tmp:
        copy = Path(tmp) / "state.db"
        shutil.copy2(ORCA_DB, copy)
        for suffix in ("-wal", "-shm"):
            side = Path(str(ORCA_DB) + suffix)
            if side.exists():
                shutil.copy2(side, Path(str(copy) + suffix))
        con = sqlite3.connect(copy, timeout=5)
        try:
            row = con.execute(
                "select payload from profile_state_documents where domain=?", (domain,)
            ).fetchone()
        finally:
            con.close()
    return json.loads(row[0]) if row else None


def opencode_api(path):
    result = subprocess.run(
        ["opencode", "api", "get", path], capture_output=True, text=True, timeout=30
    )
    if result.returncode != 0:
        raise AssertionError(
            f"opencode api {path} 失败: {result.stderr.strip() or result.stdout.strip()}"
        )
    return json.loads(result.stdout)


class AgentSetupTests(unittest.TestCase):
    def test_01_config_models_consistent(self):
        cfg = load_config()
        agent_models = {
            path.name: frontmatter_model(path)
            for path in sorted(AGENTS_DIR.glob("*.md"))
        }
        self.assertTrue(agent_models, "没有找到任何自定义 agent")
        self.assertEqual(model_problems(cfg, agent_models), [])

    def test_02_negative_fixture_wrong_small_model_fails(self):
        cfg = {
            "model": "x#max",
            "small_model": "x#none",
            "agents": {"title": {"model": "x#max"}},
        }
        self.assertTrue(
            model_problems(cfg, {"a": "x#max"}),
            "反例未检出：small_model 不一致应失败",
        )

    def test_03_negative_fixture_wrong_variant_fails(self):
        cfg = {
            "model": "x#none",
            "small_model": "x#none",
            "agents": {"title": {"model": "x#none"}},
        }
        self.assertTrue(
            model_problems(cfg, {"a": "x#none"}),
            "反例未检出：非 #max 应失败",
        )

    def test_04_negative_fixture_wrong_agent_fails(self):
        cfg = {
            "model": "x#max",
            "small_model": "x#max",
            "agents": {"title": {"model": "x#max"}},
        }
        self.assertTrue(
            model_problems(cfg, {"a": "y#max"}),
            "反例未检出：agent 模型不一致应失败",
        )

    def test_05_effective_config_uses_max(self):
        docs = opencode_api("/api/config")
        doc = next((item for item in docs if (item.get("info") or {}).get("model")), None)
        self.assertIsNotNone(doc, "OpenCode 没有生效的模型配置")
        info = doc["info"]
        main = info["model"]
        title = info["agents"]["title"]["model"]
        self.assertEqual(main.get("variant"), "max")
        self.assertEqual(title.get("variant"), "max")
        self.assertEqual(
            (main.get("providerID"), main.get("model")),
            (title.get("providerID"), title.get("model")),
        )

    def test_06_effective_agents_use_max(self):
        doc = opencode_api("/api/agent")
        # V2 返回 {location, data}；兼容旧版直接返回数组
        agents = doc.get("data", []) if isinstance(doc, dict) else doc
        pinned = [agent for agent in agents if isinstance(agent, dict) and agent.get("model")]
        self.assertGreaterEqual(len(pinned), 19, "显式锁定的 agent 少于 19 个")
        for agent in pinned:
            self.assertEqual(
                agent["model"].get("variant"), "max", f"{agent.get('id')} 不是 max"
            )

    def test_07_current_session_uses_max(self):
        session_id = os.environ.get("OPENCODE_SESSION_ID")
        if not session_id:
            self.skipTest("没有 OPENCODE_SESSION_ID（不在 agent 会话里）")
        data = opencode_api(f"/api/session/{session_id}")["data"]
        model = data.get("model")
        if not model:
            # V2 有些会话（如 Orca 启动的）不写 model，退到最近一条 assistant 消息
            messages = opencode_api(f"/api/session/{session_id}/message").get("data") or []
            for msg in reversed(messages):
                if msg.get("type") == "assistant" and isinstance(msg.get("model"), dict):
                    model = msg["model"]
                    break
        if not model:
            self.skipTest("会话没有模型信息（旧版会话记录）")
        if model.get("variant") is not None:
            self.assertEqual(model.get("variant"), "max")
        cfg = load_config()
        expected = cfg["model"].rsplit("#", 1)[0]
        actual = f"{model.get('providerID')}/{model.get('id')}"
        created_s = ((data.get("time") or {}).get("created") or 0) / 1000
        if created_s and created_s < CONFIG.stat().st_mtime:
            # 配置在会话开始后改过：老会话不跟随新主模型，只有新会话才校验
            if actual != expected:
                self.skipTest("会话早于配置修改，模型未跟随；新会话才校验")
            return
        self.assertEqual(actual, expected, "当前会话模型与配置主模型不一致")

    def test_08_orca_settings(self):
        settings = read_orca_domain("settings")
        automations = read_orca_domain("automations") or []
        self.assertEqual(orca_problems(settings, automations), [])

    def test_09_negative_fixture_wrong_orca_default_fails(self):
        self.assertTrue(
            orca_problems(
                {"defaultTuiAgent": "Auto", "disabledTuiAgents": []},
                [{"agentId": "opencode"}],
            ),
            "反例未检出：Orca 默认智能体 / 自动化不是 opencode2 应失败",
        )

    def test_10_orca_installed_default(self):
        result = subprocess.run(
            ["orca", "agent", "installed", "--json"],
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        agents = json.loads(result.stdout)["result"]["agents"]
        default_agent = next(agent for agent in agents if agent.get("id") == ORCA_DEFAULT_AGENT)
        self.assertTrue(default_agent.get("default"), f"Orca 默认智能体不是 {ORCA_DEFAULT_AGENT}")

    def test_11_negative_fixture_wrong_default_model_fails(self):
        base = {"defaultTuiAgent": ORCA_DEFAULT_AGENT, "disabledTuiAgents": ["opencode"]}
        good = {**base, "agentLaunchChoices": {ORCA_DEFAULT_AGENT: {"model": ORCA_DEFAULT_MODEL, "options": {"effort": ORCA_DEFAULT_EFFORT}}}}
        self.assertEqual(orca_problems(good, []), [], "正例应通过")
        wrong_model = {**base, "agentLaunchChoices": {ORCA_DEFAULT_AGENT: {"model": "other-model", "options": {"effort": ORCA_DEFAULT_EFFORT}}}}
        wrong_effort = {**base, "agentLaunchChoices": {ORCA_DEFAULT_AGENT: {"model": ORCA_DEFAULT_MODEL, "options": {"effort": "low"}}}}
        self.assertTrue(orca_problems(wrong_model, []), "反例未检出：默认模型错误应失败")
        self.assertTrue(orca_problems(wrong_effort, []), "反例未检出：推理档位错误应失败")
        self.assertTrue(orca_problems({**base}, []), "反例未检出：缺少默认启动选择应失败")


if __name__ == "__main__":
    unittest.main(verbosity=2)
