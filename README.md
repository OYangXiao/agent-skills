# Agent Skills

> 一句话：把散落在多个仓库里的 Harness Agent 规则，变成**可版本化、可校验、可跨机器同步**的集合。
> 换一台电脑，装这套工具 + 几条命令就能复原全部 Agent 能力。

本仓库是**安装器与发布器**，本身不含任何 Agent 规则正文。规则在各子仓库里。

---

## 这个仓库解决什么

个人 Agent 规则天然会散开：模型路由一个仓库、产品调研一个仓库、业务工程又一个仓库。
散开本身没问题，问题是**换机器时怎么复原**：

- 逐个 clone → 忘记哪个版本、漏装某个、不知道装在哪
- 有个 README 写着"同步即可" → 命令是错的，照抄跑不通
- 装完不确定是不是最新 → 靠文件修改时间猜，而 Git 不保留 mtime

本仓库给三样东西：**统一的安装位置**、**内容哈希校验**、**发布流程**。

---

## 快速开始

```bash
# 1. 装同步器本身（只需一次）
gh repo clone OYangXiao/agent-skills ~/.harness-agents/agent-skills
chmod +x ~/.harness-agents/agent-skills/*.sh

# 2. 装各 Agent 规则
~/.harness-agents/agent-skills/sync-agents.sh install OYangXiao/harness-model-router
~/.harness-agents/agent-skills/sync-agents.sh install OYangXiao/product-discovery

# 3. 检查是否需要升级
~/.harness-agents/agent-skills/sync-agents.sh check OYangXiao/harness-model-router
```

安装位置固定：`~/.harness-agents/skills/<repo-name>/`

> **注意命令名**：是 `install` 和 `check`，不是 `install-github` / `check-github`。
> 早期文档写过带 `-github` 后缀的形式，脚本从未支持。

---

## 完整用法

### 安装 / 覆盖

```bash
sync-agents.sh install <owner/repo> [--ref main] [--target PATH]
```

- `--ref` 指定分支或 tag，默认 `main`
- `--target` 指定安装目录，默认 `~/.harness-agents/skills/<repo-name>`
- 已安装旧版本会先备份到 `<target>.backup` 再覆盖

### 检查升级

```bash
sync-agents.sh check <owner/repo> [--ref main] [--target PATH]
```

比较**版本号**与**内容哈希**，都不变则报告已是最新。

### 计算本地指纹

```bash
sync-agents.sh fingerprint <agent-directory>
```

输出该目录的确定性内容哈希，用于校验本地副本是否被改过。

### 发布新版本

```bash
release-agent.sh <agent-directory> <major.minor.patch>
```

依次：校验版本格式 → 递增 → **重算 contentSha256** → 更新 releasedAt。

> **顺序很重要。** 脚本先改文件、再算哈希、最后写回 version.json。
> 如果你在发布**之后**又改了任何内容文件，必须重跑一次——否则哈希就对不上了。
> 曾经因为漏了这一步，导致新机器因校验失败装不上（见「故障排查」）。

---

## 为什么不依赖修改时间

Git 只记录**提交时间**，不保证保留源文件 mtime；GitHub ZIP 下载也可能重设文件时间。
所以 mtime 不能用来判断是否需要升级。

每个 Agent 用 `version.json` 三个字段做判据：

```json
{
  "id": "harness-model-router",
  "version": "0.4.7",
  "contentSha256": "5b46ff6a554c95b3...",
  "releasedAt": "2026-12-01T16:25:00Z"
}
```

| 字段 | 含义 |
|---|---|
| `version` | 语义化版本，每次正式修改递增 |
| `contentSha256` | 全部有效文件的确定性哈希（排除 `.git/`、`__pycache__/`、`version.json` 自身） |
| `releasedAt` | 发布时间，**仅作信息展示**，不参与判断 |

**版本相同且哈希相同 → 无需更新。**

---

## 子 Agent 清单

| Agent | 仓库 | 职责 |
|---|---|---|
| Harness Model Router | [OYangXiao/harness-model-router](https://github.com/OYangXiao/harness-model-router) | 探测、去重、按任务路由本机模型；多 Agent 调度与防 Token 爆炸 |
| Product Discovery | [OYangXiao/product-discovery](https://github.com/OYangXiao/product-discovery) | 战略、调研、复盘、优化与真人验证 |

另有不属于本体系、但常一起出现的仓库：

| 仓库 | 职责 |
|---|---|
| [dsh-im-per-chat](https://github.com/OYangXiao/dsh-im-per-chat) | DSH 飞书 IM 每群独立会话插件 |
| [ashare-agent-kit](https://github.com/OYangXiao/ashare-agent-kit) | A 股投顾 Agent 工程 |

---

## 故障排查

### `Remote content hash mismatch; aborting.`

**原因**：仓库里 `version.json` 声明的 `contentSha256` 与当前内容不符。
通常是发布后内容又被改动，但没重跑 `release-agent.sh`。

**处理**：在仓库里重跑发布脚本，或临时用它计算正确哈希：

```bash
source agent-hash.sh && fingerprint_agent /path/to/agent-repo
```

然后把结果写回 `version.json` 的 `contentSha256` 并提交。

**不要**为了装上去而绕过校验——校验存在的意义就是拦住"内容与声明的版本不一致"。

### `gh is required`

```bash
gh auth login
```

### 装完 Agent 读不到规则

安装目录是 `~/.harness-agents/skills/`，但 Harness 实际扫描的 skill 目录未必是这里。
检查 Harness 的 skill 配置（DSH 里是 `skill-filesystem` 的 `customSkillDirs`）。

---

## 设计取舍

**为什么不建议 Agent 自动升级并立即生效？**

规则变化会影响所有后续会话的行为。自动升级意味着某天早上你的 Agent 悄悄换了一套判据，
而没人审阅过。所以本工具只**安装**和**检查**，是否升级由人决定。

**为什么哈希要排除 version.json 自身？**

否则无法自洽：改了 version.json 就改变哈希，改变哈希又要改 version.json，无限循环。

---

## 依赖

**gh（已登录）+ git + Bash**。不需要 Python、Node 或任何包管理器。
