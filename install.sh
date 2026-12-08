#!/bin/zsh
# Compatibility for callers of the previous Bash entry point.
if [ -z "${ZSH_VERSION:-}" ]; then exec /bin/zsh "$0" "$@"; fi

# Run from a reviewed local checkout; never mix scripts from different refs.

# Settings
GITHUB_USERNAME="Steven-ZYC"

# Leave empty to reuse your existing global git config, or get asked for them
GIT_NAME=""
GIT_EMAIL=""

# Turns on Remote Login (sshd), only when you need to ssh into this Mac.
# When on, password logins are switched off, so add your public key to
# ~/.ssh/authorized_keys before you rely on it
USE_SSH=0
SSHD_DROPIN="/etc/ssh/sshd_config.d/050-bootstrap.conf"

# Temporary NOPASSWD sudo rule for the length of the run. Everything the run
# executes (Homebrew, casks, other repos) can become root while it exists.
# Set to 0 to keep the password-once-plus-keepalive behaviour only
PASSWORDLESS_SUDO=0

# Where Codex comes from: brew (default), installer, npm or skip
export CODEX_METHOD="${CODEX_METHOD:-brew}"

# Optional chat apps: leave empty to be asked, or all, none, wechat,discord
export SOCIAL_APPS="${SOCIAL_APPS:-}"
SSH_DIR="$HOME/.ssh"
SSH_KEY_FILE="$SSH_DIR/id_ed25519"
ALLOWED_SIGNERS_FILE="$SSH_DIR/allowed_signers"
GH_KEY_SCOPES="admin:public_key,admin:ssh_signing_key"
GIT_DIR="$HOME/git"
BOOTSTRAP_DIR="$(cd "$(dirname "$0")" && pwd)"
SUDOERS_FILE="/etc/sudoers.d/bootstrap-nopasswd"

set -eu
set -o pipefail

if [ "$(uname -s)" != Darwin ] || [ "$(uname -m)" != arm64 ]; then
    echo "Run this in a native Apple Silicon macOS terminal." >&2
    exit 1
fi
[ -f "$BOOTSTRAP_DIR/Brewfile" ] || { echo "Clone the repository first." >&2; exit 1; }
if ! xcode-select -p >/dev/null 2>&1; then
    xcode-select --install || true
    echo "Complete Command Line Tools installation, then re-run." >&2
    exit 1
fi


# Utils
GREEN='\033[0;32m'
NC='\033[0m' # No Color
STAGE_INDEX=0
STAGE_TOTAL=26
green_echo() {
    STAGE_INDEX=$((STAGE_INDEX + 1))
    local filled=$(((STAGE_INDEX - 1) * 20 / STAGE_TOTAL)) bar='' i
    for ((i=0; i<20; i++)); do
        if (( i < filled )); then bar+='#'; else bar+='-'; fi
    done
    printf "\n[%s] Stage %d/%d | %b%s%b\n" "$bar" "$STAGE_INDEX" "$STAGE_TOTAL" "$GREEN" "$1" "$NC"
}

abort() {
  printf "%s\n" "$@" >&2
  exit 1
}

# The password is asked once at the start and kept alive in the background.
# If the sudo ticket is ever lost, this asks again instead of failing a step
ensure_sudo() {
    sudo -n true 2> /dev/null || sudo -v
}

# Nice-to-have steps: a failure is reported at the end, but never stops the run
OPTIONAL_FAILED=""
optional_stage() {
    local name="$1"
    shift
    local started=$SECONDS
    if "$@"; then
        printf "OK: %s (%ds)\n" "$name" "$((SECONDS - started))"
    else
        OPTIONAL_FAILED="$OPTIONAL_FAILED $name"
        printf "FAILED: %s (%ds); continuing\n" "$name" "$((SECONDS - started))" >&2
    fi
}

add_github_key() {
    local key_type="$1" output
    if output=$(gh ssh-key add "$SSH_KEY_FILE.pub" --title "$HOSTNAME" \
        --type "$key_type" 2>&1); then
        echo "Added the $key_type key"
    elif echo "$output" | grep -qi 'already'; then
        echo "The $key_type key is already registered"
    else
        abort "$output"
    fi
}

green_echo "STARTING MAC BOOTSTRAP SCRIPT"
echo "This script will set up command line tools, ssh, git, install all Homebrew"
echo "packages from the Brewfile, set up the Mac preferences and App preferences."

CURRENT_HOSTNAME="$(scutil --get ComputerName 2> /dev/null || hostname -s)"
read -r "HOSTNAME?Enter this Mac's hostname [$CURRENT_HOSTNAME]: " < /dev/tty
HOSTNAME="${HOSTNAME:-$CURRENT_HOSTNAME}"

