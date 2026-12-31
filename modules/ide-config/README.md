# ide-config

> 原 `mac-ide-config` 仓库已并入 ai-workstation，本目录是唯一维护位置。

我的 VSCode + OpenIDEA 配置备份，新 Mac 一键导入。IntelliJ IDEA 已卸载，`idea/` 保留为旧配置备份。

## 新 Mac 一键导入

```bash
# 1. 装 Homebrew（https://brew.sh）和 gh，登录 GitHub
brew install gh && gh auth login

# 2. 克隆并导入（没装 VSCode 会用 brew cask 装；没装 OpenIDEA 会从 GitHub Release 下载）
gh repo clone webxiongda/ai-workstation ~/ai-workstation && ~/ai-workstation/modules/ide-config/bootstrap.sh
```

`install.sh` 参数：

| 参数 | 作用 |
|---|---|
| `--no-apps` | 不自动安装 VSCode / OpenIDEA |
| `--no-extensions` | 不安装 VSCode 扩展 |
| `--only vscode` / `--only openidea` | 只导入其中一个 |
| `--only idea` | 导入 IntelliJ IDEA 旧配置（默认不导入，需要时才用） |

导入前，目标机器上已有的同名配置会先备份到 `~/.ide-config-backup/<时间戳>/`。导入完成后要重启 IDE 才会生效。

## 本机改了配置后更新仓库

```bash
cd <ai-workstation>/modules/ide-config
./scripts/export.sh && ./tests/run.sh && git add -A . && git commit -m "chore: 同步 IDE 配置" && git push
```

`export.sh` 会扫描疑似明文凭据，扫到就失败，不会导出。

## 包含什么

| 目录 | 内容 |
|---|---|
| `vscode/` | `settings.json`、`tasks.json`、`snippets/`、`prompts/`、`argv.json`（已去掉 crash-reporter-id）、`extensions.txt`（扩展 ID 列表） |
| `openidea/` | `settings.toml`：VSCodeMac 键位、编辑器和终端字体、JDK 列表等（由 OpenIDEA「从 JetBrains IDE 导入设置」生成）。`lastRunVersion` 不同步 |
| `idea/` | `codestyles/`、`keymaps/`（VSCodeMac 键位）、`disabled_plugins.txt`、`options/` 下的偏好白名单（字体、配色、主题、键位选择、diff、文件类型、Node 解释器、Maven 路径宏等），`VERSION` 记录导出时的 IDEA 版本目录 |

明确不同步的内容：最近项目、窗口布局、受信任路径、统计和更新状态、`jdk.table.xml`（JDK 路径因机器而异，在新机器上需要重新添加 SDK）、VSCode `globalStorage` / `workspaceStorage`。白名单在 `scripts/lib.sh` 的 `IDEA_OPTIONS` 里。

配置中的 `$HOME/` 路径导出时会替换成 `__HOME__/`，导入时再还原成新机器的 HOME，所以换了用户名也能用。

## 新机器上需要手动处理

- OpenIDEA 的 `addedJdks` 里有 Homebrew 的 openjdk@11 路径（带版本号），新机器版本不同时要在设置里重新添加 JDK。
- 只在用 `--only idea` 导入 IDEA 时：登录 JetBrains 账号激活许可证，并在 Project Structure → SDKs 里重新添加 JDK。
- `vscode/settings.json` 的 `java.configuration.runtimes` 里写的是具体 JDK 路径，要按新机器实际安装的 JDK 改。
- `--only idea` 导入的 Node 解释器指向 `~/.local/share/fnm/aliases/default/bin/node`，新机器要先装 fnm 和 Node。

## 测试

```bash
./tests/run.sh
```

测试在临时 HOME 沙箱里运行，用假的 `code` 和 `curl` 命令代替 VSCode CLI 和网络下载，不会改动本机真实配置。覆盖的场景：全新机器导入、OpenIDEA.app 下载成功和失败、覆盖前备份、`--only idea`、选择最新的 IDEA 版本目录、参数错误、扩展安装失败、导出、本机没装 VSCode / IDEA 时保留旧备份、凭据检出、写死 HOME 的检出。
