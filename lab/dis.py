# Chạy trong lldb: liệt kê hàm và selector mà từng hàm gọi, và tìm mọi nơi gọi tới vài hàm C của tấm nền.
import lldb, re, struct, os
def cstr(p, a):
    e = lldb.SBError(); s = p.ReadCStringFromMemory(a, 200, e); return s if e.Success() else None
def ptr(p, a):
    e = lldb.SBError(); v = p.ReadPointerFromMemory(a, e); return v if e.Success() else None
def symname(t, a):
    s = t.ResolveLoadAddress(a).GetSymbol(); return s.GetName() if s.IsValid() else None
def body(t, p, sym, out):
    regs = {}; out.write('\n## %s\n' % sym.GetName())
    ins = sym.GetInstructions(t)
    for i in range(min(ins.GetSize(), 900)):
        n = ins.GetInstructionAtIndex(i); a = n.GetAddress().GetLoadAddress(t); m = n.GetMnemonic(t); o = n.GetOperands(t); c = n.GetComment(t) or ''
        off = a - sym.GetStartAddress().GetLoadAddress(t)
        if m == 'adrp':
            r = re.match(r'(x\d+), (-?\d+)', o)
            if r: regs[r.group(1)] = ((a & ~0xfff) + int(r.group(2)) * 4096)
            continue
        r = re.match(r'(x\d+), \[(x\d+), #(0x[0-9a-f]+|\d+)\]', o) if m == 'ldr' else None
        if r and r.group(2) in regs:
            v = ptr(p, regs[r.group(2)] + int(r.group(3), 0)); regs[r.group(1)] = v
            if v:
                s = cstr(p, v)
                if s and re.match(r'^[A-Za-z_][\w:]*$', s) and r.group(1) == 'x1': regs['sel'] = s
            continue
        r = re.match(r'(x\d+), (x\d+), #(0x[0-9a-f]+|\d+)$', o) if m == 'add' else None
        if r and r.group(2) in regs and regs[r.group(2)]:
            regs[r.group(1)] = regs[r.group(2)] + int(r.group(3), 0); s = symname(t, regs[r.group(1)])
            if s and ('block' in s or 'descriptor' in s): out.write('   %5d  khối %s\n' % (off, s))
            continue
        if m in ('bl', 'b', 'call', 'callq', 'jmp', 'blr', 'br'):
            r = re.search(r'0x[0-9a-f]+', o); name = symname(t, int(r.group(0), 16)) if r and m not in ('blr', 'br') else None
            if m == 'b' and name == sym.GetName(): out.write('   %5d  b +%d\n' % (off, int(r.group(0), 16) - sym.GetStartAddress().GetLoadAddress(t))); continue
            name = name or c or o
            if re.search(r'objc_(retain|release|autorelease|claim|unsafeClaim|storeStrong|alloc_init|opt_)', name) or 'stack_chk' in name: continue
            if name.startswith('objc_msgSend') and '$' not in name: name = '[%s]' % regs.pop('sel', '?')
            out.write('   %5d  %s %s\n' % (off, 'gọi' if m not in ('b', 'jmp') else 'nhảy', name))
        elif m.startswith(('fcmp', 'cbz', 'cbnz', 'tbz', 'tbnz', 'b.', 'fmov', 'cmp', 'ccmp', 'fccmp', 'csel', 'cset', 'j', 'ucomi', 'test')):
            r = re.search(r'0x[0-9a-f]{6,}', o); 
            if r: o = o.replace(r.group(0), '+%d' % (int(r.group(0), 16) - sym.GetStartAddress().GetLoadAddress(t)))
            out.write('   %5d     %s %s\n' % (off, m, o))
def dis(debugger, command, result, internal):
    path, listing = command.split(); t = debugger.GetSelectedTarget(); p = t.GetProcess(); out = open(path, 'w')
    for line in open(listing):
        q = line.strip()
        if not q: continue
        if q.startswith('~'):
            found = t.FindGlobalFunctions(q[1:], 40, lldb.eMatchTypeRegex)
        else: found = t.FindSymbols(q)
        seen = set()
        for k in range(found.GetSize()):
            s = found.GetContextAtIndex(k).GetSymbol()
            if not s.IsValid() or s.GetType() != lldb.eSymbolTypeCode: continue
            a = s.GetStartAddress().GetLoadAddress(t)
            if a in seen: continue
            seen.add(a); body(t, p, s, out)
        if not seen: out.write('\n## KHÔNG THẤY %s\n' % q)
    out.close()
def callers(debugger, command, result, internal):
    path, names = command.split(' ', 1); t = debugger.GetSelectedTarget(); p = t.GetProcess(); out = open(path, 'w'); want = {}
    for n in names.split():
        f = t.FindSymbols(n)
        for k in range(f.GetSize()):
            s = f.GetContextAtIndex(k).GetSymbol()
            if s.IsValid(): want[s.GetStartAddress().GetLoadAddress(t)] = n
    for m in t.module_iter():
        base = m.GetFileSpec().GetFilename(); d = m.GetFileSpec().GetDirectory() or ''
        if base not in ('SpringBoard', 'CoverSheet', 'SpringBoardFoundation', 'SpringBoardUIServices') or 'Frameworks' not in d: continue
        text = m.FindSection('__TEXT').FindSubSection('__text'); a0 = text.GetLoadAddress(t); size = text.GetByteSize(); e = lldb.SBError()
        data = p.ReadMemory(a0, size, e)
        out.write('# %s %x %d %s\n' % (base, a0, size, e.GetCString()))
        if not e.Success(): continue
        hits = []
        if 'arm64' in t.GetTriple():
            for i, w in enumerate(struct.unpack('<%dI' % (len(data) // 4), data[:len(data) // 4 * 4])):
                if (w & 0x7c000000) == 0x14000000:
                    imm = w & 0x3ffffff; imm = imm - (1 << 26) if imm & (1 << 25) else imm
                    dst = a0 + i * 4 + imm * 4
                    if dst in want: hits.append((a0 + i * 4, want[dst]))
        else:
            i = data.find(b'\xe8')
            while i >= 0 and i + 5 <= len(data):
                dst = a0 + i + 5 + struct.unpack('<i', data[i + 1:i + 5])[0]
                if dst in want: hits.append((a0 + i, want[dst]))
                i = data.find(b'\xe8', i + 1)
        for a, n in hits: out.write('%s <- %s\n' % (n, symname(t, a)))
    out.close()
def __lldb_init_module(debugger, internal):
    debugger.HandleCommand('command script add -f dis.dis aodis'); debugger.HandleCommand('command script add -f dis.callers aocallers')
