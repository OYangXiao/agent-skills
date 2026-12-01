# BOOTSTRAP · 新机器接入

> **怎么用这份文档**：在一台新电脑上装好 DSH 后，把下面「粘贴区」到下一个空行之间的全部内容
> 复制给新会话。它会自己完成探测、下载、安装和验收。
>
> 不要只复制一部分。验收章节会真的运行检测，不通过就报错——不会假装成功。

---

## 粘贴区开始

你正在一台新的 macOS 电脑上，任务是复原我的 Agent 环境。请**按顺序**执行，
每一步都要真实检测通过才能继续。失败就停下来报告，**不要跳过、不要谎报成功**。

### 第 0 步：环境自检

逐项确认，缺什么告诉我：

```bash
node --version        # 需要 >= 24
dsh --version         # 需要 >= 0.2.3-alpha.3
gh auth status        # 必须已登录
git --version
python3 --version     # skill 的探测脚本需要
ls ~/Github           # 不存在就 mkdir -p
```

`gh` 未登录时停下来，让我先执行 `gh auth login`。没有它后续全部无法进行。

### 第 1 步：克隆仓库

```bash
mkdir -p ~/Github && cd ~/Github
gh repo clone OYangXiao/agent-skills
gh repo clone OYangXiao/harness-model-router
gh repo clone OYangXiao/product-discovery
gh repo clone OYangXiao/dsh-im-per-chat
gh repo clone OYangXiao/ashare-agent-kit
```

### 第 2 步：安装同步器与 Agent 规则

```bash
mkdir -p ~/.harness-agents
cp -R ~/Github/agent-skills ~/.harness-agents/agent-skills
chmod +x ~/.harness-agents/agent-skills/*.sh

~/.harness-agents/agent-skills/sync-agents.sh install OYangXiao/harness-model-router
~/.harness-agents/agent-skills/sync-agents.sh install OYangXiao/product-discovery
```

**验收**：两条命令都必须输出 `Installed <name> <version> → ...`。
如果出现 `Remote content hash mismatch`，停下来把原文告诉我，**不要绕过校验**。

### 第 3 步：生成模型档案

```bash
python3 ~/.harness-agents/skills/harness-model-router/scripts/probe-harness.py --write
```

**验收**：`~/.harness-agents/registry.json` 存在，且 `harnesses` 数组非空。

这一步只探测目录与登录状态，**不发起任何模型推理，不消耗配额**。

### 第 4 步：安装飞书 IM 能力（两个都装，顺序不能反）

这一条最容易搞错，务必按顺序：

**先装官方 IM bundle**（提供 `im` 服务与飞书适配器）：

```bash
dsh plugin --profile web add @deepseek-ai/dsh-im-bundle
```

**再装每群独立会话插件**（它 `inject: ['im']`，没有上一步就不会激活）。
这个插件**用绝对路径加载**，不复制副本，保证一台机器只有一份：

```yaml
# 追加到 ~/.dsh/profiles/web/cordis.patch.yml
# 注意必须用 insert: 形式。直接写 - id: 会报 name mismatch，因为
# loader 要求覆盖已有 id 时保持原包名，只有 insert 才接受换成路径。
- insert:
    - id: im-per-chat
      name: /Users/<你的用户名>/Github/dsh-im-per-chat/index.js
      config:
        chats: group
        addressedOnly: true
        owner: conversation
        composition:
          agentPreset: standard
          provider: ''
          model: ''
          cwd: ''
          output: none
          delivery: steer
        rules:
          enabled: true
          file: ~/.dsh/im-rules.md
          order: 82
          name: im:per-chat-rules
        newchat:
          enabled: true
          defaultDirectory: /Users/<你的用户名>/Github/ashare-agent-kit
        groups:
          enabled: false
          nameTemplate: 'DSH · {title}'
          users: []
          type: private
          chatMode: group
```

把两处 `<你的用户名>` 换成实际值（`whoami`）。

**为什么要绝对路径**：写成包名就得把它装进 profile 的 `node_modules`，
那是第二份副本——改了源码不会生效，还要重新装。绝对路径直接指向仓库，
改了立刻在所有 Harness 里一致。

### 第 5 步：配置飞书应用凭据

在 `~/.dsh/profiles/web/cordis.patch.yml` 里补（值找我要，不要自己编）：

