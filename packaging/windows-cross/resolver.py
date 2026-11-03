#!/usr/bin/env python3
# Resolve dependências de pacotes MSYS2 (ucrt64) pelo índice ucrt64.db e lista os arquivos pra baixar.
import sys, tarfile, re
db = tarfile.open(sys.argv[1])
pk = {}
prov = {}
for m in db.getmembers():
    if not m.name.endswith('/desc'): continue
    t = db.extractfile(m).read().decode()
    d = {}
    for blk in t.strip().split('\n\n'):
        lines = blk.strip().split('\n'); d[lines[0].strip('%')] = lines[1:]
    name = d['NAME'][0]; pk[name] = d
    for p in d.get('PROVIDES', []): prov[re.split('[<>=]', p)[0]] = name
want = [a if a.startswith('mingw-w64') else 'mingw-w64-ucrt-x86_64-' + a for a in sys.argv[2:]]
skip = {'mingw-w64-ucrt-x86_64-gcc-libs', 'mingw-w64-ucrt-x86_64-gcc', 'mingw-w64-ucrt-x86_64-python', 'mingw-w64-ucrt-x86_64-perl', 'mingw-w64-ucrt-x86_64-tcl', 'mingw-w64-ucrt-x86_64-tk'}
seen = set(); order = []
def visit(n):
    n = re.split('[<>=]', n)[0]
    n = n if n in pk else prov.get(n, n)
    if n in seen or n in skip: return
    seen.add(n)
    if n not in pk: print('FALTA', n, file=sys.stderr); return
    for dep in pk[n].get('DEPENDS', []): visit(dep)
    order.append(n)
for w in want: visit(w)
for n in order: print(pk[n]['FILENAME'][0])
