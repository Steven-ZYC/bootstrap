# Bootstrap

**English** | [简体中文](README.zh-CN.md)

Automatically set up a new Mac from scratch.

## TL;DR Run the installer

```
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Steven-ZYC/bootstrap/main/install.sh)"
```

The installer opens a browser twice for a GitHub device-code prompt: once to log in
and upload this machine's SSH key, and once to hand the key-management scopes back
afterwards so the everyday token keeps only the default permissions.

The script is idempotent so you can re-run it as often as you want once it's installed.

The installer asks for your password once at the start, then installs a temporary
`/etc/sudoers.d/bootstrap-nopasswd` rule so the rest of the run you never have to enter
your password again. While that rule exists, everything the run executes can become
root, so set `PASSWORDLESS_SUDO=0` at the top of `install.sh` if you'd rather not.

## Safety notes

- The one-liner runs whatever is on `main`. For a fixed version, replace `main` in the
  URL with a full commit SHA you have read.
- The SSH key is created with a passphrase that goes in the macOS Keychain.
- Remote Login (sshd) stays off unless you set `USE_SSH=1`. When on, only key logins
  are allowed, so add your public key to `~/.ssh/authorized_keys` first.
- The GitHub token only gets key-management scopes while the key is uploaded. Every run
  checks for them and removes them if they are still there.
- `github-repos.txt` lists repos that are cloned, and a repo named `home` with an
  `install.sh` is executed. Only list repos you control.
- Turn on FileVault and the macOS firewall by hand, the installer doesn't.

## Customization

I recommend customizing the following files to your own needs:

- Brewfile, which also has suggested additions at the bottom of the formulas and
  commented-out casks
- `install.sh`'s settings at the top of the file
- `spaces-items.txt`, which app goes on which Desktop (Desktop number, bundle ID)
- `firefox/user.js` and `firefox/userChrome.css`, linked into every Firefox profile
  by `firefox-setup.sh` (restart Firefox to see changes)
