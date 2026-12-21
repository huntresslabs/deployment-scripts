#!/bin/bash -p
# Copyright 2025 Huntress Labs, Inc. All rights reserved.
#
# Unauthorized copying of this file, via any medium is strictly prohibited
# without the express written consent of Huntress Labs, Inc.

set -euo pipefail

# fixed PATH
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH

unset BASH_ENV ENV

# private files by default
umask 077

declare ACCOUNT_KEY=
declare ORG_KEY=
declare TAGS=
declare API_URL=
declare EETEE_URL=
declare INTERACTIVE=1
declare -a ARGS
declare PORTAL_URL="https://huntress.io"
declare PACKAGE_FILE=
declare ARCH=
declare SCRIPT_VERSION=0.0.1
declare CURL_INSTALLED=
declare WGET_INSTALLED=
declare key=

# set by make_staging_dir at runtime
declare STAGING_DIR=
declare HUNTRESS_PKG=

# services
readonly huntress_agent_service=huntress-agent
readonly huntress_updater_service=huntress-updater
readonly huntress_agent="/usr/share/huntress/${huntress_agent_service}"
readonly huntress_updater="/usr/share/huntress/${huntress_updater_service}"

ARGS=()

logo() {
  cat <<EOF
⠀⠀⠀⠀⠀⠀⠀⠀⠀⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⢸⣇⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠸⣿⣧⣀⠀⢀⣀⣀⣀⣀⣀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⢳⣶⣦⣄⠹⣿⣿⣷⣤⡈⠉⢉⠉⠙⠻⢶⣤⡀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠻⣿⣿⣷⣾⣿⣿⣿⣿⣦⠀⢷⡄⢰⡄⠈⠻⣷⡄⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⢀⣀⣀⣈⣙⠛⠿⠿⣿⣿⣿⣿⡇⢸⣿⣾⣿⣄⣦⠈⢻⣆⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠙⠿⣿⣿⣿⣿⣶⣾⣿⣿⣿⡇⣸⣿⣿⣿⣿⣿⣇⠀⢿⡆⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠚⣀⣠⣤⣭⣭⣭⣭⣿⣿⣿⣷⣿⣿⠉⠳⢦⣤⣤⡄⢸⣧⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠚⠛⠛⠛⠛⢋⣉⣥⢾⣿⣿⠸⣿⣿⡀⢢⣤⣤⠀⡇⠘⣿⡄⠀⠀⠀
⠀⠀⠀⠀⠀⢸⣧⠀⡴⠿⠛⣋⣴⠞⣿⡿⠀⢻⣿⣧⠈⢿⣿⡀⠣⠀⠟⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⢻⣆⠀⠰⠟⠋⣡⣾⠟⢁⣦⡀⠻⣿⡗⢀⣿⣷⠄⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠹⣷⣄⠀⠈⠉⣀⣴⣿⣿⣿⣷⣾⠀⣾⣿⠷⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠈⠛⢷⣦⣄⣀⠀⠉⠛⢿⣿⣿⡄⢹⡟⠁⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠉⠙⠛⠛⠓⠂⠉⢿⣷⠀⠃⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⡆⠀⢰⠀⡆⠀⡆⠀⣦⠀⡆ ⢲⠂⢰⠒⠒⡄⠋⡖⠒ ⢠⡒⠢⠀⣔⠒⠄
⠀⠀⡏⠉⢹⠀⢇⣀⠇⠀⡇⠱⡇⠀⢸⠀⢸⠉⠹⡀ ⣏⣉ ⠠⣈⡱⠀⢄⣉⠆
EOF
}

usage() {
  logo
  echo
  cat <<EOF
Usage: $0 [options...] --account_key <account_key> --organization_key <organization_key>

-a, --account_key      <account_key>      The account key to use for this agent install
-o, --organization_key <organization_key> The org key to use for this agent install
-t, --tags             <tags>             A comma-separated list of agent tags
    --batch_only                          Do not prompt the user for missing info
-h, --help                                Print this message
EOF
}

log_info() {
  local ts
  ts=$(date -u +"%Y-%m-%dT%H:%M:%S")
  echo "$ts $*"
}

# not for use inside $()
die() {
  log_info "[x] $*"
  exit 1
}

