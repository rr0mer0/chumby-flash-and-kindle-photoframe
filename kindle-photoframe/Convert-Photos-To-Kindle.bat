@echo off
title Kindle Photo Frame - Photo Converter
echo.
echo ========================================================
echo   Kindle Photo Frame - Easy Photo Converter (Crop Mode)
echo ========================================================
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Optimize-KindlePhotos.ps1" -Interactive %*
echo.
pause
