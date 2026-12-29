#!/bin/bash
# Vòng lặp trên máy macOS: cài iOS một lần, rồi làm lần lượt từng lệnh (lab3/lenh.sh) được đẩy lên nhánh thu-nghiem.
# Đợi quá NGHI giây mà không có lệnh mới thì trả máy.
export NHANH="ket-qua-$MAY-$OS-$LAN"; KQ=/tmp/ketqua; mkdir -p "$KQ"; exec > >(tee -a "$KQ/may.log") 2>&1
date; sw_vers | tr '\n' ' '; uname -m; sysctl -n hw.ncpu hw.memsize | tr '\n' ' '; df -h / | tail -1; xcodebuild -version | tr '\n' ' '
have() { xcrun simctl list runtimes | grep -q "iOS $1 "; }
command -v xcodes >/dev/null || { curl -fsSL -o /tmp/xcodes.zip "$(curl -fsSL https://api.github.com/repos/XcodesOrg/xcodes/releases/latest | grep -o 'https://[^"]*xcodes.zip' | head -1)" && unzip -oq /tmp/xcodes.zip -d /tmp/xcodes && export PATH="/tmp/xcodes:$PATH"; }
for v in $RUNTIME; do have "$v" || { echo "=== cài iOS $v"; date; sudo "$(command -v xcodes)" runtimes install "iOS $v" --no-color 2>&1 | tail -2; date; }; done
( . lab3/ham.sh; gui )  # báo là máy đã sẵn sàng
cu=""; luc=$SECONDS
while [ $SECONDS -lt "${TONG:-7200}" ] && [ $((SECONDS - luc)) -lt "${NGHI:-2100}" ]; do
  git fetch -q --depth 1 origin thu-nghiem && git checkout -q -f FETCH_HEAD; moi=$(git rev-parse HEAD:lab3)
  if [ "$moi" != "$cu" ]; then
    cu=$moi; so=$(sed -n 's/^SO=//p' lab3/lenh.sh | head -1); echo "=== lệnh $so ($moi)"; date
    ( export OUT="$KQ/l$so"; mkdir -p "$OUT"; . lab3/ham.sh; dich; . lab3/lenh.sh; gui ) > >(tee "$KQ/lenh-$so.log") 2>&1
    echo "=== xong lệnh $so"; date; luc=$SECONDS
  fi
  sleep 8
done
echo "=== nghỉ"; date; ( . lab3/ham.sh; gui )
