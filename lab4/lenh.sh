SO=8
case "$MAY" in ip16) tao ip16 "iPhone X" com.apple.CoreSimulator.SimRuntime.iOS-16-4;; ip15) tao ip15 "iPhone 8" com.apple.CoreSimulator.SimRuntime.iOS-15-5;;
  *) R=$(xcrun simctl list runtimes | grep -o 'com.apple.CoreSimulator.SimRuntime.iOS-2[67]-[0-9-]*' | tail -1); tao ip26 "$(xcrun simctl list devicetypes | grep -oE '^iPhone 1[67]( Pro)? ' | tail -1 | sed 's/ $//')" "$R";; esac
[ -n "$UDID" ] || exit 0
. lab4/chung.sh
case "$MAY" in ip26*) muc a-envn chay a-envn goc en-VN en_VN; muc a-ja chay a-ja goc ja-JP ja_JP; muc a-zh chay a-zh goc zh-Hans-CN zh_CN;;
ip15) muc h-vi chay h-vi tweak vi-VN vi_VN; muc h-en chay h-en tweak en-US en_US; muc h-fr chay h-fr tweak fr-FR fr_FR;;
*) muc f-en chay f-en tweak en-US en_US; muc g-aod chung g-aod hinh AODX_GIALAP=tui,giatoc,pin; muc h-vi chay h-vi tweak vi-VN vi_VN; muc f-fr chay f-fr tweak fr-FR fr_FR; muc f-zh chay f-zh tweak zh-Hans-CN zh_CN;; esac
