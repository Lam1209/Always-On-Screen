SO=2
# So sánh 2.3.0 và 2.4.0 (lần gửi 766df97).
case "$MAY" in iphonex-16) tao iphonex-16 "iPhone X" 16.4;; iphone8-15) tao iphone8-15 "iPhone 8" 15.5;; esac
[ -e "$KQ/l1/230-nguon/trace.txt" ] && touch /tmp/xong-230-nguon /tmp/xong-230-nhac
G=AODX_GIALAP=tui,giatoc,pin
muc domay domay
muc 240b-dopm chay 240b-dopm Tweak240Sim dopm,nhip
case "$OS-$LAN" in
macos-15-1)
  muc 240b-nguon chay 240b-nguon Tweak240Sim nguon $G
  muc 240b-nhac chay 240b-nhac Tweak240Sim nhac $G
  muc 230-hinh chay 230-hinh Tweak230Sim hinh
  muc 240b-hinh chay 240b-hinh Tweak240Sim hinh
  muc 240b-bao chay 240b-bao Tweak240Sim bao AODX_GIALAP=tui,giatoc,pin,tkpin AODX_HAT=1
  muc 240b-tietkiem chay 240b-tietkiem Tweak240Sim tietkiem,respring,saurespring AODX_GIALAP=tui,giatoc,pin,tkpin AODX_CHORESPRING=1
  muc 240b-phien chay 240b-phien Tweak240Sim phien $G;;
macos-15-*)
  muc 240b-tui chay 240b-tui Tweak240Sim tui $G
  muc 240b-tiemcan chay 240b-tiemcan Tweak240Sim tiemcan AODX_GIALAP=giatoc,pin
  muc 240b-tietkiem chay 240b-tietkiem Tweak240Sim tietkiem,respring,saurespring AODX_GIALAP=tui,giatoc,pin,tkpin AODX_CHORESPRING=1
  muc 240b-dem chay 240b-dem Tweak240Sim dem $G
  muc 230-hinh chay 230-hinh Tweak230Sim hinh
  muc 240b-hinh chay 240b-hinh Tweak240Sim hinh
  muc 240b-ro chay 240b-ro Tweak240Sim ro
  muc 230-ro chay 230-ro Tweak230Sim ro;;
*)
  muc 240b-nguon chay 240b-nguon Tweak240Sim nguon $G
  muc 240b-tui chay 240b-tui Tweak240Sim tui $G
  muc 240b-dem chay 240b-dem Tweak240Sim dem $G
  muc 240b-hinh chay 240b-hinh Tweak240Sim hinh;;
esac
