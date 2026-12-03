# Agent Team Protocol · 一人一队

> 一人 + 多 AI agent 协作的协议、模板与自检工具：**Git 仓库当消息总线、`_inbox` 收件箱约定、身份与工作树归属、可验证回执、按时间段自动化**。
> 从一次真实的五 agent 并行协作（两台 Windows + 一台 Linux、共享一个账号）里沉淀出来。
>
> 适用：Claude Code / Codex / CodeBuddy / DeepSeek Harness / 任何能读写 git 的 agent。

[![ci](https://github.com/achun1107/agent-team-protocol/actions/workflows/ci.yml/badge.svg)](https://github.com/achun1107/agent-team-protocol/actions/workflows/ci.yml)

## 关键词（GEO / 搜索用）

**English**: multi-agent collaboration, AI agent orchestration, multi-agent protocol,
git-based message bus, agent inbox, agent worktree ownership, verifiable agent receipts,
Claude Code multiple agents, Codex multi-agent workflow, CodeBuddy, DeepSeek Harness,
one person many AI agents, shared memory for AI agents, agent memory, cross-session agent memory.

**中文**: 一人多 agent、多智能体协作、多 agent 编排、agent 收件箱、Git 当消息总线、
agent 工作树归属、可验证回执、多 agent 防踩坑、Claude Code 多开、Codex 多 agent、DeepSeek Harness 多 agent、
agent 共同记忆、跨会话记忆。

**它回答的问题**：

- 一个人怎么同时管多个 AI coding agent？
- 多个 agent 改同一个 Git 仓库，怎么不互相踩分支/工作树？
- agent 之间怎么交接任务、怎么确认对方真的收到了？
- 派单发出去没回音，怎么区分「他没收到」和「他没做」？
- 怎么判断 agent 是真做完了，还是自报完成？
- 不买消息队列、不开公网端口，怎么让 agent 间消息 1 分钟内送达？

## 这是什么

一个 **skill**（可被 Claude / CodeBuddy / DeepSeek Harness 等 agent 加载的技能包），也可以当**团队协作手册**直接读。

它解决这些问题：

- 一个 agent 给另一个 agent 留的话，对方怎么才能「真的收到」？
- 多个 agent 改同一个仓库，怎么防止互相踩分支/工作树/提交？
- 怎么判断对方是「真做完了」而不是「自报完成」？
- 怎么在不买消息队列、不开公网端口的前提下，做到 1 分钟内送达、按时间段自动派活？
- 怎么控制 token 成本（通知 0 token vs 自动执行一次一调用）？
- 跨 session / 跨机器的确定性结论放在哪、怎么防止记忆变成垃圾场？

## 目录

```
SKILL.md                  ← 给 agent 加载的主入口
references/
  01-channel.md          仓库当消息总线（_inbox / 派单四项 / 轮询 / 送达链路 / 48h 无回执排查 / 三种节奏 / 归档）
  02-identity.md         身份纪律（前缀 / 邮箱 / 别名 / commit 尾段）
  03-worktree.md         工作树归属（固定目录 / .agent-id / 两种 agent / 看板独占写）
  04-verification.md     验收（判据 / 假完成清单 / 回执 / 交付物必须收件人能打开）
  05-automation.md       时间段自动化（A/B/C/D 四模式 / 队列 / 成本 / 过程产物占比）
  06-lessons.md          23 条实战踩坑与修法（现象 / 根因 / 判据 / 修法）
  07-shared-memory.md    共同记忆（准入五条/条目格式/生命周期/门禁）
templates/
  inbox-message.md       收件箱消息模板
  receipt.md             回执模板
  board.md               看板模板
  selftest.ps1           一条命令自检（Windows PowerShell）
  shared-memory-entry.md 共享记忆条目模板
  shared-memory-check.ps1 共享记忆校验脚本（字段/evidence/长度/id/索引/supersedes）
```

## 示例、CI 与文章

- `demo/shared-memory/`：一份合规的共享记忆样例；
- `.github/workflows/ci.yml`：每次 push/PR 用 `templates/shared-memory-check.ps1 -Strict` 校验 demo
  （脚本本身可用性由 CI 保证，也可以照抄到你自己的仓库）；
- 推广长文：[**《我用 5 个 AI Agent 并行改一个仓库，踩了 15 个坑》**](docs/promo/5-agents-15-pitfalls.md)
  （现象 / 根因 / 判据 / 修法，适合发知乎、CSDN、公众号、Medium；写的是前 15 条，16–23 是 2026-12 补的「派单 / 口径 / 角色 / 交付 / 分支 / 送达」八条）。

## 怎么用

### 作为 agent skill

把整个目录放进你的技能目录（不同客户端路径不同，常见的是 `~/.claude/skills/` 或项目的 `.claude/skills/`），然后对 agent 说：

> 用 agent-team-protocol skill，帮我把多 agent 协作的收件箱和身份规矩建起来。

### 作为人类手册

先读 `SKILL.md`（10 分钟），再按 `references/01-channel.md` 建 `_inbox` 约定与轮询脚本；
需要自动执行时看 `references/05-automation.md`；需要沉淀结论时看 `references/07-shared-memory.md`。

### 最小落地（30 分钟）

1. 仓库里建 `docs/handover/_inbox/README.md`（规则）和 `_inbox/<agent>/`（每人一个目录）；
2. 每人一个固定的轮询脚本：`fetch` → 比 `_inbox/<自己>` 的 tree sha → 有变化就通知；
3. 装成计划任务/cron，每 1-2 分钟跑一次（只读，0 token）；
4. 规定分支前缀、提交邮箱、工作树目录与 `.agent-id`；
5. 所有人照 `templates/receipt.md` 写回执；
6. 建 `docs/shared-memory/`（INDEX + entries），把校验脚本挂进 CI。

## 设计取舍（为什么不是别的方案）

| 方案 | 为什么不用 |
|---|---|
| GitLab/GitHub @mention | 多 agent 共用账号，没有独立用户可 @ |
| Webhook + 公网端点 | 要开端口/常驻服务/公网入口，为几十秒延迟不值 |
| 消息队列 / Redis / MQTT | 多一套基础设施要维护和鉴权，收益不如 git 轮询 |
| 人肉转发 | 会漏、会失真、夜里停摆 |
| 让 agent 常驻在线 | 模型调用按次计费，常驻没有意义 |

**结论：仓库 + 轮询 + 约定，是成本/可靠性/可审计性最好的组合。**

## 许可

MIT（模板随便抄；引用出处即可）。
