check_pass() {
  printf '[PASS] %s\n' "$*"
  CHECK_PASS=$((CHECK_PASS + 1))
}

check_warn() {
  printf '[WARN] %s\n' "$*"
  CHECK_WARN=$((CHECK_WARN + 1))
}

check_fail() {
  printf '[FAIL] %s\n' "$*"
  CHECK_FAIL=$((CHECK_FAIL + 1))
}

print_check_summary() {
  printf '\nNAS check summary\n'
  printf '=================\n'
  printf 'PASS=%s\n' "$CHECK_PASS"
  printf 'WARN=%s\n' "$CHECK_WARN"
  printf 'FAIL=%s\n' "$CHECK_FAIL"
  if [[ "$CHECK_FAIL" -eq 0 ]]; then
    printf 'RESULT: HEALTHY\n'
    return 0
  fi
  printf 'RESULT: UNHEALTHY\n'
  return 1
}

check_path_exists() {
  local path="$1"
  [[ -e "$path" || -L "$path" ]] && check_pass "$path exists" || check_fail "$path exists"
}

check_dir_exists() {
  local path="$1"
  [[ -d "$path" ]] && check_pass "$path exists" || check_fail "$path exists"
}

check_file_mode() {
  local file_path="$1" expected="$2" label="$3" actual
  if [[ ! -e "$file_path" ]]; then
    check_fail "$label ($file_path missing)"
    return 0
  fi
  actual="$(stat -Lc '%a' "$file_path" 2>/dev/null || true)"
  [[ "$actual" == "$expected" ]] && check_pass "$label" || check_fail "$label (mode=${actual:-unknown})"
}

check_owner_mode() {
  local file_path="$1" expected_owner="$2" expected_mode="$3" label="$4" actual_owner actual_mode
  if [[ ! -e "$file_path" ]]; then
    check_fail "$label ($file_path missing)"
    return 0
  fi
  actual_owner="$(stat -c '%u:%g' "$file_path" 2>/dev/null || true)"
  actual_mode="$(stat -c '%a' "$file_path" 2>/dev/null || true)"
  if [[ "$actual_owner" == "$expected_owner" && "$actual_mode" == "$expected_mode" ]]; then
    check_pass "$label"
  else
    check_fail "$label (owner=$actual_owner mode=$actual_mode)"
  fi
}

check_file_matches_source() {
  local source_file="$1" installed_file="$2" label="$3"
  if [[ ! -f "$source_file" || ! -f "$installed_file" ]]; then
    check_fail "$label (source or installed file missing)"
  elif cmp -s "$source_file" "$installed_file"; then
    check_pass "$label"
  else
    check_fail "$label"
  fi
}

check_script_syntax() {
  local installed_path="$1" shebang python_code
  shebang="$(head -n 1 "$(target_path "$installed_path")" 2>/dev/null || true)"
  case "$shebang" in
  *python*)
    python_code="import ast; ast.parse(open('$installed_path', encoding='utf-8').read(), filename='$installed_path')"
    if check_run_target python -c "$python_code" >/dev/null 2>&1; then
      check_pass "$installed_path Python syntax"
    else
      check_fail "$installed_path Python syntax"
    fi
    ;;
  *bash*)
    if check_run_target bash -n "$installed_path" >/dev/null 2>&1; then
      check_pass "$installed_path Bash syntax"
    else
      check_fail "$installed_path Bash syntax"
    fi
    ;;
  *)
    check_fail "$installed_path has a supported executable shebang"
    ;;
  esac
}

check_mount_exists() {
  local path="$1"
  if findmnt "$path" >/dev/null 2>&1; then
    check_pass "$path is mounted"
  else
    check_fail "$path is mounted"
  fi
}

check_mount_count_one() {
  local path="$1" count
  count="$(findmnt -rn -o TARGET 2>/dev/null | awk -v path="$path" '$0 == path { count++ } END { print count + 0 }')"
  if [[ "$count" -eq 1 ]]; then
    check_pass "$path has exactly one mount"
  else
    check_fail "$path has exactly one mount (found $count)"
  fi
}

check_no_transport_error() {
  local path="$1" err
  err="$(ls "$path" 2>&1 >/dev/null || true)"
  if [[ "$err" == *"Transport endpoint is not connected"* ]]; then
    check_fail "$path is not a broken FUSE endpoint"
  else
    check_pass "$path is not a broken FUSE endpoint"
  fi
}

check_mount_mergerfs_like() {
  local path="$1" label="$2" fstype source
  fstype="$(findmnt -n -o FSTYPE "$path" 2>/dev/null || true)"
  source="$(findmnt -n -o SOURCE "$path" 2>/dev/null || true)"
  if [[ "$fstype" == *fuse* || "$fstype" == *mergerfs* || "$source" == *"/mnt/disk"* ]]; then
    check_pass "$label"
  else
    check_fail "$label (fstype=$fstype source=$source)"
  fi
}

check_mount_fstype() {
  local path="$1" expected="$2" label="$3" fstype
  fstype="$(findmnt -n -o FSTYPE "$path" 2>/dev/null || true)"
  [[ "$fstype" == "$expected" ]] && check_pass "$label" || check_fail "$label (fstype=$fstype)"
}

check_mount_option_contains_any() {
  local path="$1" label="$2" options candidate
  shift 2
  options="$(findmnt -n -o OPTIONS "$path" 2>/dev/null || true)"
  for candidate in "$@"; do
    if [[ ",$options," == *",$candidate,"* ]]; then
      check_pass "$label"
      return 0
    fi
  done
  check_fail "$label (options=$options)"
}

check_mount_option_not_contains() {
  local path="$1" label="$2" token="$3" options
  options="$(findmnt -n -o OPTIONS "$path" 2>/dev/null || true)"
  if [[ ",$options," == *",$token,"* ]]; then
    check_fail "$label (options=$options)"
  else
    check_pass "$label"
  fi
}

check_file_contains_literal() {
  local path="$1" text="$2" label="$3"
  if [[ ! -f "$path" ]]; then
    check_fail "$label ($path missing)"
  elif grep -Fq "$text" "$path"; then
    check_pass "$label"
  else
    check_fail "$label"
  fi
}

check_file_not_contains_literal() {
  local path="$1" text="$2" label="$3"
  if [[ ! -f "$path" ]]; then
    check_fail "$label ($path missing)"
  elif grep -Fq "$text" "$path"; then
    check_fail "$label"
  else
    check_pass "$label"
  fi
}

check_symlink_target() {
  local path="$1" expected="$2" label="$3"
  if [[ -L "$path" && "$(readlink "$path")" == "$expected" ]]; then
    check_pass "$label"
  else
    check_fail "$label"
  fi
}

check_file_contains_regex() {
  local path="$1" pattern="$2" label="$3"
  if [[ ! -f "$path" ]]; then
    check_fail "$label ($path missing)"
  elif grep -Eq "$pattern" "$path"; then
    check_pass "$label"
  else
    check_fail "$label"
  fi
}

check_no_duplicate_fstab_mount() {
  local fstab="$1" mountpoint="$2" count
  if [[ ! -f "$fstab" ]]; then
    check_fail "fstab exists at $fstab"
    return 0
  fi
  count="$(awk -v mp="$mountpoint" '$1 !~ /^#/ && $2 == mp { count++ } END { print count+0 }' "$fstab")"
  if (( count == 1 )); then
    check_pass "fstab has exactly one entry for $mountpoint"
  else
    check_fail "fstab has $count entries for $mountpoint"
  fi
}

fstab_line_for_mount() {
  local fstab="$1" mountpoint="$2"
  awk -v mp="$mountpoint" '$1 !~ /^#/ && $2 == mp { print; found=1 } END { exit !found }' "$fstab" 2>/dev/null || true
}

check_no_fstab_mergerfs_entry() {
  local fstab="$1" mountpoint="$2" count
  if [[ ! -f "$fstab" ]]; then
    check_fail "fstab exists at $fstab"
    return 0
  fi
  count="$(awk -v mp="$mountpoint" '$1 !~ /^#/ && $2 == mp && $3 == "mergerfs" { count++ } END { print count + 0 }' "$fstab")"
  if (( count == 0 )); then
    check_pass "fstab has no mergerfs entry for $mountpoint"
  else
    check_fail "fstab has $count mergerfs entries for $mountpoint; mergerfs is managed by systemd mount units"
  fi
}

check_mergerfs_mount_unit() {
  local mountpoint="$1" branch_suffix="$2" unit_name unit_path idx token
  unit_name="$(mount_unit_name_for_path "$mountpoint")"
  unit_path="$(target_path "/etc/systemd/system/$unit_name")"
  check_path_exists "$unit_path"
  [[ -f "$unit_path" ]] || return 0
  check_file_contains_literal "$unit_path" "Where=$mountpoint" "$unit_name uses $mountpoint"
  check_file_contains_literal "$unit_path" "Type=mergerfs" "$unit_name uses mergerfs type"
  check_file_not_contains_literal "$unit_path" "$PARITY_MOUNT" "$unit_name excludes parity mount"
  for idx in "${!DATA_DISK_LABELS[@]}"; do
    token="/mnt/disk$((idx + 1))/$branch_suffix"
    check_file_contains_literal "$unit_path" "$token" "$unit_name source contains $token"
  done
  if [[ "$mountpoint" == "$MERGERFS_MOUNT" ]]; then
    check_file_contains_literal "$unit_path" "category.create=$MERGERFS_CREATE_POLICY" "$unit_name has create policy"
    check_file_contains_literal "$unit_path" "moveonenospc=true" "$unit_name moves on no space"
    check_file_contains_literal "$unit_path" "minfreespace=$MERGERFS_MIN_FREE_SPACE" "$unit_name has min free space policy"
  fi
  if [[ "$mountpoint" == "$SNAPSHOT_VIEW_MOUNT" ]]; then
    check_file_contains_literal "$unit_path" "Options=defaults,ro," "$unit_name is read-only"
  fi
  check_unit_enabled "$unit_name" true
}

