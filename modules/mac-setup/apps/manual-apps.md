# 无法用 Homebrew 还原的应用

由 `scripts/export.sh` 生成。这些应用来自官网 / App Store / 自带安装器，没有映射到 cask。
新机器按此表手动安装；找到 cask 后把 `Bundle ID<TAB>cask` 补进 `apps/cask-map.tsv`。

| 应用 | 版本 | Bundle ID |
|---|---|---|
| Mole | 1.26.0 | `com.tw93.MoleApp` |
| capcap | 1.7.23 | `cn.skyrin.capcap` |
| 汽水音乐 | 3.9.0 | `com.soda.music` |
| Claude Code URL Handler | - | `com.anthropic.claude-code-url-handler` |

由 ai-workstation 其他层自动安装（不用手动装）：Magpie / Cua Driver / ego lite（ai-agent-stack `--full`）、OpenIDEA（ide-config）。
