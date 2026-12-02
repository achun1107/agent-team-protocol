---
id: SM-20261202-001
date: 2026-12-02
agent: bob
scope: repo-x
status: active
supersedes: []
evidence:
  - kind: command
    ref: "npm test → 42 pass / 0 fail"
---

## 「合了 main」不等于「线上在跑」

部署后必须比对线上产物与 origin/main，再重启服务；
pipeline 绿只证明能构建，不证明已上线。
