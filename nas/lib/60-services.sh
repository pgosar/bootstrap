configure_operations_basics() {
  log "Phase: journald limits, shell reminders, and backup placeholders"
  ensure_dir "$(target_path /etc/systemd/journald.conf.d)"
  ensure_dir "$(target_path /etc/profile.d)"
  ensure_dir "$(target_path /etc/NetworkManager/system-connections)"
  ensure_dir "$(target_path /etc/default)"
  ensure_dir "$(target_path /etc/sysctl.d)"
  ensure_dir "$(target_path /etc/tmpfiles.d)"
  ensure_dir "$(target_path /etc/zsh)"
  ensure_dir "$(target_path /usr/local/sbin)"
  ensure_dir "$(target_path /mnt/docker-state-backup)"
  ensure_dir "$(target_path "$MERGERFS_MOUNT/backups/docker-state")"
  ensure_dir "$(target_path /var/lib/nas-secrets/locked)"
  run chown root:root "$(target_path /var/lib/nas-secrets/locked)"
  run chmod 0555 "$(target_path /var/lib/nas-secrets/locked)"
  copy_with_backup "$NAS_ROOT/config/profile.d/nas-kernel-reminder.sh" "$(target_path /etc/profile.d/nas-kernel-reminder.sh)"
  copy_with_backup "$NAS_ROOT/config/nas-power-profile" "$(target_path /usr/local/sbin/nas-power-profile)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-power-profile)"
  copy_with_backup "$NAS_ROOT/config/systemd/nas-power-profile.service" "$(target_path /etc/systemd/system/nas-power-profile.service)"
  copy_with_backup "$NAS_ROOT/config/nas-parity-spindown" "$(target_path /usr/local/sbin/nas-parity-spindown)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-parity-spindown)"
  copy_with_backup "$NAS_ROOT/config/systemd/nas-parity-spindown.service" "$(target_path /etc/systemd/system/nas-parity-spindown.service)"
  write_text "$(target_path /etc/default/nas-storage)" \
"PARITY_DISK=$(printf '%q' "$PARITY_DISK")"$'\n'\
"NAS_USER=$(printf '%q' "$NAS_USER")"$'\n'\
"NAS_GROUP=$(printf '%q' "$NAS_GROUP")"$'\n'\
"NAS_TIMEZONE=$(printf '%q' "$TIMEZONE")"$'\n'\
"NAS_UPTIME_BASELINE=$(printf '%q' "$NAS_UPTIME_BASELINE")"$'\n'
  copy_with_backup "$NAS_ROOT/config/nas-kernel-maintenance-reminder" "$(target_path /usr/local/sbin/nas-kernel-maintenance-reminder)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-kernel-maintenance-reminder)"
  copy_with_backup "$NAS_ROOT/config/systemd/nas-kernel-maintenance-reminder.service" "$(target_path /etc/systemd/system/nas-kernel-maintenance-reminder.service)"
  copy_with_backup "$NAS_ROOT/config/systemd/nas-kernel-maintenance-reminder.timer" "$(target_path /etc/systemd/system/nas-kernel-maintenance-reminder.timer)"
  copy_with_backup "$NAS_ROOT/config/zsh/zshrc" "$(target_path /etc/zsh/zshrc)"
  copy_with_backup "$NAS_ROOT/config/sysctl/99-ipv4-only.conf" "$(target_path /etc/sysctl.d/99-ipv4-only.conf)"
  copy_with_backup "$NAS_ROOT/config/sysctl/99-swappiness.conf" "$(target_path /etc/sysctl.d/99-swappiness.conf)"
  copy_with_backup "$NAS_ROOT/config/network/nas-ipv4-ethernet.nmconnection" "$(target_path /etc/NetworkManager/system-connections/nas-ipv4-ethernet.nmconnection)"
  run chmod 0600 "$(target_path /etc/NetworkManager/system-connections/nas-ipv4-ethernet.nmconnection)"
  if [[ "$APPLY" == true && "$TARGET_MODE" == "host" ]]; then
    target_run sysctl --system
    target_run nmcli connection reload
  fi
  backup_file "$(target_path /etc/systemd/journald.conf.d/90-nas-bootstrap.conf)"
  write_text "$(target_path /etc/systemd/journald.conf.d/90-nas-bootstrap.conf)" \
    "[Journal]"$'\n'"SystemMaxUse=$JOURNALD_SYSTEM_MAX_USE"$'\n'"RuntimeMaxUse=$JOURNALD_RUNTIME_MAX_USE"$'\n'"MaxRetentionSec=$JOURNALD_MAX_RETENTION_SEC"$'\n'
  copy_with_backup "$NAS_ROOT/config/tmpfiles.d/nas-uptime.conf" "$(target_path /etc/tmpfiles.d/nas-uptime.conf)"
  copy_with_backup "$NAS_ROOT/config/nas-notify" "$(target_path /usr/local/sbin/nas-notify)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-notify)"
  # Alert log Casper reads over SSH; group-writable for the nas group.
  ensure_dir "$(target_path /var/lib/nas-alerts)"
  run chown "root:$NAS_GROUP" "$(target_path /var/lib/nas-alerts)"
  run chmod 2775 "$(target_path /var/lib/nas-alerts)"
  copy_with_backup "$NAS_ROOT/config/nas-weekly-digest" "$(target_path /usr/local/sbin/nas-weekly-digest)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-weekly-digest)"
  copy_with_backup "$NAS_ROOT/config/systemd/nas-weekly-digest.service" "$(target_path /etc/systemd/system/nas-weekly-digest.service)"
  copy_with_backup "$NAS_ROOT/config/systemd/nas-weekly-digest.timer" "$(target_path /etc/systemd/system/nas-weekly-digest.timer)"
  copy_with_backup "$NAS_ROOT/config/igmp-querier.py" "$(target_path /usr/local/sbin/igmp-querier.py)"
  run chmod 0755 "$(target_path /usr/local/sbin/igmp-querier.py)"
  copy_with_backup "$NAS_ROOT/config/systemd/igmp-querier.service" "$(target_path /etc/systemd/system/igmp-querier.service)"
  copy_with_backup "$NAS_ROOT/config/homekit-discovery-watchdog" "$(target_path /usr/local/sbin/homekit-discovery-watchdog)"
  run chmod 0755 "$(target_path /usr/local/sbin/homekit-discovery-watchdog)"
  copy_with_backup "$NAS_ROOT/config/systemd/homekit-discovery-watchdog.service" "$(target_path /etc/systemd/system/homekit-discovery-watchdog.service)"
  copy_with_backup "$NAS_ROOT/config/systemd/homekit-discovery-watchdog.timer" "$(target_path /etc/systemd/system/homekit-discovery-watchdog.timer)"
  copy_with_backup "$NAS_ROOT/../common/workstation-state/workstation-state-recorder" "$(target_path /usr/local/bin/workstation-state-recorder)"
  run chmod 0755 "$(target_path /usr/local/bin/workstation-state-recorder)"
  copy_with_backup "$NAS_ROOT/../common/workstation-state/state-diff" "$(target_path /usr/local/bin/state-diff)"
  run chmod 0755 "$(target_path /usr/local/bin/state-diff)"
  copy_with_backup "$NAS_ROOT/../common/workstation-state/workstation-state-prune" "$(target_path /usr/local/bin/workstation-state-prune)"
  run chmod 0755 "$(target_path /usr/local/bin/workstation-state-prune)"
  copy_with_backup "$NAS_ROOT/config/systemd/workstation-state-recorder.service" "$(target_path /etc/systemd/system/workstation-state-recorder.service)"
  run sed -i -e "s/__STATE_USER__/$NAS_USER/g" -e "s/__STATE_GROUP__/$NAS_GROUP/g" "$(target_path /etc/systemd/system/workstation-state-recorder.service)"
  copy_with_backup "$NAS_ROOT/config/systemd/workstation-state-recorder.timer" "$(target_path /etc/systemd/system/workstation-state-recorder.timer)"
  if [[ "$AMAZON_CART_ENABLE" == "true" ]]; then
    copy_with_backup "$NAS_ROOT/config/systemd/amazon-cart.service" "$(target_path /etc/systemd/system/amazon-cart.service)"
    run sed -i -e "s/__NAS_USER__/$NAS_USER/g" "$(target_path /etc/systemd/system/amazon-cart.service)"
  fi
  # Arch does not ship logrotate systemd units; install our own.
  copy_with_backup "$NAS_ROOT/config/systemd/logrotate.service" "$(target_path /etc/systemd/system/logrotate.service)"
  copy_with_backup "$NAS_ROOT/config/systemd/logrotate.timer" "$(target_path /etc/systemd/system/logrotate.timer)"
  ensure_dir "$(target_path /data/personal/system-state/nas)"
  ensure_dir "$(target_path /data/personal/system-state/pc)"
  run chown -R "$PUID:$PGID" "$(target_path /data/personal/system-state)"
  run chmod 0750 "$(target_path /data/personal/system-state)" "$(target_path /data/personal/system-state/nas)" "$(target_path /data/personal/system-state/pc)"
  copy_with_backup "$NAS_ROOT/config/nas-recent-files" "$(target_path /usr/local/sbin/nas-recent-files)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-recent-files)"
  copy_with_backup "$NAS_ROOT/config/nas-duplicate-report" "$(target_path /usr/local/sbin/nas-duplicate-report)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-duplicate-report)"
  copy_with_backup "$NAS_ROOT/config/nas-uptime-ledger" "$(target_path /usr/local/sbin/nas-uptime-ledger)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-uptime-ledger)"
  copy_with_backup "$NAS_ROOT/config/nas-container-health-alert" "$(target_path /usr/local/sbin/nas-container-health-alert)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-container-health-alert)"
  copy_with_backup "$NAS_ROOT/config/nas-systemd-failure-alert" "$(target_path /usr/local/sbin/nas-systemd-failure-alert)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-systemd-failure-alert)"
  copy_with_backup "$NAS_ROOT/config/nas-tm-watchdog" "$(target_path /usr/local/sbin/nas-tm-watchdog)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-tm-watchdog)"
  copy_with_backup "$NAS_ROOT/config/nas-tm-alert" "$(target_path /usr/local/sbin/nas-tm-alert)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-tm-alert)"
  copy_with_backup "$NAS_ROOT/config/nas-workstation-smart-monitor" "$(target_path /usr/local/sbin/nas-workstation-smart-monitor)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-workstation-smart-monitor)"
  copy_with_backup "$NAS_ROOT/config/nas-container-image-monitor" "$(target_path /usr/local/sbin/nas-container-image-monitor)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-container-image-monitor)"
  copy_with_backup "$NAS_ROOT/config/nas-nextcloud-external-scan" "$(target_path /usr/local/sbin/nas-nextcloud-external-scan)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-nextcloud-external-scan)"
  copy_with_backup "$NAS_ROOT/config/nas-ssd-image-backup" "$(target_path /usr/local/sbin/nas-ssd-image-backup)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-ssd-image-backup)"
  copy_with_backup "$NAS_ROOT/config/nas-systemd-health-check" "$(target_path /usr/local/sbin/nas-systemd-health-check)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-systemd-health-check)"
  copy_with_backup "$NAS_ROOT/config/nas-bootstrap-test" "$(target_path /usr/local/sbin/nas-bootstrap-test)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-bootstrap-test)"
  copy_with_backup "$NAS_ROOT/config/minecraft-sync.sh" "$(target_path /usr/local/bin/minecraft-sync.sh)"
  run chmod 0755 "$(target_path /usr/local/bin/minecraft-sync.sh)"
  copy_with_backup "$NAS_ROOT/config/atuin-server-setup.sh" "$(target_path /usr/local/bin/atuin-server-setup.sh)"
  run chmod 0755 "$(target_path /usr/local/bin/atuin-server-setup.sh)"
  copy_with_backup "$NAS_ROOT/config/immich-album-router.sh" "$(target_path /usr/local/sbin/immich-album-router.sh)"
  run chmod 0755 "$(target_path /usr/local/sbin/immich-album-router.sh)"
  for unit in nas-recent-files.service nas-recent-files.timer nas-duplicate-report.service nas-duplicate-report.timer nas-uptime-ledger.service nas-uptime-ledger.timer nas-container-health-alert.service nas-container-health-alert.timer nas-systemd-failure-alert.service nas-systemd-failure-alert.timer nas-tm-watchdog.service nas-tm-watchdog.timer nas-workstation-smart-monitor.service nas-workstation-smart-monitor.timer nas-container-image-monitor.service nas-container-image-monitor.timer nas-nextcloud-external-scan.service nas-nextcloud-external-scan.timer nas-ssd-image-backup.service nas-ssd-image-backup.timer nas-systemd-health-check.service nas-systemd-health-check.timer nas-bootstrap-test.service nas-bootstrap-test.timer nas-docker-image-prune.service nas-docker-image-prune.timer minecraft-sync.path minecraft-sync.service minecraft-sync.timer immich-album-router.service immich-album-router.timer; do
    copy_with_backup "$NAS_ROOT/config/systemd/$unit" "$(target_path "/etc/systemd/system/$unit")"
  done
  copy_with_backup "$NAS_ROOT/config/nas-secrets" "$(target_path /usr/local/bin/nas-secrets)"
  run chmod 0755 "$(target_path /usr/local/bin/nas-secrets)"
  copy_with_backup "$NAS_ROOT/config/nas-notify.env.example" "$(target_path /etc/nas-notify.env.example)"
  run chmod 0600 "$(target_path /etc/nas-notify.env.example)"
  copy_with_backup "$NAS_ROOT/config/nas-url-queue-notify" "$(target_path /usr/local/sbin/nas-url-queue-notify)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-url-queue-notify)"
  copy_with_backup "$NAS_ROOT/config/nas-url-queue-tailscale" "$(target_path /usr/local/sbin/nas-url-queue-tailscale)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-url-queue-tailscale)"
  copy_with_backup "$NAS_ROOT/config/nas-clipboard-tailscale" "$(target_path /usr/local/sbin/nas-clipboard-tailscale)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-clipboard-tailscale)"
  copy_with_backup "$NAS_ROOT/config/systemd/nas-tailscale-serve.service" "$(target_path /etc/systemd/system/nas-tailscale-serve.service)"
  copy_with_backup "$NAS_ROOT/config/systemd/nas-url-queue-notify.service" "$(target_path /etc/systemd/system/nas-url-queue-notify.service)"
  copy_with_backup "$NAS_ROOT/config/systemd/nas-url-queue-notify.path" "$(target_path /etc/systemd/system/nas-url-queue-notify.path)"
  copy_with_backup "$NAS_ROOT/config/btrfs-scrub.sh" "$(target_path /usr/local/bin/nas-btrfs-scrub)"
  run chmod 0755 "$(target_path /usr/local/bin/nas-btrfs-scrub)"
  copy_with_backup "$NAS_ROOT/config/systemd/nas-btrfs-scrub@.service" "$(target_path /etc/systemd/system/nas-btrfs-scrub@.service)"
  for unit in nas-btrfs-scrub-disk1.timer nas-btrfs-scrub-disk2.timer nas-btrfs-scrub-disk3.timer; do
    copy_with_backup "$NAS_ROOT/config/systemd/$unit" "$(target_path "/etc/systemd/system/$unit")"
  done
}

