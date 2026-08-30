#!/bin/bash
# OW Workshop IDE — 服务器端部署脚本
# 用法: bash setup.sh /opt/ow-ide/ow-ide-deploy.zip
set -euo pipefail

ZIP="${1:-/opt/ow-ide/ow-ide-deploy.zip}"
APP_DIR=/opt/ow-ide
OLD_DIR=/var/www/workshop
PORT=3210

echo "===== 1/7 环境检查 ====="
node -v || { echo "Node.js 未安装，请先安装"; exit 1; }
command -v nginx >/dev/null && nginx -v || echo "(nginx 未安装，跳过)"
echo "磁盘剩余:"; df -h / | tail -1

echo "===== 2/7 备份旧站点 ====="
if [ -d "$OLD_DIR" ]; then
  echo "旧站点目录:"; ls -la "$OLD_DIR"
  du -sh "$OLD_DIR"
else
  echo "旧站点目录不存在: $OLD_DIR"
fi
# 保留一份 nginx 配置备份
[ -f /etc/nginx/nginx.conf ] && cp /etc/nginx/nginx.conf /etc/nginx/nginx.conf.bak.$(date +%s) && echo "nginx.conf 已备份"

echo "===== 3/7 解压部署包 ====="
mkdir -p "$APP_DIR"
cd "$APP_DIR"
unzip -oq "$ZIP" -d "$APP_DIR"
echo "解压完成，文件数: $(find "$APP_DIR" -type f | wc -l)"
ls -la "$APP_DIR"

echo "===== 4/7 权限与目录检查 ====="
chmod -R 755 "$APP_DIR"
[ -f "$APP_DIR/server.js" ] || { echo "缺少 server.js，解压异常"; exit 1; }
[ -d "$APP_DIR/.next" ] || { echo "缺少 .next，解压异常"; exit 1; }
[ -f "$APP_DIR/public/model_data.json" ] && echo "model_data.json: $(du -h "$APP_DIR/public/model_data.json" | cut -f1)"

echo "===== 5/7 配置 systemd 服务 ====="
cat > /etc/systemd/system/ow-ide.service <<EOF
[Unit]
Description=OW Workshop IDE
After=network.target

[Service]
Type=simple
WorkingDirectory=$APP_DIR
Environment=NODE_ENV=production
Environment=PORT=$PORT
Environment=HOSTNAME=0.0.0.0
ExecStart=/usr/bin/node $APP_DIR/server.js
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable ow-ide

echo "===== 6/7 启动服务 ====="
systemctl restart ow-ide
sleep 4
systemctl status ow-ide --no-pager | head -15
echo "--- 本地探测 ---"
curl -s -o /dev/null -w "http://127.0.0.1:$PORT/ => %{http_code}\n" --max-time 10 "http://127.0.0.1:$PORT/" || echo "探测失败"

echo "===== 7/7 完成 ====="
echo "应用目录: $APP_DIR"
echo "监听端口: $PORT"
echo "查看日志: journalctl -u ow-ide -f"