# Ask for the password upfront
echo "Your password is required for some admin work"
sudo -v

CAFFEINATE_PID=""
SUDO_KEEPALIVE_PID=""
SUDOERS_INSTALLED=""

install_passwordless_sudo() {
    local tmp
    tmp="$(mktemp)"
    printf '%s ALL=(ALL) NOPASSWD: ALL\n' "$(id -un)" > "$tmp"

    if ! visudo -c -q -f "$tmp"; then
        rm -f "$tmp"
        abort "Refusing to install an unparseable sudoers rule"
    fi

    SUDOERS_INSTALLED="yes"
    sudo install -m 0440 -o root -g wheel "$tmp" "$SUDOERS_FILE"
    rm -f "$tmp"
}

has_key_scopes() {
    local auth_status
    auth_status="$(gh auth status --hostname github.com 2>&1 || true)"
    printf "%s\n" "$auth_status" | grep -E "admin:public_key|admin:ssh_signing_key" >/dev/null
}

release_privileges() {
    if [ -n "$SUDOERS_INSTALLED" ]; then
        SUDOERS_INSTALLED=""
        sudo -n rm -f "$SUDOERS_FILE" 2> /dev/null \
            || echo "WARNING: please remove $SUDOERS_FILE by hand" >&2
    fi
    [ -n "$SUDO_KEEPALIVE_PID" ] && kill "$SUDO_KEEPALIVE_PID" 2> /dev/null
    [ -n "$CAFFEINATE_PID" ] && kill "$CAFFEINATE_PID" 2> /dev/null

    # Dropping scopes needs a browser prompt, so an exit trap only warns.
    # The next run drops them in the "CHECKING GITHUB TOKEN SCOPES" step
    if command -v gh &> /dev/null && has_key_scopes; then
        echo "WARNING: the GitHub token still has key-management scopes, run:" >&2
        echo "gh auth refresh --hostname github.com --remove-scopes $GH_KEY_SCOPES" >&2
    fi
    return 0
}
trap release_privileges EXIT
trap 'exit 1' INT TERM

if [ -f "$SUDOERS_FILE" ]; then
    echo "Removing the rule an interrupted run left behind"
    sudo rm -f "$SUDOERS_FILE"
fi

if [ "$PASSWORDLESS_SUDO" = "1" ]; then
    install_passwordless_sudo

    sudo -k
    if ! sudo -n true 2> /dev/null; then
        echo "WARNING: /etc/sudoers.d is not read, expect password prompts" >&2
        sudo rm -f "$SUDOERS_FILE"
        SUDOERS_INSTALLED=""
        sudo -v
    fi
fi

# Stay awake the whole run
caffeinate -dims -w "$$" &
CAFFEINATE_PID=$!

# Keep sudo privileges alive
(
    trap - EXIT INT TERM
    set +e
    while kill -0 "$$" 2> /dev/null; do
        sudo -n -v 2> /dev/null
        sleep 30
    done
) &
SUDO_KEEPALIVE_PID=$!

green_echo "INSTALL ALL AVAILABLE UPDATES"
sudo softwareupdate -ia --verbose

sudo scutil --set ComputerName "$HOSTNAME"
sudo scutil --set HostName "$HOSTNAME"
sudo scutil --set LocalHostName "$(echo "$HOSTNAME" \
    | sed -e 's/[^A-Za-z0-9-]/-/g' -e 's/--*/-/g' -e 's/^-//' -e 's/-$//')"

if [ "$USE_SSH" = "1" ]; then
    # Key-only logins, written before sshd is switched on
    sudo mkdir -p "$(dirname "$SSHD_DROPIN")"
    printf '%s\n' "PasswordAuthentication no" "KbdInteractiveAuthentication no" \
        "PermitRootLogin no" | sudo tee "$SSHD_DROPIN" > /dev/null
    if ! sudo sshd -t; then
        sudo rm -f "$SSHD_DROPIN"
        abort "sshd rejected the hardening drop-in, not enabling Remote Login"
    fi
    sudo launchctl enable system/com.openssh.sshd
    if ! sudo launchctl print system/com.openssh.sshd &> /dev/null; then
        sudo launchctl bootstrap system /System/Library/LaunchDaemons/ssh.plist
    fi
fi

green_echo "CHECK HOMEBREW STATUS"
if [ ! -x /opt/homebrew/bin/brew ]; then
	echo "Installing Homebrew..."
	NONINTERACTIVE=1 /bin/bash -c \
        "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
else
	echo "All good"
fi
eval "$(/opt/homebrew/bin/brew shellenv zsh)"

green_echo "UPDATE HOMEBREW"
brew update
 # Existing packages are not blanket-upgraded; brew bundle installs missing entries.

