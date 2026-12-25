#!/usr/bin/env bash
set -uo pipefail
if [[ -w /var/log ]]; then
  exec > >(tee -a /var/log/server-system.log) 2>&1
fi

DRY_RUN="${DRY_RUN:-0}"
TARGET_USER="${TARGET_USER:-}"
DOTFILES_URL="${DOTFILES_URL:-https://github.com/iAziz786/dotfiles.git}"
FAILURES=0
FAILED_STEPS=()

if [[ -z "$TARGET_USER" ]]; then
  if id ubuntu >/dev/null 2>&1; then
    TARGET_USER=ubuntu
  elif id ec2-user >/dev/null 2>&1; then
    TARGET_USER=ec2-user
  elif [[ $EUID -ne 0 ]]; then
    TARGET_USER="$(whoami)"
  else
    TARGET_USER=root
  fi
fi

if [[ "$TARGET_USER" == "$(whoami)" ]]; then
  TARGET_HOME="$HOME"
elif command -v getent >/dev/null 2>&1; then
  TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
elif [[ -d "/home/$TARGET_USER" ]]; then
  TARGET_HOME="/home/$TARGET_USER"
else
  TARGET_HOME="/home/$TARGET_USER"
fi
[[ -n "${TARGET_HOME:-}" ]] || TARGET_HOME="$HOME"
TARGET_UID="$(id -u "$TARGET_USER" 2>/dev/null || echo 1000)"

log() { printf '%s %s\n' "$(date +%Y-%m-%dT%H:%M:%S%z)" "$*"; }
warn() { printf '%s WARN: %s\n' "$(date +%Y-%m-%dT%H:%M:%S%z)" "$*" >&2; }
dry_run() { [[ "$DRY_RUN" == "1" ]]; }

run() {
  if dry_run; then
    printf '[dry-run] %s\n' "$*"
    return 0
  fi
  "$@"
}

as_user() {
  if dry_run; then
    printf '[dry-run] (as %s) %s\n' "$TARGET_USER" "$1"
    return 0
  fi
  if [[ $EUID -eq 0 && "$TARGET_USER" != "root" ]]; then
    runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" USER="$TARGET_USER" LOGNAME="$TARGET_USER" PATH="$TARGET_HOME/.local/bin:/usr/local/bin:/usr/bin:/bin" SHELL=/bin/bash /bin/bash -c "$1"
  else
    env HOME="$TARGET_HOME" USER="$TARGET_USER" LOGNAME="$TARGET_USER" PATH="$TARGET_HOME/.local/bin:/usr/local/bin:/usr/bin:/bin" /bin/bash -c "$1"
  fi
}

as_user_systemctl() {
  if dry_run; then
    printf '[dry-run] (systemctl --user as %s) %s\n' "$TARGET_USER" "$*"
    return 0
  fi
  runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" XDG_RUNTIME_DIR="/run/user/$TARGET_UID" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$TARGET_UID/bus" systemctl --user "$@"
}

step() {
  local name="$1"
  shift
  log "step: $name"
  if "$@"; then
    log "ok: $name"
  else
    FAILURES=$((FAILURES + 1))
    FAILED_STEPS+=("$name")
    warn "failed: $name"
  fi
}

apt_base() {
  export DEBIAN_FRONTEND=noninteractive
  run dpkg --configure -a || warn "dpkg configure recovery failed"
  run apt-get update || return 1
  run apt-get install -y ca-certificates curl git stow unzip xz-utils file python3 libatomic1 build-essential zsh libx11-6 libxi6 libxtst6 docker.io postgresql-client || return 1
  run apt-get install -y adb || warn "adb package not installed"
}

dotfiles_and_mise() {
  as_user 'test -d "$HOME/Documents/github.com/iAziz786/dotfiles/.git" || git clone --depth 1 '"$DOTFILES_URL"' "$HOME/Documents/github.com/iAziz786/dotfiles"'
  as_user 'cd "$HOME/Documents/github.com/iAziz786/dotfiles" && stow --restow mise'
  as_user 'test -L "$HOME/.agents" || ln -s Documents/github.com/iAziz786/dotfiles/.agents "$HOME/.agents"'
  as_user 'test -d "$HOME/.oh-my-zsh" || git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"'
  run chsh -s /bin/zsh "$TARGET_USER"
  as_user 'curl -fsSL https://mise.run | MISE_INSTALL_HELP=0 sh'
  as_user 'test -x "$HOME/.local/bin/mise"'
}