configure_swap() {
  log "Phase: OS swapfile"
  if [[ "$SWAP_ENABLE" != "true" ]]; then
    warn "SWAP_ENABLE is false; skipping swapfile setup."
    return 0
  fi
  [[ "$SWAP_MOUNT" == /* ]] || die "SWAP_MOUNT must be an absolute path"
  [[ "$SWAP_FILE" == /* ]] || die "SWAP_FILE must be an absolute path"
  [[ "$(dirname -- "$SWAP_FILE")" == "$SWAP_MOUNT" ]] || die "SWAP_FILE must live directly under SWAP_MOUNT"
  [[ "$SWAP_SIZE" =~ ^[0-9]+[KkMmGgTt]?$ ]] || die "SWAP_SIZE must look like 12g"

  local swap_path fstab line
  swap_path="$(target_path "$SWAP_FILE")"
  fstab="$(target_path /etc/fstab)"
  line="$SWAP_FILE none swap defaults 0 0"

  if [[ "$APPLY" == true ]]; then
    ensure_dir "$(target_path "$SWAP_MOUNT")"
    if ! findmnt -rn --mountpoint "$(target_path "$SWAP_MOUNT")" >/dev/null 2>&1; then
      die "$SWAP_MOUNT must be mounted from the dedicated @swap subvolume before creating swap"
    fi
    if [[ ! -e "$swap_path" ]]; then
      target_run btrfs filesystem mkswapfile --size "$SWAP_SIZE" "$SWAP_FILE"
    fi
    run chmod 0600 "$swap_path"
    if [[ "$TARGET_MODE" == "host" ]] && ! swapon --show=NAME --noheadings | grep -Fxq "$SWAP_FILE"; then
      target_run swapon "$SWAP_FILE"
    fi
  else
    log "+ btrfs filesystem mkswapfile --size $(printf '%q' "$SWAP_SIZE") $(printf '%q' "$SWAP_FILE")"
    log "+ swapon $(printf '%q' "$SWAP_FILE")"
  fi

  backup_file "$fstab"
  if [[ "$APPLY" == true ]] && grep -Fxq "$line" "$fstab"; then
    log "+ fstab already contains $SWAP_FILE swap entry"
  elif [[ "$APPLY" == true ]]; then
    printf '\n# NAS bootstrap swapfile on NVMe root filesystem\n%s\n' "$line" >>"$fstab"
  else
    log "+ append swap entry to $fstab: $line"
  fi
}

configure_firewall() {
  log "Phase: nftables firewall"
  if [[ "$FIREWALL_ENABLE" != "true" ]]; then
    warn "FIREWALL_ENABLE is false; skipping nftables policy generation."
    return 0
  fi

  local cidr cidr_csv="" has_cidr=false
  read -r -a firewall_cidrs <<<"${FIREWALL_LAN_CIDRS:-}"
  for cidr in "${firewall_cidrs[@]}"; do
    [[ -n "$cidr" ]] || continue
    has_cidr=true
    cidr_csv+="${cidr_csv:+, }$cidr"
  done
  [[ "$has_cidr" == true ]] || die "FIREWALL_LAN_CIDRS is empty"

  local dport dport_csv=""
  read -r -a docker_ports <<<"${DOCKER_PORTS:-}"
  for dport in "${docker_ports[@]}"; do
    [[ -n "$dport" ]] || continue
    dport_csv+="${dport_csv:+, }$dport"
  done
  [[ -n "$dport_csv" ]] || die "DOCKER_PORTS is empty"

  backup_file "$(target_path /etc/nftables.conf)"
  write_text "$(target_path /etc/nftables.conf)" "$(
    cat <<EOF
# Generated by NAS bootstrap
# Reset only our own table; loading this file never touches Docker's tables.
add table inet filter
delete table inet filter

table inet filter {
  set lan_cidrs {
    type ipv4_addr
    flags interval
    elements = { $cidr_csv }
  }

  # TCP ports published by Docker containers (0.0.0.0 bindings).
  set docker_ports {
    type inet_service
    elements = { $dport_csv }
  }

  chain input {
    type filter hook input priority 0; policy drop;
    iif "lo" accept
    ct state established,related accept
    ct state invalid drop
    ip protocol icmp accept
    ip6 nexthdr icmpv6 accept
    tcp dport 22 ip saddr @lan_cidrs accept
    tcp dport 3004 ip saddr 172.16.0.0/12 accept
    tcp dport { 139, 445 } ip saddr @lan_cidrs accept
    udp dport { 137, 138 } ip saddr @lan_cidrs accept
    udp dport 5353 ip saddr @lan_cidrs accept
    tcp dport @docker_ports ip saddr @lan_cidrs accept
    tcp dport @docker_ports ip saddr 172.16.0.0/12 accept
  }

  chain forward {
    type filter hook forward priority 0; policy drop;
    ct state established,related accept
    ip saddr @lan_cidrs ip daddr 172.16.0.0/12 accept
    ip saddr 172.16.0.0/12 accept
    ip saddr 172.16.0.0/12 ip daddr @lan_cidrs accept
    ip saddr 172.16.0.0/12 ip daddr 172.16.0.0/12 accept
  }

  chain output {
    type filter hook output priority 0; policy accept;
  }
}
EOF
  )"

  if [[ "$APPLY" == true ]] && target_command_available nft; then
    target_run nft -c -f /etc/nftables.conf
  fi
}

configure_smartd() {
  log "Phase: smartmontools and smartd"
  if [[ "$SMART_ENABLE" != "true" ]]; then
    warn "SMART_ENABLE is false; skipping smartd configuration."
    return 0
  fi
  ensure_dir "$(target_path /etc)"
  copy_with_backup "$NAS_ROOT/config/smartd.conf" "$(target_path /etc/smartd.conf)"
}

configure_nut() {
  log "Phase: NUT UPS monitoring (APC Back-UPS)"
  if [[ "$NUT_ENABLE" != "true" ]]; then
    warn "NUT_ENABLE is false; skipping UPS configuration."
    return 0
  fi
  ensure_dir "$(target_path /etc/nut)"
  copy_with_backup "$NAS_ROOT/config/nut/ups.conf" "$(target_path /etc/nut/ups.conf)"
  copy_with_backup "$NAS_ROOT/config/nut/upsd.conf" "$(target_path /etc/nut/upsd.conf)"
  copy_with_backup "$NAS_ROOT/config/nut/nut.conf" "$(target_path /etc/nut/nut.conf)"
  copy_with_backup "$NAS_ROOT/config/nut/upssched.conf" "$(target_path /etc/nut/upssched.conf)"
  copy_with_backup "$NAS_ROOT/config/nut/upssched-cmd" "$(target_path /usr/bin/upssched-cmd)"
  run chmod 0755 "$(target_path /usr/bin/upssched-cmd)"
  # Monitor password is generated once and kept out of the repo.
  if [[ "$APPLY" == true ]]; then
    if ! target_run test -f /etc/nut/.monpass; then
      target_run bash -c 'openssl rand -hex 16 > /etc/nut/.monpass && chmod 600 /etc/nut/.monpass'
    fi
  fi
  # upsd.users and upsmon.conf embed the generated password.
  if [[ "$APPLY" == true ]]; then
    target_run bash -c 'NUTPASS=$(cat /etc/nut/.monpass); printf "[monuser]\n    password = %s\n    upsmon primary\n" "$NUTPASS" > /etc/nut/upsd.users; printf "MONITOR apc-ups@localhost 1 monuser %s primary\nMINSUPPLIES 1\nSHUTDOWNCMD \"/usr/bin/systemctl poweroff\"\nNOTIFYCMD /usr/bin/upssched\nPOWERDOWNFLAG /etc/killpower\nNOTIFYFLAG ONBATT SYSLOG+EXEC\nNOTIFYFLAG ONLINE SYSLOG+EXEC\nNOTIFYFLAG LOWBATT SYSLOG+EXEC\nRBWARNTIME 43200\nNOCOMMWARNTIME 300\nFINALDELAY 5\n" "$NUTPASS" > /etc/nut/upsmon.conf; chmod 640 /etc/nut/upsd.users /etc/nut/upsmon.conf'
  fi
}

configure_snapraid() {
  log "Phase: SnapRAID config and timers"
  if ! target_command_available snapraid; then
    warn "snapraid command not found; install it before enabling timers."
  fi
  copy_with_backup "$NAS_ROOT/config/snapraid.conf.example" "$(target_path /etc/snapraid.conf)"
  ensure_dir "$(target_path /var/lib/snapraid)"
  run chown root:root "$(target_path /var/lib/snapraid)"
  run chmod 0755 "$(target_path /var/lib/snapraid)"

  # Install the guarded sync script
  ensure_dir "$(target_path /usr/local/bin)"
  copy_with_backup "$NAS_ROOT/config/snapraid-sync.sh" "$(target_path /usr/local/bin/snapraid-sync.sh)"
  run chmod 0755 "$(target_path /usr/local/bin/snapraid-sync.sh)"
  copy_with_backup "$NAS_ROOT/config/snapraid-scrub.sh" "$(target_path /usr/local/bin/snapraid-scrub.sh)"
  run chmod 0755 "$(target_path /usr/local/bin/snapraid-scrub.sh)"

  local unit
  for unit in snapraid-sync.service snapraid-sync.timer snapraid-scrub.service snapraid-scrub.timer; do
    copy_with_backup "$NAS_ROOT/config/systemd/$unit" "$(target_path "/etc/systemd/system/$unit")"
  done
}

configure_btrbk() {
  log "Phase: btrbk config and timer"
  copy_with_backup "$NAS_ROOT/config/btrbk.conf.example" "$(target_path /etc/btrbk/btrbk.conf)"
  # The read-only backup union is enabled at boot, before the first backup job
  # has had a chance to create its per-source roots.  Create every mergerfs
  # branch up front so a fresh install does not start with failed mount units.
  ensure_dir "$(target_path /mnt/disk2/pool/backups/docker-state/disk1)"
  ensure_dir "$(target_path /mnt/disk3/pool/backups/docker-state/disk2)"
  ensure_dir "$(target_path /mnt/disk1/pool/backups/docker-state/disk3)"
  ensure_dir "$(target_path /usr/local/sbin)"
  copy_with_backup "$NAS_ROOT/config/nas-docker-state-backup" "$(target_path /usr/local/sbin/nas-docker-state-backup)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-docker-state-backup)"
  copy_with_backup "$NAS_ROOT/config/nas-database-backup" "$(target_path /usr/local/sbin/nas-database-backup)"
  run chmod 0755 "$(target_path /usr/local/sbin/nas-database-backup)"
  local unit
  for unit in btrbk.service btrbk.timer nas-docker-state-backup.service nas-docker-state-backup.timer 'mnt-docker\x2dstate\x2dbackup.mount' 'data-backups-docker\x2dstate.mount'; do
    copy_with_backup "$NAS_ROOT/config/systemd/$unit" "$(target_path "/etc/systemd/system/$unit")"
  done
}

configure_docker() {
  log "Phase: Docker directories and /data dependency"
  local active_data active_docker_root active_compose active_appdata
  active_data="$(active_mount_path "$MERGERFS_MOUNT")"
  active_docker_root="$(target_path "$DOCKER_ROOT")"
  active_compose="$(target_path "$DOCKER_COMPOSE_DIR")"
  active_appdata="$(target_path "$DOCKER_APPDATA_DIR")"
  if [[ "$TARGET_MODE" == "live" ]]; then
    ensure_live_mergerfs_healthy
  fi
  if [[ "$APPLY" == true ]] && ! findmnt -n "$active_data" >/dev/null 2>&1; then
    die "$active_data must be mounted before Docker setup"
  fi
  ensure_dir "$active_docker_root"
  if [[ "$NAS_DOCKER_REPO_REQUIRED" == "true" ]]; then
    local repo_check_path="$active_docker_root"
    if [[ "$TARGET_MODE" == "live" ]]; then
      repo_check_path="$DOCKER_ROOT"
    fi
    if [[ "$APPLY" == true ]] && ! target_run_capture sudo -Hu "$NAS_USER" git -C "$repo_check_path" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      is_placeholder "$NAS_DOCKER_REPO_SOURCE" && die "NAS_DOCKER_REPO_SOURCE must name an accessible git bundle, local repository, or clone URL on a fresh install"
      if find "$active_docker_root" -mindepth 1 -maxdepth 1 -print -quit | grep -q .; then
        die "$active_docker_root is not a Git checkout and is not empty; restore or move the existing state before cloning nas-docker"
      fi
      if [[ "$TARGET_MODE" == "live" && -f "$NAS_DOCKER_REPO_SOURCE" ]]; then
        local staged_repo_source="/var/tmp/nas-docker-source.bundle"
        run install -m 0600 "$NAS_DOCKER_REPO_SOURCE" "$(target_path "$staged_repo_source")"
        target_run chown "$NAS_USER:$NAS_GROUP" "$staged_repo_source"
        target_run sudo -Hu "$NAS_USER" git clone --no-hardlinks --branch "$NAS_DOCKER_REPO_BRANCH" "$staged_repo_source" "$DOCKER_ROOT"
        run rm -f "$(target_path "$staged_repo_source")"
      elif [[ "$TARGET_MODE" == "live" && -e "$NAS_DOCKER_REPO_SOURCE" ]]; then
        die "live-mode local NAS_DOCKER_REPO_SOURCE must be a git bundle file; use git bundle create or a clone URL"
      else
        target_run sudo -Hu "$NAS_USER" git clone --no-hardlinks --branch "$NAS_DOCKER_REPO_BRANCH" "$NAS_DOCKER_REPO_SOURCE" "$DOCKER_ROOT"
      fi
    elif [[ "$APPLY" != true ]]; then
      log "+ ensure nas-docker checkout at $(printf '%q' "$active_docker_root") from $(printf '%q' "$NAS_DOCKER_REPO_SOURCE")"
    fi
    if [[ "$APPLY" == true ]]; then
      target_run_capture sudo -Hu "$NAS_USER" git -C "$repo_check_path" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
        || die "$active_docker_root is not a usable nas-docker Git checkout"
      [[ "$(target_run_capture sudo -Hu "$NAS_USER" git -C "$repo_check_path" branch --show-current)" == "$NAS_DOCKER_REPO_BRANCH" ]] \
        || die "$active_docker_root is not on reviewed branch $NAS_DOCKER_REPO_BRANCH"
    fi
  fi
  ensure_dir "$active_compose"
  ensure_dir "$active_appdata"
  if [[ "$APPLY" == true ]]; then
    verify_dir_exists "$active_docker_root"
    verify_dir_exists "$active_compose"
    verify_dir_exists "$active_appdata"
  fi
  run chown -R "$PUID:$PGID" "$active_docker_root"
  backup_file "$(target_path /etc/systemd/system/docker.service.d/wait-for-data.conf)"
  write_text "$(target_path /etc/systemd/system/docker.service.d/wait-for-data.conf)" \
    "# Generated by NAS bootstrap."$'\n'\
"# nftables protects host services. Docker published ports are explicit exposure."$'\n'\
"# Compose files should avoid broad 0.0.0.0 bindings unless intentionally reviewed."$'\n'\
"# Prefer LAN-only, Tailscale-only, or localhost bindings for admin UIs."$'\n'\
"# TODO: add a small /data/docker/compose exposure audit before real Compose stacks."$'\n'\
"[Unit]"$'\n'"RequiresMountsFor=$MERGERFS_MOUNT /mnt/disk1 /mnt/disk2 /mnt/disk3"$'\n'"After=network-online.target"$'\n'"Wants=network-online.target"$'\n'
  copy_with_backup "$NAS_ROOT/config/docker-daemon.json.example" "$(target_path /etc/docker/daemon.json)"
}

configure_pc_worker_orchestration() {
  log "Phase: PC worker orchestration units"
  if [[ "$PC_WORKER_ORCHESTRATION_ENABLE" != "true" ]]; then
    warn "PC_WORKER_ORCHESTRATION_ENABLE is false; skipping PC worker orchestration units."
    return 0
  fi

  local orchestrator_source="$DOCKER_ROOT/nightly-orchestrator"
  local orchestrator_compat="$DOCKER_COMPOSE_DIR/nightly-orchestrator"
  ensure_dir "$(target_path /etc/logrotate.d)"
  copy_with_backup \
    "$NAS_ROOT/config/logrotate/pc-worker-orchestration" \
    "$(target_path /etc/logrotate.d/pc-worker-orchestration)"
  run sed -i \
    -e "s/__NAS_USER__/$NAS_USER/g" \
    -e "s/__NAS_GROUP__/$NAS_GROUP/g" \
    "$(target_path /etc/logrotate.d/pc-worker-orchestration)"
  ensure_dir "$(target_path "$orchestrator_compat")"
  local orchestrator_script source_path compat_path
  for orchestrator_script in \
    immich-ml-wake-proxy.py \
    nightly-pc-jobs.sh \
    pc-worker-ensure.sh \
    tdarr-wake-monitor.sh; do
    source_path="$(target_path "$orchestrator_source/$orchestrator_script")"
    compat_path="$(target_path "$orchestrator_compat/$orchestrator_script")"
    if [[ "$APPLY" == true ]]; then
      [[ -f "$source_path" ]] \
        || die "tracked PC worker orchestration source is missing after Docker repo restore: $orchestrator_source/$orchestrator_script"
      if [[ -e "$compat_path" && ! -L "$compat_path" ]]; then
        die "refusing to replace non-symlink PC worker compatibility path: $orchestrator_compat/$orchestrator_script"
      fi
    fi
    run ln -sfn "../../nightly-orchestrator/$orchestrator_script" "$compat_path"
  done

  if [[ "$APPLY" == true ]]; then
    local required_script
    for required_script in \
      "$DOCKER_COMPOSE_DIR/nightly-orchestrator/immich-ml-wake-proxy.py" \
      "$DOCKER_COMPOSE_DIR/nightly-orchestrator/tdarr-wake-monitor.sh" \
      "$DOCKER_COMPOSE_DIR/nightly-orchestrator/pc-worker-ensure.sh"; do
      [[ -f "$(target_path "$required_script")" ]] \
        || die "PC worker orchestration source is missing after Docker repo restore: $required_script"
    done
  fi

  local unit
  for unit in immich-ml-wake-proxy.service tdarr-wake-monitor.service tdarr-wake-monitor.timer; do
    copy_with_backup "$NAS_ROOT/config/systemd/$unit" "$(target_path "/etc/systemd/system/$unit")"
  done
  for unit in immich-ml-wake-proxy.service tdarr-wake-monitor.service; do
    log "+ set User=$NAS_USER in $(target_path "/etc/systemd/system/$unit")"
    if [[ "$APPLY" == true ]]; then
      sed -i -E "s/^User=.*/User=$NAS_USER/" "$(target_path "/etc/systemd/system/$unit")"
    fi
  done
}

configure_samba() {
  log "Phase: Samba config"
  copy_with_backup "$NAS_ROOT/config/smb.conf.example" "$(target_path /etc/samba/smb.conf)"
  log "+ set reviewed Samba interfaces in $(target_path /etc/samba/smb.conf)"
  if [[ "$APPLY" == true ]]; then
    sed -i "s|REPLACE_ME_SMB_INTERFACES|$SMB_INTERFACES|" "$(target_path /etc/samba/smb.conf)"
  fi
  if target_command_available testparm; then
    target_run testparm -s /etc/samba/smb.conf
  else
    warn "testparm not found; install samba before health checks."
  fi
}

configure_tailscale() {
  log "Phase: SSH and Tailscale"
  ensure_dir "$(target_path /etc/ssh/sshd_config.d)"
  copy_with_backup "$NAS_ROOT/config/ssh/99-ipv4-only.conf" "$(target_path /etc/ssh/sshd_config.d/99-ipv4-only.conf)"
  warn "Tailscale auth keys are not stored in this repo."
  log "Manual next step after service enablement: sudo tailscale up"
}

configure_services() {
  configure_operations_basics
  configure_swap
  configure_firewall
  configure_smartd
  configure_nut
  configure_snapraid
  configure_btrbk
  configure_docker
  configure_pc_worker_orchestration
  configure_samba
  configure_tailscale
}

enable_services() {
  log "Phase: enable services"
  if [[ "$TARGET_MODE" == "host" ]]; then
    run systemctl daemon-reload
  else
    warn "TARGET_MODE=live: enabling target services only; not starting services inside chroot."
  fi
  if [[ "$FIREWALL_ENABLE" == "true" ]]; then
    target_run systemctl enable nftables
    if [[ "$START_SERVICES" == true && "$TARGET_MODE" == "host" ]]; then
      target_run systemctl start nftables
    fi
  fi
  target_run systemctl enable systemd-timesyncd.service
  target_run systemctl enable nas-kernel-maintenance-reminder.timer
  target_run systemctl enable nas-weekly-digest.timer
  target_run systemctl enable igmp-querier.service
  target_run systemctl enable homekit-discovery-watchdog.timer
  if [[ "$AMAZON_CART_ENABLE" == "true" ]]; then
    target_run systemctl enable amazon-cart.service
  fi
  target_run systemctl enable workstation-state-recorder.timer
  target_run systemctl enable nas-recent-files.timer
  target_run systemctl enable nas-duplicate-report.timer
  target_run systemctl enable nas-uptime-ledger.timer
  target_run systemctl enable nas-container-health-alert.timer
  target_run systemctl enable nas-systemd-failure-alert.timer
  target_run systemctl enable nas-tm-watchdog.timer
  target_run systemctl enable immich-album-router.timer
  target_run systemctl enable nas-workstation-smart-monitor.timer
  target_run systemctl enable nas-container-image-monitor.timer
  target_run systemctl enable nas-nextcloud-external-scan.timer
  target_run systemctl enable nas-ssd-image-backup.timer
  target_run systemctl enable nas-systemd-health-check.timer
  target_run systemctl enable nas-bootstrap-test.timer
  target_run systemctl enable nas-docker-image-prune.timer
  target_run systemctl enable minecraft-sync.path
  target_run systemctl enable minecraft-sync.timer
  target_run systemctl enable logrotate.timer
  if [[ "$START_SERVICES" == true && "$TARGET_MODE" == "host" ]]; then
    target_run systemctl start systemd-timesyncd.service
    target_run systemctl start logrotate.timer
  fi
  if [[ "$SMART_ENABLE" == "true" ]]; then
    target_run systemctl enable smartd.service
    if [[ "$START_SERVICES" == true && "$TARGET_MODE" == "host" ]]; then
      target_run systemctl start smartd.service
    fi
  fi
  if [[ "$NUT_ENABLE" == "true" ]]; then
    target_run systemctl enable nut.target
    target_run systemctl enable nut-driver.target
    target_run systemctl enable nut-driver@apc-ups.service
    target_run systemctl enable nut-server.service
    target_run systemctl enable nut-monitor.service
    if [[ "$START_SERVICES" == true && "$TARGET_MODE" == "host" ]]; then
      target_run systemctl start nut-driver@apc-ups.service
      target_run systemctl start nut-server.service
      target_run systemctl start nut-monitor.service
    fi
  fi
  if [[ "$DOCKER_ENABLE" == "true" ]]; then
    target_run systemctl enable docker
    if [[ "$START_SERVICES" == true && "$TARGET_MODE" == "host" ]]; then
      target_run systemctl start docker
    fi
  fi
  if [[ "$PC_WORKER_ORCHESTRATION_ENABLE" == "true" ]]; then
    target_run systemctl enable immich-ml-wake-proxy.service tdarr-wake-monitor.timer
    if [[ "$START_SERVICES" == true && "$TARGET_MODE" == "host" ]]; then
      target_run systemctl start immich-ml-wake-proxy.service tdarr-wake-monitor.timer
    fi
  fi
  if [[ "$TAILSCALE_ENABLE" == "true" ]]; then
    target_run systemctl enable sshd tailscaled
    if [[ "$START_SERVICES" == true && "$TARGET_MODE" == "host" ]]; then
      target_run systemctl start sshd tailscaled
    fi
  else
    target_run systemctl enable sshd
  fi
  if [[ "$SMB_ENABLE" == "true" ]]; then
    target_run systemctl enable smb nmb
    if [[ "$START_SERVICES" == true && "$TARGET_MODE" == "host" ]]; then
      target_run systemctl start smb nmb
    fi
  fi
  if [[ "$SNAPRAID_ENABLE" == "true" ]]; then
    target_run systemctl enable snapraid-sync.timer snapraid-scrub.timer
  fi
  if [[ "$BTRBK_ENABLE" == "true" ]]; then
    target_run systemctl enable btrbk.timer nas-docker-state-backup.timer 'mnt-docker\x2dstate\x2dbackup.mount' 'data-backups-docker\x2dstate.mount'
  fi
  target_run systemctl enable nas-btrfs-scrub-disk1.timer nas-btrfs-scrub-disk2.timer nas-btrfs-scrub-disk3.timer
  target_run systemctl enable nas-power-profile.service
  if [[ "$PARITY_SPINDOWN_ENABLE" == "true" ]]; then
    target_run systemctl enable nas-parity-spindown.service
  fi
  target_run systemctl enable nas-url-queue-notify.path nas-tailscale-serve.service
  if [[ "$SNAPPER_ENABLE" == "true" ]]; then
    target_run systemctl enable snapper-timeline.timer snapper-cleanup.timer
    if [[ "$START_SERVICES" == true && "$TARGET_MODE" == "host" ]]; then
      target_run systemctl start snapper-timeline.timer snapper-cleanup.timer
    fi
  fi
  if [[ "$GRUB_BTRFS_ENABLE" == "true" ]]; then
    if [[ "$APPLY" != true ]] || target_unit_exists grub-btrfsd.service; then
      target_run systemctl enable grub-btrfsd.service
      if [[ "$START_SERVICES" == true && "$TARGET_MODE" == "host" ]]; then
        target_run systemctl start grub-btrfsd.service
      fi
    else
      warn "grub-btrfsd.service is not available; GRUB snapshot menu auto-refresh will not be enabled."
    fi
  fi
}

post_install_next_steps_text() {
  cat <<EOF
Set passwords before rebooting:

  arch-chroot $TARGET_ROOT passwd
  arch-chroot $TARGET_ROOT passwd $NAS_USER

Then run:

  sudo $SCRIPT_DIR/bootstrap-nas.sh --env-file $ENV_FILE --check-live-target

Then reboot without the ISO and run:

  sudo $SCRIPT_DIR/bootstrap-nas.sh --env-file $ENV_FILE --check-health

The tracked Docker source is restored during bootstrap. Before starting
application stacks, follow $DOCKER_ROOT/NAS_RESTORE.md to restore encrypted
environment inputs, application state, and database archives. Tailscale,
Samba passwords, and notification delivery also require their protected
operator-managed credentials.
EOF
}

write_post_install_next_steps() {
  [[ "$INSTALL_ARCH" == true ]] || return 0
  local path="$TARGET_ROOT/root/NAS_POST_INSTALL_NEXT_STEPS.txt"
  log "+ write $path"
  if [[ "$APPLY" == true ]]; then
    mkdir -p "$TARGET_ROOT/root"
    post_install_next_steps_text >"$path"
  fi
}

print_post_install_password_reminder() {
  [[ "$INSTALL_ARCH" == true ]] || return 0
  cat <<EOF
================================================================================
IMPORTANT NEXT STEP: SET PASSWORDS BEFORE REBOOTING
================================================================================

The installed system was created, but passwords may not be set yet.

Run these before rebooting out of the Arch ISO:

  arch-chroot $TARGET_ROOT passwd
  arch-chroot $TARGET_ROOT passwd $NAS_USER

Then run the pre-reboot live target check:

  sudo $SCRIPT_DIR/bootstrap-nas.sh \\
    --env-file $ENV_FILE \\
    --check-live-target

Only reboot after passwords and the live target check are done.

After rebooting without the ISO, run:

  sudo $SCRIPT_DIR/bootstrap-nas.sh \\
    --env-file $ENV_FILE \\
    --check-health

================================================================================
EOF
}

CHECK_PASS=0
CHECK_WARN=0
