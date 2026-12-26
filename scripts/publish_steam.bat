@echo off
setlocal
chcp 65001 >nul

echo ============================================================
echo   Civ 6 MP_QoL_Pack - Windows Steam Workshop Publisher
echo ============================================================
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0publish_steam.ps1" %*
set "EXIT_CODE=%ERRORLEVEL%"

echo.
if not "%EXIT_CODE%"=="0" (
    echo [ERROR] Script exited with code %EXIT_CODE%.
) else (
    echo [DONE] Finished successfully.
)

if "%~1"=="" pause
exit /b %EXIT_CODE%
