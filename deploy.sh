#!/bin/bash
# 部署 / 更新脚本：把 index.html 推到 GitHub Pages
# 用法: ./deploy.sh "提交说明"
# 依赖: github-connector 的 get_token.sh（自动取 OAuth Token）
set -e

SKILL_DIR="/root/.codebuddy/skills/github-connector/scripts"
REPO="${DEPLOY_REPO:-work-buddy}"          # 可用环境变量覆盖仓库名
MSG="${1:-更新 $(date '+%Y-%m-%d %H:%M')}"

echo "▶ 获取 GitHub Token ..."
source "$SKILL_DIR/get_token.sh" github

echo "▶ 查询当前用户 ..."
OWNER=$(curl -s -H "Authorization: Bearer $GITHUB_TOKEN" https://api.github.com/user \
  | python3 -c "import sys,json;print(json.load(sys.stdin)['login'])")
echo "  用户: $OWNER / 仓库: $REPO"

# 动态设置 git 身份（避免 commit 报错）
git config user.name "$OWNER"
git config user.email "$OWNER@users.noreply.github.com"

echo "▶ 创建仓库（若已存在则忽略 422）..."
HTTP=$(curl -s -o /dev/null -w "%{http_code}" -X POST \
  -H "Authorization: Bearer $GITHUB_TOKEN" -H "Content-Type: application/json" \
  -d "{\"name\":\"$REPO\",\"description\":\"校招项目全周期工作台\",\"public\":true,\"auto_init\":false}" \
  https://api.github.com/user/repos)
echo "  创建仓库 HTTP=$HTTP (201=新建 / 422=已存在，均可继续)"

echo "▶ 配置远程并推送 main ..."
git remote remove origin 2>/dev/null || true
git remote add origin "https://oauth2:${GITHUB_TOKEN}@github.com/${OWNER}/${REPO}.git"
git add -A
git commit -m "$MSG" || echo "（无新改动，跳过 commit）"
git push -u origin main

echo "▶ 启用 GitHub Pages（main 分支根目录）..."
curl -s -o /dev/null -w "%{http_code}\n" -X POST \
  -H "Authorization: Bearer $GITHUB_TOKEN" -H "Content-Type: application/json" \
  -d '{"source":{"branch":"main","path":"/"}}' \
  https://api.github.com/repos/${OWNER}/${REPO}/pages || true

echo ""
echo "✅ 部署完成！站点地址："
echo "   https://${OWNER}.github.io/${REPO}/"
echo "   首次启用 Pages 后通常需等 1~2 分钟生效。"
