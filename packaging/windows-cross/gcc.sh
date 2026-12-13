#!/bin/sh
exec x86_64-w64-mingw32-gcc -I/home/valentim/Projetos/andamento/prism-fork/windows/include-fix "$@" -Wno-error
