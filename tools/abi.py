"""Maintainer tool. Read NDK sysroot/usr/lib or a test.sh output tree."""
import collections, pathlib, subprocess, re, sys
def collect(root, generated=False):
    masks = collections.defaultdict(int)
    total = 0
    for i, arch in enumerate(('aarch64','x86_64')):
        for api in range(29,36):
            d = root / (f'{arch}-{api}/stubs' if generated else f'{arch}-linux-android/{api}')
            for lib in ('libc','libdl','libm'):
                path = d / (lib+'.so')
                def elf(*opts):
                    return subprocess.check_output(['readelf','-W',*opts,path],text=True)
                dynamic = elf('-d')
                assert f'Library soname: [{lib}.so]' in dynamic and '(NEEDED)' not in dynamic, path
                names = set()
                for row in elf('--dyn-syms').splitlines():
                    fields = row.split()
                    if not fields or not fields[0].endswith(':') or not fields[0][:-1].isdigit() or fields[0]=='0:': continue
                    _, _, size, kind, bind, vis, ndx, sym = fields
                    name, version = sym.split('@@')
                    assert bind=='GLOBAL' and vis=='DEFAULT' and ndx!='UND' and name not in names, row
                    assert re.fullmatch(r'[a-zA-Z_][a-zA-Z_0-9]*',name) and re.fullmatch(r'LIBC\w*',version), row
                    names.add(name)
                    if kind=='FUNC':
                        assert int(size)==(8 if i==0 else 1)
                        tag='F'
                    else:
                        assert kind in ('OBJECT','TLS')
                        tag=kind[0]+size
                    masks[lib,version,tag,name] |= 1 << (7*i+api-29)
                    total+=1
                assert names, path
    print(total, 'exports checked across 42 shared libraries', file=sys.stderr)
    prev=None
    for (lib,version,kind,name),mask in sorted(masks.items()):
        group=(lib,version,kind,mask)
        if group!=prev:
            yield f'!{lib} {version} {kind} {mask:x}\n'
            prev=group
        yield name+'\n'
if __name__=='__main__':
    sys.stdout.writelines(collect(pathlib.Path(sys.argv[1]),sys.argv[2:]==['--generated']))
