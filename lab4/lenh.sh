SO=2
case "$MAY" in ip16) tao ip16 "iPhone X" com.apple.CoreSimulator.SimRuntime.iOS-16-4;; ip15) tao ip15 "iPhone 8" com.apple.CoreSimulator.SimRuntime.iOS-15-5;;
  *) xcrun simctl list runtimes; xcrun simctl list devicetypes | grep iPhone | tail -6; R=$(xcrun simctl list runtimes | grep -o 'com.apple.CoreSimulator.SimRuntime.iOS-2[67]-[0-9-]*' | tail -1); tao ip26 "$(xcrun simctl list devicetypes | grep -oE '^iPhone 1[67]( Pro)? ' | tail -1 | sed 's/ $//')" "$R";; esac
[ -n "$UDID" ] || exit 0
. lab4/mau26.sh; case "$MAY" in ip26*) muc c-mau mau26;; esac
muc a-vi chay a-vi goc vi-VN vi_VN
muc a-en chay a-en goc en-US en_US
case "$MAY" in ip26*) muc a-envn chay a-envn goc en-VN en_VN; muc a-engb chay a-engb goc en-GB en_GB; muc a-de chay a-de goc de-DE de_DE;; *) muc b-vi chay b-vi tweak vi-VN vi_VN; muc b-en chay b-en tweak en-US en_US;; esac
