@echo off
setlocal
chcp 65001 >nul
if not defined CANGJIE_HOME set "CANGJIE_HOME=D:\cangjie"
if not exist "%CANGJIE_HOME%\envsetup.bat" (
  echo Cangjie SDK 1.0.5 not found. Set CANGJIE_HOME to the SDK directory.
  exit /b 1
)
call "%CANGJIE_HOME%\envsetup.bat"
cd /d "%~dp0"
if not exist "bin\campus_ops.exe" (
  echo Build first with build.cmd from an ASCII-only directory.
  exit /b 1
)
"%~dp0bin\campus_ops.exe" %*
exit /b %ERRORLEVEL%
