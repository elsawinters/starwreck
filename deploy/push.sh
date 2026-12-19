#!/usr/bin/env bash
# 一键发布 game.zjzsenergy.com 站点文件
# 用法：./push.sh            （默认走 ssh 别名 elsa-srv-1）
#      HOST=elsa@1.2.3.4 ./push.sh
set -euo pipefail

HOST="${HOST:-elsa-srv-1}"
SSH_OPTS="${SSH_OPTS:-}"
TARGET="/var/www/game.zjzsenergy.com"
SRC="$(cd "$(dirname "$0")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "→ 打包 $SRC"
COPYFILE_DISABLE=1 tar czf "$TMP/site.tgz" -C "$SRC" \
  index.html 404.html robots.txt starwreck assets

echo "→ 上传到 $HOST"
scp -q $SSH_OPTS "$TMP/site.tgz" "$HOST:/tmp/game-site.tgz"

echo "→ 解包到 $TARGET"
ssh $SSH_OPTS "$HOST" "set -e
  sudo mkdir -p $TARGET
  sudo tar xzf /tmp/game-site.tgz -C $TARGET
  sudo find $TARGET -name '._*' -delete
  sudo chown -R www-data:www-data $TARGET
  sudo find $TARGET -type d -exec chmod 755 {} \;
  sudo find $TARGET -type f -exec chmod 644 {} \;
  rm -f /tmp/game-site.tgz
  sudo nginx -t >/dev/null && sudo systemctl reload nginx
  echo '✔ 发布完成'"

echo "→ 线上自检"
ssh $SSH_OPTS "$HOST" "for u in / /starwreck/ /assets/vendor/three.min.js; do
  printf '  %-30s ' \"\$u\"
  curl -sk -o /dev/null -w 'HTTP %{http_code}  %{size_download}B\n' \
    --resolve game.zjzsenergy.com:443:127.0.0.1 \"https://game.zjzsenergy.com\$u\"
done"
