@echo off
setlocal
call "C:\Program Files\Microsoft Visual Studio\18\Professional\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
cd /d "%~dp0"
if not exist build mkdir build
rc /nologo /fo build\MacStream.res app.rc || exit /b 1
cl /nologo /std:c++20 /O2 /EHsc /W4 /utf-8 /MT /DUNICODE /D_UNICODE /Fo:build\ src\*.cpp build\MacStream.res /Fe:build\MacStream.exe ^
   /link /SUBSYSTEM:WINDOWS d3d11.lib dxgi.lib mfplat.lib mfuuid.lib wmcodecdspuuid.lib strmiids.lib ^
   d3dcompiler.lib ws2_32.lib iphlpapi.lib bcrypt.lib user32.lib gdi32.lib ole32.lib imm32.lib shell32.lib
