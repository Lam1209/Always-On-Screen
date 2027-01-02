SO=2
case "$MAY" in ip16) tao ip16 "iPhone X" com.apple.CoreSimulator.SimRuntime.iOS-16-4;; ip15) tao ip15 "iPhone 8" com.apple.CoreSimulator.SimRuntime.iOS-15-5;; esac
[ -n "$UDID" ] || exit 0
. lab4/chung.sh; bienquay
muc lap-1 laplr lap-1
muc lap-khongquay laplr lap-khongquay LR_KHONGQUAY=1
muc lap-khongaod laplr lap-khongaod LR_KHONGAOD=1
muc r-1 quay r-1
