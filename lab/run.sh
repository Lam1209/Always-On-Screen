#!/bin/bash
# Chạy máy dò trong SpringBoard của iOS Simulator. Kết quả nằm trong thư mục out/.
OUT="$PWD/out"; mkdir -p "$OUT"; exec > >(tee "$OUT/run.log") 2>&1
date; sw_vers; csrutil status; sysctl -n hw.ncpu hw.memsize; df -h / | tail -1; ls -d /Applications/Xcode*.app; xcodebuild -version
xcrun simctl list runtimes
RUNTIMES="${RUNTIMES:-15.5 16.4}"
have() { xcrun simctl list runtimes | grep -q "iOS $1 "; }
if ! command -v xcodes >/dev/null; then
  curl -fsSL -o /tmp/xcodes.zip "$(curl -fsSL https://api.github.com/repos/XcodesOrg/xcodes/releases/latest | grep -o 'https://[^"]*xcodes.zip' | head -1)" && unzip -oq /tmp/xcodes.zip -d /tmp/xcodes && export PATH="/tmp/xcodes:$PATH"
fi
command -v xcodes && xcodes version
xcodes runtimes 2>&1 | grep -E "iOS (15|16)" | head -20
for v in $RUNTIMES; do
  have "$v" && continue
  echo "=== cài iOS $v"; time sudo "$(command -v xcodes)" runtimes install "iOS $v" --no-color 2>&1 | tail -5; df -h / | tail -1
done
xcrun simctl list runtimes; xcrun simctl runtime list 2>&1 | head -30

SDK=$(xcrun --sdk iphonesimulator --show-sdk-path); echo "SDK $SDK"
clang -target "$(uname -m)-apple-ios15.0-simulator" -isysroot "$SDK" -fobjc-arc -dynamiclib -Wno-everything -framework UIKit -framework Foundation -framework QuartzCore -framework CoreGraphics lab/probe.m -o /tmp/probe.dylib && codesign -f -s - /tmp/probe.dylib && echo "đã biên dịch máy dò"

run() { # run <tên> <kiểu máy> <iOS>
  local name="$1" type="$2" os="$3" dir="/tmp/aodx-$1"; rm -rf "$dir"; mkdir -p "$dir" "$OUT/$name"
  local udid; udid=$(xcrun simctl create "$name" "$type" "com.apple.CoreSimulator.SimRuntime.iOS-${os//./-}") || { echo "không tạo được $name"; return; }
  echo "=== $name $udid"; date
  SIMCTL_CHILD_AODX_DIR="$dir" SIMCTL_CHILD_DYLD_INSERT_LIBRARIES=/tmp/probe.dylib xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b | tail -3 &
  sleep 5; xcrun simctl spawn "$udid" log stream --level debug --style compact --predicate 'process == "SpringBoard" AND subsystem CONTAINS "SpringBoard"' > "$dir/log.txt" 2>&1 &
  local stream=$!
  for i in $(seq 1 700); do
    for w in "$dir"/want-*; do [ -e "$w" ] || continue; n=$(basename "$w"); n=${n#want-}; rm -f "$w"; xcrun simctl io "$udid" screenshot --type=png "$dir/$n.png" >/dev/null 2>&1; done
    [ -e "$dir/done" ] && break; sleep 0.3
  done
  echo "xong $name: $(ls "$dir" | tr '\n' ' ')"; date
  local pid; pid=$(pgrep -f "RuntimeRoot/System/Library/CoreServices/SpringBoard.app/SpringBoard" | head -1)
  if [ -n "$pid" ] && [ -f "lab/list-$os.txt" ] && [ ! -e "/tmp/da-xem-$os" ]; then
    touch "/tmp/da-xem-$os"
    lldb --batch -p "$pid" -o "command script import lab/dis.py" -o "aodis $OUT/$name/ham.txt lab/list-$os.txt" -o "aocallers $OUT/$name/noi-goi.txt SBGetBacklightFactor SBGetLastBacklightFactor SBAnimateBacklightToFactor SBSetBacklightFactor SBSetBacklightFactorPending BKSHIDServicesGetBacklightFactor BKSHIDServicesSetBacklightFactorPending BKSHIDServicesSetBacklightFactorWithFadeDuration BKSHIDServicesSetBacklightFactorWithFadeDurationSilently BKSDisplayServicesSetScreenBlanked BKSDisplayServicesWillUnblank" > "$OUT/$name/lldb.txt" 2>&1; tail -5 "$OUT/$name/lldb.txt"
  fi
  kill $stream; cp "$dir/trace.txt" "$OUT/$name/"; grep -aE "acklight|Lock|lock|CoverSheet|cover sheet|Wake|wake|leep" "$dir/log.txt" | tail -900 | cut -c1-420 > "$OUT/$name/log.txt"
  for p in "$dir"/*.png; do sips -Z 700 "$p" --out "$OUT/$name/$(basename "$p")" >/dev/null 2>&1; done
  xcrun simctl shutdown "$udid"; xcrun simctl delete "$udid"
}
run iphone8-15 "iPhone 8" 15.5
run iphonex-16 "iPhone X" 16.4
date; ls -R "$OUT" | head -60
