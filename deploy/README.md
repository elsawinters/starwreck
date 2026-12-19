# game.zjzsenergy.com 部署说明

游戏入口站点：**https://game.zjzsenergy.com**
服务器：`elsa-srv-1`（106.14.86.17，Debian 13 + nginx 1.26）

## 目录结构（服务器）

```
/var/www/game.zjzsenergy.com/
├── index.html              游戏门户首页
├── 404.html                404 页
├── robots.txt
├── assets/vendor/
│   └── three.min.js        three.js r128（本地化，避免 cdnjs 在国内不可达）
└── starwreck/index.html    游戏一：《星骸漫游者 v2.0》
```

## 相关路径

| 用途 | 路径 |
| --- | --- |
| nginx 站点配置 | `/etc/nginx/sites-available/game.zjzsenergy.com`（软链在 `sites-enabled/`） |
| 主站占位配置 | `/etc/nginx/sites-available/zjzsenergy-placeholder`（`www.zjzsenergy.com` + 裸域统一返回 404 页） |
| 证书 | `/etc/nginx/ssl/game.zjzsenergy.com/{fullchain.pem,privkey.pem}` |
| 访问日志 | `/var/log/nginx/access.log` |

## 发布方式

本地改动后执行 `./push.sh`（需要本机 ssh 能连 `elsa-srv-1`）。脚本会打包上传、修正权限、reload nginx 并做线上自检。

新增游戏：在 `deploy/` 下建 `新游戏名/index.html`，然后在门户 `index.html` 的 `.grid` 里加一张卡片，`href` 指向 `/新游戏名/`。

## 主站占位（www / 裸域）

`www.zjzsenergy.com` 与 `zjzsenergy.com` 在主站上线前统一返回 404 页面
（复用 `/var/www/game.zjzsenergy.com/404.html`，HTTP 状态为 404，`Cache-Control: no-store`）。
配置见 `nginx-www-404.conf`；任何路径都回 404，不做目录暴露。

要让 `https://www.zjzsenergy.com` 也能正常显示这个 404 页，证书需覆盖 `www`
（签发时用 `-d game.zjzsenergy.com -d www.zjzsenergy.com`），并在占位配置里补一个 443 server 块。

## 证书（已签发，2026-12-13）

- 签发方式：**TLS-ALPN-01**（acme.sh 3.1.1 + socat），因为该域名 80 端口被备案策略拦截、HTTP-01 不可用
- 证书：Let's Encrypt ECC，覆盖 **zjzsenergy.com / www.zjzsenergy.com / game.zjzsenergy.com**
- 路径：`/etc/nginx/ssl/game.zjzsenergy.com/{fullchain.pem,privkey.pem}`（三个站点共用这一张）
- 到期：2027-03-13，自动续期 `/etc/cron.d/acme-renew`（root 每天 04:17 跑 `acme.sh --cron`）
- 续期 hook 写在 `/root/.acme.sh/zjzsenergy.com_ecc/zjzsenergy.com.conf`：
  `Le_PreHook='systemctl stop nginx'`、`Le_PostHook='systemctl start nginx'`（ALPN 需要独占 443）

手动续期/重签：

```bash
sudo systemctl stop nginx
sudo acme.sh --issue --alpn --server letsencrypt --force \
  -d zjzsenergy.com -d www.zjzsenergy.com -d game.zjzsenergy.com --keylength ec-256
sudo systemctl start nginx
sudo acme.sh --install-cert -d zjzsenergy.com --ecc \
  --key-file       /etc/nginx/ssl/game.zjzsenergy.com/privkey.pem \
  --fullchain-file /etc/nginx/ssl/game.zjzsenergy.com/fullchain.pem \
  --reloadcmd      "systemctl reload nginx"
```

注意：acme.sh 以首个 `-d` 作为配置目录名（这里是 `zjzsenergy.com_ecc`），换 `-d` 顺序会另建一份配置，续期会重复。

## DNS 结构

- `zjzsenergy.com` / `www.zjzsenergy.com` → A `106.14.86.17`
- `game.zjzsenergy.com` → CNAME `www.zjzsenergy.com`
- nginx 按 Host 分流，CNAME 不改变 Host 头，两站点互不影响

> 若日后 www 接入 CDN（Cloudflare / 阿里云 CDN），CNAME 到 www 的 game 会跟着指过去，
> 但 CDN 不认未配置的加速域名（会报 1001 / 域名未接入）。届时需把 game 也加进 CDN，或改回 A 记录。