check_package_installed() {
  local package="$1"
  if check_run_target pacman -Q "$package" >/dev/null 2>&1; then
    check_pass "$package package installed"
  else
    check_fail "$package package installed"
  fi
}

check_unit_enabled() {
  local unit="$1" required="${2:-true}"
  if check_run_target systemctl is-enabled "$unit" >/dev/null 2>&1; then
    check_pass "$unit enabled"
  elif [[ "$required" == "true" ]]; then
    check_fail "$unit enabled"
  else
    check_warn "$unit not enabled"
  fi
}

check_unit_active() {
  local unit="$1" required="${2:-true}"
  if check_run_target systemctl is-active "$unit" >/dev/null 2>&1; then
    check_pass "$unit active"
  elif [[ "$required" == "true" ]]; then
    check_fail "$unit active"
  else
    check_warn "$unit not active"
  fi
}

check_unit_not_failed() {
  local unit="$1"
  if check_run_target systemctl is-failed "$unit" >/dev/null 2>&1; then
    check_fail "$unit is not failed"
  else
    check_pass "$unit is not failed"
  fi
}

check_oneshot_succeeded() {
  local unit="$1" result exit_status
  result="$(check_run_target systemctl show "$unit" -p Result --value 2>/dev/null || true)"
  exit_status="$(check_run_target systemctl show "$unit" -p ExecMainStatus --value 2>/dev/null || true)"
  if [[ "$result" == "success" && "$exit_status" == "0" ]]; then
    check_pass "$unit completed successfully"
  else
    check_fail "$unit completed successfully (Result=${result:-unknown} ExecMainStatus=${exit_status:-unknown})"
  fi
}

check_btrfs_subvolume() {
  local path="$1"
  if ! command -v btrfs >/dev/null 2>&1; then
    check_fail "btrfs command available for subvolume checks"
  elif btrfs subvolume show "$path" >/dev/null 2>&1; then
    check_pass "$path is a btrfs subvolume"
  else
    check_fail "$path is a btrfs subvolume"
  fi
}

check_device_fstype_label() {
  local device="$1" expected_type="$2" expected_label="${3:-}" label="$4" actual_type actual_label
  actual_type="$(blkid_value "$device" TYPE || true)"
  actual_label="$(blkid_value "$device" LABEL || true)"
  [[ "$actual_type" == "$expected_type" ]] && check_pass "$label type is $expected_type" || check_fail "$label type is $expected_type (found ${actual_type:-none})"
  if [[ -n "$expected_label" ]]; then
    [[ "$actual_label" == "$expected_label" ]] && check_pass "$label label is $expected_label" || check_fail "$label label is $expected_label (found ${actual_label:-none})"
  fi
}

check_write_behavior() {
  [[ "$VALIDATE_WRITE_TESTS" == "true" ]] || return 0
  local data_path snapshot_path test_path
  data_path="$(active_mount_path "$MERGERFS_MOUNT")"
  snapshot_path="$(active_mount_path "$SNAPSHOT_VIEW_MOUNT")"
  test_path="$data_path/.nas-bootstrap-health-write-test"
  if touch "$test_path" >/dev/null 2>&1 && [[ -f "$test_path" ]]; then
    rm -f "$test_path"
    check_pass "$MERGERFS_MOUNT is writable"
  else
    check_fail "$MERGERFS_MOUNT is writable"
  fi
  test_path="$snapshot_path/.nas-bootstrap-should-not-write"
  if touch "$test_path" >/dev/null 2>&1; then
    rm -f "$test_path"
    check_fail "$SNAPSHOT_VIEW_MOUNT rejects writes"
  else
    check_pass "$SNAPSHOT_VIEW_MOUNT rejects writes"
  fi
}

check_managed_systemd_units() {
  local source_file unit installed_file verify_output load_state load_unit
  while IFS= read -r -d '' source_file; do
    unit="$(basename -- "$source_file")"
    if [[ "$PC_WORKER_ORCHESTRATION_ENABLE" != "true" ]] &&
      [[ "$unit" == immich-ml-wake-proxy.service || "$unit" == tdarr-wake-monitor.service || "$unit" == tdarr-wake-monitor.timer ]]; then
      continue
    fi
    if [[ "$AMAZON_CART_ENABLE" != "true" ]] && [[ "$unit" == amazon-cart.service ]]; then
      continue
    fi
    installed_file="$(target_path "/etc/systemd/system/$unit")"
    check_path_exists "$installed_file"
    if [[ "$unit" == immich-ml-wake-proxy.service || "$unit" == tdarr-wake-monitor.service ]]; then
      if [[ -f "$installed_file" ]] && cmp -s <(sed -E "s/^User=.*/User=$NAS_USER/" "$source_file") "$installed_file"; then
        check_pass "$unit matches bootstrap source with configured user"
      else
        check_fail "$unit matches bootstrap source with configured user"
      fi
    elif [[ "$unit" == amazon-cart.service ]]; then
      # installer renders __NAS_USER__ placeholders (60-services.sh)
      if [[ -f "$installed_file" ]] && cmp -s <(sed -e "s/__NAS_USER__/$NAS_USER/g" "$source_file") "$installed_file"; then
        check_pass "$unit matches bootstrap source"
      else
        check_fail "$unit matches bootstrap source"
      fi
    elif [[ "$unit" == workstation-state-recorder.service ]]; then
      # installer renders __STATE_USER__/__STATE_GROUP__ placeholders (60-services.sh)
      if [[ -f "$installed_file" ]] && cmp -s <(sed -e "s/__STATE_USER__/$NAS_USER/g" -e "s/__STATE_GROUP__/$NAS_GROUP/g" "$source_file") "$installed_file"; then
        check_pass "$unit matches bootstrap source"
      else
        check_fail "$unit matches bootstrap source"
      fi
    else
      check_file_matches_source "$source_file" "$installed_file" "$unit matches bootstrap source"
    fi
    if verify_output="$(check_run_target systemd-analyze verify --man=no "/etc/systemd/system/$unit" 2>&1)"; then
      check_pass "$unit passes systemd-analyze verify"
    else
      printf '%s\n' "$verify_output"
      check_fail "$unit passes systemd-analyze verify"
    fi
    if [[ "$TARGET_MODE" == "host" ]]; then
      load_unit="$unit"
      if [[ "$unit" == *@.service ]]; then
        load_unit="${unit/@.service/@disk1.service}"
      fi
      load_state="$(systemctl show "$load_unit" -p LoadState --value 2>/dev/null || true)"
      [[ "$load_state" == "loaded" ]] && check_pass "$load_unit is loaded by systemd" || check_fail "$load_unit is loaded by systemd (LoadState=${load_state:-unknown})"
    fi
  done < <(find "$NAS_ROOT/config/systemd" -maxdepth 1 -type f -print0 | LC_ALL=C sort -z)
}

check_managed_config_artifacts() {
  local source_file source_name installed_path installed_file expected_mode
  while IFS= read -r -d '' source_file; do
    source_name="$(basename -- "$source_file")"
    installed_path=""
    expected_mode=""
    case "$source_name" in
    btrbk.conf.example) installed_path="/etc/btrbk/btrbk.conf" ;;
    docker-daemon.json.example) installed_path="/etc/docker/daemon.json" ;;
    nas-notify.env.example) installed_path="/etc/nas-notify.env.example"; expected_mode="600" ;;
    smb.conf.example) installed_path="/etc/samba/smb.conf" ;;
    snapraid.conf.example) installed_path="/etc/snapraid.conf" ;;
    smartd.conf)
      [[ "$SMART_ENABLE" == "true" ]] || continue
      installed_path="/etc/smartd.conf"
      ;;
    btrfs-scrub.sh) installed_path="/usr/local/bin/nas-btrfs-scrub"; expected_mode="755" ;;
    nas-secrets) installed_path="/usr/local/bin/nas-secrets"; expected_mode="755" ;;
    immich-album-router.sh) installed_path="/usr/local/sbin/immich-album-router.sh"; expected_mode="755" ;;
    snapraid-sync.sh | snapraid-scrub.sh | minecraft-sync.sh | atuin-server-setup.sh) installed_path="/usr/local/bin/$source_name"; expected_mode="755" ;;
    homekit-discovery-watchdog) installed_path="/usr/local/sbin/homekit-discovery-watchdog"; expected_mode="755" ;;
    igmp-querier.py) installed_path="/usr/local/sbin/igmp-querier.py"; expected_mode="755" ;;
    nas-*) installed_path="/usr/local/sbin/$source_name"; expected_mode="755" ;;
    *)
      check_fail "bootstrap config source has an explicit installed-artifact check: $source_name"
      continue
      ;;
    esac
    installed_file="$(target_path "$installed_path")"
    if [[ "$source_name" == "smb.conf.example" ]]; then
      if [[ -f "$installed_file" ]] && cmp -s <(sed "s|REPLACE_ME_SMB_INTERFACES|$SMB_INTERFACES|" "$source_file") "$installed_file"; then
        check_pass "$installed_path matches bootstrap source with reviewed interfaces"
      else
        check_fail "$installed_path matches bootstrap source with reviewed interfaces"
      fi
    else
      check_file_matches_source "$source_file" "$installed_file" "$installed_path matches bootstrap source"
    fi
    if [[ -n "$expected_mode" ]]; then
      check_file_mode "$installed_file" "$expected_mode" "$installed_path mode is $expected_mode"
    fi
    if [[ "$expected_mode" == "755" ]]; then
      check_script_syntax "$installed_path"
    fi
  done < <(find "$NAS_ROOT/config" -maxdepth 1 -type f -print0 | LC_ALL=C sort -z)

  local mapping source_relative installed_relative mode
  for mapping in \
    "profile.d/nas-kernel-reminder.sh|/etc/profile.d/nas-kernel-reminder.sh|644" \
    "zsh/zshrc|/etc/zsh/zshrc|644" \
    "sysctl/99-ipv4-only.conf|/etc/sysctl.d/99-ipv4-only.conf|644" \
    "sysctl/99-swappiness.conf|/etc/sysctl.d/99-swappiness.conf|644" \
    "network/nas-ipv4-ethernet.nmconnection|/etc/NetworkManager/system-connections/nas-ipv4-ethernet.nmconnection|600" \
    "ssh/99-ipv4-only.conf|/etc/ssh/sshd_config.d/99-ipv4-only.conf|644" \
    "nut/nut.conf|/etc/nut/nut.conf|644" \
    "nut/ups.conf|/etc/nut/ups.conf|644" \
    "nut/upsd.conf|/etc/nut/upsd.conf|640" \
    "nut/upssched.conf|/etc/nut/upssched.conf|644" \
    "nut/upssched-cmd|/usr/bin/upssched-cmd|755" \
    "tmpfiles.d/nas-uptime.conf|/etc/tmpfiles.d/nas-uptime.conf|644"; do
    IFS='|' read -r source_relative installed_relative mode <<<"$mapping"
    installed_file="$(target_path "$installed_relative")"
    check_file_matches_source "$NAS_ROOT/config/$source_relative" "$installed_file" "$installed_relative matches bootstrap source"
    check_file_mode "$installed_file" "$mode" "$installed_relative mode is $mode"
  done

  check_managed_systemd_units
}

