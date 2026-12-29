SO=2
# So sánh 2.3.0 và 2.4.0 (lần gửi đầu: Pocket Mode theo sự kiện, mỗi phút thức một lần, nhạc 1 hình/giây).
case "$MAY" in iphonex-16) tao iphonex-16 "iPhone X" 16.4;; iphone8-15) tao iphone8-15 "iPhone 8" 15.5;; esac
[ -e "$KQ/l1/230-nguon/trace.txt" ] && touch /tmp/xong-230-nguon /tmp/xong-230-nhac
G=AODX_GIALAP=tui,giatoc,pin
case "$OS-$LAN" in
macos-15-1)
  muc 240a-nguon chay 240a-nguon Tweak240Sim nguon $G
  muc 240a-nhac chay 240a-nhac Tweak240Sim nhac $G
  muc 230-nguon chay 230-nguon Tweak230Sim nguon $G
  muc 230-hinh chay 230-hinh Tweak230Sim hinh
  muc 240a-hinh chay 240a-hinh Tweak240Sim hinh
  muc 240a-bao chay 240a-bao Tweak240Sim bao $G AODX_HAT=1;;
macos-15-*)
  muc 240a-tui chay 240a-tui Tweak240Sim tui $G
  muc 240a-tiemcan chay 240a-tiemcan Tweak240Sim tiemcan AODX_GIALAP=giatoc,pin
  muc 230-hinh chay 230-hinh Tweak230Sim hinh
  muc 240a-hinh chay 240a-hinh Tweak240Sim hinh
  muc 230-nguon chay 230-nguon Tweak230Sim nguon $G
  muc 240a-nguon chay 240a-nguon Tweak240Sim nguon $G
  muc 240a-ro chay 240a-ro Tweak240Sim ro;;
*)
  muc 240a-nguon chay 240a-nguon Tweak240Sim nguon $G
  muc 240a-tui chay 240a-tui Tweak240Sim tui $G
  muc 240a-hinh chay 240a-hinh Tweak240Sim hinh;;
esac
