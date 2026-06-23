@echo off
chcp 65001 >nul
echo ============================================
echo   清理 LAN Transfer 端口转发与防火墙规则
echo ============================================
echo.

:: 删除端口转发
echo 正在清理端口转发...
netsh interface portproxy delete v4tov4 listenport=3000 >nul 2>&1
echo [OK] 端口转发已删除

:: 删除防火墙规则
echo 正在清理防火墙规则...
netsh advfirewall firewall delete rule name="LAN Transfer (3000)" >nul 2>&1
echo [OK] 防火墙规则已删除

echo.
echo 验证：
netsh interface portproxy show v4tov4 | findstr "3000"
if %errorlevel% neq 0 echo [OK] 3000 端口转发已完全清理

echo.
pause
