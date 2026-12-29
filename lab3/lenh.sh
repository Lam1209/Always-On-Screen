SO=2
# So sánh 2.3.0 và 2.4.0 (lần gửi df520f3).
case "$MAY" in iphonex-16) tao iphonex-16 "iPhone X" 16.4;; iphone8-15) tao iphone8-15 "iPhone 8" 15.5;; esac
[ -e "$KQ/l1/230-nguon/trace.txt" ] && touch /tmp/xong-230-nguon /tmp/xong-230-nhac
G=AODX_GIALAP=tui,giatoc,pin
muc domay domay
muc 240c-dopm chay 240c-dopm Tweak240Sim dopm,nhip
case "$OS-$LAN" in
macos-15-1)
  muc 240c-nguon chay 240c-nguon Tweak240Sim nguon $G
  muc 240c-nhac chay 240c-nhac Tweak240Sim nhac $G
  muc 230-hinh chay 230-hinh Tweak230Sim hinh
  muc 240c-hinh chay 240c-hinh Tweak240Sim hinh
  muc 240c-bao chay 240c-bao Tweak240Sim bao AODX_GIALAP=tui,giatoc,pin,tkpin AODX_HAT=1
  muc 240c-tietkiem chay 240c-tietkiem Tweak240Sim tietkiem,respring,saurespring AODX_GIALAP=tui,giatoc,pin,tkpin AODX_CHORESPRING=1
  muc 240c-phien chay 240c-phien Tweak240Sim phien $G;;
macos-15-*)
  muc 240c-tui chay 240c-tui Tweak240Sim tui $G
  muc 240c-tiemcan chay 240c-tiemcan Tweak240Sim tiemcan AODX_GIALAP=giatoc,pin
  muc 240c-tietkiem chay 240c-tietkiem Tweak240Sim tietkiem,respring,saurespring AODX_GIALAP=tui,giatoc,pin,tkpin AODX_CHORESPRING=1
  muc 240c-dem chay 240c-dem Tweak240Sim dem $G
  muc 230-hinh chay 230-hinh Tweak230Sim hinh
  muc 240c-hinh chay 240c-hinh Tweak240Sim hinh
  muc 240c-ro chay 240c-ro Tweak240Sim ro
  muc 230-ro chay 230-ro Tweak230Sim ro;;
*)
  muc 240c-nguon chay 240c-nguon Tweak240Sim nguon $G
  muc 240c-tui chay 240c-tui Tweak240Sim tui $G
  muc 240c-dem chay 240c-dem Tweak240Sim dem $G
  muc 240c-hinh chay 240c-hinh Tweak240Sim hinh;;
esac
