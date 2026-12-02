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

## 二、轮询：把「一条命令」交给定时器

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

## 三、送达链路（几种常见形态与代价）

| 链路 | 时延 | 代价 | 何时用 |
|---|---|---|---|
| 人工转发 | 几分钟~几小时 | 会漏/会失真 | 兜底 |
| 轮询 `_inbox` / main sha | 1-2 分钟 | 0 token | 默认方案 |
| 队列 + 本机定时自动化 | 自动化周期（如每小时） | 一次任务一次模型调用 | 需要自动执行时 |
| Webhook + 公网接收端 | 秒级 | 端口/隧道/常驻服务/安全面 | 极少数必须秒级的场景 |
| IM 长连接（飞书等） | 秒级 | 建应用+常驻进程 | 人机混合场景 |

**结论：90% 的 agent 协作不需要秒级。** 先后悔「1 分钟」，再考虑上基础设施。

---

## 四、反模式（会静默失效）

```
✗ 写在你自己分支上就以为对方能看到 → 没合 main = 没送达
✗ 用 FETCH_HEAD 当通道 → 它是 .git 下单个共享文件，任何 fetch 都会覆盖，且不报错
✗ 用「工作区文件」当「最新版本」→ 你的 worktree 可能是旧的
✗ 靠文件名判断收件人 → 文件名一般是 <时间>-<发件人>
✗ 每 5 分钟全量 fetch 大仓 → 用 `git ls-remote` 比 HEAD 更轻
```

---

## 五、最小验收

```
[ ] 两个 agent 互相能读到对方的 _inbox 文件
[ ] 一方在 main 写后，另一方 ≤2 分钟自动知道（日志有时间）
[ ] 文件写在自己分支但没合 main 时，对方明确「看不到」——不是猜的
[ ] 轮询脚本只读，不 fetch 别人的分支、不写任何提交
```