```yaml
- id: im-feishu
  name: '@deepseek-ai/cordis-plugin-im-adapter-lark'
  config:
    platform: feishu
    appId: cli_xxx
    appSecret: xxx
    cardStreaming: true
    callbacks: true
```

再配置接纳规则（只允许我的飞书账号驱动 agent）：

```yaml
- id: im
  name: '@deepseek-ai/dsh-im'
  config:
    sources:
      - id: operator
        bot: lark:cli_xxx
        users:
          - ou_xxx
        writable: true
        store: all
```

### 第 6 步：写 IM 规则文件

`~/.dsh/im-rules.md` 是注入到每个 IM 会话的行为规则。内容找我要，
或者告诉我「用默认规则」，我按汇报节奏、发图方式、一群一任务这三类来写。

### 第 7 步：验收

逐条执行并报告结果，**每条都要真实输出**：

```bash
# 7.1 两个 skill 已装且版本正确
ls ~/.harness-agents/skills/
~/.harness-agents/agent-skills/sync-agents.sh check OYangXiao/harness-model-router

# 7.2 模型档案可用
python3 -c "import json;d=json.load(open('$HOME/.harness-agents/registry.json'));print('harnesses:',len(d['harnesses']),'models:',len(d['models']))"

# 7.3 DSH 配置能合成（不启动，只校验）
dsh --profile web --dump-config | grep -c "im-per-chat"

# 7.4 插件模块能被加载
node --input-type=module -e "
const m = await import('$HOME/Github/dsh-im-per-chat/index.js')
console.log('name:', m.name, '| inject:', JSON.stringify(m.inject))
"

# 7.5 IM 插件自带的测试
cd ~/Github/dsh-im-per-chat && pnpm install && pnpm test
```

期望：7.1 两个目录都在；7.2 数字大于 0；7.3 至少 1；7.4 输出 `inject: ["im"]`；7.5 全部通过。

### 第 8 步：报告

把每步的真实输出汇总给我：

```
环境：node / dsh / gh / python3 版本
仓库：5 个是否都 clone 成功
skill：版本号
模型档案：harnesses / models 数量
IM：dump-config 里 im-per-chat 出现次数
测试：通过 / 总数
失败项：逐条列出原因
```

任何一项失败，说清是什么、卡在哪一步，不要用「应该可以」搪塞。

## 粘贴区结束

---

## 这份文档为什么存在

换一台机器，最容易出的不是技术问题，而是**顺序与来源问题**：

| 常见错误 | 后果 | 本文怎么防 |
|---|---|---|
| 先装 `dsh-im-per-chat` | 它 `inject: ['im']`，没有 im 服务就不激活，以为装坏了 | 第 4 步强制先装 bundle |
| 用 `npm install` 装插件 | 产生第二份副本，改源码不生效 | 改用绝对路径直接指向仓库 |
| 直接 `git clone` skill | 跳过哈希校验，可能拿到与声明版本不一致的内容 | 第 2 步强制走 `sync-agents.sh` |
| 照抄旧文档的 `install-github` | 命令不存在，直接 usage 报错 | 已在 agent-skills README 修正 |
| 用文件时间判断升级 | Git 不保留 mtime，判断必然错 | 一律比 `version.json` 的版本 + 哈希 |

## 仓库清单

| 仓库 | 作用 | 必需 |
|---|---|---|
| [agent-skills](https://github.com/OYangXiao/agent-skills) | 同步器与发布工具 | ✅ |
| [harness-model-router](https://github.com/OYangXiao/harness-model-router) | 模型探测、路由、多 Agent 调度、防 Token 爆炸 | ✅ |
| [product-discovery](https://github.com/OYangXiao/product-discovery) | 产品调研方法论 | 建议 |
| [dsh-im-per-chat](https://github.com/OYangXiao/dsh-im-per-chat) | 飞书每群独立会话 | 需要飞书时 |
| [ashare-agent-kit](https://github.com/OYangXiao/ashare-agent-kit) | A 股投顾业务工程 | 按需 |

## 更新已有机器

不用重跑全文，只同步 skill：

```bash
~/.harness-agents/agent-skills/sync-agents.sh check OYangXiao/harness-model-router
~/.harness-agents/agent-skills/sync-agents.sh install OYangXiao/harness-model-router
```

插件仓库更新后无需重装——profile 里的绝对路径直接指向仓库文件，
改动在下一次 profile 重组或重启后生效。
