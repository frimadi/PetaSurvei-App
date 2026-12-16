#!/usr/bin/env python3
"""Merangkum galat build per FITUR agar mudah dilacak.

Memakai:  python3 tool/ringkas_galat.py LOGDIR
Membaca (bila ada) di LOGDIR: pubget.log, uji.log, analyze.log, build.log
Menulis ringkasan ke $GITHUB_STEP_SUMMARY dan anotasi ::error:: / ::warning:: ke log.
Keluar dengan kode 0 selalu (tidak mengubah hasil build); tahap yang gagal sudah gagal sendiri.
"""
import json, os, re, sys

logdir = sys.argv[1] if len(sys.argv) > 1 else 'logs'
here = os.path.dirname(os.path.abspath(__file__))
peta = json.load(open(os.path.join(here, 'peta_fitur.json'), encoding='utf-8'))


def baca(nama):
    p = os.path.join(logdir, nama)
    if not os.path.exists(p):
        return None
    return open(p, encoding='utf-8', errors='replace').read()


def fitur_dari(berkas):
    return peta.get(os.path.basename(berkas), 'Berkas lain: ' + os.path.basename(berkas))


baris = []   # (tahap, fitur, lokasi, pesan)
anotasi = []

pubget = baca('pubget.log')
if pubget and re.search(r'version solving failed|Because .* depends on|pub get failed', pubget):
    pesan = ' '.join([l.strip() for l in pubget.splitlines() if 'because' in l.lower() or 'Because' in l][:3]) or 'Pemilihan versi paket gagal.'
    baris.append(('Unduh paket', 'Dependensi (pubspec.yaml)', 'app_src/pubspec.yaml', pesan[:300]))
    anotasi.append(('error', 'app_src/pubspec.yaml', 1, 'Unduh paket gagal: ' + pesan[:200]))

uji = baca('uji.log')
if uji:
    for l in uji.splitlines():
        m = re.match(r'GAGAL \[(.+?)\] (.*)', l)
        if m:
            baris.append(('Uji logika murni', m.group(1), 'tests/uji_v010.dart', m.group(2)[:200]))
            anotasi.append(('warning', 'tests/uji_v010.dart', 1, 'Uji gagal [%s] %s' % (m.group(1), m.group(2)[:150])))

analyze = baca('analyze.log')
if analyze:
    # format: "  error • Pesan • lib/berkas.dart:12:5 • kode"
    for m in re.finditer(r'^\s*error\s+[•-]\s+(.*?)\s+[•-]\s+(lib/[^\s:]+\.dart):(\d+):(\d+)', analyze, re.M):
        pesan, berkas, b, k = m.group(1), m.group(2), int(m.group(3)), m.group(4)
        baris.append(('Periksa kode', fitur_dari(berkas), '%s:%d' % (berkas, b), pesan[:200]))
        anotasi.append(('error', 'app_src/' + berkas, b, pesan[:200]))

build = baca('build.log')
if build:
    for m in re.finditer(r'^(lib/[^\s:]+\.dart):(\d+):(\d+): Error: (.*)$', build, re.M):
        berkas, b, pesan = m.group(1), int(m.group(2)), m.group(4)
        baris.append(('Bangun APK (Dart)', fitur_dari(berkas), '%s:%d' % (berkas, b), pesan[:200]))
        anotasi.append(('error', 'app_src/' + berkas, b, pesan[:200]))
    if re.search(r'FAILURE: Build failed|Execution failed for task', build) and not any(t == 'Bangun APK (Dart)' for t, *_ in baris):
        sebab = re.search(r'\* What went wrong:\s*\n(.*?)(?:\n\*|\Z)', build, re.S)
        teks = (sebab.group(1).strip() if sebab else 'Gradle gagal.')[:400]
        kat = 'Build Android (Gradle, manifest, plugin)'
        if 'AndroidManifest' in teks or 'Manifest merger' in teks:
            kat = 'Manifest Android (tool/patch_manifest.py)'
        elif 'minSdk' in teks or 'compileSdk' in teks:
            kat = 'Versi Android SDK (minSdk/compileSdk)'
        baris.append(('Bangun APK (Gradle)', kat, 'build.log', teks.replace('\n', ' ')))
        anotasi.append(('error', 'tool/patch_manifest.py', 1, 'Gradle: ' + teks.replace('\n', ' ')[:250]))

# keluarkan anotasi (maks. 40) dan ringkasan
for jenis, berkas, b, pesan in anotasi[:40]:
    pesan = pesan.replace('%', '%25').replace('\r', '').replace('\n', ' ')
    print('::%s file=%s,line=%d::%s' % (jenis, berkas, b, pesan))

ringkas = []
ringkas.append('## Ringkasan build per fitur\n')
if not baris:
    ringkas.append('Tidak ada galat yang terdeteksi di log. Semua tahap yang berjalan lolos.\n')
else:
    per_fitur = {}
    for t, f, lok, ps in baris:
        per_fitur.setdefault(f, []).append((t, lok, ps))
    ringkas.append('**Fitur yang bermasalah: %d**\n' % len(per_fitur))
    ringkas.append('| Fitur | Tahap | Lokasi | Pesan |')
    ringkas.append('|---|---|---|---|')
    for f, daftar in per_fitur.items():
        for t, lok, ps in daftar[:6]:
            ringkas.append('| %s | %s | `%s` | %s |' % (f, t, lok, ps.replace('|', '\\|')))
    ringkas.append('\nKirim isi tabel ini (atau log langkah yang merah) ke Claude untuk diperbaiki.')
teks = '\n'.join(ringkas) + '\n'
print(teks)
tujuan = os.environ.get('GITHUB_STEP_SUMMARY')
if tujuan:
    with open(tujuan, 'a', encoding='utf-8') as f:
        f.write(teks)
sys.exit(0)
