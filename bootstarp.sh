#!/data/data/com.termux/files/usr/bin/bash

# ============================================================
# SYCRONIX BOOTSTRAP v1.0
# Termux package installer with multiple modes and extra features
# ============================================================

# Colour definitions
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

# Log file
LOG_FILE="bootstrap.log"
> "$LOG_FILE"   # clear previous log

# Helper: log with timestamp
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

# ------------------- Package Lists -------------------
CORE_PKGS=(
    git curl wget zip unzip tar nano vim tree which file
    findutils coreutils grep sed gawk less procps psmisc util-linux
)

MINIMAL_EXTRA=(
    openssh tmux
)

DEV_PKGS=(
    python python-pip nodejs-lts clang make cmake pkg-config git-lfs
    fish zsh neovim ripgrep fd jq yq httpie
)

HACKER_PKGS=(
    # Networking
    dnsutils net-tools iproute2 nmap tcpdump whois bind-tools inetutils
    # Web
    php composer ruby golang rust java
    # Databases
    sqlite postgresql mariadb redis
    # Utilities
    htop btop ncdu fzf ranger bat eza
    # Compression
    p7zip xz-utils gzip bzip2
    # Extra CLI
    ffmpeg imagemagick termux-api
)

# Combine for each mode
MINIMAL_PKGS=("${CORE_PKGS[@]}" "${MINIMAL_EXTRA[@]}")
DEVELOPER_PKGS=("${MINIMAL_PKGS[@]}" "${DEV_PKGS[@]}")
HACKER_PKGS=("${DEVELOPER_PKGS[@]}" "${HACKER_PKGS[@]}")

# ------------------- Helper Functions -------------------

check_internet() {
    echo -e "${CYAN}Checking internet connection...${RESET}"
    if curl -s --head --connect-timeout 5 https://8.8.8.8 > /dev/null; then
        echo -e "${GREEN}✓ Internet OK${RESET}"
        return 0
    else
        echo -e "${RED}✗ No internet connection. Aborting.${RESET}"
        exit 1
    fi
}

update_termux() {
    echo -e "${CYAN}Updating Termux packages...${RESET}"
    pkg update -y 2>&1 | tee -a "$LOG_FILE"
    echo -e "${GREEN}✓ Update done${RESET}"
}

# ==================== NEW BANNER ====================
show_logo() {
    echo -e "${BOLD}${BLUE}"
    cat << "EOF"
   ███████╗██╗   ██╗ ██████╗██████╗  ██████╗ ███╗   ██╗██╗██╗  ██╗
   ██╔════╝╚██╗ ██╔╝██╔════╝██╔══██╗██╔═══██╗████╗  ██║██║╚██╗██╔╝
   ███████╗ ╚████╔╝ ██║     ██████╔╝██║   ██║██╔██╗ ██║██║ ╚███╔╝ 
   ╚════██║  ╚██╔╝  ██║     ██╔══██╗██║   ██║██║╚██╗██║██║ ██╔██╗ 
   ███████║   ██║   ╚██████╗██║  ██║╚██████╔╝██║ ╚████║██║██╔╝ ██╗
   ╚══════╝   ╚═╝    ╚═════╝╚═╝  ╚═╝ ╚═════╝ ╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝
EOF
    echo -e "${RESET}"
    echo -e "${CYAN} 		      Termux Bootstrap Installer  v1.0${RESET}"
    echo -e "${YELLOW}          		Author : officialsycronix${RESET}"
    echo -e "${BLUE}======================================================================${RESET}"
}
# ====================================================

