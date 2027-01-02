SO=4
. lab3/ham.sh; dich
case "$MAY" in ip16) tao ip16 "iPhone X" 16.4;; ip15) tao ip15 "iPhone 8" 15.5;; esac
[ -n "$UDID" ] || exit 0
muc4() { local n="$1"; shift; [ -e "/tmp/xong-$n" ] && return 0; "$@"; touch "/tmp/xong-$n"; gui; git fetch -q --depth 1 origin thu-nghiem; [ "$(git rev-parse FETCH_HEAD:lab4)" = "$(git rev-parse HEAD:lab4)" ] || { echo "có danh sách mới"; exit 0; }; }
GIOIHAN=420; G=AODX_GIALAP=tui,giatoc,pin; N=""; [ "$MAY" = ip15 ] && N=KINH_NHAC=1
muc4 p-giu chay p-giu Tweak262Sim kinh $G KINH=2 $N
muc4 p-ios chay p-ios Tweak262Sim kinh $G $N
muc4 p-nen chay p-nen Tweak262Sim kinh $G KINH=1 KINH_NEN=1 $N
muc4 p-cu chay p-cu Tweak251Sim kinh $G KINH=1 $N