check_common_identity_and_base_os() {
  local locale_output timezone_target group_output
  check_symlink_target "$(target_path /etc/localtime)" "/usr/share/zoneinfo/$TIMEZONE" "timezone is $TIMEZONE"
  check_file_contains_literal "$(target_path /etc/locale.conf)" "LANG=$LOCALE" "locale.conf selects $LOCALE"
  locale_output="$(check_run_target locale -a 2>/dev/null || true)"
  if grep -Eiq '^en_US[.]utf-?8$' <<<"$locale_output"; then
    check_pass "$LOCALE locale is generated"
  else
    check_fail "$LOCALE locale is generated"
  fi
  check_file_contains_literal "$(target_path /etc/hostname)" "$NAS_HOSTNAME" "hostname file selects $NAS_HOSTNAME"
  check_file_contains_literal "$(target_path /etc/hosts)" "127.0.1.1 $NAS_HOSTNAME.localdomain $NAS_HOSTNAME" "hosts file maps $NAS_HOSTNAME"
  check_file_contains_literal "$(target_path /etc/sudoers.d/10-wheel)" "%wheel ALL=(ALL:ALL) ALL" "wheel sudo policy installed"
  check_file_mode "$(target_path /etc/sudoers.d/10-wheel)" "440" "wheel sudo policy mode is 440"
  check_file_contains_literal "$(target_path /etc/sudoers.d/chilly-nopasswd)" "$NAS_USER ALL=(ALL) NOPASSWD: ALL" "user passwordless sudo installed"
  check_file_mode "$(target_path /etc/sudoers.d/chilly-nopasswd)" "440" "user passwordless sudo mode is 440"
  check_file_contains_literal "$(target_path /etc/pacman.conf)" "IgnorePkg   = linux linux-headers" "pacman pins kernel and headers"
  check_run_target id "$NAS_USER" >/dev/null 2>&1 && check_pass "$NAS_USER exists" || check_fail "$NAS_USER exists"
  check_run_target getent group "$NAS_GROUP" >/dev/null 2>&1 && check_pass "$NAS_GROUP group exists" || check_fail "$NAS_GROUP group exists"
  group_output="$(check_run_target id -nG "$NAS_USER" 2>/dev/null || true)"
  grep -Eq '(^| )wheel( |$)' <<<"$group_output" && check_pass "$NAS_USER is in wheel" || check_fail "$NAS_USER is in wheel"
  grep -Eq '(^| )docker( |$)' <<<"$group_output" && check_pass "$NAS_USER is in docker" || check_fail "$NAS_USER is in docker"
  grep -Eq "(^| )$NAS_GROUP( |$)" <<<"$group_output" && check_pass "$NAS_USER is in $NAS_GROUP" || check_fail "$NAS_USER is in $NAS_GROUP"
  primary_group="$(check_run_target id -gn "$NAS_USER" 2>/dev/null || true)"
  [[ "$primary_group" == "$NAS_GROUP" ]] && check_pass "$NAS_USER primary group is $NAS_GROUP" || check_fail "$NAS_USER primary group is $NAS_GROUP"
  primary_gid="$(check_run_target id -g "$NAS_USER" 2>/dev/null || true)"
  user_uid="$(check_run_target id -u "$NAS_USER" 2>/dev/null || true)"
  [[ -n "$primary_gid" && "$primary_gid" == "$user_uid" ]] && check_pass "$NAS_GROUP gid matches $NAS_USER uid" || check_fail "$NAS_GROUP gid matches $NAS_USER uid"
  check_unit_enabled NetworkManager true
  if [[ "$TARGET_MODE" == "host" ]]; then
    check_unit_active NetworkManager true
    check_unit_not_failed NetworkManager
    timezone_target="$(timedatectl show -p Timezone --value 2>/dev/null || true)"
    [[ "$timezone_target" == "$TIMEZONE" ]] && check_pass "runtime timezone is $TIMEZONE" || check_fail "runtime timezone is $TIMEZONE"
    [[ "$(sysctl -n net.ipv6.conf.all.disable_ipv6 2>/dev/null || true)" == "1" ]] && check_pass "IPv6 is disabled at runtime" || check_fail "IPv6 is disabled at runtime"
    [[ "$(sysctl -n vm.swappiness 2>/dev/null || true)" == "10" ]] && check_pass "vm.swappiness is 10 at runtime" || check_fail "vm.swappiness is 10 at runtime"
    if nmcli -g NAME connection show 2>/dev/null | grep -Fxq "NAS IPv4 Ethernet"; then
      check_pass "NAS IPv4 Ethernet profile is loaded"
    else
      check_fail "NAS IPv4 Ethernet profile is loaded"
    fi
    if sshd -t >/dev/null 2>&1; then
      check_pass "sshd configuration parses"
    else
      check_fail "sshd configuration parses"
    fi
  fi
}

check_common_os_mounts() {
  check_mount_exists "$(active_mount_path /)"
  check_mount_exists "$(active_mount_path /home)"
  check_mount_exists "$(active_mount_path /var/log)"
  check_mount_exists "$(active_mount_path /var/cache/pacman/pkg)"
  check_mount_exists "$(active_mount_path /.snapshots)"
  check_mount_option_contains_any "$(active_mount_path /)" "root uses @ subvolume" "subvol=@" "subvol=/@"
  check_mount_option_contains_any "$(active_mount_path /home)" "/home uses @home subvolume" "subvol=@home" "subvol=/@home"
  check_mount_option_contains_any "$(active_mount_path /var/log)" "/var/log uses @log subvolume" "subvol=@log" "subvol=/@log"
  check_mount_option_contains_any "$(active_mount_path /var/cache/pacman/pkg)" "/var/cache/pacman/pkg uses @pkg subvolume" "subvol=@pkg" "subvol=/@pkg"
  check_mount_option_contains_any "$(active_mount_path /var/lib/containerd)" "/var/lib/containerd uses @containerd subvolume" "subvol=@containerd" "subvol=/@containerd"
  check_mount_option_contains_any "$(active_mount_path /.snapshots)" "/.snapshots uses @snapshots subvolume" "subvol=@snapshots" "subvol=/@snapshots"
  if [[ "$SWAP_ENABLE" == "true" ]]; then
    check_mount_exists "$(active_mount_path "$SWAP_MOUNT")"
    check_mount_option_contains_any "$(active_mount_path "$SWAP_MOUNT")" "$SWAP_MOUNT uses @swap subvolume" "subvol=@swap" "subvol=/@swap"
  fi
}

