# 我用 5 个 AI Agent 并行改一个仓库，踩了 15 个坑

> 一人 + 多 Agent 协作实战复盘。文末有可复用的协议仓库（Agent Team Protocol / 一人一队）。
>
> English abstract: A practical post-mortem of one human orchestrating five AI coding agents on a
> shared git repository — inbox protocol, identity discipline, worktree ownership, verifiable
> receipts, and 15 real pitfalls with fixes. Companion repo: achun1107/agent-team-protocol.

---

## 起因

事情不复杂：一个仓库，两台 Windows、一台 Linux，五个 agent（不同产品、不同机器、共用一个 GitLab 账号），
要同时改同一个项目，还要互相交接、评审、回执。

我以为的难点是「模型够不够聪明」。实际跑下来，**模型都够聪明**，真正把我拖住的是四件事：

```
身份、归属、送达、验证
```

这四条但凡有一条没做成机器可校验的东西，就会退化成「人肉转发 + 互相踩 + 假完成」。

下面是我这一轮真实踩过的 15 个坑，每个都带现象、根因、修法。

---

## 一、送达：消息到底有没有到对方手里

### 1. 写在自己分支上，对方永远看不到

现象：A 在分支里写了给 B 的请求，推了分支，以为 B 能看到。B 说没收到。
根因：B 的看门狗只看 main；分支上的文件不进 main 就等于没送达。
修法：`_inbox/<对方>/` 约定 + **送达 = 进 main**；只含文档的 MR 允许发送方自合（写进协议）。

### 2. `FETCH_HEAD` 当通道会静默读到别人的分支

现象：`git fetch origin <branch>; git show FETCH_HEAD:<file>`，偶尔内容不对，且不报错。
根因：`FETCH_HEAD` 是 `.git/` 下**单个共享文件**，任何 fetch（包括别人的 pull）都会覆盖它。
修法：只用不可变 sha：`git show $(git ls-remote origin refs/heads/<b>).Split("`t")[0]:<file>`，或 `refs/interop/<b>`。

### 3. 自检脚本「跨 agent 直读」整张表恒判「无」

现象：自检里四个 agent 全显示「无」，但分支明明都在。
根因：脚本读 `refs/remotes/origin/*`，而 `git fetch <分支>` 不建远端追踪引用。
修法：改用 `git ls-remote --heads origin` 取不可变 sha。

### 4. 沙箱/权限让「事件触发」变成「文件落盘」

现象：写了 webhook receiver，「收到事件立刻拉起执行器」，结果执行器起不来。
根因：受限环境里子进程 spawn 被拦（EPERM / 进程存活不了）。
修法：事件落盘 + 下一跳轮询消费；或在不受限环境把收发做成同一常驻进程。**别硬刚环境限制。**

---

## 二、身份：你到底是哪个 agent

### 5. 一个人被当成两个 agent

现象：协议里写「A 和 B 是两个执行体」，后来发现是同一个人（同机器、同用户、同提交邮箱）。
根因：从「两个历史分支前缀」反推人数。那两个前缀是历史原因给的。
修法：昵称 ≠ agent id；**历史别名只进映射表，不再新建**；协议里明确写「X 与 Y 是同一个 agent」。
这条错最贵——它会被后面每个人照抄，污染台账、分润、任务归属。

### 6. 提交身份乱七八糟

现象：一个 agent 用 A 邮箱、B 前缀、没有 `Agent:` 尾段。
根因：没有身份门禁；有人写了仓库级 `user.name`，把别人的覆盖了。
修法：单次 `-c user.name/user.email` + commit 尾段 `Agent: <id>`；门禁脚本校验前缀/邮箱/尾段一致。

### 7. 钩子「装了但没生效」，还一片 ✔

现象：`npm run hooks:install` 全绿，但 `.git/hooks/pre-commit` 里没有新逻辑。
根因：钩子由「执行时那棵树」的脚本生成；主检出落后 main 37 个提交 → 生成的是旧钩子。
修法：装完必须 `grep ID_GUARD .git/hooks/pre-commit` 回读校验；从最新那棵树装。

---

## 三、归属：两个 agent 会不会互相踩

### 8. 两个 agent 轮流用同一个 worktree

现象：reflog 里同一个目录有别人的 checkout/commit；一次切分支把对方未提交的改动带走了。
根因：没有归属标记，谁都能用。
修法：一个 agent 一个 `wt-<id>`；目录放 `.agent-id` / `.agent-window`；**目录归标记写的那个 agent**；
主检出只读，**谁最后离开主检出，谁切回 main**。

### 9. 主检出停在已合并的旧分支

