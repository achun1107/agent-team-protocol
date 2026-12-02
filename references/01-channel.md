# 01 · 通道：仓库当消息总线

> 目标：让 A 给 B 留的话，B 在 **≤1-2 分钟**内自己知道，不需要人转。

---

## 一、核心约定：`_inbox/<agent-id>/`

```
docs/handover/
  _inbox/
    README.md                 ← 规则（本文的简化版）
    <agent-a>/20261202-1630-agent-b.md
    <agent-b>/…
```

**规则**

1. 给某人留话 = 在 `_inbox/<对方>/` 下新建 `<日期>-<时间>-<我>.md`；
2. 文件名里的「我」是**发件人**，不是收件人（收件人由目录决定，别用文件名猜）；
3. **送达 = 进 main**。看门狗/轮询只看 main（或自己分支的 `_inbox/<自己>`）；写在你自己分支上、没合 main 的，对方永远看不到；
4. 谁合 main：owner/监工；或按约定「只含 `_inbox/` 文档的 MR 由发送方自合」——但必须写进协议；
5. 读完不回执、不删（历史即证据）；回执写在自己的分支/回执文件里。

**为什么用 tree sha 判断「有没有新话」**

```bash
git fetch origin main
git rev-parse origin/main:docs/handover/_inbox/<agent>
```

这个 sha 变了 = 有新东西。**只记 sha，不比对文件列表**（格式化/排序差异会骗人）。

---

## 二、派单必写四项（缺一不算派单）

给谁派活 = 在 `_inbox/<对方>/` 下写一份派单文件。文件里必须写全这四项：

```
① 做什么      动作 + 边界（改哪个仓 / 哪些文件 / 明确不许碰什么）
② 验收标准    可实测的判据（命令 + 期望输出，或实际值 + 采集时间）
③ 什么时候要  具体到日期时间；不写「尽快」「有空就做」
④ 做完就停    交回执到 _inbox/<调度者>/，然后停下等下一单
```

**第 4 项是止损条款，不是礼貌用语。**

只给「推进」不给「到此为止」，agent 会自己发明活儿往下干：它收不到「停」，只能把「还有余量」理解成「还有活」。

> 来源：某业务团队 2026-12 的协作复盘。某 agent 一天提交 26 个 commit，全是文档与回执，
> 真实业务问题一个没解决。查证下来，那条「继续，按之前的任务清单往下推进」不是任何人发的 ——
> 是调度方此前每份指令都只写前三项，从没写过第四项。**agent 是在「没人叫停」里长出来的。**

**派单文件就这五行，多一个字都不要**

```
T-0xx：<一句话说清做什么>
① 做什么：<动作>；只在 <分支/目录> 内，不许碰 <范围外>
② 验收标准：<命令> 输出 <期望值>（或：<实际值> + 采集时间）
③ 什么时候要：YYYY-MM-DD HH:MM
④ 做完就停：回执写到 _inbox/<调度者>/，然后停；手上还有别的想做的，列出来等派，不要自己开工
```

**执行方收到后照做，不讨价还价**：四项里有一项读不懂（尤其第 ① 项的边界），先回一句问清再动手 —— 猜边界比问一句贵得多。

---

## 三、目录即状态：`_inbox` 剩几件，`_done` 是已结案

不打开文件也能读出状态：

```
_inbox/<agent>/          手上还没交的 —— 剩几个文件 = 还有几件活
_done/<年月>/<agent>/    已验收归档（由调度者 git mv 过来）
_inbox/<调度者>/         执行方回话（紧急直连 + 回执）
```

**想知道某人还剩几件：`ls _inbox/<agent>/`，不用一个个打开看状态。**

验收完由调度者归档（`git mv` 不是 `rm`）：

```bash
git mv docs/handover/_inbox/<agent>/20260101-0900-T-001.md \
       docs/handover/_done/2026-01/<agent>/20260101-0900-T-001.md

# 历史一点没少：能看到它被创建、被改、被归档的全过程
git log --follow docs/handover/_done/2026-01/<agent>/20260101-0900-T-001.md
```

**归档不是删历史，是让「没做完的」看得见。**

不归档的代价是算过的：一年 400–600 个派单文件全堆在 `_inbox/<agent>/` 里，`ls` 一屏看不完，
**「他还剩几件活」这个问题就答不出来了** —— 而这恰好是调度者唯一真正需要的数字。