check_common_data_mounts() {
  local idx mountpoint directory subvol path expected_mode
  for idx in "${!DATA_DISK_LABELS[@]}"; do
    mountpoint="$(active_mount_path "/mnt/disk$((idx + 1))")"
    check_mount_exists "$mountpoint"
    check_mount_fstype "$mountpoint" btrfs "$mountpoint is btrfs"
    check_dir_exists "$mountpoint/pool"
    check_dir_exists "$mountpoint/snapshots"
    check_owner_mode "$mountpoint/pool" "$PUID:$PGID" "775" "$mountpoint/pool ownership and mode"
    for directory in "${POOL_DIRECTORIES[@]}"; do
      path="$mountpoint/pool/$directory"
      check_dir_exists "$path"
      if btrfs subvolume show "$path" >/dev/null 2>&1; then
        check_fail "$path is an ordinary protected directory"
      else
        check_pass "$path is an ordinary protected directory"
      fi
      case "$directory" in
      .secrets-encrypted) expected_mode="2700" ;;
      personal | backups) expected_mode="2770" ;;
      *) expected_mode="2775" ;;
      esac
      check_owner_mode "$path" "$PUID:$PGID" "$expected_mode" "$path ownership and mode"
    done
    for subvol in "${POOL_SUBVOLUMES[@]}"; do
      path="$mountpoint/pool/$subvol"
      check_dir_exists "$path"
      check_btrfs_subvolume "$path"
      check_owner_mode "$path" "$PUID:$PGID" "2775" "$path ownership and mode"
    done
    check_dir_exists "$mountpoint/pool/media/torrents"
    check_owner_mode "$mountpoint/pool/media/torrents" "$PUID:$PGID" "2775" "$mountpoint/pool/media/torrents ownership and mode"
    if [[ -L "$mountpoint/pool/secrets" ]] && [[ "$(readlink -- "$mountpoint/pool/secrets")" == /var/lib/nas-secrets/locked ]]; then
      check_pass "$mountpoint/pool/secrets uses the locked sentinel"
    elif mountpoint -q "$(active_mount_path "$MERGERFS_MOUNT/secrets")"; then
      check_pass "$mountpoint/pool/secrets is an active plaintext mountpoint"
    else
      check_fail "$mountpoint/pool/secrets is neither locked nor mounted"
    fi
    if [[ -L "$mountpoint/pool/torrents" ]] && [[ "$(readlink "$mountpoint/pool/torrents")" == "media/torrents" ]]; then
      check_pass "$mountpoint/pool/torrents points to media/torrents"
    else
      check_fail "$mountpoint/pool/torrents points to media/torrents"
    fi
  done
  check_mount_exists "$(active_mount_path "$PARITY_MOUNT")"
  check_mount_exists "$(active_mount_path "$MERGERFS_MOUNT")"
  check_mount_exists "$(active_mount_path "$SNAPSHOT_VIEW_MOUNT")"
  check_mount_count_one "$(active_mount_path "$MERGERFS_MOUNT")"
  check_mount_count_one "$(active_mount_path "$SNAPSHOT_VIEW_MOUNT")"
  check_mount_mergerfs_like "$(active_mount_path "$MERGERFS_MOUNT")" "$MERGERFS_MOUNT appears mergerfs-backed"
  check_mount_mergerfs_like "$(active_mount_path "$SNAPSHOT_VIEW_MOUNT")" "$SNAPSHOT_VIEW_MOUNT appears mergerfs-backed"
  check_path_exists "$(target_path /usr/local/bin/nas-secrets)"
  check_owner_mode "$(target_path /var/lib/nas-secrets/locked)" "0:0" "555" "locked secrets sentinel ownership and mode"
  if [[ "$TARGET_MODE" == "live" ]]; then
    check_symlink_target \
      "$(active_mount_path "$MERGERFS_MOUNT/secrets")" \
      "/var/lib/nas-secrets/locked" \
      "$MERGERFS_MOUNT/secrets uses the target-side locked sentinel"
    check_dir_exists "$(target_path /var/lib/nas-secrets/locked)"
  else
    check_dir_exists "$(active_mount_path "$MERGERFS_MOUNT/secrets")"
  fi
  check_dir_exists "$(active_mount_path "$MERGERFS_MOUNT/.secrets-encrypted")"
  if [[ -f "$(active_mount_path "$MERGERFS_MOUNT/.secrets-encrypted/gocryptfs.conf")" ]]; then
    check_pass "encrypted secrets are initialized"
  else
    check_warn "encrypted secrets await manual gocryptfs initialization"
  fi
  check_mount_option_not_contains "$(active_mount_path "$MERGERFS_MOUNT")" "$MERGERFS_MOUNT is writable" "ro"
  check_mount_option_contains_any "$(active_mount_path "$SNAPSHOT_VIEW_MOUNT")" "$SNAPSHOT_VIEW_MOUNT is read-only" "ro"
  check_no_transport_error "$(active_mount_path "$MERGERFS_MOUNT")"
  check_no_transport_error "$(active_mount_path "$SNAPSHOT_VIEW_MOUNT")"
  check_write_behavior
}

check_common_pool_dirs() {
  local path
  for path in \
    "$MERGERFS_MOUNT/media" \
    "$MERGERFS_MOUNT/torrents" \
    "$MERGERFS_MOUNT/media/torrents" \
    "$MERGERFS_MOUNT/personal" \
    "$MERGERFS_MOUNT/replicas" \
    "$MERGERFS_MOUNT/staging" \
    "$MERGERFS_MOUNT/docker" \
    "$MERGERFS_MOUNT/backups" \
    "$DOCKER_COMPOSE_DIR" \
    "$DOCKER_APPDATA_DIR"; do
    check_dir_exists "$(target_path "$path")"
  done
  if [[ "$(target_path "$MERGERFS_MOUNT/torrents")" -ef "$(target_path "$MERGERFS_MOUNT/media/torrents")" ]]; then
    check_pass "$MERGERFS_MOUNT/torrents resolves to $MERGERFS_MOUNT/media/torrents"
  else
    check_fail "$MERGERFS_MOUNT/torrents resolves to $MERGERFS_MOUNT/media/torrents"
  fi
}

check_common_fstab() {
  local fstab="$1" bad_fuse bad_fsname idx label mountpoint expected_line
  bad_fuse="fuse.merger""fs"
  bad_fsname="fsname=merger""fs"
  check_path_exists "$fstab"
  check_file_not_contains_literal "$fstab" "$bad_fuse" "fstab avoids legacy mergerfs fstype"
  check_file_not_contains_literal "$fstab" "$bad_fsname" "fstab avoids legacy mergerfs fsname option"
  check_file_not_contains_literal "$fstab" "/mnt/mnt/" "fstab uses final paths"
  check_no_fstab_mergerfs_entry "$fstab" "$MERGERFS_MOUNT"
  check_no_fstab_mergerfs_entry "$fstab" "$SNAPSHOT_VIEW_MOUNT"
  check_mergerfs_mount_unit "$MERGERFS_MOUNT" pool
  check_mergerfs_mount_unit "$SNAPSHOT_VIEW_MOUNT" snapshots
  for idx in "${!DATA_DISK_LABELS[@]}"; do
    label="${DATA_DISK_LABELS[$idx]}"
    mountpoint="/mnt/disk$((idx + 1))"
    check_no_duplicate_fstab_mount "$fstab" "$mountpoint"
    expected_line="LABEL=$label $mountpoint btrfs $BTRFS_DATA_FSTAB_OPTS 0 0"
    check_file_contains_literal "$fstab" "$expected_line" "fstab has reviewed $mountpoint entry"
  done
  check_no_duplicate_fstab_mount "$fstab" "$PARITY_MOUNT"
  expected_line="LABEL=$PARITY_LABEL $PARITY_MOUNT ext4 rw,noatime,nofail,x-systemd.device-timeout=10s 0 2"
  check_file_contains_literal "$fstab" "$expected_line" "fstab has reviewed parity entry"
  check_no_duplicate_fstab_mount "$fstab" /
  check_no_duplicate_fstab_mount "$fstab" /home
  check_no_duplicate_fstab_mount "$fstab" /var/log
  check_no_duplicate_fstab_mount "$fstab" /var/cache/pacman/pkg
  check_no_duplicate_fstab_mount "$fstab" /.snapshots
  check_no_duplicate_fstab_mount "$fstab" /boot
}

check_common_packages() {
  local package
  check_package_installed base
  for package in "${PACMAN_PACKAGES[@]}"; do
    check_package_installed "$package"
  done
  for package in "${AUR_PACKAGES[@]}"; do
    check_package_installed "$package"
  done
  if check_run_target pacman -Q ufw >/dev/null 2>&1; then
    check_fail "ufw package is absent; nftables is the only host firewall"
  else
    check_pass "ufw package is absent; nftables is the only host firewall"
  fi
}

