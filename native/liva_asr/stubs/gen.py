import sys,subprocess,re
d=sys.argv[1]; syms=[s for s in sys.argv[2].split()] if len(sys.argv)>2 else []
L={'c':[], 'm':[], 'dl':[], 'log':[], 'unwind':[]}
M=re.compile(r'^(exp|log|pow|sin|cos|tan|sqrt|cbrt|floor|ceil|round|trunc|fma|fmin|fmax|atan|asin|acos|tanh|erf|ldexp|hypot|rint|nearbyint|lrint|fabs|fmod)\w*f?$')
for s in syms:
    k='unwind' if s.startswith('_Unwind') else 'dl' if re.match(r'^dl(open|sym|close|error|addr|_iterate_phdr)$',s) else 'log' if s.startswith('__android_log') else 'm' if M.match(s) and not s.startswith('login') else 'c'
    L[k].append(s)
for k,v in L.items():
    src='#![no_std]\n#![allow(non_snake_case)]\n'+''.join(f'#[unsafe(no_mangle)] pub extern "C" fn {s}() {{}}\n' for s in v)+'#[panic_handler] fn p(_:&core::panic::PanicInfo)->!{loop{}}\n'
    open(f'{d}/{k}.rs','w').write(src)
    cmd=['rustc','--cap-lints','allow','--edition','2024','--target','aarch64-linux-android','-Cpanic=abort','-Copt-level=1','--crate-name','stub_'+k]
    if k=='unwind': cmd+=['--crate-type','staticlib',f'{d}/{k}.rs','-o',f'{d}/libunwind.a']
    else: cmd+=['--crate-type','cdylib',f'{d}/{k}.rs','-o',f'{d}/lib{k}.so','-Clinker='+sys.argv[0] if False else '-Clinker=/tmp/tc/lib/rustlib/x86_64-unknown-linux-gnu/bin/rust-lld',f'-Clink-arg=-soname=lib{k}.so']
    r=subprocess.run(cmd,capture_output=True,text=True)
    if r.returncode: print(k,r.stderr[-600:])
print({k:len(v) for k,v in L.items()})