# remove staged package on exit
cleanup() {
  if [ -d "$STAGING_DIR" ]; then
    rm -rf "$STAGING_DIR"
  fi
}

# private staging dir
make_staging_dir() {
  STAGING_DIR=$(mktemp -d /tmp/huntress-install.XXXXXXXXXX) ||
    die "Failed to create a staging directory for the package"
  HUNTRESS_PKG="${STAGING_DIR}/HuntressAgentPackage"
}

# get user configuration
get_user_creds() {
  # ask the user for the account key if not passed in and we are
  # "interactive" (see --batch_only)
  if [[ -z $ACCOUNT_KEY && $INTERACTIVE -eq 1 ]]; then
    echo -n "Account Key: "
    read -r ACCOUNT_KEY
  fi

  # ask the user for the organization key if not passed in and we are
  # "interactive" (see --batch_only)
  if [[ -z $ORG_KEY && $INTERACTIVE -eq 1 ]]; then
    echo -n "Organization Key: "
    read -r ORG_KEY
  fi

  # account key and organization key are required
  if [[ -z $ACCOUNT_KEY || -z $ORG_KEY ]]; then
    echo "Error: --account_key and --organization_key are both required" >&2
    echo >&2
    usage >&2
    exit 1
  fi
}

# download latest Huntress package from S3
download_latest() {
  local status_code="0"
  local rc=0

  # `|| rc=$?` keeps set -e from exiting before the status check below
  # If neither wget or curl exists on the system, then we fail at the previous validation step
  if [ "$CURL_INSTALLED" = true ]; then
    status_code=$(curl -f -L -o "${HUNTRESS_PKG}" -w "%{http_code}" \
      "${PORTAL_URL}/download/linux/${ACCOUNT_KEY}?arch=${ARCH}") || rc=$?
  else
    # last HTTP status line from -S headers (end of any redirect chain)
    status_code=$(wget -S -O "${HUNTRESS_PKG}" "${PORTAL_URL}/download/linux/${ACCOUNT_KEY}?arch=${ARCH}" 2>&1 |
      awk '/^[[:space:]]*HTTP\//{ code = $2 } END { print code }') || rc=$?
  fi

  if [ "$rc" -ne 0 ]; then
    case "$status_code" in
    400) die "Account Key not valid." ;;
    404) die "File not found on S3." ;;
    409) die "Linux EDR support has not been enabled for this account." ;;
    # no HTTP response: "" from wget, 000 from curl
    "" | 000) die "Download failed: no HTTP response (exit code ${rc}). Check network connectivity and --portal_url." ;;
    *) die "Download failed with status ${status_code}" ;;
    esac
  fi

  if ! [ -s "$HUNTRESS_PKG" ]; then
    die "File download failed."
  fi
}

# determine arch type
get_host_info() {
  local arch

  arch="$(uname -m)"
  case "${arch}" in
  x86_64)
    ARCH="amd64"
    ;;
  aarch64)
    ARCH="arm64"
    ;;
  *) die "unknown arch: ${arch}" ;;
  esac
}

# check if package file was provided
validate_package() {
  if [ -n "$PACKAGE_FILE" ]; then
    log_info "[+] Validating package"
    if [ -f "$PACKAGE_FILE" ]; then
      cp -f "$PACKAGE_FILE" "$HUNTRESS_PKG"
    else
      die "$PACKAGE_FILE was not found"
    fi
  else
    log_info "[+] Downloading latest package"
    download_latest
  fi
}

# confirm a URL is reachable, or die
# call after validate_requirements
test_url() {
  local exit_code=0

  # use curl if installed
  if [ "$CURL_INSTALLED" = true ]; then
    if curl -s -o /dev/null "$1"; then
      return 0 # success
    fi
  elif [ "$WGET_INSTALLED" = true ]; then
    wget --spider --quiet "$1" || exit_code=$?

    # return code 8 connection succeeded, but the server returned a non-200 status
    if [ "$exit_code" -eq 0 ] || [ "$exit_code" -eq 8 ]; then
      return 0 # success
    fi
  fi

  die "CONNECTION FAILURE: Unable to reach $1"
}

