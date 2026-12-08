# 二开同步上游：本仓库迁移计划

2026-12-08 北京，由 ai-workflow 工作流开出（用户 2026-12-08 14:02 北京：「把每个项目应该怎么做给他们开出去 PR，对应项目直接去进行」）。
做法依据：GOXF/ai-workflow 的 docs/fork-sync.md（模板在 templates/fork-sync/）。本 PR 只放计划，**由本项目的 AI 接手执行**；做完删掉本文件或改成「已完成」。
动线上分支（改默认分支、重置 main、force 推）前先推备份分支 `backup/<分支>-20261208`，并先问用户。

## 现状
- 不是 GitHub fork；main 本身就是定制，手动同步上游；无镜像分支、无台账。

## 要做
1. 先确认上游仓库和分支（写进 CUSTOMIZATIONS.md 首段：「fork 自 owner/name（上游分支 main）」，体检靠这句找上游）。
2. 从当前 main 建 goxf 分支，设为默认分支；部署脚本、CI、发版里写死 main 的地方改成 goxf。
3. 推备份 backup/main-20261208 后，main 重置为上游 main（只读镜像）。
4. 拷同步工作流模板，UPSTREAM_REPO 填上游；不是 fork 也能用（工作流按 URL 拉上游）。手动跑一次。
5. 补台账：`git log --oneline upstream/main..goxf` 归类编号。
6. AGENTS.md 加分支说明一行。
