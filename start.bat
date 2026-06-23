@echo off
title LAN Transfer
echo ============================================
echo   LAN Transfer - LAN File Transfer Tool
echo   Pure Node.js, no WSL required
echo ============================================
echo.
echo To change port, press Ctrl+C and run:
echo   set PORT=3001 ^&^& start.bat
echo.
echo Press Ctrl+C to stop the server
echo ============================================
echo.

node server.js

echo.
pause
