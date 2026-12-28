# Từ bản dịch ngược của lldb, chỉ giữ tên phương thức và danh sách hàm/selector mà nó gọi.
import re,sys
for l in open(sys.argv[1],encoding='utf-8',errors='replace'):
    m=re.match(r"^(?:\S+`)?([+-]\[[^\]]+\]|__\S+block_invoke\S*)[:<]?.*:?$",l.strip())
    if re.match(r'^\S+`',l) and l.rstrip().endswith(':'): print('\n## '+l.strip().split('`',1)[1]); continue
    m=re.search(r'<\+(\d+)>:\s+(\S+)\s+(.*)$',l)
    if not m: 
        if 'error' in l: print('!! '+l.strip()[:160])
        continue
    op,rest=m.group(2),m.group(3)
    c=re.search(r';\s*(.*)$',rest)
    if (op.startswith(('call','jmp')) or op in ('bl','b','blr','braa','blraa')) and c and 'objc_msgSend' not in c.group(1) and not re.search(r'<\+\d+>',c.group(1)): print('   gọi',c.group(1)[:150])
    elif c and re.search(r'"[^"]*"',c.group(1)): print('   ',c.group(1)[:150])
    elif op.startswith(('ucomis','cvt','movsd','movss','xorps','cmp','test','j','fcmp','fcvt','fmov','cb','tb','b.')): print('      ',op,rest[:90])
