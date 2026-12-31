g = "android/app/build.gradle"
s = open(g).read()
s = s.replace("compileOptions {", "compileOptions {\ncoreLibraryDesugaringEnabled true", 1)
s += "\nandroid {\nbuildTypes {\nrelease {\nminifyEnabled false\nshrinkResources false\n}\n}\n}\n"
s += "dependencies {\ncoreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.0.4'\n}\n"
open(g, "w").write(s)
m = "android/app/src/main/AndroidManifest.xml"
s = open(m).read()
p = "".join('<uses-permission android:name="android.permission.%s"/>\n' % n for n in ["POST_NOTIFICATIONS", "RECEIVE_BOOT_COMPLETED", "SCHEDULE_EXACT_ALARM", "VIBRATE"])
q = '<queries>\n<intent>\n<action android:name="android.intent.action.VIEW"/>\n<data android:scheme="https"/>\n</intent>\n<intent>\n<action android:name="android.intent.action.DIAL"/>\n<data android:scheme="tel"/>\n</intent>\n</queries>\n'
r = "com.dexterous.flutterlocalnotifications."
x = '<receiver android:exported="false" android:name="%sScheduledNotificationReceiver"/>\n' % r
x += '<receiver android:exported="false" android:name="%sScheduledNotificationBootReceiver">\n<intent-filter>\n<action android:name="android.intent.action.BOOT_COMPLETED"/>\n<action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>\n</intent-filter>\n</receiver>\n' % r
s = s.replace("<application", p + q + "<application", 1)
s = s.replace("</application>", x + "</application>")
s = s.replace('android:label="sukhman_crm"', 'android:label="Sukhman CRM"')
open(m, "w").write(s)
s = open(g).read()
s = s.replace("compileSdk = flutter.compileSdkVersion", "compileSdk = 35")
s = s.replace("signingConfig = signingConfigs.debug", "signingConfig = signingConfigs.fixed")
s = s.replace("buildTypes {", 'signingConfigs {\nfixed {\nstoreFile file("../../tool/key.p12")\nstoreType "pkcs12"\nstorePassword "sukhman123"\nkeyAlias "sukhman"\nkeyPassword "sukhman123"\n}\n}\nbuildTypes {', 1)
open(g, "w").write(s)
s = open(m).read()
s = s.replace("<application", '<uses-permission android:name="android.permission.INTERNET"/>\n<application', 1)
open(m, "w").write(s)
