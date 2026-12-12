#!/usr/bin/env bash
# Eğitimin son adımı (GitHub iş akışında): parçaların ortalamasını modele ekler, uygulamadaki
# llama.cpp sürümüyle GGUF'a çevirir, Q4_0'a sıkıştırır, hazır modelle karşılaştırır ve
# "egitimli-model" sürümüne yükler.
#   tools/egitim/son.sh <parça klasörü> <çıkış dosya adı>
set -euo pipefail
GIRDI="$1"
AD="$2"
: "${LLAMA_CPP_COMMIT:?}"

python tools/egitim/egit.py son --girdi "$GIRDI" --cikti birlesik | tee son.txt
{
  echo "### Son tur"
  python3 tools/egitim/parca_ozeti.py "$GIRDI"
  cat son.txt
} | tee egitim-raporu.md >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
rm -rf ~/.cache/huggingface
df -h / | tail -1

# Uygulamanın llama.cpp'si (llamadart 0.17.5 → llamadart-native v0.8.0-1)
git init -q llama.cpp
( cd llama.cpp
  git fetch -q --depth 1 https://github.com/ggml-org/llama.cpp "$LLAMA_CPP_COMMIT"
  git checkout -q FETCH_HEAD
  pip install -q -r requirements/requirements-convert_hf_to_gguf.txt
  pip install -q ./gguf-py
  cmake -B build -DLLAMA_CURL=OFF -DGGML_NATIVE=OFF -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_SERVER=OFF > /dev/null
  cmake --build build --target llama-quantize -j4 > /dev/null )

# Uygulamadaki hazır model (unsloth): çok-token tahmin katmanı (MTP) yok → --no-mtp; katmanların
# sayı biçimleri de onunkiyle aynı olsun (bazıları Q8_0/Q5_K/Q4_1).
python llama.cpp/convert_hf_to_gguf.py birlesik --outtype f16 --no-mtp --outfile egitimli-f16.gguf
rm -rf birlesik
curl -sSL --retry 3 -o hazir.gguf "https://huggingface.co/unsloth/Qwen3.5-2B-GGUF/resolve/main/Qwen3.5-2B-Q4_0.gguf"
EXTRA=$(python tools/egitim/tur_esle.py hazir.gguf turler.txt)
# shellcheck disable=SC2086
llama.cpp/build/bin/llama-quantize --tensor-type-file turler.txt $EXTRA egitimli-f16.gguf "$AD" Q4_0 2>&1 | grep -v "applying manual override" | tail -5
rm -f egitimli-f16.gguf
# Sohbet şablonu da hazır modelinki olsun (yalnız araç çağrısı biçiminde ayrılıyor; düşünmeli/düşünmesiz
# istemler aynı — sablon_karsilastir.py). Uygulama bugün bu şablonla çalışıyor.
python - <<'PY'
from gguf import GGUFReader
open("sablon.jinja", "w", encoding="utf-8").write(GGUFReader("hazir.gguf").fields["tokenizer.chat_template"].contents())
PY
python llama.cpp/gguf-py/gguf/scripts/gguf_new_metadata.py "$AD" sablonlu.gguf --chat-template-file sablon.jinja --force > /dev/null
mv sablonlu.gguf "$AD"
ls -l "$AD"

python tools/egitim/gguf_karsilastir.py hazir.gguf "$AD" egitim-raporu.md | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"

gh release view egitimli-model >/dev/null 2>&1 || gh release create egitimli-model --prerelease \
  --title "Eğitilmiş yerel model (Qwen3.5 2B)" \
  --notes "Programın açıklamalı sorularıyla eğitilmiş Qwen3.5 2B (Q4_0, GGUF). Kişisel kullanım."
cp egitim-raporu.md "${AD%.gguf}-rapor.md"
gh release upload egitimli-model "$AD" "${AD%.gguf}-rapor.md" --clobber
