@echo off
rem Recompile GuildTool.exe (Python 3.11 + pip install --user pywebview pyinstaller)
cd /d "%~dp0"
python -m PyInstaller --noconfirm --onefile --windowed --name GuildTool --icon icon.ico --add-data "web;web" --add-data "cloud.json;." --exclude-module numpy --distpath dist --workpath "%TEMP%\rpbuild" --specpath "%TEMP%\rpbuild" app.py
pause
