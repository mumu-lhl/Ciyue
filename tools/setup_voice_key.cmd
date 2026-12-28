@echo off
setlocal
set "NoDefaultCurrentDirectoryInExePath=1"
if defined JAVA_HOME set "PATH=%JAVA_HOME%\bin;%PATH%"
where py.exe >nul 2>&1
if errorlevel 1 (
    python.exe -I "%~dp0setup_voice_key.py" %*
) else (
    py.exe -3 -I "%~dp0setup_voice_key.py" %*
)
exit /b %errorlevel%
