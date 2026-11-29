#!/usr/bin/env bash

# This script can run from a curl one-liner, will clone the rest of
# the repo into a proper location

# Settings
GITHUB_USERNAME="Steven-ZYC"
BOOTSTRAP_REPO_NAME="bootstrap"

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
PASSWORDLESS_SUDO=1
SSH_DIR="$HOME/.ssh"
SSH_KEY_FILE="$SSH_DIR/id_ed25519"
ALLOWED_SIGNERS_FILE="$SSH_DIR/allowed_signers"
GH_KEY_SCOPES="admin:public_key,admin:ssh_signing_key"
GIT_DIR="$HOME/git"
BOOTSTRAP_DIR="$GIT_DIR/$BOOTSTRAP_REPO_NAME"
SUDOERS_FILE="/etc/sudoers.d/bootstrap-nopasswd"

set -eu

# Utils
GREEN='\033[0;32m'
NC='\033[0m' # No Color
green_echo()(echo; echo -e "==> ${GREEN}$1${NC}")

abort() {
  printf "%s\n" "$@" >&2
  exit 1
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

# Fail when not using bash
if [ -z "${BASH_VERSION:-}" ]
then
  abort "Bash is required to run this script."
fi

green_echo "STARTING MAC BOOTSTRAP SCRIPT"
echo "This script will set up command line tools, ssh, git, install all Homebrew"
echo "packages from the Brewfile, set up the Mac preferences and App preferences."

CURRENT_HOSTNAME="$(scutil --get ComputerName 2> /dev/null || hostname -s)"
read -r -p "Enter this Mac's hostname [$CURRENT_HOSTNAME]: " HOSTNAME < /dev/tty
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
    gh auth status --hostname github.com 2>&1 | grep -q "'admin:public_key'"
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
eval "$(/opt/homebrew/bin/brew shellenv)"

green_echo "UPDATE HOMEBREW"
brew update
brew upgrade --yes

green_echo "CHECK GITHUB CLI STATUS"
if ! command -v gh &> /dev/null; then
	echo "Installing the GitHub CLI..."
	brew install gh
else
	echo "All good"
fi

mkdir -p "$SSH_DIR"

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

green_echo "CHECKING GITHUB SSH ACCESS"
if ssh -o BatchMode=yes -o IdentitiesOnly=yes -i "$SSH_KEY_FILE" \
    -T git@github.com 2>&1 | grep -q 'success'; then
    echo "All good"
else
    echo "Registering this machine's public key with GitHub"

    # Only needed when we were already logged in with the default scopes
    if ! has_key_scopes; then
        gh auth refresh --hostname github.com --scopes "$GH_KEY_SCOPES"
    fi

    add_github_key authentication
    add_github_key signing

    ssh -o BatchMode=yes -o IdentitiesOnly=yes -i "$SSH_KEY_FILE" \
        -T git@github.com 2>&1 | grep -q 'success' \
        || abort "SSH access to github.com is still not working."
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
    read -r -p "Git name (for commits): " GIT_NAME < /dev/tty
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

green_echo "ENSURE BOOTSTRAP REPOSITORY IS PULLED AND UPDATED"
mkdir -p "$GIT_DIR"
if [ -d "$BOOTSTRAP_DIR" ]
then
	echo "Refreshing the Bootstrap repository"
	cd "$BOOTSTRAP_DIR"
	git pull --ff-only
	cd "$HOME"
else
	echo "Cloning the entire Bootstrap repository"
	cd "$GIT_DIR"
	git clone "git@github.com:$GITHUB_USERNAME/$BOOTSTRAP_REPO_NAME"
	cd "$HOME"
fi

green_echo "INSTALLING ALL HOMEBREW PACKAGES"
brew trust --formula asmvik/formulae/skhd
brew trust --formula stripe/stripe-cli/stripe

# mas can no longer sign in by itself, the App Store app has to do it
if brew bundle check --verbose --file "$BOOTSTRAP_DIR/Brewfile" 2> /dev/null \
    | grep -q '→ App '; then
    open -a "App Store"
    read -r -p "Press enter once you've signed in to the App Store... " _ < /dev/tty
fi

WACOM_IS_NEW=""
if ! brew list --cask wacom-tablet &> /dev/null; then
    WACOM_IS_NEW="yes"
fi

BUNDLE_FAILED=""
if ! brew bundle --no-upgrade --file "$BOOTSTRAP_DIR/Brewfile"; then
    BUNDLE_FAILED="yes"
fi
brew cleanup

# Pin Neovim so it doesn't randomly break
brew pin neovim

green_echo "SETTING UP XCODE"
XCODE_DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"

# A failed Brewfile entry shouldn't stop the rest of the bootstrap
if [ -d "$XCODE_DEVELOPER_DIR" ]; then
    sudo xcode-select --switch "$XCODE_DEVELOPER_DIR"
    sudo xcodebuild -license accept
    sudo xcodebuild -runFirstLaunch
else
    echo "Xcode is not installed, skipping"
fi

green_echo "SET PREFERENCES"
"$BOOTSTRAP_DIR/preferences.sh"

green_echo "SETUP THE DOCK"
cd "$BOOTSTRAP_DIR"
./dock-setup.sh
cd "$HOME"

green_echo "ASSIGN APPS TO DESKTOPS"
cd "$BOOTSTRAP_DIR"
./spaces-setup.sh
cd "$HOME"

green_echo "LINKING THE FIREFOX USERCHROME.CSS"
"$BOOTSTRAP_DIR/firefox-setup.sh"

green_echo "KEEPING FIGMAAGENT OUT OF THE LOGIN ITEMS"
"$BOOTSTRAP_DIR/figma-setup.sh"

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

green_echo "INITIALIZING DROPBOX"
DROPBOX_INFO="$HOME/.dropbox/info.json"

# Signed in once Dropbox wrote its info file and the synced folders exist
dropbox_ready() {
    local path
    [ -f "$DROPBOX_INFO" ] || return 1
    while read -r path; do
        [ -d "$path" ] || return 1
    done < <(jq -r '.[].path' "$DROPBOX_INFO" 2> /dev/null)
}

if dropbox_ready; then
    echo "All good"
else
    open -a Dropbox
    echo "Waiting for the Dropbox sign-in (press enter to skip)"
    until dropbox_ready; do
        if read -r -t 5 _ < /dev/tty; then
            echo "Skipping, Dropbox folders won't be linked"
            break
        fi
    done
fi

green_echo "SETTING UP THE MAIL ACCOUNTS"
MAIL_FAILED=""
if ! "$BOOTSTRAP_DIR/mail-setup.sh"; then
    MAIL_FAILED="yes"
fi

green_echo "DOWNLOADING AND INSTALLING DOTFILE CONFIGS"
# Runs whatever install.sh your "home" repo contains, so only list a repo
# you control and trust
if [ -x "$GIT_DIR/home/install.sh" ]; then
    cd "$GIT_DIR/home"
    ./install.sh
    cd "$HOME"
else
    echo "No $GIT_DIR/home/install.sh, skipping the dotfiles"
fi

green_echo "STARTING SKHD"
SKHD_PLIST="$HOME/Library/LaunchAgents/com.koekeishiya.skhd.plist"

# --restart-service only works on a loaded service, --start-service loads it
skhd_start() {
    if launchctl print "gui/$(id -u)/com.koekeishiya.skhd" &> /dev/null; then
        skhd --restart-service
    else
        skhd --start-service
    fi
}

[ -f "$SKHD_PLIST" ] || skhd --install-service
skhd_start

# skhd needs Accessibility access, which only the user can grant
sleep 2
if ! pgrep -x skhd &> /dev/null; then
    echo "Allow skhd under Accessibility (use + and Cmd+Shift+G to add"
    echo "$(readlink -f "$(command -v skhd)") if it's not listed)"
    open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    read -r -p "Press enter once skhd is allowed... " _ < /dev/tty
    skhd_start
fi

# The Wacom driver needs permissions only the user can grant, so ask once
if [ -n "$WACOM_IS_NEW" ] && brew list --cask wacom-tablet &> /dev/null; then
    green_echo "ALLOWING THE WACOM DRIVER"
    echo "Allow the Wacom entries under Accessibility"
    open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    read -r -p "Press enter once they're allowed... " _ < /dev/tty
    echo "Allow the Wacom entries under Input Monitoring"
    open "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
    read -r -p "Press enter once they're allowed... " _ < /dev/tty
fi

green_echo "ALL DONE"
if [ -n "$BUNDLE_FAILED" ]; then
    echo "WARNING: some Brewfile entries failed to install, see the output above," >&2
    echo "then run: brew bundle --file $BOOTSTRAP_DIR/Brewfile" >&2
fi
if [ -n "$MAIL_FAILED" ]; then
    echo "WARNING: the Mail accounts weren't set up, see the output above," >&2
    echo "then run: $BOOTSTRAP_DIR/mail-setup.sh" >&2
fi

echo "Open a new terminal window to load the new PATH and dotfiles"
echo "Restart the Mac to load the audio driver and the key remapping"
