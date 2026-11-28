
#!/bin/sh
# Lumen - gera a ISO
set -eu

ALPINE_VER="${ALPINE_VER:-v3.22}"
HERE="$(cd "$(dirname "$0")" && pwd)"

if [ ! -d "$HERE/overlay" ] && [ -f "$HERE/overlay.tar.gz" ]; then
  tar xzf "$HERE/overlay.tar.gz" -C "$HERE"
fi

OUT="${OUT:-$HOME/lumen-iso}"
WORK="${WORK:-$HOME/aports}"

echo ">> Instalando ferramentas de build"

sudo apk add --no-cache alpine-sdk alpine-conf xorriso squashfs-tools \
  grub grub-efi mtools dosfstools git

if [ ! -f "$HOME/.abuild/abuild.conf" ] && ! ls "$HOME"/.abuild/*.rsa >/dev/null 2>&1; then
  echo ">> Gerando chave de assinatura"
  abuild-keygen -i -a -n
fi

sudo addgroup "$(id -un)" abuild 2>/dev/null || true

if [ ! -d "$WORK/.git" ]; then
  echo ">> Baixando aports pelo espelho oficial do GitHub"

  rm -rf "$WORK"

  git clone --depth=1 \
    https://github.com/alpinelinux/aports.git \
    "$WORK"
fi

echo ">> Copiando perfil Lumen"

cp "$HERE/mkimg.lumen.sh" "$WORK/scripts/mkimg.lumen.sh"
cp "$HERE/genapkovl-lumen.sh" "$WORK/scripts/genapkovl-lumen.sh"

chmod +x "$WORK/scripts/genapkovl-lumen.sh"

rm -rf "$WORK/scripts/lumen-overlay"
cp -a "$HERE/overlay" "$WORK/scripts/lumen-overlay"

mkdir -p "$OUT"

cd "$WORK/scripts"

echo ">> Iniciando geração da ISO"

sh mkimage.sh \
  --tag "$ALPINE_VER" \
  --outdir "$OUT" \
  --arch x86_64 \
  --repository "https://dl-cdn.alpinelinux.org/alpine/$ALPINE_VER/main" \
  --repository "https://dl-cdn.alpinelinux.org/alpine/$ALPINE_VER/community" \
  --profile lumen

echo ">> Verificando ISO gerada"

find "$OUT" -maxdepth 1 -type f -name "*.iso" -print

if ! find "$OUT" -maxdepth 1 -type f -name "*.iso" | grep -q .; then
  echo "ERRO: nenhuma ISO foi gerada"
  exit 1
fi

echo ">> ISO Lumen gerada com sucesso!"
ls -lh "$OUT"/*.iso
