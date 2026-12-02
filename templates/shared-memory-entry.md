# 共享记忆条目模板

```markdown
---
id: SM-YYYYMMDD-001
date: YYYY-MM-DD
agent: <agent-id>
scope: <repo-id | 业务线 | global>
status: active
supersedes: []
evidence:
  - kind: mr
    ref: "!<iid>"
  - kind: command
    ref: "<命令> → <关键输出>"
---

## <一句话结论>

<为什么这么定 / 下次该怎么做。3~8 行。>

## 影响范围

<谁受影响、改哪儿、不改什么。>
```

## 填写检查

```
[ ] 结论能一句话说清（不是标题堆叠）
[ ] 五条准入判据全部满足
[ ] evidence 至少 1 条、能被别人独立复现
[ ] 正文 ≤ 40 行
[ ] 若取代旧条目：supersedes 填了旧 id，旧条目 status 改为 superseded
[ ] 提交前跑校验 --strict，并重新生成索引
[ ] 走分支 + MR，不直推 main
```
