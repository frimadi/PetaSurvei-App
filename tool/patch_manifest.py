import re, sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
izin = '''    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.CAMERA"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
'''
if 'android.permission.CAMERA' not in s:
    s = s.replace('<application', izin + '    <application', 1)
if 'FOREGROUND_SERVICE_LOCATION' not in s:   # v0.10: perekaman trase saat layar mati (layanan latar depan jenis lokasi)
    izin2 = '''    <uses-permission android:name=\"android.permission.FOREGROUND_SERVICE\"/>\n    <uses-permission android:name=\"android.permission.FOREGROUND_SERVICE_LOCATION\"/>\n    <uses-permission android:name=\"android.permission.POST_NOTIFICATIONS\"/>\n    <uses-permission android:name=\"android.permission.WAKE_LOCK\"/>\n'''
    s = s.replace('<application', izin2 + '    <application', 1)
if 'WRITE_EXTERNAL_STORAGE' not in s:   # penyimpanan galeri sampai Android 10 (paket gal)
    # Plugin kamera sudah mendeklarasikan izin ini dengan maxSdkVersion=28; kita timpa ke 29.
    if 'xmlns:tools=' not in s:
        s = s.replace('<manifest', '<manifest xmlns:tools="http://schemas.android.com/tools"', 1)
    s = s.replace('<application', '    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29" tools:replace="android:maxSdkVersion"/>\n    <application', 1)
if 'requestLegacyExternalStorage' not in s:   # album galeri di Android 10
    s = s.replace('<application', '<application android:requestLegacyExternalStorage="true"', 1)
if 'android:scheme="surveijalan"' not in s:   # tautan surveijalan://foto/ID dari tombol "Buka di aplikasi" di website
    filt = (
        '        <intent-filter>\n'
        '            <action android:name="android.intent.action.VIEW"/>\n'
        '            <category android:name="android.intent.category.DEFAULT"/>\n'
        '            <category android:name="android.intent.category.BROWSABLE"/>\n'
        '            <data android:scheme="surveijalan"/>\n'
        '        </intent-filter>\n'
        '        <meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>\n'
    )
    s = s.replace('</activity>', filt + '        </activity>', 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="Survei Jalan"', s, count=1)
open(p, 'w', encoding='utf-8').write(s)
print('Manifest diperbarui')
