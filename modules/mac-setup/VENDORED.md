# 内置模块说明

- 来源：本机 `~/mac-setup`（原 `webxiongda/mac-setup`，远端已不存在），最后提交 `7537a18`（2026-12-06）
- 现状：本目录是唯一维护位置，可以直接改；改后跑 `tests/run.sh`
- 与原仓库的差异：
  - dotfiles 从「软链到仓库」改为「复制 + HOME 路径模板化」，仓库移动不再影响 shell；
  - IntelliJ 部分删除（IDE 配置统一由 `modules/ide-config` 负责）；
  - 导出 / 安装都排除已卸载的 `omp`；
  - cask 改为逐个安装，同名 `.app` 已存在时跳过；
  - 新增沙箱测试 `tests/run.sh`。
