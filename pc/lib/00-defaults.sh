DEFAULT_ENV_FILE="$PC_ROOT/.env"
EXAMPLE_ENV_FILE="$PC_ROOT/.env.example"
PACKAGE_FILE="$PC_ROOT/packages.txt"
AUR_PACKAGE_FILE="$PC_ROOT/aur-packages.txt"
STAGING_DIR="$PC_ROOT/.work/bootstrap"
CONFIRM_PHRASE="yes, do as I say"

TARGET_MODE="host"
TARGET_ROOT="/mnt"

APPLY=false
INSTALL_ARCH=false
PARTITION_OS_DISK=false
PACKAGES=false
SYSTEM=false
SERVICES=false
ENABLE_SERVICES=false
START_SERVICES=false
CHECK_LIVE_TARGET=false
CHECK_HEALTH=false
ALL=false
INIT_ENV=false
LIST_DISKS=false

ENV_FILE="$DEFAULT_ENV_FILE"
CLI_TARGET_MODE=""
CLI_TARGET_ROOT=""
LOADED_REAL_ENV=false
LOADED_EXAMPLE_ENV=false
DESTRUCTIVE_CONFIRMED=false

PC_HOSTNAME="REPLACE_ME_HOSTNAME"
PC_USER="REPLACE_ME_USERNAME"
TIMEZONE="America/Los_Angeles"
LOCALE="en_US.UTF-8"
KEYMAP="us"
OS_DISK="/dev/disk/by-id/REPLACE_ME_OS_DISK"
EFI_PARTITION="/dev/disk/by-id/REPLACE_ME_OS_DISK-part1"
ROOT_PARTITION="/dev/disk/by-id/REPLACE_ME_OS_DISK-part2"
BOOTLOADER="grub"
GRUB_BOOTLOADER_ID="cachyos"
KERNEL_PACKAGE="linux-cachyos"
KERNEL_HEADERS_PACKAGE="linux-cachyos-headers"
# No per-kernel NVIDIA module packages: the driver is the pinned AUR
# 595 production DKMS set in aur-packages.txt (615/620 broke resume).
KERNEL_EXTRA_PACKAGES=(
  linux-cachyos-lts
  linux-cachyos-lts-headers
)
CACHYOS_VARIANT="znver4"
CACHYOS_KEY_FPR="882DCFE48E2051D48E2562ABF3B607488DB35A47"
MICROCODE_PACKAGE="amd-ucode"
INSTALL_MICROCODE="true"
BTRFS_OS_MOUNT_OPTS="rw,noatime,compress=zstd:1"
OS_SUBVOL_TEMP_MOUNT="/run/pc-bootstrap-rootfs"
ROOT_SUBVOL_LAYOUT=(
  "@|/"
  "@home|/home"
  "@root|/root"
  "@srv|/srv"
  "@cache|/var/cache"
  "@tmp|/var/tmp"
  "@log|/var/log"
)
USER_SUPPLEMENTAL_GROUPS=(
  wheel
  network
  libvirt
  audio
  video
  storage
  lp
  rfkill
  docker
  users
  nopasswdlogin
  sys
  input
  gamemode
  i2c
)
ENABLE_UFW="true"
KDECONNECT_LAN_CIDR="192.168.1.0/24"
TAILSCALE_CIDR="100.64.0.0/10"
ENABLE_SYSTEMD_TIMESYNCD="true"
ENABLE_SYSTEMD_RESOLVED="true"
ENABLE_NETWORKMANAGER="true"
ENABLE_BLUETOOTH="true"
ENABLE_LIBVIRTD="true"
ENABLE_PLASMALOGIN="true"
ENABLE_AVAHI="true"
ENABLE_FSTRIM_TIMER="true"
ENABLE_SMARTD="false"
ENABLE_NFTABLES="false"
ENABLE_PODMAN="true"
ENABLE_DISTROBOX="true"
ENABLE_FIREFOX="true"
ENABLE_ZSH="true"
ENABLE_TAILSCALED="true"
ENABLE_DOCKER="true"
ENABLE_KEYD="true"
ENABLE_LACTD="true"
ENABLE_SSH_INHIBIT="true"
ENABLE_RAM_RGB="true"
ENABLE_PC_WOL="true"
ENABLE_PC_WORKERS="true"
ENABLE_BPFTUNE="true"
ENABLE_NVIDIA_SUSPEND_HOOKS="true"
ENABLE_SNAPPER_TIMELINE="false"
ENABLE_SYSTEMD_OOMD="false"
EXPECT_INSTALLED_MARKERS="false"
SETUP_DOTFILES="true"
PC_WOL_INTERFACE="enp9s0"
NAS_SERVER_IP="192.168.1.218"
NAS_SHARES=(media personal torrents replicas backups staging)
NAS_CREDS_SOURCE=""
PC_STATIC_ADDRESS="192.168.1.50/24"
PC_GATEWAY="192.168.1.254"
PC_DNS="1.1.1.1;8.8.8.8;"
START_SERVICES_AFTER_ENABLE="false"
ALLOW_RAW_DEV_PATHS="false"
ALLOW_QEMU_DEVICE_NAMES="false"
DISK_LAYOUT_REVIEWED="false"
VALIDATE_WRITE_TESTS="true"

declare -a PACMAN_PACKAGES=()
declare -a AUR_PACKAGES=()
declare -A AUR_PACKAGE_VERSIONS=()
