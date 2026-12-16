---
name: git-commit-push
description: 一键提交并推送当前仓库的改动。自动分析 diff、生成中文 Conventional Commits 提交信息、git add、commit、push 到当前分支上游。当用户说"提交代码""提交推送""推一下""commit and push""/git-commit-push"时使用。
---

# git-commit-push

把当前仓库的改动一键提交并推送，中途不打断用户。

## 执行流程

按顺序执行，全部用 Bash 工具。不要跳过任何一步。

### 1. 看清现状

并行执行：

```bash
git status --porcelain=v1
git diff HEAD
git log --oneline -10
git rev-parse --abbrev-ref HEAD
git rev-parse --abbrev-ref --symbolic-full-name @{u}
```

- 最后一条在**没有上游分支**时会报错，属正常，按第 4 步处理。
- 如果 `git status` 显示**没有任何改动**（工作区和暂存区都干净、也没有未跟踪文件），直接告诉用户"没有需要提交的改动"，**结束，不要提交空提交**。

### 2. 生成提交信息

严格遵循全局 `~/.omp/agent/AGENTS.md` 里的提交规范：

- 格式 `<type>: <中文描述>`，type 从 `feat` / `fix` / `docs` / `refactor` / `chore` / `ui` 里选最贴切的一个。
- 描述用中文，一句话说清改了什么，**不加句号**。
- 改动涉及多个文件或不止一件事时加正文，用 `-` 列点，每点一行。
- 参考 `git log` 的历史语气，保持一致（该仓库历史示例：`feat: docs/添加使用操作文档`、`chore: 移除 Fish 配置并加强 Zsh 配置`）。

参考 `git diff HEAD` 的实际内容写，**不要凭文件名猜**。

### 3. 提交

```bash
git add -A
git commit -m "<标题>" -m "<正文，可省略>"
```

- 一律用 `git add -A`，把已跟踪改动和新增文件都带上。
- **不要加 `Co-Authored-By` 之类的尾注**。
- **绝对不要用 `--no-verify`**。如果 pre-commit hook 失败，停下来把完整报错贴给用户，让用户决定怎么处理。
- 先用 heredoc 或 `-m` 传多行信息，别用交互式编辑器（`-i`、裸 `git commit` 都会卡住）。

### 4. 推送

```bash
git push                    # 有上游时
git push -u origin <分支名>  # 没有上游时（第 1 步报错的那种情况）
```

- **禁止 `--force` / `--force-with-lease`**。如果推送被拒（远端有新提交），停下来告诉用户，让用户决定是 pull 还是 rebase。
- 推送失败时如实报告错误原文，不要重试第二次就当作成功。

### 5. 汇报

用一两句话说明结果：提交信息是什么、推到了哪个分支。例如：

> 已提交并推送到 `origin/main`：`feat: 添加全局开发规范`

失败了就直接说失败在哪一步、报错是什么。

## 边界情况

| 情况 | 处理 |
| --- | --- |
| 没有改动 | 说明后结束，不提交空提交 |
| 在 `main` 分支上 | 正常提交推送（本仓库工作流就是直接在 main 上提交） |
| 处于 rebase / merge 中途 | 停下来告诉用户，让用户先处理完 |
| 有冲突标记的文件 | 停下来指出是哪些文件 |
| pre-commit hook 失败 | 贴完整报错，不绕过 |
| 推送被拒 | 贴报错，不 force push |