green_echo "CHECK GITHUB CLI STATUS"
if ! command -v gh &> /dev/null; then
	echo "Installing the GitHub CLI..."
	brew install gh
else
	echo "All good"
fi

mkdir -p "$SSH_DIR"
chmod 700 "$SSH_DIR"

green_echo "CHECKING SSH KEY PAIR"
if [ ! -f "$SSH_KEY_FILE" ]; then
    echo "Creating a new Ed25519 SSH key pair"
    echo "Choose a passphrase, it is kept in the macOS Keychain after this"
    ssh-keygen -t ed25519 -f "$SSH_KEY_FILE" -C "$USER@$HOSTNAME" < /dev/tty
    ssh-add --apple-use-keychain "$SSH_KEY_FILE" < /dev/tty
    if ! grep -qs 'UseKeychain' "$SSH_DIR/config"; then
        printf '\nHost github.com\n    AddKeysToAgent yes\n    UseKeychain yes\n    IdentityFile %s\n' \
            "$SSH_KEY_FILE" >> "$SSH_DIR/config"
    fi
else
    echo "All good"
fi

green_echo "CHECKING GITHUB CLI AUTHENTICATION"
if ! gh auth status --hostname github.com &> /dev/null; then
    # Ask for the key scopes up front so a fresh Mac needs only one login
    echo "Logging in to GitHub"
    gh auth login --hostname github.com --git-protocol ssh --web \
        --skip-ssh-key --scopes "$GH_KEY_SCOPES"
else
    echo "All good"
fi

green_echo "CHECKING GITHUB SSH HOST KEYS"
if ! ssh-keygen -F "github.com" -f "$SSH_DIR/known_hosts" &> /dev/null; then
    echo "Adding GitHub's host keys to $SSH_DIR/known_hosts"
    gh api meta --jq '.ssh_keys[]' \
        | sed 's/^/github.com /' >> "$SSH_DIR/known_hosts"
else
    echo "All good"
fi

github_ssh_ok() {
    local output
    # GitHub intentionally exits nonzero after successful SSH authentication.
    output="$(ssh -o ConnectTimeout=20 -o BatchMode=yes -o IdentitiesOnly=yes -i "$SSH_KEY_FILE" -T git@github.com 2>&1 || true)"
    printf "%s\n" "$output" | grep -qi "successfully authenticated"
}

green_echo "CHECKING GITHUB SSH ACCESS"
if github_ssh_ok; then
    echo "All good"
else
    echo "Registering this machine's public key with GitHub"

    # Only needed when we were already logged in with the default scopes
    scope_status="$(gh auth status --hostname github.com 2>&1 || true)"
    if [[ "$scope_status" != *admin:public_key* || "$scope_status" != *admin:ssh_signing_key* ]]; then
        gh auth refresh --hostname github.com --scopes "$GH_KEY_SCOPES"
    fi

    add_github_key authentication
    add_github_key signing

    github_ssh_ok || abort "SSH access to github.com is still not working."
fi

green_echo "CHECKING GITHUB TOKEN SCOPES"
# Key management is a privilege escalation, keep it off the daily token. This
# runs on every run so a run that died halfway can't leave the scopes behind
if has_key_scopes; then
    echo "Dropping the key-management scopes"
    gh auth refresh --hostname github.com --remove-scopes "$GH_KEY_SCOPES"
else
    echo "All good"
fi

green_echo "CONFIGURING GIT SIGNING"
if [ -z "$GIT_NAME" ]; then
    GIT_NAME="$(git config --global --get user.name || true)"
fi
if [ -z "$GIT_EMAIL" ]; then
    GIT_EMAIL="$(git config --global --get user.email || true)"
fi
if [ -z "$GIT_NAME" ]; then
    read -r "GIT_NAME?Git name (for commits): " < /dev/tty
fi
if [ -z "$GIT_EMAIL" ]; then
    read -r -p "Git email (use your GitHub noreply address if you like): " \
        GIT_EMAIL < /dev/tty
fi
git config --global user.name "$GIT_NAME"
git config --global user.email "$GIT_EMAIL"
git config --global gpg.format ssh
git config --global user.signingkey "$SSH_KEY_FILE.pub"
git config --global commit.gpgsign true
git config --global gpg.ssh.allowedSignersFile "$ALLOWED_SIGNERS_FILE"

SIGNER_LINE="$GIT_EMAIL namespaces=\"git\" $(cat "$SSH_KEY_FILE.pub")"
if ! grep -qxF "$SIGNER_LINE" "$ALLOWED_SIGNERS_FILE" 2> /dev/null; then
    echo "$SIGNER_LINE" >> "$ALLOWED_SIGNERS_FILE"
