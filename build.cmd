@echo off
setlocal
if not defined CANGJIE_HOME set "CANGJIE_HOME=D:\cangjie"
if not exist "%CANGJIE_HOME%\envsetup.bat" exit /b 1
call "%CANGJIE_HOME%\envsetup.bat"
cd /d "%~dp0"
cjpm build
if errorlevel 1 exit /b 1
if not exist "bin" mkdir "bin"
copy /y "target\release\bin\main.exe" "bin\campus_ops.exe" >nul
exit /b %ERRORLEVEL%
