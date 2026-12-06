# 状态（交接）

更新：2026-12-06 北京

- main 目标版本：上游 v0.2.27（PR #38），另 cherry-pick 上游 dompurify 3.5.0、vue-i18n 11.4.25 安全修复。
- 上游 main 比 v0.2.27 多约 208 个未发版提交，未合。
- harkembed 待办：#39–#44。
- 自动同步 `.github/workflows/hark-sync.yml`：2026-12-03 起因 `HARK2API_TOKEN` 失效失败（#39）。注意它合并的是上游 main（含未发版提交）并直接推 main。
- CLA Assistant（上游专用工作流）在 fork 里已停用（Actions 里 disable，文件保留以免同步冲突）。
