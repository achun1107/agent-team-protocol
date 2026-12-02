# 02 · 身份：一个 agent 一套可追溯的签名

> 目标：任何时候看到一条提交/一个分支，都能立刻回答「谁干的、在哪台机、哪个窗口」。

---

## 一、命名

```
分支前缀   <agent-id>-receipt-<主题>      例：alice-receipt-onboard
agent id   小写、短、稳定（不要用昵称当 id）
提交邮箱   <agent-id>@host          （窗口级：<agent-id>-local@ / <agent-id>-feishu@）
commit 尾段  Agent: <agent-id>
```

**agent id 与昵称分离**：昵称（如「小D」）是称呼，id（如 `xiaod`）是身份。协议、分支、邮箱一律用 id。

---

## 二、提交身份

```bash
git -c user.name="<显示名>" -c user.email="<agent-id>@host" commit -m "..." -m "Agent: <agent-id>"
```

- **不要**写仓库级 / 全局 `user.name/user.email`（多人共用一个工作树时会互相覆盖）；
- 历史提交的旧邮箱不重写（rebase 改写历史不值当）；
- 身份门禁（`check-commit-identity`）的合法邮箱集合应包含：`<agent>@host`、`<agent>-local@host`、`<agent>-feishu@host`。

---

## 三、同一个人的多个历史别名（很容易踩）

真实事故：一个人先后给了同一个人两个前缀（`dsh-receipt-*` 与 `xiaod-receipt-*`），
第二个 agent 从分支名反推「这是两个 agent」，把身份写错，**协议、台账、看板全被带歪**。

**正确做法**

```
正式 id      xiaod- / alice- / bob-
历史别名     dsh-receipt-* / dsh-remote-*  → 只进「映射表」，不再新建
协议里写死   「dsh-remote 与 xiaod 是同一个 agent（同一个人，历史署名不同）」
```

**判据**：如果两个前缀指向同一个人的两份任务书/同一台机器/同一个提交邮箱 → 大概率是同一个人。
**不要用分支名前缀去反推 agent 数量。**

---

## 四、身份门禁（建议加）

- 提交前：`check-commit-identity` 类脚本校验 `Agent:` 尾段与邮箱前缀一致；
- 安装钩子后**必须验产物**：`grep -q 'ID_GUARD' .git/hooks/pre-commit`，否则「装了」等于没装；
- 钩子由「执行时那棵树」的脚本生成：**主检出落后 main 时装出来的是旧钩子**，装完必须回读校验。

---

## 五、最小验收

```
[ ] 每个 agent 的分支前缀、邮箱、commit 尾段三者一致
[ ] 协议里有「别名映射表」，且写清哪些是历史、哪些是正式
[ ] 身份钩子装好后 grep 得到 ID_GUARD
[ ] 没有仓库级/全局 user.* 覆盖
```
