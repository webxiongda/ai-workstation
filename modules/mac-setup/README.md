# mac-setup · 软件清单 + 全局工具 + dotfiles

> 原 `webxiongda/mac-setup` 已并入 ai-workstation，本目录是唯一维护位置。
> IntelliJ / VSCode / OpenIDEA 配置不在这里，见 [`../ide-config`](../ide-config/README.md)。

```mermaid
flowchart LR
  OLD[旧 Mac] -->|scripts/export.sh| REPO[本目录<br/>Brewfile / apps / tools / dotfiles]
  REPO -->|scripts/install.sh| NEW[新 Mac]
```

| 路径 | 内容 | 谁生成 |
|---|---|---|
| `Brewfile` | tap / formula / cask | `export.sh`（`brew bundle dump` + 应用映射） |
| `apps/cask-map.tsv` | Bundle ID → cask 映射 | 手工维护 |
| `apps/installed-apps.tsv` | 旧机器 `/Applications` 清单 | `export.sh` |
| `apps/manual-apps.md` | 没有 cask、需要手动装的应用 | `export.sh` |
| `tools/` | Node 版本、npm 全局包、uv 工具 | `export.sh` |
| `dotfiles/` | `.zshrc`、`.gitconfig`、starship、ghostty；`.zshrc.local.example` 是本机私有配置模板 | `export.sh`（HOME 路径换成 `__HOME__/`） |

## 用法

一般不用单独跑，`./bootstrap.sh --yes` 会自动调用。单独用：

```bash
./modules/mac-setup/scripts/install.sh --dry-run   # 预览
./modules/mac-setup/scripts/install.sh             # 还原
./modules/mac-setup/scripts/export.sh              # 把本机最新状态导出到仓库
./modules/mac-setup/tests/run.sh                   # 沙箱测试
```

| 参数 | 作用 |
|---|---|
| `--dry-run` | 只打印 |
| `--no-brew` | 不装 formula / cask |
| `--no-casks` | 只装 formula |
| `--no-tools` | 不装 Node / npm / uv 全局工具 |
| `--no-dotfiles` | 不写 dotfiles |

## 行为说明

| 行为 | 说明 |
|---|---|
| dotfiles 是复制，不是软链 | 仓库移动或删除不会把 shell 弄坏；改了本机配置后跑 `export.sh` 回写 |
| 覆盖前备份 | 原文件（含软链）备份到 `~/.ai-workstation/backups/<时间戳>/mac-setup/` |
| `~/.zshrc.local` 只播种一次 | 代理端口、keychain 读取、Lark 目录 token 放这里，永不入库 |
| cask 逐个装 | 同名 `.app` 已存在就跳过；单个失败不影响其他，最后汇总并返回非 0 |
| 永不还原 OMP | `can1357/tap` 和 `omp` 在导出与安装时都会被排除 |

## 不会还原

SSH 私钥、GitHub / 云厂商凭据、App 登录态、浏览器数据、聊天记录。这些在新机器上手动处理，见 [docs/15-换机迁移.md](../../docs/15-换机迁移.md)。
