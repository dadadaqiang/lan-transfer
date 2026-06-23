#!/bin/bash
# ⚠️  WSL 专用增强启动脚本
#
# 在 WSL2 环境下自动配置 Windows 端口转发，让局域网设备
# 可通过 Windows 主机的 IP 访问 WSL 中运行的服务。
#
# 如果你在其他平台（macOS / Linux / Windows 原生）运行，
# 直接执行以下命令即可（无需此脚本）：
#   npm start
#
# LAN Transfer 一键启动脚本 (WSL)
# 自动检测并配置 Windows 端口转发，让局域网设备可访问 WSL 中的服务

PORT=3000
WSL_IP=$(hostname -I | awk '{print $1}')

echo ""
echo "  📡 LAN Transfer 启动脚本"
echo "  ─────────────────────────"
echo "  WSL IP: $WSL_IP"
echo "  端口:   $PORT"
echo ""

# 获取 Windows 局域网 IP
WIN_IP=$(/mnt/c/Windows/System32/cmd.exe /c "ipconfig" 2>/dev/null | \
  grep -oP '\d+\.\d+\.\d+\.\d+' | grep -v '^127\.' | grep -v '^172\.' | head -1)

# 检测现有端口转发，检查 IP 是否正确
proxy_good=false
CURRENT_PROXY=$(/mnt/c/Windows/System32/netsh.exe interface portproxy show v4tov4 2>/dev/null | grep "3000")
if echo "$CURRENT_PROXY" | grep -q "$WSL_IP"; then
  proxy_good=true
fi

if [ "$proxy_good" = true ]; then
  echo "  ✅ 端口转发配置正确"
else
  echo "  ⚠️  端口转发需要更新"
  echo "  ⚠️  WSL IP 已变更！当前: $WSL_IP"
  echo ""
  echo "  请以管理员身份运行以下命令修复："
  echo ""
  echo "  ┌─────────────────────────────────────────────────────────┐"
  echo "  │ 1. 在 Windows 搜索框输入 cmd，右键"以管理员身份运行"    │"
  echo "  │ 2. 粘贴执行：                                           │"
  echo "  │    cd /d %USERPROFILE%\\lan-transfer                     │"
  echo "  │    setup-portforward.bat                                 │"
  echo "  └─────────────────────────────────────────────────────────┘"
  echo ""
  echo "  或者手动执行（一键修复）："
  echo "  ┌─────────────────────────────────────────────────────────┐"
  echo "  │ netsh interface portproxy set v4tov4                    │"
  echo "  │   listenport=3000 listenaddress=0.0.0.0                 │"
  echo "  │   connectport=3000 connectaddress=$WSL_IP              │"
  echo "  │                                                         │"
  echo "  │ netsh advfirewall firewall add rule                     │"
  echo "  │   name=\"LAN Transfer\" dir=in action=allow             │"
  echo "  │   protocol=TCP localport=3000                           │"
  echo "  └─────────────────────────────────────────────────────────┘"
  echo ""
fi

# 检查防火墙规则
FWRULE=$(/mnt/c/Windows/System32/netsh.exe advfirewall firewall show rule name="LAN Transfer*" 2>/dev/null | grep -c "Rule Name" || true)
if [ "$FWRULE" -eq 0 ]; then
  echo "  ⚠️  未检测到 Windows 防火墙规则（手机可能连不上）"
  echo "  ⚠️  请以管理员身份运行 setup-portforward.bat 解决"
  echo ""
fi

echo ""
echo "  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  🌐 本机访问:    http://localhost:$PORT"
echo "  📡 局域网访问:  http://${WIN_IP}:$PORT"
echo ""
if [ "$proxy_good" != true ]; then
  echo "  ⚠️  端口转发未更新，手机可能无法连接"
  echo "  ⚠️  请按上述指引以管理员身份运行 setup-portforward.bat"
else
  echo "  ✅ 手机/其他设备打开上面局域网地址即可"
fi
echo "  💡 按 Ctrl+C 停止服务"
echo "  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# 启动服务
cd "$(dirname "$0")" || exit 1
node server.js
