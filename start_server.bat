@echo off
title Clinical Expert System Web API
echo 🚀 Starting Clinical Expert System Web Server...
echo.
swipl -s web_api.pl -g start_server -t halt
pause
