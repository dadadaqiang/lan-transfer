#!/bin/bash
# 清理端口转发规则

echo ""
echo "  🧹 清理 LAN Transfer 端口转发"
echo "  ─────────────────────────────"
echo ""

/mnt/c/Windows/System32/netsh.exe interface portproxy delete v4tov4 listenport=3000 2>/dev/null && echo "  ✅ 端口转发已删除" || echo "  ❌ 删除失败（可能需要管理员权限）"

/mnt/c/Windows/System32/netsh.exe advfirewall firewall delete rule name="LAN Transfer (3000)" 2>/dev/null && echo "  ✅ 防火墙规则已删除" || echo "  ❌ 删除防火墙规则失败"

echo ""
echo "  验证:"
/mnt/c/Windows/System32/netsh.exe interface portproxy show v4tov4 2>/dev/null | grep "3000" || echo "  ✅ 3000 端口已无转发规则"
echo ""
