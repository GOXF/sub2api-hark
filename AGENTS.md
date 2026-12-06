# AGENTS.md（GOXF fork 补充规则）

上游 README/CONTRIBUTING 仍适用；本 fork 额外约定：

- 上游同步：只跟上游发版 tag（`git merge vX.Y.Z`），用普通 merge 保留上游历史，不要 squash 同步 PR。
- Hark 接入：`backend/internal/pkg/harkembed` 由单独的工单（标签 `harkembed`）处理；通用代码里的 Hark 接入点（平台登记、provider profile、附件路由、`http_upstream` 分流、gateway_handler 分支、用量）同步时逐行核对不能丢。
- 构建线上二进制要带 `-tags embed`（前端打进二进制）。
- 状态、决定、历史见 `handoff/state.md`。仓库公开：IP、账号、路径、令牌不写进仓库。
