"""Membuat berkas atribut SK Jalan untuk aplikasi (dimuat hanya saat ruas diketuk di peta).
Pemakaian:
  python3 tool/atribut_sk.py SK_Jalan_Kotim_2026.geojson app_src/assets/data/atr_kab.json K
  python3 tool/atribut_sk.py SK-Jalan-Desa-2026.geojson   app_src/assets/data/atr_desa.json D
Format keluaran (kolom-per-kolom agar ringkas):
  {"v":1,"j":"K","kolom":["ID_GIS","NAMA_JL",...],"ida":{"ID-00001":[nilai|null, ...]}}
Aturan pembersihan:
  - kolom teknis (OBJECTID, test, Cek, koordinat, dll.) dibuang;
  - nilai kosong, "0", "0.0", "-" dianggap tidak ada (null);
  - kolom yang semua nilainya tidak ada dibuang;
  - angka panjang dibulatkan (Panjang_M 2 desimal, lainnya 3 desimal), ".0" di belakang bilangan bulat dibuang.
Berkas sumber TIDAK diubah."""
import json, re, sys

BUANG = {
    'K': {'OBJECTID', 'Id', 'SK_Jln_Ast', 'Kd_Bd_PU', 'Kd_Jns_Inf', 'Kd_Inf', 'Km_Akhir', 'Urut', 'Urut_Rev', 'Urut_Rev_D',
          'Nomor_ID', 'Cek', 'test', 'geo_test', 'Jumlah_Des', 'ID_Update_', 'No_SK2026A', 'No_SK2026B', 'POLY_LIST',
          'Kecamatan2', 'KEC2', 'DesKel', 'Desa_Kel_P', 'upper_ruas', 'Ruas_Nama2', 'Nm_Ruas', 'Kl_Dat_Das', 'Ura_Dukung',
          'Mendukung', 'Tk_Ruas_Aw', 'Tk_Ruas_Ak', 'Panjang', 'Panjang_KM', 'Koord_X_Aw', 'Koord_Y_Aw', 'Koord_X_Ak',
          'Koord_Y_Ak', 'Kode_Kec', 'Propinsi', 'Kab_Kot'},
    'D': {'OBJECTID_1', 'OBJECTID_2', 'OBJECTID', 'FID_code', 'Jaringan', 'Kode_Aset', 'Alur', 'No_Aset', 'SK_Jln_Ast',
          'X_Awal', 'Y_Awal', 'X_Akhir', 'Y_Akhir', 'Shape_Leng', 'Shape_Le_1', 'Status_Jl', 'SK_no_edit', 'No_ID_chec',
          'No_ID_Fina', 'Test', 'No_SK_Desa', 'SKDes2026A', 'panjang_KM', 'Panjang_De', 'Panjang_KE', 'NAMA_RUAS_',
          'Pangkal', 'Ujung', 'Kode_Kec', 'Provinsi', 'Kabupaten', 'Jalan'},
}
# Urutan tampil (yang tidak tercantum mengikuti urutan sumber di belakangnya)
URUTAN = ['ID_GIS', 'NAMA_JL', 'Nama_Lain', 'kecamatan', 'Desa_Kel', 'DESA_KELUR', 'Status', 'Status_Jal', 'Fungsi',
          'KONDISI_JL', 'KONSTRUKSI', 'Lebar', 'Panjang_M', 'Ttik_Pangk', 'Titik_Ujun', 'Km_Awal', 'Thn_Data']
KOSONG = {'', '0', '0.0', '-', 'None', 'null'}
DESIMAL = {'Panjang_M': 2, 'Lebar': 1}

def bersih(kunci, v):
    if v is None:
        return None
    s = str(v).strip()
    if s in KOSONG:
        return None
    if isinstance(v, float) or re.fullmatch(r'-?\d+\.\d+', s):
        try:
            x = float(s)
            n = DESIMAL.get(kunci, 3)
            s = f'{x:.{n}f}'.rstrip('0').rstrip('.')
            if s in KOSONG:
                return None
        except ValueError:
            pass
    return s

def main(src, dst, jenis):
    g = json.load(open(src, encoding='utf-8'))
    buang = BUANG[jenis]
    kolom = []
    for f in g['features']:
        for k in f['properties']:
            if k not in buang and k not in kolom:
                kolom.append(k)
    baris = {}
    terisi = {k: 0 for k in kolom}
    for f in g['features']:
        p = f['properties']
        idg = str(p.get('ID_GIS') or '').strip()
        if not idg:
            continue
        baris[idg] = [bersih(k, p.get(k)) for k in kolom]
        for k, v in zip(kolom, baris[idg]):
            if v is not None:
                terisi[k] += 1
    ada = [k for k in kolom if terisi[k] > 0]
    ada.sort(key=lambda k: (URUTAN.index(k) if k in URUTAN else 999, kolom.index(k)))
    idx = [kolom.index(k) for k in ada]
    out = {'v': 1, 'j': jenis, 'kolom': ada, 'ida': {i: [b[x] for x in idx] for i, b in baris.items()}}
    json.dump(out, open(dst, 'w', encoding='utf-8'), separators=(',', ':'), ensure_ascii=False)
    print(f'{src}: {len(baris)} ruas, {len(ada)} kolom dipakai dari {len(kolom)}: {", ".join(ada)}')

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3])
