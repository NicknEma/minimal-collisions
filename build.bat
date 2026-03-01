@echo off

set opts=-debug
set root=%cd%

if not exist build mkdir build
pushd build
odin build %root%/source %opts% -out:mc_debug.exe
popd
