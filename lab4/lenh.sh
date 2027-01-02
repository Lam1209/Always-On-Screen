SO=4
case "$MAY" in ip16) tao ip16 "iPhone X" com.apple.CoreSimulator.SimRuntime.iOS-16-4;; ip15) tao ip15 "iPhone 8" com.apple.CoreSimulator.SimRuntime.iOS-15-5;; esac
[ -n "$UDID" ] || exit 0
. lab4/chung.sh; bienquay
muc t-lr trang t-lr lr LRRootListController
muc t-sd trang t-sd sd SDRootListController
if [ "$MAY" = ip16 ]; then tao nho "iPhone 8" com.apple.CoreSimulator.SimRuntime.iOS-16-4; muc s-1 quay s-1; else muc s-1 quay s-1; muc s-lap laplr s-lap; fi
