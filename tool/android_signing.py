"""يربط مفتاح رفع Google Play (upload key) بنسخة الـ release.

بيشتغل بس لو ملف android/key.properties موجود (يعني الـ Secrets متحطوطة).
"""
import glob
import os

if not os.path.exists("android/key.properties"):
    print("No key.properties: release stays signed with the debug key (fine for testing, not for Play).")
    raise SystemExit(0)

KTS_BLOCK = '''
    signingConfigs {
        create("release") {
            val props = java.util.Properties()
            props.load(java.io.FileInputStream(rootProject.file("key.properties")))
            keyAlias = props["keyAlias"] as String
            keyPassword = props["keyPassword"] as String
            storeFile = file(props["storeFile"] as String)
            storePassword = props["storePassword"] as String
        }
    }
'''

GROOVY_BLOCK = '''
    signingConfigs {
        release {
            def props = new Properties()
            props.load(new FileInputStream(rootProject.file("key.properties")))
            keyAlias props["keyAlias"]
            keyPassword props["keyPassword"]
            storeFile file(props["storeFile"])
            storePassword props["storePassword"]
        }
    }
'''

done = False
for p in glob.glob("android/app/build.gradle*"):
    s = open(p, encoding="utf-8").read()
    kts = p.endswith(".kts")
    block = KTS_BLOCK if kts else GROOVY_BLOCK
    if "buildTypes {" not in s:
        continue
    s = s.replace("    buildTypes {", block + "\n    buildTypes {", 1)
    if kts:
        s = s.replace('signingConfig = signingConfigs.getByName("debug")',
                      'signingConfig = signingConfigs.getByName("release")')
    else:
        s = s.replace("signingConfig signingConfigs.debug",
                      "signingConfig signingConfigs.release")
    open(p, "w", encoding="utf-8").write(s)
    done = True
    print(f"Release signing set in {p}")

if not done:
    raise SystemExit("Could not find buildTypes in android/app/build.gradle(.kts)")
