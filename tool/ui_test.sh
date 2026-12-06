#!/usr/bin/env bash
# تجربة التطبيق كأنك عميل: بيفتح التطبيق، ويتنقل، ويضيف منتج للسلة، ويروح للدفع.
# كل خطوة بتتصور في فولدر shots.
set +e
export SHOTS_DIR=shots
mkdir -p "$SHOTS_DIR"
UI="python3 tool/ui.py"
W() { sleep "$1"; }

adb install -r app.apk
PKG=$(adb shell pm list packages | tr -d '\r' | grep -o 'com\.storeapp\.[a-z0-9]*' | head -1)
[ -z "$PKG" ] && PKG="com.storeapp.${SLUG}"
echo "Package: $PKG" | tee -a $SHOTS_DIR/log.txt
adb shell wm size | tee -a $SHOTS_DIR/log.txt

# 1) فتح التطبيق
adb logcat -c
ACT=$(adb shell cmd package resolve-activity --brief "$PKG" | tr -d '\r' | tail -1)
echo "Activity: $ACT" | tee -a $SHOTS_DIR/log.txt
adb shell am start -W -n "$ACT" | tee -a $SHOTS_DIR/log.txt
W 4;  $UI shot 01_splash_loading
W 25; $UI shot 02_home
$UI dump 02_home
echo "pid: $(adb shell pidof $PKG)" | tee -a $SHOTS_DIR/log.txt
adb logcat -d -b crash > $SHOTS_DIR/crash_log.txt
adb logcat -d -s flutter:V AndroidRuntime:E chromium:E cr_AwContents:E > $SHOTS_DIR/app_log.txt
# لو التطبيق قفل، نجرّب نفتحه تاني
if [ -z "$(adb shell pidof $PKG)" ]; then
  echo "App not running, relaunching" | tee -a $SHOTS_DIR/log.txt
  adb shell am start -W -n "$ACT"; W 25; $UI shot 02b_home_relaunch; $UI dump 02b_home
fi

# 2) المنتجات
$UI tap "المنتجات"; W 15; $UI shot 03_products
$UI dump 03_products

# 3) فتح أول منتج
adb shell input swipe 540 1500 540 900 300; W 3
if ! $UI tap "عباية"; then $UI tap "ر.س"; fi
W 15; $UI shot 04_product
$UI dump 04_product

# 4) إضافة للسلة
adb shell input swipe 540 1600 540 900 300; W 3
$UI tap "إضافة للسلة" || $UI tap "أضف للسلة" || $UI tap "اضافة للسلة" || $UI tap "للسلة"
W 8; $UI shot 05_added_to_cart

# 5) السلة
$UI tap "السلة"; W 15; $UI shot 06_cart
$UI dump 06_cart

# 6) إتمام الطلب
$UI tap "إتمام الطلب"; W 20; $UI shot 07_checkout
$UI dump 07_checkout
adb shell input swipe 540 1500 540 700 300; W 3; $UI shot 08_checkout_scrolled
$UI has "تسجيل الدخول"
$UI has "الشراء كضيف"

# 7) حسابي (لازم يفتح نافذة تسجيل الدخول)
$UI tap "حسابي"; W 15; $UI shot 09_account
$UI dump 09_account
$UI has "البريد الإلكتروني"

# 8) المفضلة
adb shell input keyevent 4; W 3
$UI tap "المفضلة"; W 12; $UI shot 10_wishlist

# 9) الرئيسية + البحث
$UI tap "الرئيسية"; W 12; $UI shot 11_home_again
$UI tap "بحث"; W 3; $UI shot 12_search_sheet
adb shell input keyevent 4; W 2; adb shell input keyevent 4; W 2

# 10) المشاركة
$UI tap "مشاركة"; W 4; $UI shot 13_share_sheet
adb shell input keyevent 4; W 2

# 11) زرار الرجوع في أندرويد
$UI tap "المنتجات"; W 12
adb shell input keyevent 4; W 8; $UI shot 14_after_back_button

# 12) التحديث
$UI tap "تحديث"; W 10; $UI shot 15_after_refresh

# 13) من غير إنترنت
adb shell svc wifi disable; adb shell svc data disable; W 2
$UI tap "تحديث"; W 10; $UI shot 16_offline
adb shell svc wifi enable; adb shell svc data enable; W 6
$UI tap "إعادة المحاولة"; W 15; $UI shot 17_back_online

echo "Done" | tee -a $SHOTS_DIR/log.txt
adb logcat -d -b crash > $SHOTS_DIR/crash_log_end.txt
adb logcat -d -s flutter:V AndroidRuntime:E > $SHOTS_DIR/app_log_end.txt
