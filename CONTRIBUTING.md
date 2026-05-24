# Contributing to odoo-quickstart

Thanks for considering a contribution. This is a small project — the goal is to
keep the script clean, the README accurate, and the install path frictionless.

## Ways to contribute

- 🐛 **Bug reports** — open an issue with the failing command, OS version, and `./odoo_setup.sh --version`
- 💡 **Feature ideas** — open an issue first; not every idea fits the "one script, runs everywhere" goal
- 📝 **Docs** — typos, clarifications, troubleshooting entries are always welcome
- 🚀 **Code** — see below

## Development setup

You need a clean Ubuntu environment to test. Options:

```bash
# Multipass (recommended — fast Ubuntu VMs)
multipass launch 22.04 --name odoo-test
multipass shell odoo-test

# Or Docker
docker run -it --rm ubuntu:22.04 bash
apt update && apt install -y sudo
adduser tester && usermod -aG sudo tester && su - tester
```

Then clone your fork and run the script.

## Testing changes

Before submitting a PR, verify on a clean Ubuntu VM:

```bash
# Full install, one version
ODOO_VERSIONS="19" ./odoo_setup.sh

# Multi-version
ODOO_VERSIONS="17,18,19" ./odoo_setup.sh

# Re-run (idempotency check)
ODOO_VERSIONS="19" ./odoo_setup.sh

# Verify Odoo starts
cd ~/workspace/odoo-19 && python odoo-bin --help
```

## Code style

- Bash with `set -u` (no `set -e` — soft-fail philosophy)
- 4-space indent
- Functions in `snake_case`
- All output through `log_info` / `log_ok` / `log_warn` / `log_err`
- Every step soft-fails with `|| log_warn` so one broken package doesn't kill the run
- Shellcheck clean: `shellcheck odoo_setup.sh`

## Adding a new Odoo version

1. Add the version to the `PYTHON_DEFAULTS` array in `odoo_setup.sh`
2. Add it to the menu in `select_versions()`
3. Update the matrix table in `README.md`
4. Test the full install on a clean VM

## Commit messages

Conventional commits:

- `feat:` new feature
- `fix:` bug fix
- `docs:` documentation only
- `chore:` tooling / housekeeping
- `refactor:` no behavior change

Example: `feat: add Odoo 20 support with Python 3.13 default`

## PR checklist

- [ ] Tested on a clean Ubuntu VM
- [ ] Re-run works (idempotent)
- [ ] README updated if user-facing
- [ ] Shellcheck passes
- [ ] Conventional commit message
