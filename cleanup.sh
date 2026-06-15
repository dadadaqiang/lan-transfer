#!/bin/bash
# 移除 LAN Transfer 的端口转发和防火墙规则

PORT=3000

echo "🧹 正在清理端口转发规则..."

/mnt/c/Windows/System32/netsh.exe interface portproxy delete v4tov4 \
  listenport=$PORT listenaddress=0.0.0.0 2>/dev/null

/mnt/c/Windows/System32/netsh.exe advfirewall firewall delete rule \
  name="LAN Transfer ($PORT)" 2>/dev/null

echo "✅ 清理完成"