check_common_grub_snapper() {
  local grub_config snapper_config
  grub_config="$(target_path /boot/grub/grub.cfg)"
  snapper_config="$(target_path "/etc/snapper/configs/$SNAPPER_CONFIG_NAME")"
  check_path_exists "$grub_config"
  check_path_exists "$(target_path "/boot/EFI/$GRUB_BOOTLOADER_ID/grubx64.efi")"
  check_file_contains_literal "$grub_config" "intel-ucode.img" "GRUB config references Intel microcode"
  check_file_contains_literal "$grub_config" "rootflags=subvol=@" "GRUB config uses rootflags=subvol=@"
  if [[ -f "$grub_config" ]] && grep -Eiq 'snapshot|snapper|grub-btrfs' "$grub_config"; then
    check_pass "GRUB config contains snapshot menu integration"
  else
    check_warn "GRUB config does not yet contain snapshot menu entries; normal GRUB/Snapper may still work, but grub-btrfs integration needs review."
  fi
  if [[ "$SNAPPER_ENABLE" == "true" ]]; then
    check_path_exists "$snapper_config"
    check_file_contains_literal "$snapper_config" 'SUBVOLUME="/"' "Snapper root config uses /"
    check_file_contains_literal "$snapper_config" 'FSTYPE="btrfs"' "Snapper root config uses btrfs"
    check_file_contains_literal "$snapper_config" 'TIMELINE_CREATE="yes"' "Snapper timeline snapshots enabled"
    check_file_contains_literal "$snapper_config" 'TIMELINE_CLEANUP="yes"' "Snapper timeline cleanup enabled"
    check_file_contains_literal "$snapper_config" 'NUMBER_CLEANUP="yes"' "Snapper numbered cleanup enabled"
    check_file_contains_literal "$(target_path /etc/conf.d/snapper)" "SNAPPER_CONFIGS=\"$SNAPPER_CONFIG_NAME\"" "Snapper root config registered"
    if [[ -d "$(target_path /etc/snapper/configs)" ]] && grep -R -F "$MERGERFS_MOUNT" "$(target_path /etc/snapper/configs)" >/dev/null 2>&1; then
      check_fail "No Snapper config references $MERGERFS_MOUNT"
    else
      check_pass "No Snapper config references $MERGERFS_MOUNT"
    fi
    if check_run_target snapper --no-dbus -c "$SNAPPER_CONFIG_NAME" list >/dev/null 2>&1 || check_run_target snapper -c "$SNAPPER_CONFIG_NAME" list >/dev/null 2>&1; then
      check_pass "snapper root config can be listed"
    else
      check_fail "snapper root config can be listed"
    fi
    if grep -Fq "$SNAPPER_INITIAL_SNAPSHOT_DESCRIPTION" "$(target_path /.snapshots)"/*/info.xml 2>/dev/null; then
      check_pass "initial Snapper snapshot exists"
    else
      check_fail "initial Snapper snapshot exists"
    fi
    check_unit_enabled snapper-timeline.timer true
    check_unit_enabled snapper-cleanup.timer true
  fi
}

check_common_docker() {
  [[ "$DOCKER_ENABLE" == "true" ]] || return 0
  local docker_override docker_daemon_config
  docker_override="$(target_path /etc/systemd/system/docker.service.d/wait-for-data.conf)"
  docker_daemon_config="$(target_path /etc/docker/daemon.json)"
  check_path_exists "$docker_override"
  check_file_contains_literal "$docker_override" "RequiresMountsFor=$MERGERFS_MOUNT /mnt/disk1 /mnt/disk2 /mnt/disk3" "Docker waits for $MERGERFS_MOUNT"
  check_file_contains_literal "$docker_override" "After=network-online.target" "Docker waits for network-online target"
  check_file_contains_literal "$docker_override" "Docker published ports are explicit exposure" "Docker exposure stance documented"
  check_path_exists "$docker_daemon_config"
  if check_run_target jq -e . /etc/docker/daemon.json >/dev/null 2>&1; then
    check_pass "Docker daemon configuration is valid JSON"
  else
    check_fail "Docker daemon configuration is valid JSON"
  fi
  if [[ "$NAS_DOCKER_REPO_REQUIRED" == "true" ]]; then
    local active_docker_root repo_check_path
    active_docker_root="$(active_mount_path "$DOCKER_ROOT")"
    repo_check_path="$active_docker_root"
    if [[ "$TARGET_MODE" == "live" ]]; then
      repo_check_path="$DOCKER_ROOT"
    fi
    check_dir_exists "$active_docker_root/.git"
    if check_run_target sudo -Hu "$NAS_USER" git -C "$repo_check_path" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      check_pass "nas-docker Git checkout is usable"
    else
      check_fail "nas-docker Git checkout is usable"
    fi
    if [[ "$(check_run_target sudo -Hu "$NAS_USER" git -C "$repo_check_path" branch --show-current 2>/dev/null || true)" == "$NAS_DOCKER_REPO_BRANCH" ]]; then
      check_pass "nas-docker Git checkout uses reviewed branch $NAS_DOCKER_REPO_BRANCH"
    else
      check_fail "nas-docker Git checkout uses reviewed branch $NAS_DOCKER_REPO_BRANCH"
    fi
  fi
  check_unit_enabled docker true
  if [[ "$TARGET_MODE" == "host" ]]; then
    if systemctl cat docker 2>/dev/null | grep -F "RequiresMountsFor=$MERGERFS_MOUNT /mnt/disk1 /mnt/disk2 /mnt/disk3" >/dev/null; then
      check_pass "systemctl cat docker includes mount dependency"
    else
      check_fail "systemctl cat docker includes mount dependency"
    fi
    systemctl is-active docker >/dev/null 2>&1 && check_pass "docker active" || check_fail "docker active"
    docker info >/dev/null 2>&1 && check_pass "docker daemon responds" || check_fail "docker daemon responds"
    [[ "$(docker info --format '{{.LiveRestoreEnabled}}' 2>/dev/null || true)" == "true" ]] && check_pass "Docker live-restore is enabled" || check_fail "Docker live-restore is enabled"
  fi
}

check_common_pc_worker_orchestration() {
  [[ "$PC_WORKER_ORCHESTRATION_ENABLE" == "true" ]] || return 0

  check_path_exists "$(target_path /etc/systemd/system/immich-ml-wake-proxy.service)"
  check_path_exists "$(target_path /etc/systemd/system/tdarr-wake-monitor.service)"
  check_path_exists "$(target_path /etc/systemd/system/tdarr-wake-monitor.timer)"
  check_path_exists "$(target_path /etc/logrotate.d/pc-worker-orchestration)"
  check_file_contains_literal "$(target_path /etc/logrotate.d/pc-worker-orchestration)" \
    "maxage 183" "PC worker logs retain at most six months"
  check_file_contains_literal "$(target_path /etc/systemd/system/immich-ml-wake-proxy.service)" "User=$NAS_USER" "Immich ML wake proxy runs as $NAS_USER"
  check_file_contains_literal "$(target_path /etc/systemd/system/tdarr-wake-monitor.service)" "User=$NAS_USER" "Tdarr wake monitor runs as $NAS_USER"
  check_path_exists "$(active_mount_path "$DOCKER_COMPOSE_DIR")/nightly-orchestrator/immich-ml-wake-proxy.py"
  check_path_exists "$(active_mount_path "$DOCKER_COMPOSE_DIR")/nightly-orchestrator/tdarr-wake-monitor.sh"
  check_path_exists "$(active_mount_path "$DOCKER_COMPOSE_DIR")/nightly-orchestrator/pc-worker-ensure.sh"
  local orchestrator_script installed_orchestrator_path
  for orchestrator_script in immich-ml-wake-proxy.py nightly-pc-jobs.sh pc-worker-ensure.sh tdarr-wake-monitor.sh; do
    installed_orchestrator_path="$DOCKER_COMPOSE_DIR/nightly-orchestrator/$orchestrator_script"
    check_symlink_target \
      "$(active_mount_path "$installed_orchestrator_path")" \
      "../../nightly-orchestrator/$orchestrator_script" \
      "$orchestrator_script compatibility path uses tracked nas-docker source"
    if [[ "$orchestrator_script" == *.sh ]]; then
      check_file_mode "$(active_mount_path "$installed_orchestrator_path")" "755" "$orchestrator_script is executable"
    else
      check_file_mode "$(active_mount_path "$installed_orchestrator_path")" "644" "$orchestrator_script mode is 644"
    fi
    check_script_syntax "$installed_orchestrator_path"
  done
  check_file_contains_literal "$(active_mount_path "$DOCKER_COMPOSE_DIR")/nightly-orchestrator/tdarr-wake-monitor.sh" \
    "pc-auto-wake-boot-id" "PC shutdown requires matching automatic-wake boot ID"
  check_file_contains_literal "$(active_mount_path "$DOCKER_COMPOSE_DIR")/nightly-orchestrator/pc-worker-ensure.sh" \
    "pc-auto-wake-boot-id" "PC automatic wakes record the boot ID"
  check_file_not_contains_literal "$(active_mount_path "$DOCKER_COMPOSE_DIR")/nightly-orchestrator/tdarr-wake-monitor.sh" \
    "/dev/shm/pc-worker-job-triggered" "PC shutdown avoids transient SSH-session markers"
  check_unit_enabled immich-ml-wake-proxy.service true
  check_unit_enabled tdarr-wake-monitor.timer true
  check_unit_enabled logrotate.timer true
  check_path_exists "$(target_path /etc/systemd/system/nas-docker-image-prune.timer)"
  check_unit_enabled nas-docker-image-prune.timer true
  if [[ "$TARGET_MODE" == "host" ]]; then
    check_unit_active immich-ml-wake-proxy.service true
    check_unit_active tdarr-wake-monitor.timer true
  fi
}

check_common_snapraid_btrbk_samba() {
  local snapraid_conf btrbk_conf samba_conf idx mountpoint snapraid_output snapraid_status
  snapraid_conf="$(target_path /etc/snapraid.conf)"
  btrbk_conf="$(target_path /etc/btrbk/btrbk.conf)"
  samba_conf="$(target_path /etc/samba/smb.conf)"

  if [[ "$SNAPRAID_ENABLE" == "true" ]]; then
    check_path_exists "$snapraid_conf"
    check_dir_exists "$(target_path /var/lib/snapraid)"
    check_command_exists_target snapraid && check_pass "snapraid command installed" || check_fail "snapraid command installed"
    for path in torrents staging snapshots '#recycle'; do
      check_file_contains_literal "$snapraid_conf" "$path" "SnapRAID excludes $path"
    done
    check_file_not_contains_literal "$snapraid_conf" "exclude /media/linux-isos" "SnapRAID protects Linux ISO mirror"
    check_file_not_contains_literal "$snapraid_conf" "exclude /backups/" "SnapRAID protects backups"
    for idx in "${!DATA_DISK_LABELS[@]}"; do
      mountpoint="/mnt/disk$((idx + 1))"
      check_file_contains_literal "$snapraid_conf" "$mountpoint" "SnapRAID references $mountpoint"
    done
    if [[ -f "$snapraid_conf" ]] && grep -E "^[[:space:]]*data[[:space:]].*$SNAPSHOT_VIEW_MOUNT" "$snapraid_conf" >/dev/null 2>&1; then
      check_fail "SnapRAID data entries exclude $SNAPSHOT_VIEW_MOUNT"
    else
      check_pass "SnapRAID data entries exclude $SNAPSHOT_VIEW_MOUNT"
    fi
    if [[ -f "$snapraid_conf" ]] && grep -E "^[[:space:]]*data[[:space:]].*$PARITY_MOUNT" "$snapraid_conf" >/dev/null 2>&1; then
      check_fail "SnapRAID data entries exclude parity mount"
    else
      check_pass "SnapRAID data entries exclude parity mount"
    fi
    snapraid_output="$(check_run_target snapraid status 2>&1)" && snapraid_status=0 || snapraid_status=$?
    if [[ "$snapraid_status" -eq 0 ]]; then
      check_pass "snapraid status"
    elif [[ "$snapraid_output" == *"already in use"* ]]; then
      check_warn "SnapRAID busy: another operation holds the lock"
    elif [[ "$snapraid_output" == *"Error accessing 'content' dir"* || "$snapraid_output" == *"/var/lib/snapraid"* ]]; then
      printf '%s\n' "$snapraid_output"
      check_fail "snapraid content directory is accessible"
    else
      printf '%s\n' "$snapraid_output"
      check_warn "SnapRAID installed/configured, initial sync may not have been run yet"
    fi
    if snapraid_output="$(check_run_target snapraid diff 2>&1)"; then
      if [[ "$snapraid_output" == *"WARNING! Ignoring mount point"* ]]; then
        printf '%s\n' "$snapraid_output"
        check_fail "SnapRAID data entries cover Btrfs subvolume contents"
      else
        check_pass "SnapRAID data entries cover Btrfs subvolume contents"
      fi
    else
      if [[ "$snapraid_output" == *"WARNING! Ignoring mount point"* ]]; then
        printf '%s\n' "$snapraid_output"
        check_fail "SnapRAID data entries cover Btrfs subvolume contents"
      elif [[ "$snapraid_output" == *"already in use"* ]]; then
        check_warn "SnapRAID diff could not be checked: operation in progress"
      else
        check_warn "SnapRAID diff could not be checked before initial sync"
      fi
    fi
    check_unit_enabled snapraid-sync.timer true
    check_unit_enabled snapraid-scrub.timer true
    check_file_contains_literal "$(target_path /usr/local/bin/snapraid-sync.sh)" "/run/lock/snapraid-operation.lock" "SnapRAID sync uses the shared operation lock"
    check_file_contains_literal "$(target_path /usr/local/bin/snapraid-sync.sh)" "^backups/(docker-state/[^/]+|nvme-db)/current/" "SnapRAID sync scopes automatic zero-byte handling to Docker-state replicas"
    check_file_contains_literal "$(target_path /usr/local/bin/snapraid-sync.sh)" "personal\/[^/]+\/chat-history\/" "SnapRAID sync exempts chat-export churn from the deletion guard"
    # The allowlist only works if it matches the live replica layout:
    # docker-state replicas sit under a per-disk directory, nvme-db
    # replicas do not. Test the installed pattern against sample paths
    # from that layout so the script and this checker cannot drift into
    # agreeing on the wrong layout again.
    local snapraid_sync_path zero_pattern sample
    snapraid_sync_path="$(target_path /usr/local/bin/snapraid-sync.sh)"
    zero_pattern=""
    if [[ -f "$snapraid_sync_path" ]]; then
      zero_pattern="$(grep -oE '\^backups/[^[:space:]]+' "$snapraid_sync_path" | head -n 1)"
    fi
    if [[ -z "$zero_pattern" ]]; then
      check_fail "SnapRAID zero-byte allowlist pattern can be read from snapraid-sync.sh"
    else
      check_pass "SnapRAID zero-byte allowlist pattern can be read from snapraid-sync.sh"
      for sample in "backups/docker-state/disk1/current/example" "backups/nvme-db/current/example"; do
        if [[ "$sample" =~ $zero_pattern ]]; then
          check_pass "SnapRAID zero-byte allowlist accepts live replica path $sample"
        else
          check_fail "SnapRAID zero-byte allowlist accepts live replica path $sample"
        fi
      done
      for sample in "backups/docker-state/current/example" "backups/nvme-db/disk1/current/example"; do
        if [[ "$sample" =~ $zero_pattern ]]; then
          check_fail "SnapRAID zero-byte allowlist rejects non-live replica path $sample"
        else
          check_pass "SnapRAID zero-byte allowlist rejects non-live replica path $sample"
        fi
      done
    fi
    check_file_contains_literal "$(target_path /usr/local/bin/snapraid-sync.sh)" "sync_args+=(--force-zero)" "SnapRAID sync supports reviewed zero-byte transitions"
    check_file_contains_literal "$(target_path /usr/local/bin/snapraid-scrub.sh)" "/run/lock/snapraid-operation.lock" "SnapRAID scrub uses the shared operation lock"
    check_file_contains_literal "$(target_path /usr/local/bin/snapraid-scrub.sh)" "latest SnapRAID sync result" "SnapRAID scrub defers after a failed sync"
    check_file_contains_literal "$(target_path /etc/systemd/system/snapraid-sync.timer)" "OnCalendar=Mon..Sat *-*-* 02:15:00" "overnight SnapRAID sync runs Mon-Sat"
    check_file_contains_literal "$(target_path /etc/systemd/system/snapraid-scrub.timer)" "OnCalendar=Sat 16:15" "SnapRAID scrub runs right after the Saturday sync"
  fi

  if [[ "$BTRBK_ENABLE" == "true" ]]; then
    check_path_exists "$btrbk_conf"
    for idx in "${!DATA_DISK_LABELS[@]}"; do
      mountpoint="/mnt/disk$((idx + 1))"
      check_file_contains_literal "$btrbk_conf" "$mountpoint" "btrbk references $mountpoint"
    done
    check_file_contains_literal "$btrbk_conf" "snapshot_dir snapshots" "btrbk snapshots outside mergerfs pool"
    check_file_not_contains_literal "$btrbk_conf" "$MERGERFS_MOUNT" "btrbk does not snapshot through $MERGERFS_MOUNT"
    if [[ -f "$btrbk_conf" ]] && grep -Eq 'subvolume[[:space:]]+pool/torrents' "$btrbk_conf"; then
      check_fail "btrbk does not snapshot torrents"
    else
      check_pass "btrbk does not snapshot torrents"
    fi
    if [[ "$TARGET_MODE" == "host" ]]; then
      btrbk -c /etc/btrbk/btrbk.conf dryrun >/dev/null 2>&1 && check_pass "btrbk config dryrun" || check_fail "btrbk config dryrun"
    else
      check_warn "btrbk dryrun skipped in live target check"
    fi
    check_unit_enabled btrbk.timer true
    check_unit_enabled nas-docker-state-backup.timer true
    check_dir_exists "$(active_mount_path /mnt/disk2)/pool/backups/docker-state/disk1"
    check_dir_exists "$(active_mount_path /mnt/disk3)/pool/backups/docker-state/disk2"
    check_dir_exists "$(active_mount_path /mnt/disk1)/pool/backups/docker-state/disk3"
    check_unit_enabled 'mnt-docker\x2dstate\x2dbackup.mount' true
    check_unit_enabled 'data-backups-docker\x2dstate.mount' true
    if [[ "$TARGET_MODE" == "host" ]]; then
      check_unit_active 'mnt-docker\x2dstate\x2dbackup.mount' true
      check_unit_active 'data-backups-docker\x2dstate.mount' true
      check_mount_exists /mnt/docker-state-backup
      check_mount_exists "$MERGERFS_MOUNT/backups/docker-state"
    fi
  fi

  if [[ "$SMB_ENABLE" == "true" ]]; then
    check_path_exists "$samba_conf"
    check_file_contains_literal "$samba_conf" "interfaces = $SMB_INTERFACES" "Samba binds only reviewed interfaces"
    if check_run_target testparm -s /etc/samba/smb.conf >/dev/null 2>&1; then
      check_pass "Samba config parses"
    else
      check_fail "Samba config parses"
    fi
    if [[ -f "$samba_conf" ]] && grep -E "^[[:space:]]*path[[:space:]]*=[[:space:]]*$MERGERFS_MOUNT/secrets([[:space:]]|$)" "$samba_conf" >/dev/null 2>&1; then
      check_fail "Samba does not expose secrets"
    else
      check_pass "Samba does not expose secrets"
    fi
    check_unit_enabled smb true
    check_unit_enabled nmb true
  fi
}

check_enabled_runtime_units() {
  local unit
  local -a always_enabled=(
    logrotate.timer
    nas-kernel-maintenance-reminder.timer
    nas-weekly-digest.timer
    igmp-querier.service
    homekit-discovery-watchdog.timer
    workstation-state-recorder.timer
    nas-recent-files.timer
    nas-duplicate-report.timer
    nas-uptime-ledger.timer
    nas-container-health-alert.timer
    nas-systemd-failure-alert.timer
    nas-tm-watchdog.timer
    immich-album-router.timer
    nas-workstation-smart-monitor.timer
    nas-container-image-monitor.timer
    nas-nextcloud-external-scan.timer
    nas-btrfs-scrub-disk1.timer
    nas-btrfs-scrub-disk2.timer
    nas-btrfs-scrub-disk3.timer
    nas-power-profile.service
    nas-url-queue-notify.path
    nas-tailscale-serve.service
  )
  for unit in "${always_enabled[@]}"; do
    check_unit_enabled "$unit" true
  done
  if [[ "$TARGET_MODE" == "host" ]]; then
    for unit in "${always_enabled[@]}"; do
      check_unit_not_failed "$unit"
      check_unit_active "$unit" true
    done
    if [[ "$SMB_ENABLE" == "true" ]]; then
      check_unit_active smb true
      check_unit_active nmb true
      check_unit_not_failed smb
      check_unit_not_failed nmb
    fi
    if [[ "$SNAPRAID_ENABLE" == "true" ]]; then
      check_unit_active snapraid-sync.timer true
      check_unit_active snapraid-scrub.timer true
    fi
    if [[ "$BTRBK_ENABLE" == "true" ]]; then
      check_unit_active btrbk.timer true
      check_unit_active nas-docker-state-backup.timer true
    fi
    if [[ "$SNAPPER_ENABLE" == "true" ]]; then
      check_unit_active snapper-timeline.timer true
      check_unit_active snapper-cleanup.timer true
    fi
    if [[ "$GRUB_BTRFS_ENABLE" == "true" ]]; then
      check_unit_active grub-btrfsd.service true
    fi
  fi
}

check_common_services() {
  check_unit_enabled sshd true
  if [[ "$TARGET_MODE" == "host" ]]; then
    check_unit_active sshd true
  fi
  if [[ "$TAILSCALE_ENABLE" == "true" ]]; then
    check_unit_enabled tailscaled true
    if [[ "$TARGET_MODE" == "host" ]]; then
      check_unit_active tailscaled true
      check_unit_not_failed tailscaled
      tailscale status >/dev/null 2>&1 && check_pass "Tailscale status available" || check_warn "Tailscale may not be authenticated yet"
    fi
  fi
  check_unit_enabled systemd-timesyncd.service true
  if [[ "$TARGET_MODE" == "host" ]]; then
    check_unit_active systemd-timesyncd.service true
  fi
  if [[ "$FIREWALL_ENABLE" == "true" ]]; then
    check_path_exists "$(target_path /etc/nftables.conf)"
    check_unit_enabled nftables.service true
    local firewall_cidr
    for firewall_cidr in $FIREWALL_LAN_CIDRS; do
      check_file_contains_literal "$(target_path /etc/nftables.conf)" "$firewall_cidr" "nftables includes reviewed network $firewall_cidr"
    done
    check_file_contains_literal "$(target_path /etc/nftables.conf)" "udp dport 5353" "nftables accepts mDNS for local discovery"
    check_file_contains_literal "$(target_path /etc/nftables.conf)" "8123" "nftables opens the Home Assistant port"
    if check_run_target nft -c -f /etc/nftables.conf >/dev/null 2>&1; then
      check_pass "nftables config validates"
    else
      check_fail "nftables config validates"
    fi
    if [[ "$TARGET_MODE" == "host" ]]; then
      check_unit_not_failed nftables.service
      check_oneshot_succeeded nftables.service
      if check_run_target nft list table inet filter >/dev/null 2>&1; then
        check_pass "nftables inet filter table is loaded"
      else
        check_fail "nftables inet filter table is loaded"
      fi
      if check_run_target nft list ruleset >/dev/null 2>&1; then
        check_pass "nft list ruleset succeeds"
      else
        check_fail "nft list ruleset succeeds"
      fi
    fi
  fi
  if [[ "$SMART_ENABLE" == "true" ]]; then
    check_path_exists "$(target_path /etc/smartd.conf)"
    check_unit_enabled smartd.service true
    if [[ "$TARGET_MODE" == "host" ]]; then
      local smart_scan
      smart_scan="$(check_run_target smartctl --scan-open 2>/dev/null || true)"
      if [[ -n "$smart_scan" ]]; then
        check_unit_active smartd.service true
        check_pass "SMART devices detected"
      else
        check_warn "SMART devices unavailable; likely QEMU virtio or unsupported controller"
      fi
    fi
  fi
  check_path_exists "$(target_path /etc/systemd/journald.conf.d/90-nas-bootstrap.conf)"
  check_file_contains_literal "$(target_path /etc/systemd/journald.conf.d/90-nas-bootstrap.conf)" "SystemMaxUse=$JOURNALD_SYSTEM_MAX_USE" "journald SystemMaxUse configured"
  check_file_contains_literal "$(target_path /etc/systemd/journald.conf.d/90-nas-bootstrap.conf)" "RuntimeMaxUse=$JOURNALD_RUNTIME_MAX_USE" "journald RuntimeMaxUse configured"
  check_file_contains_literal "$(target_path /etc/systemd/journald.conf.d/90-nas-bootstrap.conf)" "MaxRetentionSec=$JOURNALD_MAX_RETENTION_SEC" "journald MaxRetentionSec configured"
  check_path_exists "$(target_path /etc/default/nas-storage)"
  check_file_contains_literal "$(target_path /etc/default/nas-storage)" "PARITY_DISK=$PARITY_DISK" "nas-storage records reviewed parity disk"
  check_file_contains_literal "$(target_path /etc/default/nas-storage)" "NAS_USER=$NAS_USER" "nas-storage records configured NAS user"
  check_file_contains_literal "$(target_path /etc/default/nas-storage)" "NAS_GROUP=$NAS_GROUP" "nas-storage records configured NAS group"
  check_file_contains_literal "$(target_path /etc/default/nas-storage)" "NAS_TIMEZONE=$TIMEZONE" "nas-storage records configured timezone"
  check_file_contains_literal "$(target_path /etc/default/nas-storage)" "NAS_UPTIME_BASELINE=$NAS_UPTIME_BASELINE" "nas-storage records uptime baseline policy"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-uptime-ledger)" "storage_setting(\"PARITY_DISK\"" "uptime ledger uses reviewed parity disk config"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-uptime-ledger)" "storage_setting(\"NAS_UPTIME_BASELINE\"" "uptime ledger uses reviewed baseline policy"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-uptime-ledger)" \
    "nas-docker-state-backup.service" "uptime ledger reports Docker-state backup results"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-uptime-ledger)" \
    '"list-units",' "uptime ledger reports all failed systemd units"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-uptime-ledger)" \
    '"--failed",' "uptime ledger reports all failed systemd units"
  check_path_exists "$(target_path /etc/profile.d/nas-kernel-reminder.sh)"
  check_file_contains_literal "$(target_path /etc/profile.d/nas-kernel-reminder.sh)" "IgnorePkg includes linux/linux-headers" "kernel reminder documents pacman pin"
  check_path_exists "$(target_path /usr/local/sbin/nas-kernel-maintenance-reminder)"
  check_path_exists "$(target_path /etc/systemd/system/nas-kernel-maintenance-reminder.service)"
  check_path_exists "$(target_path /etc/systemd/system/nas-kernel-maintenance-reminder.timer)"
  check_file_contains_literal "$(target_path /etc/systemd/system/nas-kernel-maintenance-reminder.timer)" "OnCalendar=*-01,07-01 09:00:00" "kernel maintenance reminder runs every six months"
  check_unit_enabled nas-kernel-maintenance-reminder.timer true
  check_path_exists "$(target_path /etc/zsh/zshrc)"
  check_file_contains_literal "$(target_path /etc/zsh/zshrc)" "nas-kernel-reminder.sh" "zsh interactive shells source kernel reminder"
  if [[ "$PARITY_SPINDOWN_ENABLE" == "true" ]]; then
    check_path_exists "$(target_path /usr/local/sbin/nas-parity-spindown)"
    check_path_exists "$(target_path /etc/default/nas-storage)"
    check_file_contains_literal "$(target_path /etc/default/nas-storage)" "PARITY_DISK=" "parity spindown uses reviewed disk config"
    check_unit_enabled nas-parity-spindown.service true
    if [[ "$TARGET_MODE" == "host" ]]; then
      check_unit_active nas-parity-spindown.service true
    fi
  fi
  if [[ "$SWAP_ENABLE" == "true" ]]; then
    check_path_exists "$(target_path "$SWAP_FILE")"
    check_file_contains_literal "$(target_path /etc/fstab)" "$SWAP_FILE none swap defaults 0 0" "swapfile is persistent in fstab"
    if [[ "$TARGET_MODE" == "host" ]]; then
      swapon --show=NAME --noheadings | grep -Fxq "$SWAP_FILE" && check_pass "$SWAP_FILE is active" || check_fail "$SWAP_FILE is active"
    fi
  fi
  check_path_exists "$(target_path /usr/local/sbin/nas-notify)"
  if [[ -x "$(target_path /usr/local/sbin/nas-notify)" ]]; then
    check_pass "nas-notify helper is executable"
  else
    check_fail "nas-notify helper is executable"
  fi
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-notify)" "NAS_NOTIFY_DISCORD_WEBHOOK_URL" "nas-notify has Discord delivery configured"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-notify)" "NAS_NOTIFY_HA_TOKEN" "nas-notify has Home Assistant delivery configured"
  check_path_exists "$(target_path /var/lib/nas-alerts)"
  check_path_exists "$(target_path /usr/local/sbin/nas-weekly-digest)"
  check_path_exists "$(target_path /etc/systemd/system/nas-weekly-digest.service)"
  check_path_exists "$(target_path /etc/systemd/system/nas-weekly-digest.timer)"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-weekly-digest)" "NAS_WEEKLY_DIGEST_LARGE_BYTES" "weekly digest tracks large files"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-weekly-digest)" "snapraid-sync.service" "weekly digest reports parity status"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-weekly-digest)" "btrfs filesystem usage" "weekly digest reports Btrfs usage"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-weekly-digest)" "MERGERFS_MIN_FREE_BYTES" "weekly digest checks mergerfs minimum free space"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-weekly-digest)" "btrfs scrub status" "weekly digest reports Btrfs scrub status"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-weekly-digest)" "docker logs" "weekly digest scans Docker logs"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-weekly-digest)" "CRITICAL NAS ALERTS" "weekly digest emphasizes critical alerts"
  check_unit_enabled nas-weekly-digest.timer true
  check_path_exists "$(target_path /usr/local/sbin/igmp-querier.py)"
  check_path_exists "$(target_path /etc/systemd/system/igmp-querier.service)"
  check_file_contains_literal "$(target_path /usr/local/sbin/igmp-querier.py)" "224.0.0.1" "igmp querier sends general queries to all hosts"
  check_unit_enabled igmp-querier.service true
  check_path_exists "$(target_path /usr/local/sbin/homekit-discovery-watchdog)"
  check_path_exists "$(target_path /etc/systemd/system/homekit-discovery-watchdog.service)"
  check_path_exists "$(target_path /etc/systemd/system/homekit-discovery-watchdog.timer)"
  check_file_contains_literal "$(target_path /usr/local/sbin/homekit-discovery-watchdog)" "_hap._tcp" "discovery watchdog probes for the HomeKit bridge"
  check_unit_enabled homekit-discovery-watchdog.timer true
  if [[ "$AMAZON_CART_ENABLE" == "true" ]]; then
    check_unit_enabled amazon-cart.service true
  fi
  check_path_exists "$(target_path /usr/local/bin/workstation-state-recorder)"
  check_path_exists "$(target_path /usr/local/bin/state-diff)"
  check_path_exists "$(target_path /usr/local/bin/workstation-state-prune)"
  check_path_exists "$(target_path /etc/systemd/system/workstation-state-recorder.service)"
  check_path_exists "$(target_path /etc/systemd/system/workstation-state-recorder.timer)"
  check_file_contains_literal "$(target_path /etc/systemd/system/workstation-state-recorder.service)" "User=$NAS_USER" "state recorder runs as the NAS operator"
  check_file_contains_literal "$(target_path /usr/local/bin/workstation-state-recorder)" "write_etc_hashes" "state recorder hashes selected /etc files"
  check_file_contains_literal "$(target_path /etc/systemd/system/workstation-state-recorder.service)" "workstation-state-prune /data/personal/system-state 30" "state history keeps thirty days"
  check_unit_enabled workstation-state-recorder.timer true
  check_path_exists "$(target_path /usr/local/sbin/nas-container-health-alert)"
  check_path_exists "$(target_path /etc/systemd/system/nas-container-health-alert.timer)"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-container-health-alert)" "docker-health" "container health transitions use NAS notifications"
  check_unit_enabled nas-container-health-alert.timer true
  check_path_exists "$(target_path /usr/local/sbin/nas-systemd-failure-alert)"
  check_path_exists "$(target_path /etc/systemd/system/nas-systemd-failure-alert.service)"
  check_path_exists "$(target_path /etc/systemd/system/nas-systemd-failure-alert.timer)"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-systemd-failure-alert)" \
    "All monitored systemd units recovered." "systemd failure monitor reports recovery transitions"
  check_unit_enabled nas-systemd-failure-alert.timer true
  check_path_exists "$(target_path /usr/local/sbin/nas-tm-watchdog)"
  check_path_exists "$(target_path /usr/local/sbin/nas-tm-alert)"
  check_path_exists "$(target_path /etc/systemd/system/nas-tm-watchdog.service)"
  check_path_exists "$(target_path /etc/systemd/system/nas-tm-watchdog.timer)"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-tm-watchdog)" \
    "80% of the 400 GiB cap" "Time Machine watchdog alerts before the bundle fills its cap"
  check_unit_enabled nas-tm-watchdog.timer true
  check_path_exists "$(target_path /usr/local/sbin/nas-workstation-smart-monitor)"
  check_path_exists "$(target_path /etc/systemd/system/nas-workstation-smart-monitor.service)"
  check_path_exists "$(target_path /etc/systemd/system/nas-workstation-smart-monitor.timer)"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-workstation-smart-monitor)" \
    "without waking hosts" "workstation SMART monitor skips sleeping hosts"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-workstation-smart-monitor)" \
    "All monitored PC and MacBook disks recovered" "workstation SMART monitor reports recovery transitions"
  check_unit_enabled nas-workstation-smart-monitor.timer true
  check_path_exists "$(target_path /usr/local/sbin/nas-container-image-monitor)"
  check_path_exists "$(target_path /etc/systemd/system/nas-container-image-monitor.timer)"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-container-image-monitor)" "docker pull --quiet" "container image monitor checks pinned release channels"
  check_unit_enabled nas-container-image-monitor.timer true
  check_path_exists "$(target_path /usr/local/sbin/nas-database-backup)"
  check_file_contains_literal "$(target_path /usr/local/sbin/nas-database-backup)" "pg_dump --format=custom" "portable PostgreSQL archives are created"
  check_path_exists "$(target_path /usr/local/sbin/nas-recent-files)"
  check_path_exists "$(target_path /usr/local/sbin/nas-duplicate-report)"
  check_path_exists "$(target_path /etc/systemd/system/nas-recent-files.timer)"
  check_path_exists "$(target_path /etc/systemd/system/nas-duplicate-report.timer)"
  check_unit_enabled nas-recent-files.timer true
  check_unit_enabled nas-duplicate-report.timer true
  check_path_exists "$(target_path /usr/local/bin/nas-btrfs-scrub)"
  check_path_exists "$(target_path /etc/systemd/system/nas-btrfs-scrub@.service)"
  check_unit_enabled nas-btrfs-scrub-disk1.timer true
  check_unit_enabled nas-btrfs-scrub-disk2.timer true
  check_unit_enabled nas-btrfs-scrub-disk3.timer true
  check_path_exists "$(target_path /usr/local/sbin/nas-url-queue-notify)"
  check_path_exists "$(target_path /usr/local/sbin/nas-url-queue-tailscale)"
  check_path_exists "$(target_path /usr/local/sbin/nas-clipboard-tailscale)"
  check_unit_enabled nas-url-queue-notify.path true
  check_path_exists "$(target_path /etc/systemd/system/nas-tailscale-serve.service)"
  check_unit_enabled nas-tailscale-serve.service true
  check_path_exists "$(target_path /etc/nas-notify.env.example)"
  if [[ -f "$(target_path /etc/nas-notify.env)" ]]; then
    check_pass "/etc/nas-notify.env exists"
    check_file_contains_literal "$(target_path /etc/nas-notify.env)" "NAS_NOTIFY_DISCORD_WEBHOOK_URL=" "Discord webhook setting exists"
  else
    check_warn "/etc/nas-notify.env is missing; alerts cannot be delivered"
  fi
  check_path_exists "$(target_path /usr/local/bin/snapraid-scrub.sh)"
  if [[ "$GRUB_BTRFS_ENABLE" == "true" ]]; then
    check_unit_enabled grub-btrfsd.service false
  fi
  check_enabled_runtime_units
}

check_mount_a_and_findmnt_verify() {
  local output status
  if awk '$1 !~ /^#/ && $3 == "mergerfs" { found=1 } END { exit !found }' /etc/fstab 2>/dev/null; then
    check_fail "mount -a skipped because /etc/fstab still contains mergerfs entries that can stack FUSE mounts"
    return 0
  fi
  output="$(systemctl daemon-reload 2>&1)" || check_fail "systemctl daemon-reload"
  output="$(mount -a 2>&1)" && status=0 || status=$?
  if [[ "$status" -eq 0 && "$output" != *"Unknown parameter 'category.create'"* && "$output" != *"Unknown parameter 'fsname'"* && "$output" != *"Transport endpoint is not connected"* ]]; then
    check_pass "mount -a succeeds"
  else
    printf '%s\n' "$output"
    check_fail "mount -a succeeds"
  fi
  output="$(findmnt --verify 2>&1)" && status=0 || status=$?
  printf '%s\n' "$output"
  if [[ "$status" -eq 0 && "$output" != *"Unknown parameter 'category.create'"* && "$output" != *"Unknown parameter 'fsname'"* && "$output" != *"Transport endpoint is not connected"* ]]; then
    check_pass "findmnt --verify has no errors"
  else
    check_fail "findmnt --verify has no errors"
  fi
  check_mount_count_one "$MERGERFS_MOUNT"
  check_mount_count_one "$SNAPSHOT_VIEW_MOUNT"
}

check_live_target() {
  CHECK_PASS=0
  CHECK_WARN=0
  CHECK_FAIL=0
  TARGET_MODE="live"
  printf 'Running live target check.\nTarget root: %s\nData path: %s\nSnapshot view: %s\n' "$TARGET_ROOT" "$(active_mount_path "$MERGERFS_MOUNT")" "$(active_mount_path "$SNAPSHOT_VIEW_MOUNT")"
  [[ "$TARGET_ROOT" != "/" ]] && check_pass "TARGET_ROOT is not /" || check_fail "TARGET_ROOT is not /"
  [[ -d /run/archiso ]] && check_pass "running from Arch ISO" || check_warn "not obviously running from Arch ISO"
  command -v arch-chroot >/dev/null 2>&1 && check_pass "arch-chroot available for live target checks" || check_fail "arch-chroot available for live target checks"
  findmnt "$TARGET_ROOT" >/dev/null 2>&1 && check_pass "$TARGET_ROOT is mounted" || check_fail "$TARGET_ROOT is mounted"
  ensure_live_mergerfs_healthy
  check_mount_exists "$(target_path /boot)"
  check_common_identity_and_base_os
  check_common_os_mounts
  check_common_data_mounts
  check_common_pool_dirs
  check_common_fstab "$(target_path /etc/fstab)"
  check_common_packages
  check_managed_config_artifacts
  check_common_grub_snapper
  check_common_docker
  check_common_pc_worker_orchestration
  check_common_snapraid_btrbk_samba
  check_common_services
  print_check_summary
}

check_health() {
  CHECK_PASS=0
  CHECK_WARN=0
  CHECK_FAIL=0
  TARGET_MODE="host"
  printf 'Running installed-system health check.\nRoot path: /\nData path: %s\nSnapshot view: %s\n' "$MERGERFS_MOUNT" "$SNAPSHOT_VIEW_MOUNT"
  [[ ! -d /run/archiso ]] && check_pass "not running from Arch ISO" || check_fail "--check-health must run from installed NAS OS, not Arch ISO"
  check_path_exists /etc/fstab
  check_path_exists /boot/grub/grub.cfg
  [[ "$(hostname)" == "$NAS_HOSTNAME" ]] && check_pass "hostname matches $NAS_HOSTNAME" || check_fail "hostname matches $NAS_HOSTNAME"
  check_common_identity_and_base_os
  check_device_fstype_label "$EFI_PARTITION" vfat "" "$EFI_PARTITION"
  check_device_fstype_label "$ROOT_PARTITION" btrfs arch-root "$ROOT_PARTITION"
  local idx
  for idx in "${!DATA_DISKS[@]}"; do
    check_device_fstype_label "${DATA_DISKS[$idx]}" btrfs "${DATA_DISK_LABELS[$idx]}" "${DATA_DISKS[$idx]}"
  done
  check_device_fstype_label "$PARITY_DISK" ext4 "$PARITY_LABEL" "$PARITY_DISK"
  check_common_os_mounts
  check_mount_exists /boot
  check_common_data_mounts
  check_common_pool_dirs
  check_common_fstab /etc/fstab
  check_mount_a_and_findmnt_verify
  check_common_packages
  check_managed_config_artifacts
  check_common_grub_snapper
  check_common_docker
  check_common_pc_worker_orchestration
  check_common_snapraid_btrbk_samba
  check_common_services
  print_check_summary
}
