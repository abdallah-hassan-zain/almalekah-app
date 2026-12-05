"""يظبط اسم التطبيق ورقمه المميز ولونه بعد flutter create.

بيقرا من المتغيرات: STORE_URL, APP_NAME, BRAND_COLOR
وبيكتب SLUG و BUNDLE_ID في GITHUB_ENV.
"""
import glob
import os
import re
from urllib.parse import urlparse

store_url = os.environ["STORE_URL"]
app_name = os.environ["APP_NAME"]
color = os.environ.get("BRAND_COLOR", "#AED8E0").strip() or "#AED8E0"
if not color.startswith("#"):
    color = "#" + color

# اسم قصير من رابط المتجر: almalekah-1999.com -> almalekah1999
host = urlparse(store_url).hostname or "store"
host = re.sub(r"^www\.", "", host.lower())
parts = host.split(".")
if len(parts) > 2 and parts[-2] in ("com", "net", "org", "co", "edu", "gov"):
    parts = parts[:-1]  # almalekah.com.sa -> almalekah.com
base = ".".join(parts[:-1]) if len(parts) > 1 else host
slug = re.sub(r"[^a-z0-9]", "", base) or "store"
if slug[0].isdigit():
    slug = "s" + slug
bundle_id = f"com.storeapp.{slug}"


def edit(path, fn):
    if not os.path.exists(path):
        return
    with open(path, encoding="utf-8") as f:
        s = f.read()
    s = fn(s)
    with open(path, "w", encoding="utf-8") as f:
        f.write(s)


xml_name = app_name.replace("&", "&amp;").replace('"', "&quot;").replace("<", "&lt;")

# أندرويد: الاسم
edit("android/app/src/main/AndroidManifest.xml",
     lambda s: re.sub(r'android:label="[^"]*"', f'android:label="{xml_name}"', s, count=1))

# أندرويد: الرقم المميز
for p in glob.glob("android/app/build.gradle*"):
    edit(p, lambda s: re.sub(r'applicationId\s*=?\s*"[^"]*"', f'applicationId = "{bundle_id}"', s))

# آيفون: الاسم
edit("ios/Runner/Info.plist",
     lambda s: re.sub(r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)",
                      lambda m: m.group(1) + xml_name + m.group(2), s))

# آيفون: الرقم المميز (Bundle ID) - من غير ما نلمس RunnerTests
edit("ios/Runner.xcodeproj/project.pbxproj",
     lambda s: re.sub(r"PRODUCT_BUNDLE_IDENTIFIER = [^;]*?(?<!RunnerTests);",
                      f"PRODUCT_BUNDLE_IDENTIFIER = {bundle_id};", s))

# لون شاشة البداية والأيقونة
edit("pubspec.yaml", lambda s: s.replace("#AED8E0", color.upper()))

# فولدر الصور لازم يكون موجود حتى لو مفيش لوجو
os.makedirs("assets", exist_ok=True)

env_file = os.environ.get("GITHUB_ENV")
if env_file:
    with open(env_file, "a", encoding="utf-8") as f:
        f.write(f"SLUG={slug}\nBUNDLE_ID={bundle_id}\n")

print(f"Store: {store_url} | Name: {app_name} | Slug: {slug} | ID: {bundle_id}")
