#!/bin/sh -e
# Gera o apkovl (configuracao embutida na ISO) a partir de ./lumen-overlay

HOSTNAME="$1"
[ -n "$HOSTNAME" ] || { echo "usage: $0 hostname"; exit 1; }

SRC="$(cd "$(dirname "$0")" && pwd)/lumen-overlay"

cleanup() { rm -rf "$tmp"; }
rc_add() {
	mkdir -p "$tmp/etc/runlevels/$2"
	ln -sf "/etc/init.d/$1" "$tmp/etc/runlevels/$2/$1"
}

tmp="$(mktemp -d)"
trap cleanup EXIT

mkdir -p "$tmp/etc/apk"
echo "$HOSTNAME" > "$tmp/etc/hostname"
printf '%s\n' "main" "community" > /dev/null   # repos sao tratados pelo mkimage
# Pacotes instalados no boot a partir da propria ISO (modo live/diskless)
cat > "$tmp/etc/apk/world" <<EOF
alpine-base
eudev
udev-init-scripts
udev-init-scripts-openrc
seatd
dbus
sway
swaybg
swayidle
swaylock
foot
waybar
wofi
mako
grim
slurp
wl-clipboard
mesa-dri-gallium
mesa-egl
mesa-gbm
libinput
pipewire
pipewire-pulse
wireplumber
pipewire-alsa
networkmanager
networkmanager-wifi
networkmanager-tui
font-inter
font-jetbrains-mono
font-awesome
nano
htop
nodejs
npm
libgcc
libstdc++
ripgrep
git
EOF

# Arquivos do tema/desktop (inittab, home do usuario, scripts de boot...)
cp -a "$SRC"/. "$tmp"/

# Restaura os nomes ocultos (no kit eles vem como dot-config, dot-profile, dot-local)
for n in config profile local; do
	if [ -e "$tmp/home/lumen/dot-$n" ]; then
		mv "$tmp/home/lumen/dot-$n" "$tmp/home/lumen/.$n"
	fi
done
chmod +x "$tmp"/etc/local.d/*.start "$tmp"/home/lumen/.local/bin/*

# Login automatico no tty1 usando o getty do busybox (nao depende do agetty)
cat > "$tmp/etc/inittab" <<'EOF'
::sysinit:/sbin/openrc sysinit
::sysinit:/sbin/openrc boot
::wait:/sbin/openrc default

tty1::respawn:/sbin/getty -n -l /usr/local/bin/lumen-login 38400 tty1
tty2::respawn:/sbin/getty 38400 tty2

::ctrlaltdel:/sbin/reboot
::shutdown:/sbin/openrc shutdown
EOF
mkdir -p "$tmp/usr/local/bin"
cat > "$tmp/usr/local/bin/lumen-login" <<'EOF'
#!/bin/sh
exec su -l lumen
EOF
chmod +x "$tmp/usr/local/bin/lumen-login"

# Em maquinas virtuais (sem 3D), usa renderizacao por software
mkdir -p "$tmp/etc/profile.d"
cat > "$tmp/etc/profile.d/lumen-vm.sh" <<'EOF'
if grep -qi hypervisor /proc/cpuinfo 2>/dev/null; then
	export WLR_RENDERER=pixman
	export WLR_NO_HARDWARE_CURSORS=1
	export LIBGL_ALWAYS_SOFTWARE=1
fi
EOF

# Servicos
rc_add devfs sysinit
rc_add dmesg sysinit
rc_add udev sysinit
rc_add udev-trigger sysinit
rc_add modloop sysinit

rc_add modules boot
rc_add sysctl boot
rc_add hostname boot
rc_add bootmisc boot
rc_add syslog boot

rc_add dbus default
rc_add seatd default
rc_add networkmanager default
rc_add udev-postmount default
rc_add local default

rc_add mount-ro shutdown
rc_add killprocs shutdown
rc_add savecache shutdown

tar -c -C "$tmp" . | gzip -9n > "$HOSTNAME.apkovl.tar.gz"