# Check minimum requirements
validate_requirements() {
  log_info "[+] Validating requirements"

  # Systemd
  if [ "$(ps -p 1 -o comm=)" != "systemd" ]; then
    die "REQUIREMENT FAILURE: Systemd is required for the Huntress Agent"
  fi

  # Curl or wget
  CURL_INSTALLED=false
  WGET_INSTALLED=false
  if command -v curl >/dev/null 2>&1; then
    CURL_INSTALLED=true
  fi
  if command -v wget >/dev/null 2>&1; then
    WGET_INSTALLED=true
  fi
  if [ "$CURL_INSTALLED" = false ] && [ "$WGET_INSTALLED" = false ]; then
    die "REQUIREMENT FAILURE: curl or wget needs to be installed"
  fi

  # tar
  if ! command -v tar >/dev/null 2>&1; then
    die "REQUIREMENT FAILURE: tar needs to be installed"
  fi

  # timeout (coreutils)
  if ! command -v timeout >/dev/null 2>&1; then
    die "REQUIREMENT FAILURE: timeout (coreutils) needs to be installed"
  fi

  test_url "https://huntress.io"
  test_url "https://s3.amazonaws.com"
  test_url "https://huntresscdn.com"
  test_url "https://bugsnag.com"
}

# Install
install_pkg() {
  log_info "[+] Unpacking installer"
  tar -zxf "${HUNTRESS_PKG}" -C / || die "Failed to unpack tar"

  # configure the agent
  $huntress_agent configure \
    -account-key "${ACCOUNT_KEY}" \
    -organization-key "${ORG_KEY}" \
    -tags "${TAGS}" \
    -api-url "${API_URL}" \
    -eetee-url "${EETEE_URL}" || die "Configuration Failed"
  log_info "[+] Configured agent with given settings"

  # register the agent
  log_info "[+] Registering Huntress Agent"
  timeout 300 $huntress_agent register || die "Failed to register agent"

  # install the services
  log_info "[+] Installing Huntress Services"
  $huntress_agent install || die "Failed installing huntress-agent service"
  $huntress_updater install || die "Failed installing huntress-updater service"

  # start the services
  log_info "[+] Starting Huntress Services"
  $huntress_agent start || die "Failed to start huntress-agent service"
  $huntress_updater start || die "Failed to start huntress-updater service"

  # trigger an update check
  log_info "[+] Checking for updates"
  $huntress_agent update
}

if [ $# -eq 0 ]; then
  usage
  exit 1
fi

while [[ $# -gt 0 ]]; do
  key="$1"

  case $key in
  # multi-word flags accept _ and - spellings; _ is the documented form
  -a | --account_key | --account-key)
    ACCOUNT_KEY="$2"
    shift
    shift
    ;;
  --batch_only | --batch-only)
    INTERACTIVE=0
    shift
    ;;
  -o | --organization_key | --organization-key)
    ORG_KEY="$2"
    shift
    shift
    ;;
  -t | --tags)
    TAGS="$2"
    shift
    shift
    ;;
  -h | --help)
    usage
    exit
    ;;
  # these are more or less hidden options. Only used for debugging
  -f | --package_file | --package-file)
    PACKAGE_FILE="$2"
    shift
    shift
    ;;
  -p | --portal_url | --portal-url)
    PORTAL_URL="$2"
    shift
    shift
    ;;
  -u | --api_url | --api-url)
    API_URL="$2"
    shift
    shift
    ;;
  --eetee_url | --eetee-url)
    EETEE_URL="$2"
    shift
    shift
    ;;
  *)
    ARGS+=("$1")
    shift
    ;;
  esac
done

set -- "${ARGS[@]}"

log_info " ---- Installing Huntress EDR for Linux | script version: ${SCRIPT_VERSION} ---- "

# signals exit normally so cleanup always runs. exit codes:
#   0    success
#   1    install failure
#   129  HUP  — terminal/SSH disconnect
#   130  INT  — Ctrl+C
#   143  TERM — killed
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

get_host_info
validate_requirements
make_staging_dir
# must precede validate_package
get_user_creds
validate_package
install_pkg
log_info " ---- Finished Installing Huntress EDR for Linux | script version: ${SCRIPT_VERSION} ---- "
