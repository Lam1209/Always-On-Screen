#!/bin/bash
# Chạy AOD X trong SpringBoard thật của iOS Simulator. Kết quả nằm trong thư mục out/.
OUT="$PWD/out"; mkdir -p "$OUT"; exec > >(tee "$OUT/run.log") 2>&1
date; sw_vers | tr '\n' ' '; uname -m; df -h / | tail -1; xcodebuild -version | tr '\n' ' '
have() { xcrun simctl list runtimes | grep -q "iOS $1 "; }
command -v xcodes >/dev/null || { curl -fsSL -o /tmp/xcodes.zip "$(curl -fsSL https://api.github.com/repos/XcodesOrg/xcodes/releases/latest | grep -o 'https://[^"]*xcodes.zip' | head -1)" && unzip -oq /tmp/xcodes.zip -d /tmp/xcodes && export PATH="/tmp/xcodes:$PATH"; }
for v in $RUNTIMES; do have "$v" || { echo "=== cài iOS $v"; date; sudo "$(command -v xcodes)" runtimes install "iOS $v" --no-color 2>&1 | tail -2; date; }; done

SDK=$(xcrun --sdk iphonesimulator --show-sdk-path); A="$(uname -m)-apple-ios15.0-simulator"
build() { clang -target "$A" -isysroot "$SDK" -fobjc-arc -dynamiclib -Wno-everything -DAOD_VERSION="\"$1\"" -framework UIKit -framework Foundation -framework QuartzCore -framework CoreGraphics -framework CoreMotion \
  "lab2/$1.m" lab2/support.m lab2/BackBoardServices.tbd -o "/tmp/$1.dylib" && codesign -f -s - "/tmp/$1.dylib" && echo "đã biên dịch $1"; }
for f in lab2/Tweak*Sim.m; do build "$(basename "$f" .m)"; done
cat > /tmp/push.apns <<'P'
{"aps":{"alert":{"title":"Thử thông báo","body":"Dòng này để kiểm tra danh sách thông báo."},"sound":"default"}}
P

run() { # run <tên> <kiểu máy> <iOS> <bản tweak>
  local name="$1" type="$2" os="$3" lib="/tmp/${4:-TweakSim}.dylib" dir="/tmp/aodx-$1"; rm -rf "$dir"; mkdir -p "$dir" "$OUT/$name"
  local udid; udid=$(xcrun simctl create "$name" "$type" "com.apple.CoreSimulator.SimRuntime.iOS-${os//./-}") || { echo "không tạo được $name"; return; }
  echo "=== $name $udid"; date
  # lần đầu không có tweak để iOS dựng dữ liệu, lần sau mới chèn tweak
  xcrun simctl boot "$udid"; xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1; sleep 5
  [ -n "$PREFS" ] && for kv in $PREFS; do xcrun simctl spawn "$udid" defaults write com.aodx.tweak "${kv%%=*}" -float "${kv#*=}"; done
  xcrun simctl shutdown "$udid"; sleep 2
  SIMCTL_CHILD_AODX_DIR="$dir" SIMCTL_CHILD_DYLD_INSERT_LIBRARIES="$lib" xcrun simctl boot "$udid"
  sleep 4; xcrun simctl spawn "$udid" log stream --level debug --style compact --predicate 'process == "SpringBoard" AND subsystem CONTAINS "SpringBoard"' > "$dir/log.txt" 2>&1 & local stream=$!
  ( sleep 20; exec xcrun simctl io "$udid" recordVideo --codec h264 --force "$dir/video.mp4" ) >/dev/null 2>&1 & local video=$!
  for i in $(seq 1 1100); do
    if [ "$i" = 240 ] && [ ! -e "$dir/trace.txt" ]; then echo "!!!! SpringBoard không chạy với tweak"; break; fi
    for w in "$dir"/want-*; do [ -e "$w" ] || continue; n=$(basename "$w"); n=${n#want-}; rm -f "$w"; xcrun simctl io "$udid" screenshot --type=png "$dir/$n.png" >/dev/null 2>&1; done
    if [ -e "$dir/ask" ]; then q=$(cat "$dir/ask"); rm -f "$dir/ask"; case "$q" in
      push) xcrun simctl push "$udid" com.apple.MobileSMS /tmp/push.apns;; app) xcrun simctl launch "$udid" com.apple.Preferences;; esac; fi
    [ -e "$dir/done" ] && break; sleep 0.25
  done
  kill -INT $video 2>/dev/null; pkill -INT -f "recordVideo.*$name" ; sleep 4; kill $stream 2>/dev/null
  echo "xong $name: $(ls "$dir" | tr '\n' ' ')"; date
  ls -t ~/Library/Logs/DiagnosticReports 2>/dev/null | head -12; head -c 600 "$dir/log.txt"
  for c in $(ls -t ~/Library/Logs/DiagnosticReports/*.ips 2>/dev/null | head -3); do cp "$c" "$OUT/$name/"; rm -f "$c"; done
  cp "$dir"/trace.txt "$dir"/nhatky.txt "$OUT/$name/" 2>/dev/null; grep -aE "acklight|LockScreenManager|lockUI|CoverSheet|Wake|leep|unlock|dim" "$dir/log.txt" | tail -700 | cut -c1-300 > "$OUT/$name/log.txt"
  for p in "$dir"/*.png; do sips -Z 700 "$p" --out "$OUT/$name/$(basename "$p")" >/dev/null 2>&1; done
  [ -f "$dir/video.mp4" ] && [ "$(stat -f %z "$dir/video.mp4")" -lt 45000000 ] && cp "$dir/video.mp4" "$OUT/$name/"
  xcrun simctl shutdown "$udid"; xcrun simctl delete "$udid"
}
eval "$PLAN"
date; ls -la "$OUT"/*
