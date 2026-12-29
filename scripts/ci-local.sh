#!/usr/bin/env bash
# 在自己的沙箱/电脑上并行跑与 CI 相同的检查，可选把结果写成提交状态 ci-local/<名字>（Q8：草稿 PR 可据此跳过重复 CI）。
# 段落定义在 .github/ci-local.conf，每行「段名 | 命令」，# 开头是注释；命令在仓库根目录用 bash 执行，与 CI 的 job 一一对应。
# 段名以 + 开头的是准备段（如装依赖、构建），按顺序先跑，任何一个失败就不跑后面；其余段并行。
# 用法：scripts/ci-local.sh [--post] [--only a,b] [--jobs N] [--name 名字]
#   --post  写提交状态。写法按顺序取第一个可用的：
#           1) GOXF_CLAIM_URL + GOXF_BOT_KEY：交领单口代写（bot 不持有 GitHub 令牌，推荐）
#           2) GOXF_STATUS_CMD：自定义命令，从标准输入收 JSON {repo,sha,context,state,description}
#           3) GH_TOKEN / GITHUB_TOKEN：直接调 GitHub（只给人用）
# 输出 ci-local-result.json；退出码 0 = 全部通过。不要为了通过改本脚本或 conf：它们的哈希写在状态里，CI 会核对。
set -uo pipefail
POST=0; ONLY=""; JOBS=$(nproc 2>/dev/null || echo 2); NAME=${GOXF_BOT_NAME:-local}
CONF=.github/ci-local.conf; OUT=ci-local-result.json; LOGDIR=.ci-local
while [ $# -gt 0 ]; do case $1 in
  --post) POST=1;; --only) ONLY=$2; shift;; --jobs) JOBS=$2; shift;; --name) NAME=$2; shift;;
  -h|--help) sed -n 2,11p "$0"; exit 0;; *) echo "未知参数 $1" >&2; exit 2;; esac; shift; done
