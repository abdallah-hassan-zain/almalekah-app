#!/usr/bin/env bash
# تجربة التطبيق كأنك عميل على موبايل Pixel 6 وهمي (1080x2400).
# الضغطات بالإحداثيات لأن أزرار Flutter والويب مش بتظهر لأداة القراءة.
set +e
export SHOTS_DIR=shots
mkdir -p "$SHOTS_DIR"
UI="python3 tool/ui.py"
W() { sleep "$1"; }
T() { adb shell input tap "$1" "$2"; echo "[tap] $3 ($1,$2)" | tee -a $SHOTS_DIR/log.txt; }
ANR() { $UI has "isn't responding" >/dev/null 2>&1 && $UI tap "Wait"; }
S() { ANR; $UI shot "$1"; }

# أماكن الأزرار (Pixel 6)
NAV_Y=2257; HOME_X=972; PRODUCTS_X=753; CART_X=538; WISH_X=323; ACCOUNT_X=108
TOP_Y=201; SEARCH_X=313; SHARE_X=188; REFRESH_X=63

adb shell settings put secure assistant "" 2>/dev/null
adb shell settings put secure voice_interaction_service "" 2>/dev/null
adb shell settings put global window_animation_scale 0; adb shell settings put global transition_animation_scale 0
adb install -r app.apk
PKG=$(adb shell pm list packages | tr -d '\r' | grep -o 'com\.storeapp\.[a-z0-9]*' | head -1)
echo "Package: $PKG" | tee -a $SHOTS_DIR/log.txt
adb logcat -c
ACT=$(adb shell cmd package resolve-activity --brief "$PKG" | tr -d '\r' | tail -1)
adb shell am start -W -n "$ACT" | tee -a $SHOTS_DIR/log.txt

W 6;  S 01_loading
W 30; S 02_home

# إضافة أول منتج للسلة من الرئيسية
T 793 1743 "add to cart (home card)"; W 10; S 03_after_add_to_cart

# المنتجات
T $PRODUCTS_X $NAV_Y "tab products"; W 20; S 04_products
adb shell input swipe 540 1700 540 900 400; W 4; S 05_products_scrolled

# السلة
T $CART_X $NAV_Y "tab cart"; W 20; S 06_cart
T 540 1378 "complete order (checkout)"; W 25; S 07_checkout
adb shell input swipe 540 1700 540 900 400; W 4; S 07b_checkout_scrolled

# المفضلة وحسابي (تسجيل الدخول)
T $WISH_X $NAV_Y "tab wishlist"; W 20; S 08_wishlist
T $ACCOUNT_X $NAV_Y "tab account"; W 20; S 09_account

# البحث
T $HOME_X $NAV_Y "tab home"; W 20
T $SEARCH_X $TOP_Y "search"; W 4; S 10_search_sheet
adb shell input text "abaya"; W 2; adb shell input keyevent 66; W 20; S 11_search_results

# المشاركة
T $SHARE_X $TOP_Y "share"; W 6; S 12_share_sheet
adb shell input keyevent 4; W 3

# زرار الرجوع
T $HOME_X $NAV_Y "tab home"; W 15
T $PRODUCTS_X $NAV_Y "tab products"; W 15
adb shell input keyevent 4; W 10; S 13_after_back

# من غير إنترنت ثم رجوع النت
adb shell svc wifi disable; adb shell svc data disable; W 3
T $REFRESH_X $TOP_Y "refresh (offline)"; W 12; S 14_offline
adb shell svc wifi enable; adb shell svc data enable; W 20
T 540 1460 "retry"; W 20; S 15_back_online

echo "pid: $(adb shell pidof $PKG)" | tee -a $SHOTS_DIR/log.txt
adb logcat -d -b crash > $SHOTS_DIR/crash_log.txt
echo "Done" | tee -a $SHOTS_DIR/log.txt
