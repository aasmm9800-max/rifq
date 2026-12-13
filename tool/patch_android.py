import pathlib, re
p = pathlib.Path('android/app/src/main/AndroidManifest.xml')
s = p.read_text()
if 'RECORD_AUDIO' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.RECORD_AUDIO"/>\n    <application', 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="رِفْق"', s)
p.write_text(s)

# أيقونة التطبيق
import shutil
shutil.copytree('tool/res', 'android/app/src/main/res', dirs_exist_ok=True)