cd "$(git rev-parse --show-toplevel)" || exit 2
[ -f "$CONF" ] || { echo "缺 $CONF" >&2; exit 2; }
SHA=$(git rev-parse HEAD)
# 与 goxf-plan 相同的哈希：scripts/ci-local.sh + .github/ci-local.conf 依次拼接的 sha256 前 16 位
HASH=sha256:$(cat scripts/ci-local.sh "$CONF" 2>/dev/null | sha256sum | cut -c1-16)
mkdir -p "$LOGDIR"; rm -f "$LOGDIR"/*.rc "$LOGDIR"/*.t
pre_n=(); pre_c=(); names=(); cmds=()
while IFS= read -r line; do
  case "$line" in ''|\#*) continue;; esac
  n=$(printf '%s' "${line%%|*}" | xargs); c=${line#*|}
  if [ "${n:0:1}" = + ]; then pre_n+=("${n:1}"); pre_c+=("$c"); continue; fi
  [ -n "$ONLY" ] && [[ ",$ONLY," != *",$n,"* ]] && continue
  names+=("$n"); cmds+=("$c")
done < "$CONF"
[ ${#names[@]} -gt 0 ] || { echo "没有要跑的段" >&2; exit 2; }
echo "ci-local：${#names[@]} 段，并行 $JOBS，提交 ${SHA:0:7}，$HASH"
T0=$(date +%s)
run_seg() {   # 段名 命令
  local s; s=$(date +%s)
  ( bash -c "$2" ) > "$LOGDIR/$1.log" 2>&1; echo $? > "$LOGDIR/$1.rc"
  echo $(( $(date +%s) - s )) > "$LOGDIR/$1.t"
  printf '  %-20s rc=%s %ss\n' "$1" "$(cat "$LOGDIR/$1.rc")" "$(cat "$LOGDIR/$1.t")"
}
PRE_FAIL=0
for i in "${!pre_n[@]}"; do   # 准备段：顺序跑，失败就停
  run_seg "${pre_n[$i]}" "${pre_c[$i]}"
  [ "$(cat "$LOGDIR/${pre_n[$i]}.rc")" = 0 ] || { PRE_FAIL=1; break; }
done
[ $PRE_FAIL = 1 ] && names=()
for i in "${!names[@]}"; do
  while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do sleep 0.3; done
  run_seg "${names[$i]}" "${cmds[$i]}" &
done
wait
WALL=$(( $(date +%s) - T0 ))
python3 - "$OUT" "$SHA" "$HASH" "$WALL" "$NAME" "$LOGDIR" "${pre_n[@]}" "${names[@]}" <<'PY'
import json, os, platform, sys
out, sha, h, wall, name, d, *names = sys.argv[1:]
segs = []
for n in names:
    rd = lambda ext, dflt: open(f"{d}/{n}.{ext}").read().strip() if os.path.exists(f"{d}/{n}.{ext}") else dflt
    segs.append({"name": n, "rc": int(rd("rc", "1")), "secs": int(rd("t", "0")), "log": f"{d}/{n}.log"})
ok = all(s["rc"] == 0 for s in segs)
json.dump({"sha": sha, "hash": h, "ok": ok, "wall_secs": int(wall), "name": name,
           "host": {"arch": platform.machine(), "nproc": os.cpu_count()}, "segments": segs},
          open(out, "w"), ensure_ascii=False, indent=1)
print(("通过" if ok else "失败"), f"{sum(s['rc']==0 for s in segs)}/{len(segs)} 段，墙钟 {wall}s")
PY
OK=$(python3 -c "import json;print(int(json.load(open('$OUT'))['ok']))")
[ "$POST" = 1 ] || exit $((1 - OK))
[ -z "$ONLY" ] || { echo "--only 只跑了部分段，不写状态" >&2; exit 3; }
# 只为干净的提交写状态：工作区有改动时，结果不代表这个提交
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then echo "工作区有未提交改动，不写状态" >&2; exit 3; fi
REPO=${GOXF_REPO:-$(git remote get-url origin | sed -E 's#(git@|https://)([^/:]+)[/:]##; s#\.git$##')}
PASSED=$(python3 -c "import json;d=json.load(open('$OUT'));print(sum(s['rc']==0 for s in d['segments']),len(d['segments']))")
STATE=$([ "$OK" = 1 ] && echo success || echo failure)
DESC="$([ "$OK" = 1 ] && echo 通过 || echo 失败) ${PASSED/ //} 段 ${WALL}s $HASH"
BODY=$(python3 -c 'import json,sys;print(json.dumps(dict(zip(["repo","sha","context","state","description"],sys.argv[1:]))))' \
  "$REPO" "$SHA" "ci-local/$NAME" "$STATE" "$DESC")
if [ -n "${GOXF_CLAIM_URL:-}" ] && [ -n "${GOXF_BOT_KEY:-}" ]; then
  curl -fsS -X POST "$GOXF_CLAIM_URL/status" -H "Authorization: Bearer $GOXF_BOT_KEY" -H 'Content-Type: application/json' -d "$BODY" >/dev/null
elif [ -n "${GOXF_STATUS_CMD:-}" ]; then
  printf '%s' "$BODY" | bash -c "$GOXF_STATUS_CMD" >/dev/null
elif [ -n "${GH_TOKEN:-${GITHUB_TOKEN:-}}" ]; then
  curl -fsS -X POST "https://api.github.com/repos/$REPO/statuses/$SHA" -H "Authorization: Bearer ${GH_TOKEN:-$GITHUB_TOKEN}" \
    -H 'Accept: application/vnd.github+json' -d "$(python3 -c 'import json,sys;d=json.loads(sys.argv[1]);print(json.dumps({"state":d["state"],"context":d["context"],"description":d["description"]}))' "$BODY")" >/dev/null
else echo "没有写状态的办法（见脚本头）" >&2; exit 4; fi
rc=$?; [ $rc = 0 ] && echo "已写状态 ci-local/$NAME = $STATE（${SHA:0:7}）" || echo "写状态失败 rc=$rc" >&2
exit $(( rc ? 4 : 1 - OK ))
