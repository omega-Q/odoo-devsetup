#!/usr/bin/env bash
# ==============================================================================
#  odoo-quickstart
#  Multi-version Odoo development environment installer for Ubuntu
#  https://github.com/<your-username>/odoo-quickstart
# ==============================================================================

set -u

VERSION="1.0.0"

WORKSPACE="${ODOO_WORKSPACE:-$HOME/workspace}"
CURRENT_USER=$(whoami)

# Predefined Python version per Odoo version (override at prompt or via env)
declare -A PYTHON_DEFAULTS=(
    [14]="3.8.18"
    [15]="3.8.18"
    [16]="3.10.13"
    [17]="3.10.13"
    [18]="3.11.9"
    [19]="3.12.3"
)

declare -A PYTHON_FOR
SELECTED=()

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'
BOLD='\033[1m'; DIM='\033[2m'; NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $*"; }
log_ok()   { echo -e "${GREEN}[ OK ]${NC} $*"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_err()  { echo -e "${RED}[ERR ]${NC} $*"; }

banner() {
cat <<'EOF'

   ____      _                          _      _        _             _
  / __ \    | |                        (_)    | |      | |           | |
 | |  | | __| | ___   ___ ______ __ _ _ _  ___| | _____| |_ __ _ _ __| |_
 | |  | |/ _` |/ _ \ / _ \______/ _` | | |/ __| |/ / __| __/ _` | '__| __|
 | |__| | (_| | (_) | (_) |    | (_| | | | (__|   <\__ \ || (_| | |  | |_
  \____/ \__,_|\___/ \___/      \__, |_|_|\___|_|\_\___/\__\__,_|_|   \__|
                                   | |
                                   |_|
EOF
    echo -e "  ${DIM}v${VERSION}  -  Multi-version Odoo installer for Ubuntu${NC}\n"
}

usage() {
cat <<EOF
Usage: $0 [OPTIONS]

Install a complete Odoo development environment (Python via pyenv,
PostgreSQL superuser, Node/less, system deps) for one or more Odoo versions.

OPTIONS:
  -h, --help              Show this help and exit
  -v, --version           Show installer version and exit

ENVIRONMENT VARIABLES (non-interactive mode):
  ODOO_VERSIONS           Comma-separated list (e.g. "18,19") or "all"
  ODOO_WORKSPACE          Workspace path (default: \$HOME/workspace)
  PY_<N>                  Override Python version for Odoo N
                          e.g. PY_18=3.11.9 PY_19=3.12.3

EXAMPLES:
  # Interactive
  ./odoo_setup.sh

  # Non-interactive: install Odoo 18 and 19 with defaults
  ODOO_VERSIONS="18,19" ./odoo_setup.sh

  # Non-interactive: install all with a custom Python for Odoo 17
  ODOO_VERSIONS="all" PY_17=3.11.9 ./odoo_setup.sh
EOF
}

# ---------- Arg parsing ----------
for arg in "$@"; do
    case "$arg" in
        -h|--help)    usage; exit 0 ;;
        -v|--version) echo "odoo-quickstart v$VERSION"; exit 0 ;;
        *) log_warn "Unknown argument: $arg" ;;
    esac
done

# ---------- Step 1: Version selection ----------
select_versions() {
    if [[ -n "${ODOO_VERSIONS:-}" ]]; then
        log_info "Non-interactive mode: ODOO_VERSIONS=$ODOO_VERSIONS"
        if [[ "$ODOO_VERSIONS" == "all" ]]; then
            SELECTED=(14 15 16 17 18 19)
        else
            IFS=',' read -ra parts <<< "$ODOO_VERSIONS"
            for p in "${parts[@]}"; do
                p=$(echo "$p" | xargs)
                case "$p" in
                    14|15|16|17|18|19) SELECTED+=("$p") ;;
                    *) log_warn "Skipping invalid version: $p" ;;
                esac
            done
        fi
    else
        echo "========================================="
        echo "      Select Odoo version(s)"
        echo "========================================="
        echo " 1) Odoo 14     4) Odoo 17"
        echo " 2) Odoo 15     5) Odoo 18"
        echo " 3) Odoo 16     6) Odoo 19"
        echo " 7) All"
        echo "========================================="
        read -rp "Select option(s) (e.g. 1 or 1,3,5 or 7): " choice

        if [[ "$choice" == "7" ]]; then
            SELECTED=(14 15 16 17 18 19)
        else
            IFS=',' read -ra parts <<< "$choice"
            for p in "${parts[@]}"; do
                p=$(echo "$p" | xargs)
                case "$p" in
                    1) SELECTED+=(14) ;;
                    2) SELECTED+=(15) ;;
                    3) SELECTED+=(16) ;;
                    4) SELECTED+=(17) ;;
                    5) SELECTED+=(18) ;;
                    6) SELECTED+=(19) ;;
                    *) log_warn "Skipping invalid option: $p" ;;
                esac
            done
        fi
    fi

    if [[ ${#SELECTED[@]} -eq 0 ]]; then
        log_err "No valid versions selected"
        exit 1
    fi
    log_ok "Selected Odoo versions: ${SELECTED[*]}"
}

# ---------- Step 1b: Python version per Odoo version ----------
select_python_versions() {
    echo ""
    log_info "Python version per Odoo version"
    for v in "${SELECTED[@]}"; do
        default="${PYTHON_DEFAULTS[$v]}"
        env_var="PY_$v"
        env_val="${!env_var:-}"

        if [[ -n "$env_val" ]]; then
            PYTHON_FOR[$v]="$env_val"
            log_info "  Odoo $v -> Python $env_val (from \$$env_var)"
        elif [[ -n "${ODOO_VERSIONS:-}" ]]; then
            PYTHON_FOR[$v]="$default"
            log_info "  Odoo $v -> Python $default (default)"
        else
            read -rp "  Python for Odoo $v [default: $default]: " custom
            PYTHON_FOR[$v]="${custom:-$default}"
            log_info "  Odoo $v -> Python ${PYTHON_FOR[$v]}"
        fi
    done
}

# ---------- Step 2: System update ----------
system_update() {
    log_info "apt-get update / upgrade"
    sudo apt-get update -y      || log_warn "apt update had warnings"
    sudo apt-get upgrade -y     || log_warn "apt upgrade had warnings"
}

# ---------- Step 3: System dependencies ----------
install_system_deps() {
    log_info "Installing system dependencies"
    sudo apt-get install -y python3-pip || log_warn "python3-pip install issue"

    PKGS=(
        python3-dev libxml2-dev libxslt1-dev zlib1g-dev
        libsasl2-dev libldap2-dev build-essential
        libssl-dev libffi-dev default-libmysqlclient-dev
        libjpeg-dev libpq-dev liblcms2-dev libblas-dev libopenblas-dev gfortran
        git curl wget
        # pyenv build deps
        make libbz2-dev libreadline-dev libsqlite3-dev
        libncursesw5-dev xz-utils tk-dev libxmlsec1-dev liblzma-dev
    )
    for pkg in "${PKGS[@]}"; do
        sudo apt-get install -y "$pkg" || log_warn "Failed: $pkg (continuing)"
    done

    log_info "Installing nodejs / npm / less"
    sudo apt-get install -y nodejs npm || log_warn "node/npm issue"
    if [[ ! -e /usr/bin/node && -e /usr/bin/nodejs ]]; then
        sudo ln -sf /usr/bin/nodejs /usr/bin/node
    fi
    sudo npm install -g less less-plugin-clean-css || log_warn "less install issue"
    sudo apt-get install -y node-less 2>/dev/null || log_warn "node-less not available (ok on newer Ubuntu)"
}

# ---------- Step 4: PostgreSQL ----------
install_postgres() {
    log_info "Installing PostgreSQL"
    sudo apt-get install -y postgresql postgresql-client || log_warn "postgres install issue"
    sudo systemctl enable postgresql 2>/dev/null || true
    sudo systemctl start  postgresql 2>/dev/null || true

    log_info "Creating PostgreSQL superuser: $CURRENT_USER (no password)"
    if sudo -u postgres psql -tAc "SELECT 1 FROM pg_roles WHERE rolname='$CURRENT_USER'" 2>/dev/null | grep -q 1; then
        log_warn "Postgres role '$CURRENT_USER' already exists"
    else
        sudo -u postgres createuser -s "$CURRENT_USER" || log_warn "createuser failed"
    fi
}

# ---------- Step 5: pyenv ----------
install_pyenv() {
    if [[ -d "$HOME/.pyenv" ]]; then
        log_warn "pyenv already installed at $HOME/.pyenv"
    else
        log_info "Installing pyenv"
        curl -fsSL https://pyenv.run | bash || { log_err "pyenv install failed"; exit 1; }
    fi

    if ! grep -q 'PYENV_ROOT' "$HOME/.bashrc"; then
        log_info "Adding pyenv lines to ~/.bashrc"
        cat >> "$HOME/.bashrc" <<'EOF'

# pyenv
export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init - bash)"
eval "$(pyenv virtualenv-init -)" 2>/dev/null || true
EOF
    fi

    export PYENV_ROOT="$HOME/.pyenv"
    export PATH="$PYENV_ROOT/bin:$PATH"
    eval "$(pyenv init - bash)"
}

# ---------- Step 6: per-version setup ----------
setup_odoo_version() {
    local v=$1
    local pyver="${PYTHON_FOR[$v]}"
    local dir="$WORKSPACE/odoo-$v"

    echo ""
    log_info "===== Setting up Odoo $v (Python $pyver) ====="
    mkdir -p "$dir"

    # Install Python via pyenv
    if ! pyenv versions --bare | grep -qx "$pyver"; then
        log_info "Installing Python $pyver via pyenv (slow, compiles from source)"
        if ! pyenv install -s "$pyver"; then
            log_err "Python $pyver install failed for Odoo $v - skipping"
            return 1
        fi
    else
        log_ok "Python $pyver already installed"
    fi

    # Clone Odoo directly INTO $dir (no nested odoo/ subfolder)
    if [[ -d "$dir/.git" ]]; then
        log_warn "Odoo $v repo already exists in $dir - skipping clone"
    elif [[ -n "$(ls -A "$dir" 2>/dev/null | grep -v '^\.python-version$' || true)" ]]; then
        log_warn "$dir is not empty - skipping clone"
    else
        log_info "Cloning Odoo $v.0 (shallow) into $dir"
        if ! git clone --depth 1 --branch "$v.0" https://github.com/odoo/odoo.git "$dir"; then
            log_err "Clone failed for Odoo $v"
            return 1
        fi
    fi

    # Set pyenv local AFTER clone (so .python-version sits beside odoo source)
    ( cd "$dir" && pyenv local "$pyver" ) && log_ok "pyenv local $pyver set in $dir"

    # Install requirements directly using pyenv-shimmed pip (no venv)
    if [[ -f "$dir/requirements.txt" ]]; then
        log_info "Installing requirements for Odoo $v with Python $pyver (no venv)"
        (
            cd "$dir" || exit 1
            pip install --upgrade pip wheel setuptools
            pip install -r requirements.txt || log_warn "Some pip requirements failed for Odoo $v"
        )
        log_ok "Requirements installed for Odoo $v"
    else
        log_warn "No requirements.txt found in $dir"
    fi
}

# ---------- Main ----------
main() {
    banner
    select_versions
    select_python_versions

    mkdir -p "$WORKSPACE"
    log_ok "Workspace: $WORKSPACE"

    system_update
    install_system_deps
    install_postgres
    install_pyenv

    for v in "${SELECTED[@]}"; do
        setup_odoo_version "$v" || log_err "Setup failed for Odoo $v (continuing)"
    done

    echo ""
    echo -e "${GREEN}=========================================${NC}"
    echo -e "${GREEN}${BOLD}  Installation complete${NC}"
    echo -e "${GREEN}=========================================${NC}"
    echo " Workspace          : $WORKSPACE"
    echo " Postgres superuser : $CURRENT_USER (no password)"
    echo " Installed versions : ${SELECTED[*]}"
    echo ""
    echo " Reload shell       : source ~/.bashrc"
    echo ""
    echo " Start an Odoo instance:"
    echo "   cd $WORKSPACE/odoo-<version>"
    echo "   python odoo-bin -d <dbname>"
    echo -e "${GREEN}=========================================${NC}"
}

main "$@"
