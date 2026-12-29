SO=3
# 2.4.0 lần gửi 0f313e8 (đã sửa vòng lặp vô hạn khi không hiện AOD), so với 2.3.0 trên cùng một máy.
case "$MAY" in iphonex-16) tao iphonex-16 "iPhone X" 16.4;; iphone8-15) tao iphone8-15 "iPhone 8" 15.5;; esac
G=AODX_GIALAP=tui,giatoc,pin; T=AODX_GIALAP=tui,giatoc,pin,tkpin
[ "$MAY-$OS" = iphonex-16-macos-15 ] && muc 241a-nhacmoi chay 241a-nhacmoi Tweak240Sim nhacmoi $G AODX_SO_TAT=1
[ "$MAY-$OS" = iphonex-16-macos-15-intel ] && muc 241a-nhacmoi chay 241a-nhacmoi Tweak240Sim nhacmoi $G
case "$MAY-$OS-$LAN" in
iphonex-16-macos-15-1)
  muc 240d-nghi chay 240d-nghi Tweak240Sim nghi $G
  muc 240d-nhacdo chay 240d-nhacdo Tweak240Sim nhacdo $G
  muc 240d-nguon chay 240d-nguon Tweak240Sim nguon $G
  muc 240d-onhac chay 240d-onhac Tweak240Sim onhac $G
  muc 230-nguon2 chay 230-nguon2 Tweak230Sim nguon $G AODX_BO_TAT=1
  muc 240d-nhac chay 240d-nhac Tweak240Sim nhac $G
  muc 230-nhac chay 230-nhac Tweak230Sim nhac $G AODX_BO_TAT=1
  muc 240d-phien chay 240d-phien Tweak240Sim phien $G
  muc 240d-bao chay 240d-bao Tweak240Sim bao $T AODX_HAT=1;;
iphonex-16-macos-15-2)
  muc 240d-hinh chay 240d-hinh Tweak240Sim hinh
  muc 230-hinh chay 230-hinh Tweak230Sim hinh
  muc 240d-tiemcan2 chay 240d-tiemcan2 Tweak240Sim tiemcan AODX_GIALAP=giatoc,pin
  muc 240d-bao2 chay 240d-bao2 Tweak240Sim bao $T AODX_HAT=2
  muc 240d-ro chay 240d-ro Tweak240Sim ro
  muc 230-ro chay 230-ro Tweak230Sim ro;;
iphonex-16-*)
  muc 240d-tietkiem2 chay 240d-tietkiem2 Tweak240Sim tietkiem,respring,saurespring $T AODX_CHORESPRING=1
  muc 240d-dem chay 240d-dem Tweak240Sim dem $G
  muc 240d-nghi chay 240d-nghi Tweak240Sim nghi $G;;
iphone8-15-*)
  muc 240d-nhacdo chay 240d-nhacdo Tweak240Sim nhacdo $G
  muc 240d-nghi chay 240d-nghi Tweak240Sim nghi $G
  muc 240d-hinh chay 240d-hinh Tweak240Sim hinh
  muc 240d-nguon chay 240d-nguon Tweak240Sim nguon $G
  muc 230-nguon2 chay 230-nguon2 Tweak230Sim nguon $G AODX_BO_TAT=1
  muc 230-hinh chay 230-hinh Tweak230Sim hinh
  muc 240d-dem chay 240d-dem Tweak240Sim dem $G;;
esac
