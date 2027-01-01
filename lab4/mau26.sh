# Tìm mẫu ngày ngắn của iOS 26 cho từng ngôn ngữ trong các file chữ của hệ thống
mau26() { mkdir -p "$OUT/mau26"; R=$(ls -d /Library/Developer/CoreSimulator/Volumes/*/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS*26*/Contents/Resources/RuntimeRoot | tail -1); echo "$R"
python3 - "$R" > "$OUT/mau26/mau.txt" 2>&1 <<'P'
import sys,os,plistlib,json
R=sys.argv[1]; kq={}
for g in ("System/Library/PrivateFrameworks","System/Library/CoreServices","System/Library/Frameworks"):
    for d,_,fs in os.walk(os.path.join(R,g)):
        if not any(k in d for k in ("CoverSheet","SpringBoard","Poster","BaseBoard","Clock")): continue
        for f in fs:
            if not f.endswith((".loctable",".strings",".plist")): continue
            p=os.path.join(d,f)
            try: x=plistlib.load(open(p,"rb"))
            except Exception: continue
            def di(o,duong):
                if isinstance(o,dict):
                    for k,v in o.items(): di(v,duong+[str(k)])
                elif isinstance(o,str) and "EEE" in o: print(p[len(R):],"|","/".join(duong),"|",o)
            di(x,[])
P
  for f in CoverSheetKit SpringBoardFoundation CoverSheet BaseBoard PosterBoardUI PosterKit SpringBoardUIServices; do b="$R/System/Library/PrivateFrameworks/$f.framework/$f"; echo "### $f"; [ -e "$b" ] && strings -a "$b" | grep -E "EEE|DATE_FORMAT|DateFormat|MMMd|Abbreviat" | head -40; done >> "$OUT/mau26/mau.txt" 2>&1; wc -l "$OUT/mau26/mau.txt"; }
boky() { mkdir -p "$OUT/boky"; R=$(ls -d /Library/Developer/CoreSimulator/Volumes/*/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS*26*/Contents/Resources/RuntimeRoot | tail -1); python3 - "$R/System/Library/PrivateFrameworks/CoverSheetKit.framework" > "$OUT/boky/boky.txt" 2>&1 <<'P'
import sys,os,plistlib
for d,_,fs in os.walk(sys.argv[1]):
    for f in fs:
        if f.endswith((".loctable",".strings")):
            try: x=plistlib.load(open(os.path.join(d,f),"rb"))
            except Exception as e: print("không đọc được",f,e); continue
            def di(o,g):
                for k,v in o.items():
                    if isinstance(v,dict): di(v,g+[k])
                    elif k=="DATE_FORMAT_CHARACTERS_TO_OMIT": print(os.path.basename(d),f,"/".join(g),repr(v))
            di(x,[])
P
wc -l "$OUT/boky/boky.txt"; }
