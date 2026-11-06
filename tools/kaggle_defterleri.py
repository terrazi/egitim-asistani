#!/usr/bin/env python3
"""Kaggle defterlerini üretir: kaggle/egitim.ipynb (GPU: veri, LoRA eğitimi, GGUF, ölçüm,
model paketi) ve kaggle/android.ipynb (CPU: Android uygulaması ve model paketleri).

    python3 tools/kaggle_defterleri.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def md(text):
    return {"cell_type": "markdown", "metadata": {}, "source": text.strip("\n").splitlines(keepends=True)}


def code(text):
    return {"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [],
            "source": text.strip("\n").splitlines(keepends=True)}


def notebook(cells, gpu):
    return {
        "cells": cells,
        "metadata": {
            "kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
            "language_info": {"name": "python"},
            "kaggle": {"accelerator": "nvidiaTeslaT4" if gpu else "none", "isInternetEnabled": True,
                       "isGpuEnabled": gpu},
        },
        "nbformat": 4,
        "nbformat_minor": 5,
    }


COMMON = r'''
import os, glob, json, re, shutil, subprocess, sys, time

# Kod paketi: sağ paneldeki "Add Input" ile eklenen egitim-asistani veri kümesi.
bulunan = sorted(glob.glob('/kaggle/input/**/pubspec.yaml', recursive=True), key=len)
assert bulunan, "Kod paketi bulunamadı: sağ panelde Add Input → Your Work / Datasets → egitim-asistani paketini ekle."
KAYNAK = os.path.dirname(bulunan[0])
KOD = '/tmp/kod'
if not os.path.exists(KOD):
    shutil.copytree(KAYNAK, KOD)
os.chdir(KOD)
CIKTI = '/kaggle/working'
BASLANGIC = time.time()

def sh(cmd, check=True, env=None, log=None):
    """Kabuk komutu; çıktısı ekranda görünür (log verilirse dosyaya da yazılır)."""
    print('$', cmd if len(cmd) < 300 else cmd[:300] + ' …', flush=True)
    full = f'set -o pipefail; ( {cmd} ) 2>&1 | tee -a {log}' if log else cmd
    p = subprocess.run(['bash', '-c', full], env={**os.environ, **(env or {})})
    if check and p.returncode != 0:
        raise SystemExit(f'HATA ({p.returncode}): {cmd[:200]}\nYukarıdaki son satırları Claude\'a gönder.')
    return p.returncode

def gecen():
    return f'{(time.time() - BASLANGIC) / 60:.0f} dk'

print('Kod:', KAYNAK, '→', KOD)
print('İşlemci:', os.cpu_count(), '| Disk:', shutil.disk_usage('/').free // 2**30, 'GB boş')
'''

FLUTTER = r'''
# Flutter (uygulamanın kendi kodu bununla çalışır). GitHub'daki derlemeyle aynı sürüm: 3.47.x
FLUTTER = '/opt/flutter'
if not os.path.exists(FLUTTER + '/bin/flutter'):
    etiketler = subprocess.run(['git', 'ls-remote', '--tags', 'https://github.com/flutter/flutter.git'],
                               capture_output=True, text=True).stdout
    surumler = sorted(set(re.findall(r'refs/tags/(3\.47\.\d+)$', etiketler, re.M)), key=lambda v: [int(x) for x in v.split('.')])
    etiket = surumler[-1] if surumler else 'stable'
    print('Flutter', etiket)
    sh(f'git clone -q --depth 1 --branch {etiket} https://github.com/flutter/flutter.git {FLUTTER}')
os.environ['PATH'] = f'{FLUTTER}/bin:' + os.environ['PATH']
os.environ['PUB_CACHE'] = '/tmp/pub-cache'
os.environ['FLUTTER_SUPPRESS_ANALYTICS'] = 'true'
os.environ['CI'] = 'true'
sh('apt-get -qq update >/dev/null 2>&1; DEBIAN_FRONTEND=noninteractive apt-get -qq install -y '
   'clang cmake ninja-build pkg-config libsqlite3-dev unzip xz-utils >/dev/null 2>&1', check=False)
sh('flutter config --no-analytics >/dev/null 2>&1; flutter --version')
sh('flutter pub get')
print('Hazır:', gecen())
'''

# ---------------------------------------------------------------- eğitim defteri
EGITIM = [
    md('''
# Eğitim Asistanı — model eğitimi (Kaggle)

Bu defter sırayla şunları yapar:

1. **Veri:** programla doğrulanmış binlerce ALES sayısal ve sözel mantık sorusu üretir; her biri uygulamanın
   modele verdiği yönerge ve cevap biçimiyle birebir yazılır (ölçüm setine benzeyen sorular atılır).
2. **Eğitim:** Qwen3.5 modelinin küçük bir ek katmanını (LoRA) eğitir.
3. **Telefon dosyası:** eğitilen modeli telefonun okuduğu biçime (GGUF, Q4_0) çevirir.
4. **Ölçüm:** 40 soruluk deneme setini eğitimden önceki ve sonraki modelle uygulamanın kendi koduyla çözer.
5. **Model paketi:** eğitilen modelle telefona kurulacak model paketini hazırlar.

**Ayarlar (sağ panel):** Accelerator **GPU T4 x2**, Internet **On**, Add Input → kod paketi.
Sonra **Save Version → Save & Run All**. Bitince **Output** sekmesinden `sonuc.txt` dosyasını aç ve içeriğini Claude'a gönder.
'''),
    code('''
# ===== AYARLAR =====
MODEL = 'dengeli'      # 'dengeli' = iPhone (Qwen3.5 2B) · 'guclu' = Samsung (Qwen3.5 4B, ölçümü çok uzun sürer)
SAYISAL = 3000         # üretilecek sayısal soru sayısı
MANTIK = 900           # üretilecek sözel mantık sorusu sayısı
TUR = 1                # eğitim turu (epoch)
OGRENME_HIZI = 2e-4
OLCUM_ONCE = True      # eğitimden önceki modeli de ölç (karşılaştırma için; ~1 saat)
OLCUM_SONRA = True     # eğitilen modeli ölç (~1 saat)
PAKET = True           # eğitilen modelle telefon model paketi hazırla
'''),
    code(COMMON),
    code(FLUTTER),
    md('## 1. Veri'),
    code(r'''
HIZLI = 'evet' if MODEL == 'dengeli' else 'otomatik'   # uygulamadaki varsayılan çözüm kipi
# Uygulamadan dışa aktarılan eğitim verisi (Ayarlar → Eğitim verisini dışa aktar) Add Input ile eklendiyse katılır.
EK = sorted(glob.glob('/kaggle/input/**/egitim-verisi*.jsonl', recursive=True))
print('Uygulamadan gelen dosyalar:', EK or 'yok')
sh(f'python3 tools/egitim_verisi.py --sayisal {SAYISAL} --mantik {MANTIK} --cikti egitim/sorular.jsonl'
   + (' --ek ' + ' '.join(f'"{e}"' for e in EK) if EK else ''))
sh('flutter test deneme/egitim_istem_test.dart --reporter expanded',
   env={'EGITIM_GIRDI': 'egitim/sorular.jsonl', 'EGITIM_CIKTI': f'{KOD}/egitim/sohbet.jsonl', 'HIZLI': HIZLI})
ORNEKLER = [json.loads(l) for l in open(f'{KOD}/egitim/sohbet.jsonl', encoding='utf-8')]
from collections import Counter
print(len(ORNEKLER), 'örnek', Counter(o['alan'] for o in ORNEKLER))
print('--- örnek ---'); print(json.dumps(ORNEKLER[0], ensure_ascii=False, indent=1)[:3000])
'''),
    md('## 2. Eğitim (LoRA)'),
    code(r'''
sh('pip install -q --upgrade --no-cache-dir unsloth unsloth_zoo')
'''),
    code(r'''
import torch
from unsloth import FastLanguageModel
TABAN = {'dengeli': 'unsloth/Qwen3.5-2B', 'guclu': 'unsloth/Qwen3.5-4B'}[MODEL]
UZUNLUK = 3072
print('GPU:', torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'YOK (Accelerator: GPU T4 x2 seçilmeli)')
try:
    model, tokenizer = FastLanguageModel.from_pretrained(model_name=TABAN, max_seq_length=UZUNLUK,
                                                         load_in_4bit=False, load_in_16bit=True, full_finetuning=False)
except Exception as e:
    print(TABAN, 'yüklenemedi, Qwen deposu deneniyor:', e)
    TABAN = TABAN.replace('unsloth/', 'Qwen/')
    model, tokenizer = FastLanguageModel.from_pretrained(model_name=TABAN, max_seq_length=UZUNLUK,
                                                         load_in_4bit=False, load_in_16bit=True, full_finetuning=False)
tok = getattr(tokenizer, 'tokenizer', tokenizer)
model = FastLanguageModel.get_peft_model(
    model, r=16, lora_alpha=16, lora_dropout=0, bias='none',
    target_modules=['q_proj', 'k_proj', 'v_proj', 'o_proj', 'gate_proj', 'up_proj', 'down_proj'],
    use_gradient_checkpointing='unsloth', random_state=3407, max_seq_length=UZUNLUK)

def metin(o):
    s, u, a = o['messages']
    dusunce = a.get('reasoning_content') or ''
    icerik = f"<think>\n{dusunce}\n</think>\n\n{a['content']}" if dusunce else f"<think>\n\n</think>\n\n{a['content']}"
    return tok.apply_chat_template([{'role': 'system', 'content': s['content']}, {'role': 'user', 'content': u['content']},
                                    {'role': 'assistant', 'content': icerik}], tokenize=False)

metinler = [metin(o) for o in ORNEKLER]
uzunluklar = [len(tok(t)['input_ids']) for t in metinler]
metinler = [t for t, n in zip(metinler, uzunluklar) if n <= UZUNLUK]
print(len(metinler), 'örnek; en uzun', max(uzunluklar), 'jeton')
print('--- şablona yerleşmiş örnek (son 1200 karakter) ---'); print(metinler[0][-1200:])
'''),
    code(r'''
from datasets import Dataset
from trl import SFTTrainer, SFTConfig
from unsloth.chat_templates import train_on_responses_only
veri = Dataset.from_dict({'text': metinler}).shuffle(seed=3407)
ayar = dict(dataset_text_field='text', per_device_train_batch_size=2, gradient_accumulation_steps=4,
            warmup_steps=20, num_train_epochs=TUR, learning_rate=OGRENME_HIZI, logging_steps=10,
            optim='adamw_8bit', weight_decay=0.01, lr_scheduler_type='linear', seed=3407,
            output_dir='/tmp/egitim-cikti', report_to='none', dataset_num_proc=1, save_strategy='no')
try:
    cfg = SFTConfig(max_seq_length=UZUNLUK, **ayar)
except TypeError:
    cfg = SFTConfig(max_length=UZUNLUK, **ayar)
try:
    trainer = SFTTrainer(model=model, processing_class=tok, train_dataset=veri, args=cfg)
except TypeError:
    trainer = SFTTrainer(model=model, tokenizer=tok, train_dataset=veri, args=cfg)
# Yalnızca modelin cevabı öğretilir (yönerge metni değil).
trainer = train_on_responses_only(trainer, instruction_part='<|im_start|>user\n', response_part='<|im_start|>assistant\n')
sonuc_egitim = trainer.train()
KAYIP = [round(h['loss'], 3) for h in trainer.state.log_history if 'loss' in h]
print('Kayıp (loss) seyri:', KAYIP[:3], '…', KAYIP[-3:], '| süre', gecen())
model.save_pretrained(f'{CIKTI}/lora-{MODEL}'); tok.save_pretrained(f'{CIKTI}/lora-{MODEL}')
'''),
    md('## 3. Telefon dosyası (GGUF)'),
    code(r'''
GGUF_DIR = '/tmp/gguf'
try:
    model.save_pretrained_gguf(GGUF_DIR, tokenizer, quantization_method='q4_0')
except Exception as e:
    print('q4_0 olmadı, q4_k_m deneniyor:', e)
    model.save_pretrained_gguf(GGUF_DIR, tokenizer, quantization_method='q4_k_m')
adaylar = [p for p in glob.glob('/tmp/**/*.gguf', recursive=True)
           if 'mmproj' not in p.lower() and '.model_indirme' not in p and re.search(r'q4', os.path.basename(p), re.I)]
assert adaylar, 'GGUF dosyası bulunamadı: ' + str(glob.glob('/tmp/**/*.gguf', recursive=True))
EGITILMIS = f'{CIKTI}/qwen35-{MODEL}-egitimli.gguf'
shutil.copyfile(max(adaylar, key=os.path.getsize), EGITILMIS)
print(EGITILMIS, os.path.getsize(EGITILMIS) // 2**20, 'MB |', gecen())
del trainer, model; import gc; gc.collect(); torch.cuda.empty_cache()
'''),
    md('## 4. Ölçüm (40 soru, uygulamanın kendi koduyla)'),
    code(r'''
sh(f'python3 tools/modelleri_indir.py --yapay-zeka {MODEL} --hedef /tmp/modeller-once')
os.makedirs('/tmp/modeller-sonra', exist_ok=True)
for ad, kaynak in (('embed.gguf', os.path.realpath('/tmp/modeller-once/embed.gguf')), ('llm.gguf', EGITILMIS)):
    hedef = f'/tmp/modeller-sonra/{ad}'
    if os.path.lexists(hedef): os.remove(hedef)
    os.symlink(kaynak, hedef)
SORULAR = [json.loads(l) for l in open('deneme/sinav2/sorular.jsonl', encoding='utf-8') if l.strip()]
BAGLAM = 2048 if MODEL == 'dengeli' else 4096   # telefondaki bağlam

def olc(ad, model_dir):
    log = f'{CIKTI}/olcum-{ad}.log'
    sh('flutter test deneme/gercek_model_test.dart --reporter expanded', check=False, log=log,
       env={'MODEL_DIR': model_dir, 'DENEME_DIR': 'deneme/sinav2', 'BAGLAM': str(BAGLAM), 'DERIN': 'hayir',
            'IS_PARCACIGI': str(min(os.cpu_count() or 4, 4)), 'RAPOR': f'{CIKTI}/olcum-{ad}.md'})
    txt = open(log, encoding='utf-8', errors='replace').read()
    return {int(m[0]): (m[3] == '✓', float(m[4]))
            for m in re.findall(r'Soru (\d+)/\d+: beklenen (\w), verilen (\S+) (✓|✗) \(([\d.]+) sn\)', txt)}

def ozet(res):
    if not res: return 'ölçülmedi / sonuç yok'
    alanlar = {}
    for n, (ok, t) in res.items():
        tur = SORULAR[n - 1]['tur']
        a = 'İngilizce' if tur.startswith('ing') else {'ales-sayisal': 'Sayısal', 'ales-sozel': 'Sözel', 'ales-mantik': 'Mantık'}.get(tur, tur)
        c = alanlar.setdefault(a, [0, 0]); c[0] += ok; c[1] += 1
    dogru = sum(ok for ok, _ in res.values()); sure = sum(t for _, t in res.values()) / len(res)
    return f"{dogru}/{len(res)} doğru, soru başına {sure:.0f} sn | " + ', '.join(f'{a} {c[0]}/{c[1]}' for a, c in alanlar.items())

ONCE = olc('once', '/tmp/modeller-once') if OLCUM_ONCE else {}
print('Eğitimden önce:', ozet(ONCE), '|', gecen())
SONRA = olc('sonra', '/tmp/modeller-sonra') if OLCUM_SONRA else {}
print('Eğitimden sonra:', ozet(SONRA), '|', gecen())
'''),
    md('## 5. Model paketi ve özet'),
    code(r'''
if PAKET:
    ad = 'iphone-egitimli' if MODEL == 'dengeli' else 'samsung-egitimli'
    sh(f'python3 tools/model_paketi_hazirla.py --yapay-zeka {MODEL} --ad {ad} --whisper base --ses fahrettin '
       f'--anlam evet --cikti {CIKTI} --llm-dosyasi {EGITILMIS}', check=False)
fark = ''
if ONCE and SONRA:
    a, b = sum(ok for ok, _ in ONCE.values()), sum(ok for ok, _ in SONRA.values())
    fark = (f'Eğitilen model {b - a} soru DAHA FAZLA doğru çözdü.' if b > a else
            f'Eğitilen model {a - b} soru daha AZ doğru çözdü; telefonda eski modelle devam edilmeli.' if b < a else
            'Doğru sayısı değişmedi.')
degisen = [f'  Soru {n} ({SORULAR[n-1]["tur"]}): ' + ('✗→✓' if SONRA[n][0] else '✓→✗')
           for n in sorted(set(ONCE) & set(SONRA)) if ONCE[n][0] != SONRA[n][0]]
rapor = f"""EĞİTİM SONUCU — {MODEL} ({TABAN})
Veri: {len(metinler)} örnek {dict(Counter(o['alan'] for o in ORNEKLER))}; tur {TUR}, öğrenme hızı {OGRENME_HIZI}
Kayıp: {KAYIP[:2]} … {KAYIP[-2:]}
Önce : {ozet(ONCE)}
Sonra: {ozet(SONRA)}
{fark}
Değişen sorular:
{chr(10).join(degisen) or '  —'}
Çıktılar: {', '.join(sorted(os.listdir(CIKTI)))}
Toplam süre: {gecen()}
"""
open(f'{CIKTI}/sonuc.txt', 'w', encoding='utf-8').write(rapor)
print(rapor)
'''),
]

# ---------------------------------------------------------------- Android defteri
ANDROID = [
    md('''
# Eğitim Asistanı — Android uygulaması ve model paketleri (Kaggle)

GitHub dakikası gerektirmeden Samsung için uygulamayı (`egitim-asistani.apk`) ve iki telefonun model paketlerini
hazırlar. Ekran kartı gerekmez.

**Ayarlar (sağ panel):** Accelerator **None**, Internet **On**, Add Input → kod paketi
(eğitilmiş modeli pakete koymak için eğitim defterinin çıktısını da Add Input ile ekleyebilirsin).
Sonra **Save Version → Save & Run All** (~30-40 dk). Bitince **Output** sekmesinden dosyaları indir.
'''),
    code('''
# ===== AYARLAR =====
APK = True              # Samsung uygulaması
PAKET_SAMSUNG = False   # Samsung model paketi (Qwen3.5 4B, ~3 GB, iki parça) — ilk kurulumda True
PAKET_IPHONE = False    # iPhone model paketi (Qwen3.5 2B, ~1,7 GB) — gerektiğinde True
EGITILMIS_KULLAN = True # eğitim defterinin çıktısı eklendiyse eğitilmiş modeli pakete koy
'''),
    code(COMMON),
    code(r'''
# Java 17 ve Android SDK
if APK:
    sh('DEBIAN_FRONTEND=noninteractive apt-get -qq update >/dev/null 2>&1; '
       'DEBIAN_FRONTEND=noninteractive apt-get -qq install -y openjdk-17-jdk-headless unzip >/dev/null 2>&1')
    JAVA_HOME = sorted(glob.glob('/usr/lib/jvm/java-17-openjdk*'))[0]
    os.environ['JAVA_HOME'] = JAVA_HOME
    SDK = '/opt/android-sdk'
    os.environ['ANDROID_HOME'] = os.environ['ANDROID_SDK_ROOT'] = SDK
    os.environ['PATH'] = f'{JAVA_HOME}/bin:{SDK}/cmdline-tools/latest/bin:{SDK}/platform-tools:' + os.environ['PATH']
    if not os.path.exists(f'{SDK}/cmdline-tools/latest/bin/sdkmanager'):
        sh(f'mkdir -p {SDK}/cmdline-tools && cd /tmp && '
           'curl -sSL -o clt.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip && '
           f'unzip -q clt.zip -d {SDK}/cmdline-tools && mv {SDK}/cmdline-tools/cmdline-tools {SDK}/cmdline-tools/latest')
    sh('yes | sdkmanager --licenses >/dev/null 2>&1; sdkmanager --install "platform-tools" "platforms;android-35" '
       '"build-tools;35.0.0" >/dev/null', check=False)
    sh('java -version')
'''),
    code(FLUTTER),
    code(r'''
if APK:
    sh(f'flutter config --android-sdk {SDK} >/dev/null 2>&1; yes | flutter doctor --android-licenses >/dev/null 2>&1', check=False)
    sh('flutter create --org com.ornek --project-name egitim_asistani --platforms android . && rm -f test/widget_test.dart '
       '&& python3 tools/android_yamala.py')
    # Her derlemede aynı imza: yeni APK eskisinin üzerine kurulur, veriler silinmez.
    sh('mkdir -p ~/.android && cp tools/imza/debug.keystore ~/.android/debug.keystore && flutter pub get')
    ok = sh('flutter build apk --release --target-platform android-arm64', check=False) == 0
    if not ok:
        print('İlk derleme olmadı; USB kamera desteği çıkarılıp yeniden deneniyor.')
        sh('python3 tools/usb_kamerayi_cikar.py && flutter pub get && flutter build apk --release --target-platform android-arm64')
    shutil.copyfile('build/app/outputs/flutter-apk/app-release.apk', f'{CIKTI}/egitim-asistani.apk')
    shutil.rmtree('build', ignore_errors=True)
    print('APK hazır:', os.path.getsize(f'{CIKTI}/egitim-asistani.apk') // 2**20, 'MB |', gecen())
'''),
    code(r'''
egitilmis = {m: sorted(glob.glob(f'/kaggle/input/**/qwen35-{m}-egitimli.gguf', recursive=True)) for m in ('dengeli', 'guclu')}
for istek, model, ad in ((PAKET_SAMSUNG, 'guclu', 'samsung'), (PAKET_IPHONE, 'dengeli', 'iphone')):
    if not istek: continue
    ek = f' --llm-dosyasi {egitilmis[model][0]}' if EGITILMIS_KULLAN and egitilmis[model] else ''
    print(ad, 'paketi', '(eğitilmiş model)' if ek else '(hazır model)')
    sh(f'python3 tools/model_paketi_hazirla.py --yapay-zeka {model} --ad {ad} --whisper base --ses fahrettin '
       f'--anlam evet --cikti {CIKTI}{ek}')
    shutil.rmtree(f'{KOD}/.model_indirme', ignore_errors=True)
print('\n'.join(f'{f}  {os.path.getsize(os.path.join(CIKTI, f)) // 2**20} MB' for f in sorted(os.listdir(CIKTI))))
print('Bitti:', gecen())
'''),
]


def main():
    out = ROOT / "kaggle"
    out.mkdir(exist_ok=True)
    (out / "egitim.ipynb").write_text(json.dumps(notebook(EGITIM, True), ensure_ascii=False, indent=1), encoding="utf-8")
    (out / "android.ipynb").write_text(json.dumps(notebook(ANDROID, False), ensure_ascii=False, indent=1), encoding="utf-8")
    print("kaggle/egitim.ipynb, kaggle/android.ipynb")


if __name__ == "__main__":
    main()
