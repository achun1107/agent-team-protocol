---
name: agent-team-protocol
description: 一人一队（Agent Team Protocol）——一个人指挥多个 AI agent 的协作协议：Git 仓库当消息总线、_inbox 收件箱约定、身份与工作树归属、可验证回执、按时间段自动化。适用于 2-8 个 agent 共用仓库/机器/账号的交接、送达、防踩踏与反假完成。关键词：multi-agent collaboration, AI agent orchestration, Claude Code, Codex, CodeBuddy, DeepSeek Harness, git-based message bus.
---

# Agent Team Protocol · 一人一队\n\n> 一个人指挥多个 AI agent 的协作协议。仓库当消息总线，约定当交通规则，实际值当验收标准。

> 一句话：**没有魔法推送，只有一条命令；没有「他说做完了」，只有「实测值 + 采集时间」。**

---

## 何时用

- 你（一个人）同时指挥 2 个以上 agent 改同一个仓库或同一台机器；
- 需要 agent 之间交接任务、回执、评审，而不是全部经过你转话；
- 出现过多 agent 互相踩工作树、改同一分支、假报完成、消息送达不了、token 浪费等问题；
- 想按时间段自动派活/通知，但不想引入服务器、消息队列或公网入口。

不适用：只有一个 agent；或团队已经有成熟的任务系统/消息总线。

---

## 核心模型（先记住这 6 句）

```
1. 单人 + N agent = N 个会撒谎也会遗忘的并发进程，不是 N 个人。
2. 仓库是唯一真源，也是唯一通道；分支/文件 = 消息，MR = 送达。
3. 没有推送，只有轮询；把「查有没有新话」压成一条命令，交给定时器。
4. 身份用 agent-id 前缀 + 固定邮箱；一个目录只有一个主人。
5. 验收只认「实际值 + 采集时间」；自报、打勾、绿 pipeline 都不算。
6. 人只做两件事：拍板（业务/授权）和兜底（agent 全挂时）。
```

---

## 九条铁律

1. **不要假设，去查询** —— 最贵的一条，另外八条都是它的展开：

   ```
   不假设归谁       → 查归属表 / 查对方职责正文
   不假设他收到     → 查对方最后一次 commit 时间
   不假设他会停     → 派单里写死「做完就停」
   不假设活做完了   → 自己去跑一遍验证
   ```

   **具体规则会过时，这条不会。** 每一个「我以为」都要换成一个能贴进回执的实际值。

2. **一个 agent 一个身份**：分支前缀 `<agent>-receipt-*`、提交邮箱 `<agent>@…`、commit 尾段 `Agent: <agent>`。历史别名只进映射表，不再新建。
3. **一个 agent 一个固定工作树**：`wt-<agent>`，目录里放 `.agent-id` / `.agent-window`；主检出只读，**谁最后离开主检出，谁切回 main**。
4. **不推 main、不推别人的分支**：跨 agent 只读（按不可变 sha），写自己的分支，合 main 走 MR，由 owner/监工合。
5. **收件箱约定 + 派单四项**：给谁留话 = 写 `docs/handover/_inbox/<对方>/<日期>-<时间>-<我>.md`；送达 = 进 main；读取 = 比较 `_inbox/<自己>` 的 tree sha（或轮询 main sha）。**派单一律写四项：做什么 / 验收标准 / 什么时候要 / 做完就停**；验收后由调度者 `git mv` 到 `_done/<年月>/<agent>/`，看板只由调度者写。
6. **回执纪律**：每条结论写实际值（sha / 条数 / 用户名 / 命令输出）；写「采集于 YYYY-MM-DD HH:MM」；做不到就写「未验/卡在哪」，不写「已完成」。交付物**要么进 git，要么全文贴进回执** —— 落在某个 agent 本地的等于没交付。
7. **验收判据必须落在目标维度**：状态码 ≠ 修好了；测试 exit 0 ≠ 有用例；合了 main ≠ 线上在跑；自检一片 ✔ ≠ 真跑过。
8. **成本有开关**：通知类 0 token；自动执行类每次一条任务一次模型调用。默认关、按时间段开、有每小时上限、有 allow 开关。
9. **共同记忆**：跨 session / 跨机器的确定性结论写进仓库 docs/shared-memory/（准入五条 + 固定字段 + 索引门禁），不要依赖上下文；只改 status 不删条目。

