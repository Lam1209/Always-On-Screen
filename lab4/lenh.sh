SO=1
case "$MAY" in ip16) tao ip16 "iPhone X" com.apple.CoreSimulator.SimRuntime.iOS-16-4;; ip15) tao ip15 "iPhone 8" com.apple.CoreSimulator.SimRuntime.iOS-15-5;; esac
[ -n "$UDID" ] || exit 0
. lab4/chung.sh; bienquay; muc quyen quyen
muc q-1 quay q-1
muc q-khong quay q-khong LR_KHONGAOD=1
muc q-60 quay q-60 LR_60=1
