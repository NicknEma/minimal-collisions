@echo off

set opts=-debug -keep-executable
set root=%cd%

if not exist build mkdir build
pushd build
odin run %root%/source %opts% -out:mc_debug.exe
popd