custom_tools() {
  as_user 'curl -fsSL https://razorpay.com/cli/latest/install.sh | bash'
  as_user 'command -v razorpay >/dev/null 2>&1' || warn "razorpay install failed"
  as_user 'curl -fsSL https://hermesagent.com/install.sh | bash -s -- --non-interactive'
  as_user 'command -v hermes >/dev/null 2>&1'
}

rex_install() {
  run /bin/bash -c 'curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh'
  as_user 'rex server install'
  as_user 'rex skill setup'
  as_user 'rex version >/dev/null 2>&1'
}

bash_activation() {
  as_user "grep -qxF '[[ -x \"\$HOME/.local/bin/mise\" ]] && eval \"\$(~/.local/bin/mise activate bash)\"' ~/.bashrc 2>/dev/null || echo '[[ -x \"\$HOME/.local/bin/mise\" ]] && eval \"\$(~/.local/bin/mise activate bash)\"' >> ~/.bashrc"
}

systemd_units() {
  local unit_dir
  unit_dir="$TARGET_HOME/.config/systemd/user"
  if dry_run; then
    printf '[dry-run] would write mise-upgrade.service/timer to %s and enable linger for %s\n' "$unit_dir" "$TARGET_USER"
    return 0
  fi
  run install -d -o "$TARGET_USER" -m 0755 "$unit_dir"
  cat > "$unit_dir/mise-upgrade.service" <<'EOF'
[Unit]
Description=Upgrade mise-managed tools

[Service]
Type=oneshot
Environment=HOME=%h
Environment=PATH=%h/.local/bin:/usr/local/bin:/usr/bin:/bin
Environment=MISE_YES=1
EnvironmentFile=-%h/.config/mise/github.env
WorkingDirectory=%h
ExecStartPre=-%h/.local/bin/mise self-update -y --no-plugins
ExecStartPre=-/usr/bin/git -C %h/Documents/github.com/iAziz786/dotfiles pull --ff-only origin main
ExecStart=%h/.local/bin/mise upgrade --global
TimeoutStartSec=25min
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=default.target
EOF
  cat > "$unit_dir/mise-upgrade.timer" <<'EOF'
[Unit]
Description=Run mise upgrade every 30 minutes

[Timer]
OnCalendar=*:0/30
RandomizedDelaySec=5min
Persistent=true
Unit=mise-upgrade.service

[Install]
WantedBy=timers.target
EOF
  run chown -R "$TARGET_USER" "$unit_dir"
}

enable_timer() {
  if [[ "$TARGET_USER" != "root" ]]; then
    run loginctl enable-linger "$TARGET_USER"
    run systemctl start "user@$TARGET_UID.service" || warn "could not start user manager"
  fi
  as_user_systemctl daemon-reload
  as_user_systemctl enable --now mise-upgrade.timer
}

mise_install_all() {
  as_user 'export PATH="$HOME/.local/bin:$PATH"; MISE_YES=1 "$HOME/.local/bin/mise" install'
}

if [[ $EUID -ne 0 ]] && ! dry_run; then
  warn "must run as root (cloud-init runs as root); re-run with sudo"
  exit 1
fi

log "target user: $TARGET_USER (home: $TARGET_HOME, uid: $TARGET_UID)"
step apt-base apt_base
step dotfiles-mise dotfiles_and_mise
step custom-tools custom_tools
step bash-activation bash_activation
step systemd-units systemd_units
step mise-install mise_install_all
step rex rex_install
step enable-timer enable_timer

if [[ $FAILURES -gt 0 ]]; then
  warn "system setup finished with failures: ${FAILED_STEPS[*]}"
  exit 1
fi
log "system setup complete for user $TARGET_USER"
