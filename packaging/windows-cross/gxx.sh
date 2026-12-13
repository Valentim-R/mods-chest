#!/bin/sh
# Embrulho do g++ MinGW pro build Windows: headers com maiúscula + avisos não viram erro (só neste build)
exec x86_64-w64-mingw32-g++ -I/home/valentim/Projetos/andamento/prism-fork/windows/include-fix "$@" -Wno-error
