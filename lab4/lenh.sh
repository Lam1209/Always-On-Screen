SO=5
case "$MAY" in ip16) tao ip16 "iPhone X" com.apple.CoreSimulator.SimRuntime.iOS-16-4;; ip15) tao ip15 "iPhone 8" com.apple.CoreSimulator.SimRuntime.iOS-15-5;; esac
[ -n "$UDID" ] || exit 0
. lab4/chung.sh
muc u-lr trang u-lr lr LRRootListController
muc u-sd trang u-sd sd SDRootListController
if [ "$MAY" = ip15 ]; then bienquay; muc s-1 quay s-1; muc s-lap laplr s-lap; fi
