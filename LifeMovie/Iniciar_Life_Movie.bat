@echo off
setlocal
set "APP_ROOT=%~dp0"
if not exist "%APP_ROOT%LifeMovie.exe" (
  echo No se encontro LifeMovie.exe. Ejecuta este archivo desde el paquete portable completo.
  pause
  exit /b 1
)
start "" "%APP_ROOT%LifeMovie.exe" --path "%APP_ROOT%LifeMovie"
