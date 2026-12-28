"""Maintainer tool. Read NDK sysroot/usr/lib or a test.sh output tree."""
import collections, pathlib, subprocess, re, sys
platform_libs = ('libandroid', 'liblog', 'libEGL', 'libGLESv2', 'libOpenSLES')
libs = ('libc', 'libdl', 'libm') + platform_libs

def collect(root, generated=False, platform=False):
    masks = collections.defaultdict(int)
    total = 0
    for i, arch in enumerate(('aarch64','x86_64')):
        for api in range(29,36):
            d = root / (f'{arch}-{api}/stubs' if generated else f'{arch}-linux-android/{api}')
            for lib in libs:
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
                    if lib in platform_libs:
                        assert '@' not in sym and kind in ('FUNC', 'OBJECT'), row
                        name, version = sym, '-'
                    else:
                        name, version = sym.split('@@')
                        assert re.fullmatch(r'LIBC\w*',version), row
                    assert bind=='GLOBAL' and vis=='DEFAULT' and ndx!='UND' and name not in names, row
                    assert re.fullmatch(r'[a-zA-Z_][a-zA-Z_0-9]*',name), row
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
    print(total, 'exports checked across', 14 * len(libs), 'shared libraries', file=sys.stderr)
    prev=None
    for (lib,version,kind,name),mask in sorted(masks.items()):
        if platform:
            if version != '-':
                continue
            # Both architectures must export the same symbols from this API onward.
            first = (mask & -mask).bit_length() - 1
            levels = (1 << 7) - (1 << first)
            assert first < 7 and mask == (levels | (levels << 7)), (name, mask)
            suffix = '' if kind == 'F' else f' {kind}'
            yield f'{lib} {29+first} {name}{suffix}\n'
            continue
        group=(lib,version,kind,mask)
        if group!=prev:
            yield f'!{lib} {version} {kind} {mask:x}\n'
            prev=group
        yield name+'\n'
if __name__=='__main__':
    sys.stdout.writelines(collect(pathlib.Path(sys.argv[1]),'--generated' in sys.argv, '--platform' in sys.argv))