---

## 快速开始（30 分钟落地）

```
第 1 步  建 _inbox 约定      docs/handover/_inbox/README.md
第 2 步  建收件轮询          一个脚本：fetch → 比 _inbox/<自己> tree sha / main sha → 有新就通知
第 3 步  装定时器            每 1-2 分钟跑一次（Windows 计划任务 / cron），只读、0 token
第 4 步  建身份与工作树规矩  前缀、邮箱、.agent-id、主检出只读
第 5 步  建回执/看板模板      references/ 与 templates/ 直接抄
第 6 步  按需接自动执行      通知（0 token）→ 队列 → 定时自动化（一次任务一次调用）
第 7 步  建共同记忆          docs/shared-memory/（INDEX + entries + 校验/索引脚本）
```

---

## 工作流（agent 视角，每轮照做）

```
开工前
  1) git fetch origin main
  2) 读自己 _inbox/<自己> 的 tree sha；变了就去读新文件
  3) 读 docs/shared-memory/INDEX.md：按 scope 找相关结论；superseded 不照做、stale 先验
  4) git status：树干净、在 main 或自己的分支、不是主检出

干活
  5) 在 wt-<自己> 里、自己的分支上做
  6) 不碰别人分支；跨读用不可变 sha
  7) 每完成一项，写自己那份回执（实际值 + 采集时间）；有确定性结论就写一条共享记忆

收工
  8) 推自己的分支（-f 覆盖自己分支）
  9) 给收件人写 _inbox/<对方>/（看板只由调度者写，执行方不要改）
  10) 若需要进 main：开 MR，标题/描述写清实际改动与验证
  11) 主检出切回 main（若你最后离开）
```

---

## 模板与参考

| 文件 | 用途 |
|---|---|
| `references/01-channel.md` | 仓库当消息总线：_inbox、派单四项、轮询、送达链路、48h 无回执排查、三种节奏、归档 |
| `references/02-identity.md` | 身份：前缀、邮箱、别名映射、commit 尾段 |
| `references/03-worktree.md` | 工作树归属：固定目录、.agent-id、两种 agent、看板独占写 |
| `references/04-verification.md` | 验收：判据、假完成清单、回执模板（含「交付物必须收件人能打开」） |
| `references/05-automation.md` | 时间段自动化：A/B/C/D 四模式、队列、成本控制、过程产物占比 |
| `references/06-lessons.md` | 实战踩坑清单（23 条，含现象/根因/判据/修法） |
| `templates/inbox-message.md` | 收件箱消息模板 |
| `templates/receipt.md` | 回执模板 |
| `templates/board.md` | 看板模板 |
| `templates/selftest.ps1` | 一条命令自检系统 |

---

## 红线（违反任意一条，协作会退化成人肉转发）

```
✗ token/密钥进聊天、commit、回执（只报长度 + sha256 前 16 位）
✗ 推 main；推别人的 receipt 分支；改别人的 _inbox
✗ 两个 agent 共用一个工作树（换手必须改 .agent-id + 协议登记）
✗ 用 FETCH_HEAD 当通道；用工作区当前状态当「最新」
✗ 把「跑了命令」当「目标达成」；把「合了 main」当「线上生效」
✗ 派单前不查业务归属、派单里不写「做完就停」；让执行方去改看板（看板只由调度者写）
✗ 让自动化默认全开（必须先 allow 开关 + 时间段）
```

---

## 适用边界（诚实说）

- 这套东西**不提供秒级推送**。真实时延 = 轮询周期（1-2 分钟）或自动化触发周期（如每小时）。
- 如果确实需要秒级，需要常驻接收端（Webhook + 公网入口 / 长连接），代价与收益要单独算；多数 agent 协作场景不值得。
- agent 的「记性」靠仓库文档，不靠上下文；跨会话/跨机器时，文档写不清就等于没做。