---

## 四、轮询：把「一条命令」交给定时器

### 最简（0 token，只通知）

PowerShell：

```powershell
$Agent = 'your-agent-id'
$Repo  = 'D:\path\to\repo'
$Inbox = "docs/handover/_inbox/$Agent"
$State = "$env:LOCALAPPDATA\agent-inbox\$Agent-sha.txt"

git -C $Repo fetch origin main --quiet
$sha = (git -C $Repo rev-parse "origin/main:$Inbox" 2>$null).Trim()
$prev = if (Test-Path $State) { (Get-Content $State -Raw).Trim() } else { '' }
if ($sha -and $sha -ne $prev) {
    Set-Content $State $sha
    Write-Host "NEW: $sha"
    # 通知：弹窗 / 写待办文件 / 调本机派活脚本
}
```

bash：

```bash
agent=your-agent-id; repo=/path/to/repo
inbox="docs/handover/_inbox/$agent"
state="$HOME/.cache/agent-inbox-$agent.sha"
git -C "$repo" fetch origin main --quiet
sha=$(git -C "$repo" rev-parse "origin/main:$inbox" 2>/dev/null) || exit 0
[ "$sha" = "$(cat "$state" 2>/dev/null)" ] && exit 0
echo "$sha" > "$state"
echo "NEW: $sha"
```

**装定时器**：

- Windows：`schtasks /create /tn agent-inbox /sc minute /mo 1 /tr "powershell -NoProfile -File ..."`
- Linux：`* * * * * /path/poll.sh`（crone 最小 1 分钟）

### 进阶（感知「别人推了 main」）

除了 `_inbox/<自己>`，同时记录 main 的 HEAD sha：

```bash
old=$(cat main.sha 2>/dev/null); new=$(git -C "$repo" rev-parse origin/main)
[ "$old" != "$new" ] && echo "main moved $old -> $new"
```

**只记日志，不必每条通知**——否则会被频繁推送刷屏。真正给「你」的文件再弹窗。

---

## 五、送达链路（几种常见形态与代价）

| 链路 | 时延 | 代价 | 何时用 |
|---|---|---|---|
| 人工转发 | 几分钟~几小时 | 会漏/会失真 | 兜底 |
| 轮询 `_inbox` / main sha | 1-2 分钟 | 0 token | 默认方案 |
| 队列 + 本机定时自动化 | 自动化周期（如每小时） | 一次任务一次模型调用 | 需要自动执行时 |
| Webhook + 公网接收端 | 秒级 | 端口/隧道/常驻服务/安全面 | 极少数必须秒级的场景 |
| IM 长连接（飞书等） | 秒级 | 建应用+常驻进程 | 人机混合场景 |

**结论：90% 的 agent 协作不需要秒级。** 先后悔「1 分钟」，再考虑上基础设施。

---

## 六、反模式（会静默失效）

```
✗ 写在你自己分支上就以为对方能看到 → 没合 main = 没送达
✗ 用 FETCH_HEAD 当通道 → 它是 .git 下单个共享文件，任何 fetch 都会覆盖，且不报错
✗ 用「工作区文件」当「最新版本」→ 你的 worktree 可能是旧的
✗ 靠文件名判断收件人 → 文件名一般是 <时间>-<发件人>
✗ 每 5 分钟全量 fetch 大仓 → 用 `git ls-remote` 比 HEAD 更轻
✗ 派单只写「做什么」不写「做完就停」→ 执行方交完这单接着自己给自己派活，产出全是过程物
✗ 验收完不归档（堆在 _inbox）→ 一年后 `ls` 一屏看不完，「还剩几件」这个问题就答不出来了
✗ 执行方为了「让看板知道」去改看板 → 多方写必冲突，看板只由调度者写
```

---

## 七、最小验收

```
[ ] 两个 agent 互相能读到对方的 _inbox 文件
[ ] 一方在 main 写后，另一方 ≤2 分钟自动知道（日志有时间）
[ ] 文件写在自己分支但没合 main 时，对方明确「看不到」——不是猜的
[ ] 轮询脚本只读，不 fetch 别人的分支、不写任何提交
[ ] 任取一份派单文件，四项齐全（第 ④ 项写的是「停下等下一单」，不是「继续推进」）
[ ] 验收完的派单文件已在 _done/<年月>/<agent>/，`git log --follow` 能看到它归档前的历史
```
