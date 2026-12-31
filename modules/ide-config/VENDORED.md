# 内置模块说明

- 来源：原私有仓库 `webxiongda/mac-ide-config`，快照 `04c68bf`（2026-12-31）
- 现状：原仓库已删除，本目录是唯一维护位置，可以直接改
- 公开前检查：gitleaks 只命中 `tests/run.sh` 里反例用的假凭据（已加 `gitleaks:allow`）；配置里的本机 HOME 路径已替换为 `__HOME__/`

与原仓库相比只改了三处：`bootstrap.sh` 的 clone 地址、`README.md` 的命令、`tests/run.sh` 的 gitleaks 注释。
