#!/bin/bash
# LAN Transfer 一键启动脚本
# 自动配置 Windows 端口转发，让局域网设备可访问 WSL 中的服务

PORT=3000
WSL_IP=$(hostname -I | awk '{print $1}')

echo ""
echo "  📡 LAN Transfer 启动脚本"
echo "  ─────────────────────────"
echo "  WSL IP: $WSL_IP"
echo "  端口:   $PORT"
echo ""

# 尝试配置端口转发（需要 Windows 管理员权限）
setup_proxy() {
  local existing
  existing=$(/mnt/c/Windows/System32/netsh.exe interface portproxy show v4tov4 2>/dev/null | grep -c "$PORT" || true)

  if [ "$existing" -eq 0 ]; then
    echo "  🔧 正在配置 Windows 端口转发..."
    /mnt/c/Windows/System32/netsh.exe interface portproxy add v4tov4 \
      listenport=$PORT listenaddress=0.0.0.0 connectport=$PORT connectaddress=$WSL_IP 2>/dev/null
    /mnt/c/Windows/System32/netsh.exe advfirewall firewall add rule \
      name="LAN Transfer ($PORT)" dir=in action=allow protocol=TCP localport=$PORT 2>/dev/null
    echo "  ✅ 端口转发已配置"
  else
    /mnt/c/Windows/System32/netsh.exe interface portproxy set v4tov4 \
      listenport=$PORT listenaddress=0.0.0.0 connectport=$PORT connectaddress=$WSL_IP 2>/dev/null
    echo "  ✅ 端口转发已更新"
  fi
}

# 检测是否已有权限
proxy_ok=false
/mnt/c/Windows/System32/netsh.exe interface portproxy show v4tov4 >/dev/null 2>&1 && proxy_ok=true

if [ "$proxy_ok" = true ]; then
  setup_proxy
else
  echo "  ⚠️  端口转发需要 Windows 管理员权限"
  echo "  ⚠️  请以管理员身份运行 Windows Terminal，再执行此脚本"
  echo "  ⚠️  或者手动在 Windows 管理员 CMD 中运行："
  echo "     netsh interface portproxy add v4tov4 listenport=$PORT listenaddress=0.0.0.0 connectport=$PORT connectaddress=$WSL_IP"
  echo "     netsh advfirewall firewall add rule name=\"LAN Transfer\" dir=in action=allow protocol=TCP localport=$PORT"
  echo ""
fi

# 获取 Windows 局域网 IP
WIN_IP=$(/mnt/c/Windows/System32/cmd.exe /c "ipconfig" 2>/dev/null | \
  grep -oP '\d+\.\d+\.\d+\.\d+' | grep -v '^127\.' | grep -v '^172\.' | head -1)

echo ""
echo "  ━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  🌐 本机访问:    http://localhost:$PORT"
echo "  📡 局域网访问:  http://${WIN_IP}:$PORT"
echo ""
echo "  💡 其他设备(手机/电脑)浏览器打开局域网地址即可"
echo "  💡 按 Ctrl+C 停止服务"
echo "  ━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# 启动服务
cd "$(dirname "$0")"
node server.js
