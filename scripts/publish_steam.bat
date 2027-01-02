@echo off
setlocal
chcp 65001 >nul
set "PUBLISH_STEAM_FROM_BAT=1"

echo ============================================================
echo   Civ 6 MP_QoL_Pack - Windows Steam Workshop Publisher
echo ============================================================
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0publish_steam.ps1" %*
set "EXIT_CODE=%ERRORLEVEL%"

echo.
if not "%EXIT_CODE%"=="0" (
    echo [失败] 发布失败！脚本退出码: %EXIT_CODE%
) else (
    echo [成功] 执行完成！
)
echo.
pause
exit /b %EXIT_CODE%
