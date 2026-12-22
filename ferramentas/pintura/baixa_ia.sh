#!/bin/bash
# Baixa o gerador de imagens local (aprovado pelo Junior em 22/12/2026) e confere o SHA-256 de cada arquivo.
# Fontes: lançamento oficial do stable-diffusion.cpp no GitHub e repositórios públicos do Hugging Face. Nenhum token é enviado.
R=/c/JogoArena/ia_local
baixa() {  # <pasta> <nome> <sha256> <url>
  local d="$R/$1" n="$2" h="$3" u="$4"
  if [ -s "$d/$n" ] && [ "$(sha256sum "$d/$n" | cut -d' ' -f1)" = "$h" ]; then echo "JA_TINHA $n"; return 0; fi
  for vez in 1 2 3 4 5 6; do
    curl -sS -L --fail --retry 8 --retry-delay 5 --retry-all-errors -C - -o "$d/$n" "$u" && break
    echo "tentativa $vez de $n falhou"; sleep 10
  done
  local g; g=$(sha256sum "$d/$n" 2>/dev/null | cut -d' ' -f1)
  if [ "$g" = "$h" ]; then echo "OK $n $(stat -c %s "$d/$n") bytes"; else echo "ERRO_HASH $n: veio $g, esperado $h"; return 1; fi
}
(
  baixa zips sd-master-9c4cbc6-bin-win-cuda12-x64.zip 0f2c51f2121ef1e7bf0fbbb23adfee4eadbffef049ff122bab652d029a6f4f4f "https://github.com/leejet/stable-diffusion.cpp/releases/download/master-1283-9c4cbc6/sd-master-9c4cbc6-bin-win-cuda12-x64.zip"
  baixa zips cudart-sd-bin-win-cu12-x64.zip fe20366827d357c00797eebb58244dddab7fd9a348d70090c3871004c320f38d "https://github.com/leejet/stable-diffusion.cpp/releases/download/master-1283-9c4cbc6/cudart-sd-bin-win-cu12-x64.zip"
  baixa modelos clip_l.safetensors 660c6f5b1abae9dc498ac2d21e1347d2abdb0cf6c0c0c8576cd796491d9a6cdd "https://huggingface.co/comfyanonymous/flux_text_encoders/resolve/main/clip_l.safetensors"
  baixa modelos ae.safetensors afc8e28272cd15db3919bacdb6918ce9c1ed22e96cb12c4d5ed0fba823529e38 "https://huggingface.co/Comfy-Org/Z-Image-Turbo/resolve/main/split_files/vae/ae.safetensors"
  baixa modelos t5-v1_1-xxl-encoder-Q4_K_M.gguf 6be2b0b7e2de7cf2919340c88cb802a103a997ce46c53131cec91958c1db1af4 "https://huggingface.co/city96/t5-v1_1-xxl-encoder-gguf/resolve/main/t5-v1_1-xxl-encoder-Q4_K_M.gguf"
) &
baixa modelos flux1-schnell-Q4_K_S.gguf 4fd16477b3a5296d0cf722c4b92a9fd7f30d09ac7495826e4465d8de9c9fd973 "https://huggingface.co/city96/FLUX.1-schnell-gguf/resolve/main/flux1-schnell-Q4_K_S.gguf"
wait
echo "FIM $(date +%H:%M)"; ls -la $R/zips $R/modelos | awk '{print $5, $9}'
