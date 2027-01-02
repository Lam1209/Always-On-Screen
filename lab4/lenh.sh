SO=3
case "$MAY" in ip16) tao ip16 "iPhone X" com.apple.CoreSimulator.SimRuntime.iOS-16-4;; ip15) tao ip15 "iPhone 8" com.apple.CoreSimulator.SimRuntime.iOS-15-5;; esac
[ -n "$UDID" ] || exit 0
. lab4/chung.sh; bienquay
muc r-1 quay r-1
muc r-60 quay r-60 LR_60=1
muc r-lap laplr r-lap