fi
echo "All good"

mkdir -p "$GIT_DIR"

green_echo "INSTALLING ALL HOMEBREW PACKAGES"
# mas can no longer sign in by itself, the App Store app has to do it
# (captured first: with pipefail a missing app makes the pipeline "fail")
BUNDLE_STATUS="$(brew bundle check --verbose --file "$BOOTSTRAP_DIR/Brewfile" 2> /dev/null || true)"
if grep -q '→ App ' <<< "$BUNDLE_STATUS"; then
    echo "Sign in to App Store if any listed App Store apps are missing."
    open -a "App Store"
    read -r "confirmation?Press enter to continue... " < /dev/tty
fi

BUNDLE_FAILED=""
ensure_sudo
if ! /bin/zsh "$BOOTSTRAP_DIR/bundle-setup.sh" "$BOOTSTRAP_DIR/Brewfile"; then
    BUNDLE_FAILED="yes"
fi
brew cleanup

green_echo "SETTING UP XCODE"
XCODE_DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"

# A failed Brewfile entry shouldn't stop the rest of the bootstrap
ensure_sudo
if [ -d "$XCODE_DEVELOPER_DIR" ]; then
    sudo xcode-select --switch "$XCODE_DEVELOPER_DIR"
    sudo xcodebuild -license accept
    sudo xcodebuild -runFirstLaunch
else
    echo "Xcode is not installed, skipping"
fi

green_echo "SET PREFERENCES"
optional_stage preferences /bin/zsh "$BOOTSTRAP_DIR/preferences.sh"

green_echo "SETUP THE DOCK"
optional_stage dock /bin/zsh "$BOOTSTRAP_DIR/dock-setup.sh"

green_echo "SETTING FIREFOX PREFERENCES"
optional_stage firefox /bin/zsh "$BOOTSTRAP_DIR/firefox-setup.sh"

green_echo "INSTALLING CODEX"
optional_stage codex /bin/zsh "$BOOTSTRAP_DIR/codex-setup.sh"

green_echo "INSTALLING NPM AGENTS"
optional_stage npm /bin/zsh "$BOOTSTRAP_DIR/npm-setup.sh"

green_echo "INSTALLING LATEX ENVIRONMENT"
optional_stage latex /bin/zsh "$BOOTSTRAP_DIR/latex-setup.sh"

green_echo "INSTALLING ARTCRAFT LAUNCHER"
optional_stage artcraft /bin/zsh "$BOOTSTRAP_DIR/artcraft-setup.sh"

green_echo "SETTING UP LCEDA PRO (CHINA EDITION)"
optional_stage lceda /bin/zsh "$BOOTSTRAP_DIR/lceda-setup.sh"

green_echo "OPTIONAL SOCIAL APPS"
optional_stage social /bin/zsh "$BOOTSTRAP_DIR/social-setup.sh"

green_echo "EXTRA APP STORE APPS"
optional_stage appstore /bin/zsh "$BOOTSTRAP_DIR/appstore-setup.sh"

green_echo "INSTALLING GITHUB REPOSITORIES"
while read -r repo; do
    # Skip blank lines and comments
    case "$repo" in ""|"#"*) continue ;; esac
    if [ -d "$GIT_DIR/$repo" ]
    then
        echo "Refreshing the $repo repository"
        cd "$GIT_DIR/$repo"
        git pull --ff-only
        cd "$HOME"
    else
        echo "Cloning the entire $repo repository"
        cd "$GIT_DIR"
        git clone "git@github.com:$GITHUB_USERNAME/$repo"
        cd "$HOME"
    fi
done < "$BOOTSTRAP_DIR/github-repos.txt"

# Running another repository's installer is an explicit opt-in.
if [ "${RUN_HOME_INSTALL:-0}" = 1 ] && [ -x "$GIT_DIR/home/install.sh" ]; then
    (cd "$GIT_DIR/home" && ./install.sh)
fi

green_echo "VERIFYING INSTALLATION"
if ! /bin/zsh "$BOOTSTRAP_DIR/verify.sh"; then BUNDLE_FAILED=yes; fi

green_echo "INSTALLATION SUMMARY"
if [ -n "$OPTIONAL_FAILED" ]; then
    echo "NOTE: these optional steps need attention:$OPTIONAL_FAILED" >&2
    echo "Fix what the output above says and re-run install.sh, it is safe to repeat." >&2
fi
if [ -n "$BUNDLE_FAILED" ]; then
    echo "WARNING: Homebrew packages or the final checks failed; review the output and re-run." >&2
    exit 1
fi
printf "[####################] All required stages finished. Optional failures, if any, are listed above.\n"
echo "Done. Open a new terminal for PATH changes."