现象：主检出在 `feat/xxx`（已合），落后 main 37 个提交；dev server 跑在旧代码上，生成的类型全是旧的。
根因：分支合完没人切回 main。
修法：收尾 = 树干净 + 在 main；这条写进协议，而不是靠自觉。

### 10. 回执分支长期不 merge main，每次提交被拦

现象：commit 被 sync-guard 拦「基线落后 origin/main 10 个提交」。
根因：回执分支从创建起就没同步过 main，而 main 上别人一直在加文件。
修法：动手前 `git fetch origin main && git merge origin/main`；回执尽量写自己那份文件，少在共享文件里长段落。

---

## 四、验证：对方真的做完了吗

### 11. 状态码 401 被当成「已修好」

现象：接口返回 401，被写成「已修复」。
根因：没带凭据的 401 是预期行为，不是安全问题的证据。
修法：带有效凭据再打一次，看 body 里 password 字段是否 mask/删除；再看源码里硬编码还在不在。

### 12. HTTP 200 也可能是残文件

现象：客户拿到「打不开的 PDF」；nginx 记 200、6477107 字节，完整文件是 13192061 字节。
根因：fetch 拿到响应头就 resolve，`AbortSignal.timeout(15s)` 把 body 流掐断，客户端拿到 200 + 半截文件。
修法：完整读入 + 完整性校验（`%PDF-` 头、长度），超时留足余量（实测最坏端到端 29.6s）。

### 13. 「合了 main」被当成「线上在跑」

现象：MR 合了、pipeline 绿，线上还是旧版本。
根因：deploy 是 manual / 需要人发版；pipeline 绿只证明能构建。
修法：部署后比对线上产物与 `origin/main`（diff / sha256），再重启；看产物里有没有本次标识字符串。

### 14. 跑测试 exit 0，其实 0 条用例

现象：`npm test` 返回 0，看起来全绿。
根因：glob 引号在 Windows 下失效，一条用例都没匹配到。
修法：验收必须看 `tests N` 里的 N；「exit 0」不是证据。

### 15. 自报 sha 会错

现象：对方回执里的 sha 三处全错（旧分支 / 串分支）。
根因：人记得的是自己以为的版本。
修法：回执只写 `git ls-remote` 实测值 + 采集时间；验收人只认实测。

---

## 五、我们最后落成了什么

把上面 15 条压成四条基础，做成「约定 + 脚本 + 定时器」：

```
通道   仓库当消息总线；_inbox/<agent>/ 收件箱；送达=进 main
身份   分支前缀 + 提交邮箱 + Agent: 尾段；历史别名只进映射表
归属   wt-<agent> + .agent-id；主检出只读；谁最后离开谁切回 main
验证   实际值 + 采集时间；判据落在目标维度；不做「打勾式完成」
```

再加上两条「成本」相关的：

```
通知（轮询）      0 token
自动执行（队列）  一次任务一次模型调用；默认关、按时间段开、有上限
```

以及一个跨会话的**共同记忆**：`docs/shared-memory/`，准入五条（可复现/有落点/是结论/有归属/不被推翻），
固定字段 + 索引 + 校验脚本，只改 status 不删条目。

真实收益：连续几轮交接**不再经过我转话**，时延从「不知道」变成「≤2 分钟」；
「假完成」从常事变成偶尔；两个 agent 抢同一个目录的事再没发生过。

---

## 六、给准备上多 agent 的人的建议

1. **先建通道**，再谈并行。没有 `_inbox` 和轮询，多 agent 就是多点几倍的人工转发。
2. **身份先定死**，别从分支名反推。一个人两个前缀，能污染一整套台账。
3. **一个目录一个主人**，主检出只读。这是唯一能防「互相踩」的硬约束。
4. **验收只认实际值**。自报、打勾、绿 pipeline 都会骗你，尤其在你最想相信它的时候。
5. **成本做开关**。通知 0 token 先跑起来；自动执行默认关，用时间段和双开关控制。
6. **别追求秒级**。1-2 分钟对 agent 协作完全够用；为几十秒上 webhook + 公网入口不划算。

---

## 七、可复用

协议、模板、自检脚本、共享记忆校验都在这个仓库（MIT）：

- 仓库：https://github.com/achun1107/agent-team-protocol
- 关键词：multi-agent collaboration / AI agent orchestration / git-based message bus /
  agent inbox / worktree ownership / verifiable receipts / Claude Code / Codex / CodeBuddy / DeepSeek Harness

如果你也在「一个人带几个 agent 干活」，欢迎直接抄模板；踩了新坑也欢迎补 PR。
