@echo off
chcp 65001 >nul
echo ============================================
echo   LAN Transfer - 端口转发配置
echo ============================================
echo.

:: 获取当前 WSL 的 IP
for /f "tokens=*" %%i in ('wsl hostname -I') do set WSL_IP=%%i
if "%WSL_IP%"=="" (
    echo [错误] 无法获取 WSL IP，请确保 WSL 正在运行
    pause
    exit /b 1
)
echo WSL IP: %WSL_IP%

:: 清除旧的转发规则
netsh interface portproxy delete v4tov4 listenport=3000 listenaddress=0.0.0.0 >nul 2>&1

:: 添加端口转发
echo.
echo 正在添加端口转发规则: 0.0.0.0:3000 → %WSL_IP%:3000
netsh interface portproxy add v4tov4 listenport=3000 listenaddress=0.0.0.0 connectport=3000 connectaddress=%WSL_IP%
if %errorlevel% neq 0 (
    echo [错误] 添加端口转发失败，请以管理员身份运行此脚本！
    pause
    exit /b 1
)

:: 添加防火墙规则
echo.
echo 正在添加防火墙规则...
netsh advfirewall firewall add rule name="LAN Transfer (3000)" dir=in action=allow protocol=TCP localport=3000 >nul 2>&1
netsh advfirewall firewall set rule name="LAN Transfer (3000)" new action=allow >nul 2>&1

:: 获取 Windows 局域网 IP
for /f "tokens=3 delims=: " %%i in ('netsh interface ip show address ^| findstr "192\." ^| findstr /v "172\."') do set WIN_IP=%%i
if "%WIN_IP%"=="" set WIN_IP=请查看

echo.
echo ============================================
echo   配置完成！
echo.
echo   局域网设备请访问: http://%WIN_IP%:3000
echo ============================================
echo.

:: 验证
netsh interface portproxy show v4tov4 | findstr "3000"
echo.
pause
