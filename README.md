# Agent Skills

自建、可版本化、可跨机器同步的 Harness Agent 技能集合。

## 子 Agent

| Agent | 仓库 | 职责 |
|---|---|---|
| Harness Model Router | [OYangXiao/harness-model-router](https://github.com/OYangXiao/harness-model-router) | 探测、去重、按任务路由本机模型 |
| Product Discovery | [OYangXiao/product-discovery](https://github.com/OYangXiao/product-discovery) | 战略、调研、复盘、优化与真人验证 |

## 为什么不依赖修改时间

Git 主要记录**提交时间**，不保证保留源文件的 mtime；GitHub ZIP 也可能重新设置文件时间。因此，**修改时间不能可靠判断是否需要升级**。

每个 Agent 使用 `version.json` 中的：

```
version         语义化版本，每次正式修改递增
contentSha256   全部有效文件的确定性内容哈希
releasedAt      发布时间，仅作信息展示
```

版本相同且内容哈希相同 → 无需更新；否则可安装/覆盖本地副本。

## 安装与检查

```bash
# 安装到用户级 Agent 目录
./sync-agents.sh install-github OYangXiao/harness-model-router \
  --target ~/.harness-agents/skills/harness-model-router

# 定期检查升级（可手工或交给系统定时器）
./sync-agents.sh check-github OYangXiao/product-discovery \
  --target ~/.harness-agents/skills/product-discovery
```

**不建议 Agent 自动升级并立即生效**：版本更新需要可审计，重要规则变化应先审阅再安装。

## 发布新版本

```bash
./release-agent.sh /path/to/agent --version 0.2.0
```

该命令更新 `version`、`releasedAt` 和 `contentSha256`；随后提交到对应仓库。

## 依赖

同步与发布只需要 **gh（已登录）+ git + Bash**，不需要 Python。
