# 03 · 工作树归属：一个目录只有一个主人

> 目标：防止「两个 agent 轮流切同一个目录的分支、把对方未提交的改动带走」。

---

## 一、约定

```
每个 agent 一个固定目录：<仓根的兄弟目录>/wt-<agent-id>
Windows:  D:\hym\wt-alice   D:\hym\wt-bob
Linux:    ~/wt/alice        ~/wt/bob
```

**标记文件（不进版本库，写进 .gitignore）**

```
.agent-id      内容 = agent id（alice / bob / …）
.agent-window  内容 = local / feishu / …（若一个 agent 多窗口）
```

**归属判定**：目录归 `.agent-id` 写的那个 agent 所有，**谁建的不算数**。换手必须改标记 + 在协议登记。

**主检出（仓根）只读**：`pull` / 看代码 / 发版可以，**不提交**。发版等确需提交时用显式逃生阀（如 `ALLOW_MAIN_COMMIT=1`），不是关掉检查。

---

## 二、迁移顺序（不能反）

```
1. git status 干净（该提交的提交、该推的推）
2. 切到新目录 / 创建 worktree
3. 装钩子、写 .agent-id
4. 再开工
```

**先装钩子再迁** = 可能把自己锁在门外（旧树钩子指向旧路径）。

---

## 三、机器可校验（一条命令）

`templates/selftest.ps1` 里包含一个简化版；也可以单独写：

```powershell
git -C $RepoRoot worktree list --porcelain | ForEach-Object {
  if ($_ -like 'worktree *') { $p = $_.Substring(9) }
  elseif ($_ -like 'branch *') {
    $id = if (Test-Path (Join-Path $p '.agent-id')) { (Get-Content (Join-Path $p '.agent-id') -Raw).Trim() } else { '（无标记）' }
    "{0,-30} {1,-34} agent={2}" -f $p, $_.Substring(7), $id
  }
}
```

**判据**

```
✗ 目录没有 .agent-id（归属不明，谁都能用）
✗ 同一目录的 reflog 里出现别人的分支切换（两个人在共用一个目录）
✗ 主检出停在 feature 分支（收尾没切回 main）
```

---

## 四、分支基线

- 开工前：`git fetch origin main && git merge origin/main`；
- 回执分支长期不 merge main → 每次提交被 sync-guard 拦「基线落后 N 个提交」；
- 建议一条纪律：**谁最后离开主检出，谁负责切回 main**（否则永远是下一个人来收拾）。

---

## 五、真实踩坑

```
· 主检出停在已经合并的旧分支，落后 main 37 个提交，
  dev server/生成物都跑在旧树上 → 看起来「正常」，实际全是旧代码
· 一个 worktree 的 reflog 里有另一个会话的 checkout/commit →
  对方的未提交改动被切走，差点丢失
· 钩子装完一片 ✔，但 .git/hooks/pre-commit 里没有新逻辑
  → 钩子由执行时那棵树的脚本生成，树旧 = 钩子旧
```

**修的根因不是「更小心」，而是把归属做成可校验的标记文件。**
