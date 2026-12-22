#!/bin/bash
# Fila educada: pinta candidatas para cada carta em rodadas curtas (4 imagens) e CEDE a placa de vídeo
# enquanto houver um Godot com janela rodando (testes de quem mede desempenho não podem ser atrapalhados).
# uso: pinta_fila.sh [quantas=8] [semente=101] [pasta=saida/cand] ["chaves separadas por espaço"]
R=/c/JogoArena/ia_local; M=$R/modelos; G="C:/Godot/Godot_v4.8-stable_win64_console.exe"
n="${1:-8}"; s="${2:-101}"; d="${3:-$R/saida/cand}"
K="${4:-geiser enraizar zunivolt trovoada cascudo espinheiro bolhuda seiva colmeia rolapedra faiscol cogulinhos dentuco maremoto nevasco bolhinha zangao}"
LOTE=4; mkdir -p "$d"; ini=$(date +%s); esperou=0
ocupado() { powershell -NoProfile -Command "(Get-CimInstance Win32_Process -Filter \"Name LIKE 'Godot%'\" | Where-Object { \$_.CommandLine -notmatch '--headless' } | Measure-Object).Count" 2>/dev/null | tr -d '\r\n '; }
cede() { local t0=$(date +%s); while [ "$(ocupado)" != "0" ]; do sleep 6; done; esperou=$(( esperou + $(date +%s) - t0 )); }
prompt() { # $1 = chave -> escreve o prompt em P
  local L=$(grep "^$1|" $R/lista_cartas.txt); [ -z "$L" ] && return 1
  local EL=$(echo "$L" | cut -d'|' -f2) D=$(echo "$L" | cut -d'|' -f3) TIPO=$(echo "$L" | cut -d'|' -f4) FD=$(echo "$L" | cut -d'|' -f5) F PRE
  case $EL in
   fogo) F="volcanic landscape with lava rivers and floating embers";;
   agua) F="glowing underwater coral reef with light rays and bubbles";;
   planta) F="enchanted mossy forest with glowing mushrooms and fireflies";;
   eletrico) F="stormy sky with lightning bolts over rocky cliffs";;
   pedra) F="ancient rocky canyon with crumbling ruins and glowing crystals";;
  esac
  [ -n "$FD" ] && F="$FD"
  if [ "$TIPO" = feitico ]; then PRE="fantasy card game spell illustration, painted digital art, $D, centered composition,"
  else PRE="fantasy card game creature illustration, painted digital art, $D, dynamic pose, centered composition, full body visible,"; fi
  P="$PRE background: $F, dramatic cinematic lighting, rim light, rich saturated colors, highly detailed, stylized, no text, no signature, no watermark, no border, no frame"
}
for k in $K; do
  prompt "$k" || { echo "$k: sem descrição"; continue; }
  echo "$P" > "$d/$k.prompt.txt"
  feitas=0; r=0
  while [ $feitas -lt $n ]; do
    q=$(( n - feitas )); [ $q -gt $LOTE ] && q=$LOTE
    letra=$(echo abcdefgh | cut -c$((r+1)))
    cede
    "$R/sd/sd-cli.exe" --diffusion-model $M/flux1-schnell-Q4_K_S.gguf --vae $M/ae.safetensors --clip_l $M/clip_l.safetensors --t5xxl $M/t5-v1_1-xxl-encoder-Q4_K_M.gguf \
      --backend te=cpu -p "$P" --cfg-scale 1.0 --sampling-method euler --steps 4 -W 1024 -H 1024 -s $(( s + r * 1000 )) -b "$q" -o "$d/${k}_${letra}%02d.png" > "$d/$k.$letra.log" 2>&1
    c=$?; [ $c -ne 0 ] && echo "$k rodada $letra: sd-cli saiu com $c"
    feitas=$(( feitas + q )); r=$(( r + 1 ))
  done
  imgs=$(ls "$d" | grep "^${k}_[a-h][0-9]*\.png$" | sort | sed "s|^|$(cygpath -m "$d")/|" | tr '\n' ' ')
  "$G" --headless -s "$(cygpath -m $R/grade.gd)" -- "$(cygpath -m "$d")/folha_$k.png" 384 $imgs >/dev/null 2>&1
  echo "$k: $(ls "$d" | grep -c "^${k}_[a-h][0-9]*\.png$") imagens ($(( ($(date +%s) - ini) / 60 )) min desde o começo)"
done
echo "FIM em $(( ($(date +%s) - ini) / 60 )) min (esperou $(( esperou / 60 )) min pela placa): $(ls "$d" | grep -c '_[a-h][0-9]*\.png$') imagens, $(ls "$d" | grep -c '^folha_') folhas"