# Spinner animation
spinner() {
    local pid=$1
    local delay=0.1
    local spinstr='|/-\'
    while ps -p "$pid" > /dev/null 2>&1; do
        local temp=${spinstr#?}
        printf " [%c]  " "$spinstr"
        local spinstr=$temp${spinstr%"$temp"}
        sleep $delay
        printf "\b\b\b\b\b\b"
    done
    printf "    \b\b\b\b"
}

# Install a single package with retry
install_package() {
    local pkg=$1
    local retries=3
    local count=0
    while [ $count -lt $retries ]; do
        if pkg list-installed | grep -q "^$pkg\$"; then
            echo -e "${GREEN}✔ $pkg already installed${RESET}"
            return 0
        fi
        log "Installing $pkg (attempt $((count+1)))"
        pkg install -y "$pkg" 2>&1 | tee -a "$LOG_FILE"
        if [ ${PIPESTATUS[0]} -eq 0 ]; then
            echo -e "${GREEN}✔ $pkg installed successfully${RESET}"
            return 0
        else
            echo -e "${RED}✗ $pkg failed, retrying...${RESET}"
            ((count++))
        fi
    done
    log "FAILED: $pkg after $retries attempts"
    echo -e "${RED}✗ $pkg installation failed after $retries attempts${RESET}"
    return 1
}

# Install a list of packages with progress counter
install_packages() {
    local pkgs=("$@")
    local total=${#pkgs[@]}
    local current=0
    local failed=0

    echo -e "${CYAN}Installing $total packages...${RESET}"
    for pkg in "${pkgs[@]}"; do
        ((current++))
        echo -ne "${BOLD}${YELLOW}[$current/$total]${RESET} Installing $pkg ... "
        if install_package "$pkg"; then
            echo -e "${GREEN}✔${RESET}"
        else
            echo -e "${RED}✘${RESET}"
            ((failed++))
        fi
    done
    echo -e "${GREEN}Installation completed. Failed: $failed${RESET}"
    return $failed
}

print_disk_usage() {
    df -h /data | awk 'NR==2 {print "Used: " $3 " / " $2 " (" $5 ")"}'
}

show_summary() {
    local end_time=$SECONDS
    local duration=$((end_time - start_time))
    echo -e "${BOLD}${GREEN}======================================${RESET}"
    echo -e "${BOLD}Summary${RESET}"
    echo -e "Time taken: $((duration / 60))m $((duration % 60))s"
    echo -e "Disk usage before: $disk_before"
    echo -e "Disk usage after : $(print_disk_usage)"
    echo -e "Log file: $LOG_FILE"
    echo -e "${BOLD}${GREEN}======================================${RESET}"
}

# Optional extras
optional_git_config() {
    read -p "Set Git username/email? (y/n): " yn
    if [[ "$yn" == "y" ]]; then
        read -p "Git username: " gitusername
        read -p "Git email: " gitemail
        git config --global user.name "$gitusername"
        git config --global user.email "$gitemail"
        echo -e "${GREEN}Git configured.${RESET}"
    fi
}

optional_storage() {
    read -p "Grant storage permission? (y/n): " yn
    if [[ "$yn" == "y" ]]; then
        termux-setup-storage
        echo -e "${GREEN}Storage permission granted.${RESET}"
    fi
}

optional_shell() {
    echo "Available shells: bash, fish, zsh"
    read -p "Change default shell? (leave empty to skip): " shell
    case "$shell" in
        bash|fish|zsh)
            chsh -s "$shell"
            echo -e "${GREEN}Default shell changed to $shell. Restart Termux.${RESET}"
            ;;
        *) echo "Skipping shell change." ;;
    esac
}

# ------------------- Mode selection -------------------

choose_mode() {
    echo -e "${BOLD}Select installation mode:${RESET}"
    echo "1) Minimal Setup (${#MINIMAL_PKGS[@]} packages)"
    echo "2) Developer Setup (${#DEVELOPER_PKGS[@]} packages)"
    echo "3) Hacker Setup (${#HACKER_PKGS[@]} packages)"
    echo "4) Custom Packages"
    echo "5) Exit"
    read -p "Select > " choice
    case $choice in
        1) selected_pkgs=("${MINIMAL_PKGS[@]}") ;;
        2) selected_pkgs=("${DEVELOPER_PKGS[@]}") ;;
        3) selected_pkgs=("${HACKER_PKGS[@]}") ;;
        4) custom_selection ;;
        5) echo "Exiting."; exit 0 ;;
        *) echo "Invalid choice, exiting."; exit 1 ;;
    esac
}

custom_selection() {
    echo -e "${CYAN}Enter package names separated by space (e.g., python nodejs):${RESET}"
    read -p "> " -a custom_pkgs
    selected_pkgs=("${custom_pkgs[@]}")
}

# ------------------- Main -------------------

# Parse command-line flags
selected_pkgs=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --minimal)   selected_pkgs=("${MINIMAL_PKGS[@]}") ;;
        --developer) selected_pkgs=("${DEVELOPER_PKGS[@]}") ;;
        --hacker)    selected_pkgs=("${HACKER_PKGS[@]}") ;;
        --custom)    custom_selection ;;
        *) echo "Unknown flag: $1"; exit 1 ;;
    esac
    shift
done

# If no flag, show menu
if [ ${#selected_pkgs[@]} -eq 0 ]; then
    show_logo
    choose_mode
fi

# Start
check_internet
update_termux

echo -e "${CYAN}Starting installation...${RESET}"
disk_before=$(print_disk_usage)
start_time=$SECONDS

# Install packages
install_packages "${selected_pkgs[@]}"

# Summary
show_summary

# Optional extras
optional_git_config
optional_storage
optional_shell

echo -e "${BOLD}${GREEN}Bootstrap complete!${RESET}"
exit 0
