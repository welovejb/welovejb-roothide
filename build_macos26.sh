#!/usr/bin/env bash
# Auto-build script for WeLoveJB (Dopamine-roothide 3.x)
# Target environment: macOS 26 Tahoe + Xcode 26.6
#
# Usage:
#   chmod +x build_macos26.sh
#   ./build_macos26.sh                 # Full setup + nightly build
#   ./build_macos26.sh --skip-deps     # Skip brew/procursus/theos/trustcache setup
#   ./build_macos26.sh --clean         # Run `gmake clean` before building
#   ./build_macos26.sh --no-nightly    # Build with NIGHTLY=0
#   ./build_macos26.sh --output-dir ~/Desktop

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

SKIP_DEPS=0
CLEAN_FIRST=0
NIGHTLY_FLAG=1
OUTPUT_DIR="$SCRIPT_DIR/Application"
LOG_FILE="$SCRIPT_DIR/build-macos.log"
EXPECTED_XCODE="26.6"
THEOS_DIR="${THEOS:-$SCRIPT_DIR/theos}"
IOS_SDK_VERSION="16.5"

while [ $# -gt 0 ]; do
  case "$1" in
    --skip-deps)
      SKIP_DEPS=1
      ;;
    --clean)
      CLEAN_FIRST=1
      ;;
    --no-nightly)
      NIGHTLY_FLAG=0
      ;;
    --output-dir)
      shift
      if [ $# -eq 0 ]; then
        echo "ERROR: --output-dir requires a path" >&2
        exit 1
      fi
      OUTPUT_DIR="$1"
      ;;
    -h|--help)
      sed -n '2,12p' "$0"
      exit 0
      ;;
    *)
      echo "ERROR: Unknown option: $1" >&2
      echo "Run ./build_macos26.sh --help for usage." >&2
      exit 1
      ;;
  esac
  shift
done

step() {
  printf '\n========== %s ==========\n' "$1"
}

show_last_error() {
  if [ -f "$LOG_FILE" ]; then
    local last
    last="$(grep -n -E " error:|Undefined symbols for architecture|^ld:|fatal error:" "$LOG_FILE" | tail -n 1 | cut -d: -f1 || true)"
    if [ -n "$last" ]; then
      local start=$((last - 35))
      [ "$start" -lt 1 ] && start=1
      printf '\n---------- Last build error (%s lines %d-%d) ----------\n' "$LOG_FILE" "$start" "$((last + 15))"
      sed -n "${start},$((last + 15))p" "$LOG_FILE"
      printf '--------------------------------------------------------\n'
    else
      printf '\n---------- Tail of %s ----------\n' "$LOG_FILE"
      tail -n 60 "$LOG_FILE"
      printf '--------------------------------\n'
    fi
  fi
}

TEMP_PATHS=()
cleanup_temps() {
  local p
  for p in ${TEMP_PATHS[@]+"${TEMP_PATHS[@]}"}; do
    if [ -n "$p" ] && [ -e "$p" ]; then
      rm -rf "$p"
    fi
  done
}

on_error() {
  local exit_code=$?
  printf '\nERROR: Build failed (exit %d). Full log: %s\n' "$exit_code" "$LOG_FILE" >&2
  show_last_error >&2
  exit "$exit_code"
}
trap on_error ERR
trap cleanup_temps EXIT

step "1/8 Checking macOS and Xcode ${EXPECTED_XCODE}"
if [ "$(uname -s)" != "Darwin" ]; then
  echo "ERROR: This script must run on macOS." >&2
  exit 1
fi

HOST_ARCH="$(uname -m)"
echo "macOS: $(sw_vers -productName) $(sw_vers -productVersion) ($(sw_vers -buildVersion)) [${HOST_ARCH}]"

# Auto-locate Xcode 26.6 if installed side-by-side and not currently selected.
if [ -z "${DEVELOPER_DIR:-}" ]; then
  CURRENT_XCODE_VER="$(xcodebuild -version 2>/dev/null | awk '/^Xcode / {print $2}' || true)"
  if [ "$CURRENT_XCODE_VER" != "$EXPECTED_XCODE" ]; then
    for candidate in \
      "/Applications/Xcode-${EXPECTED_XCODE}.app" \
      "/Applications/Xcode_${EXPECTED_XCODE}.app" \
      "/Applications/Xcode ${EXPECTED_XCODE}.app" \
      /Applications/Xcode*.app; do
      if [ -d "$candidate/Contents/Developer" ]; then
        cand_ver="$(DEVELOPER_DIR="$candidate/Contents/Developer" xcodebuild -version 2>/dev/null | awk '/^Xcode / {print $2}' || true)"
        if [ "$cand_ver" = "$EXPECTED_XCODE" ]; then
          export DEVELOPER_DIR="$candidate/Contents/Developer"
          echo "Selected Xcode ${EXPECTED_XCODE} at $DEVELOPER_DIR"
          break
        fi
      fi
    done
  fi
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "ERROR: xcodebuild not found. Install Xcode ${EXPECTED_XCODE} first." >&2
  exit 1
fi

XCODE_VERSION="$(xcodebuild -version | awk '/^Xcode / {print $2}')"
xcodebuild -version
echo "iPhoneOS SDK: $(xcrun --sdk iphoneos --show-sdk-version) ($(xcrun --sdk iphoneos --show-sdk-path))"
clang --version | head -n 1

if [ "$XCODE_VERSION" != "$EXPECTED_XCODE" ]; then
  echo "WARNING: Detected Xcode ${XCODE_VERSION} (expected ${EXPECTED_XCODE}). Continuing..."
fi

if ! xcodebuild -license check >/dev/null 2>&1; then
  echo "Accepting Xcode license (sudo required)..."
  sudo xcodebuild -license accept
fi

step "2/8 Setting up Homebrew"
if ! command -v brew >/dev/null 2>&1; then
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  else
    echo "ERROR: Homebrew is not installed. Install it from https://brew.sh and re-run." >&2
    exit 1
  fi
fi

BREW_PREFIX="$(brew --prefix)"
export PATH="${BREW_PREFIX}/bin:${BREW_PREFIX}/sbin:$PATH"

if [ "$SKIP_DEPS" -eq 0 ]; then
  brew update
  for pkg in make gnu-sed coreutils findutils openssl libarchive zstd xz; do
    if brew list --formula "$pkg" >/dev/null 2>&1; then
      echo "Homebrew package already installed: $pkg"
    else
      brew install "$pkg"
    fi
  done
fi

for pkg in make gnu-sed coreutils findutils; do
  if prefix="$(brew --prefix "$pkg" 2>/dev/null)" && [ -d "$prefix/libexec/gnubin" ]; then
    export PATH="$prefix/libexec/gnubin:$PATH"
  fi
done
export CPATH="${CPATH:+$CPATH:}/opt/procursus/include"
export LIBRARY_PATH="${LIBRARY_PATH:+$LIBRARY_PATH:}/opt/procursus/lib"

step "3/8 Setting up Procursus (ldid, dpkg-deb, GNU tools)"
if [ "$SKIP_DEPS" -eq 0 ] && [ ! -e /opt/procursus/.procursus_strapped ]; then
  case "$HOST_ARCH" in
    arm64)
      BOOTSTRAP_URL="https://apt.procurs.us/bootstraps/big_sur/bootstrap-darwin-arm64.tar.zst"
      ;;
    x86_64)
      BOOTSTRAP_URL="https://apt.procurs.us/bootstraps/big_sur/bootstrap-darwin-amd64.tar.zst"
      ;;
    *)
      echo "ERROR: Unsupported macOS architecture: $HOST_ARCH" >&2
      exit 1
      ;;
  esac

  TMP_DIR="$(mktemp -d)"
  TEMP_PATHS+=("$TMP_DIR")
  curl -fL "$BOOTSTRAP_URL" -o "$TMP_DIR/procursus-bootstrap.tar.zst"
  zstd -d "$TMP_DIR/procursus-bootstrap.tar.zst" -o "$TMP_DIR/procursus-bootstrap.tar"
  sudo tar -xpkf "$TMP_DIR/procursus-bootstrap.tar" -C /
  rm -rf "$TMP_DIR"
fi

export PATH="/opt/procursus/games:/opt/procursus/sbin:/opt/procursus/bin:/opt/procursus/local/sbin:/opt/procursus/local/bin:$PATH"

if [ "$SKIP_DEPS" -eq 0 ]; then
  if [ ! -x /opt/procursus/bin/apt-get ]; then
    echo "ERROR: /opt/procursus/bin/apt-get not found after Procursus setup." >&2
    exit 1
  fi

  if ! id _apt >/dev/null 2>&1; then
    APT_UID="$(dscl . -list /Users UniqueID | awk '{print $2}' | sort -ugr | awk '$1 < 499 {print $1 + 1; exit}')"
    if [ -z "$APT_UID" ]; then
      echo "ERROR: Could not allocate a UID for the Procursus _apt user." >&2
      exit 1
    fi
    sudo dscl . -create /Users/_apt UserShell /usr/bin/false
    sudo dscl . -create /Users/_apt NFSHomeDirectory /var/empty
    sudo dscl . -create /Users/_apt PrimaryGroupID -1
    sudo dscl . -create /Users/_apt UniqueID "$APT_UID"
    sudo dscl . -create /Users/_apt RealName "APT Sandbox User"
  fi

  printf 'Types: deb\nURIs: https://apt.procurs.us\nSuites: big_sur\nComponents: main\n' \
    | sudo tee /opt/procursus/etc/apt/sources.list.d/procursus.sources >/dev/null

  sudo env DEBIAN_FRONTEND=noninteractive /opt/procursus/bin/apt-get -y update
  sudo env DEBIAN_FRONTEND=noninteractive /opt/procursus/bin/apt-get -y --allow-downgrades \
    -o Dpkg::Options::="--force-confdef" \
    -o Dpkg::Options::="--force-confnew" dist-upgrade
  sudo env DEBIAN_FRONTEND=noninteractive /opt/procursus/bin/apt-get install -y \
    ldid findutils sed coreutils make dpkg
fi

step "4/8 Checking out pinned build dependencies"
checkout_dep() {
  local url="$1"
  local ref="$2"
  local dir="$3"

  if [ -d "$dir/.git" ]; then
    local cur_ref
    cur_ref="$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)"
    if [ "$cur_ref" != "$ref" ]; then
      echo "Updating $dir -> $ref"
      git -C "$dir" fetch --depth=1 origin "$ref" || git -C "$dir" fetch origin
      git -C "$dir" checkout --detach "$ref"
    else
      echo "Dependency OK: $dir ($ref)"
    fi
    git -C "$dir" submodule update --init --recursive
    return
  fi

  if [ -d "$dir" ] && [ -n "$(ls -A "$dir" 2>/dev/null || true)" ]; then
    echo "Dependency directory already populated (skipping clone): $dir"
    return
  fi

  rm -rf "$dir"
  mkdir -p "$(dirname "$dir")"
  git clone --no-checkout "$url" "$dir"
  git -C "$dir" checkout --detach "$ref"
  git -C "$dir" submodule update --init --recursive
}

checkout_dep https://github.com/opa334/ChOma.git 7dccded6bc17081c08f5f5cdbd7a4b051543a825 BaseBin/ChOma
checkout_dep https://github.com/opa334/XPF.git 9e12b8faa7444f6fe7f699aec6b6c96d151455d3 BaseBin/XPF
checkout_dep https://github.com/opa334/opainject.git 0068566501f3ddd04830f1ef0f1b74a8d1512281 BaseBin/opainject
checkout_dep https://github.com/opa334/litehook.git 4f062946a964575694878130acecb7c990baba38 BaseBin/_external/modules/litehook

if [ ! -f "Rootless/Resources/bootstrap_1800.tar.zst" ] || [ ! -f "Rootless/Resources/bootstrap_1900.tar.zst" ]; then
  echo "Downloading Rootless Procursus bootstraps (1800/1900)..."
  (cd Rootless/Resources && bash download_bootstraps.sh)
fi

step "5/8 Setting up roothide THEOS and iPhoneOS ${IOS_SDK_VERSION} SDK"
export BASEDIR="$SCRIPT_DIR"
export THEOS="$THEOS_DIR"

if [ "$SKIP_DEPS" -eq 0 ]; then
  if [ ! -f "$THEOS/makefiles/common.mk" ]; then
    mkdir -p "$THEOS"
    TMP_THEOS="$(mktemp)"
    TEMP_PATHS+=("$TMP_THEOS")
    curl -fsSL https://raw.githubusercontent.com/roothide/theos/master/bin/install-theos -o "$TMP_THEOS"
    gsed -E '/^\s*get_theos\s*$/,+1 s/^(\s*)(get_sdks)\s*$/\1mkdir -p ${THEOS}\/sdks\n\1touch ${THEOS}\/sdks\/sdk\n\1\2/g' -i "$TMP_THEOS"
    bash "$TMP_THEOS"
    rm -f "$TMP_THEOS"
  else
    echo "THEOS already installed at $THEOS"
  fi

  if [ ! -d "$THEOS/sdks/iPhoneOS${IOS_SDK_VERSION}.sdk" ]; then
    mkdir -p "$THEOS/sdks"
    SDK_TAR_XZ="$THEOS/sdks/iPhoneOS${IOS_SDK_VERSION}.sdk.tar.xz"
    curl -fL "https://github.com/theos/sdks/releases/latest/download/iPhoneOS${IOS_SDK_VERSION}.sdk.tar.xz" \
      -o "$SDK_TAR_XZ"
    xz -d -f "$SDK_TAR_XZ"
    tar -xf "$THEOS/sdks/iPhoneOS${IOS_SDK_VERSION}.sdk.tar" -C "$THEOS/sdks"
    rm -f "$THEOS/sdks/iPhoneOS${IOS_SDK_VERSION}.sdk.tar"
  else
    echo "SDK already installed: $THEOS/sdks/iPhoneOS${IOS_SDK_VERSION}.sdk"
  fi
fi

step "6/8 Setting up trustcache"
if [ "$SKIP_DEPS" -eq 0 ] && ! command -v trustcache >/dev/null 2>&1; then
  TMP_TC="$(mktemp -d)"
  TEMP_PATHS+=("$TMP_TC")
  git clone --depth=1 https://github.com/CRKatri/trustcache "$TMP_TC/trustcache"
  (
    cd "$TMP_TC/trustcache"
    OPENSSL_PREFIX="$(brew --prefix openssl)"
    CFLAGS="${CFLAGS:-} -I${OPENSSL_PREFIX}/include -arch ${HOST_ARCH}" \
    LDFLAGS="${LDFLAGS:-} -L${OPENSSL_PREFIX}/lib -arch ${HOST_ARCH}" \
    gmake -j"$(sysctl -n hw.logicalcpu)" OPENSSL=1
    sudo mkdir -p /opt/procursus/bin
    sudo cp trustcache /opt/procursus/bin/trustcache
  )
  rm -rf "$TMP_TC"
else
  echo "trustcache OK: $(command -v trustcache || echo 'missing')"
fi

step "7/8 Verifying build tools and building WeLoveJB"
for tool in gmake gsed ldid dpkg-deb trustcache xcrun xcodebuild swift zip plutil lipo; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "ERROR: Required tool not found in PATH: $tool" >&2
    exit 1
  fi
done

chmod +x "$SCRIPT_DIR/BaseBin/tar"
if [ -f "$SCRIPT_DIR/Application/Dopamine/Exploits/palera1n/exploit_server/layout/DEBIAN/postinst" ]; then
  chmod +x "$SCRIPT_DIR/Application/Dopamine/Exploits/palera1n/exploit_server/layout/DEBIAN/postinst"
fi

if [ "$CLEAN_FIRST" -eq 1 ]; then
  echo "Cleaning previous build artifacts..."
  gmake clean
fi

rm -f "$LOG_FILE"
NCPU="$(sysctl -n hw.logicalcpu)"
echo "Running: gmake -j${NCPU} NIGHTLY=${NIGHTLY_FLAG}"
gmake -j"$NCPU" NIGHTLY="$NIGHTLY_FLAG" 2>&1 | tee "$LOG_FILE"

APP_VERSION="$(cat ./BaseBin/_external/basebin/.version)-$(cat ./BaseBin/_external/basebin/.version-roothide)"
SHASH="$(git rev-parse --short HEAD 2>/dev/null || echo 'nogit')"
COMMIT_DATE="$(TZ=UTC git show -s --date=format-local:'%Y.%m.%d-%Z-%H.%M.%S' --format='%cd' HEAD 2>/dev/null || TZ=UTC date +'%Y.%m.%d-UTC-%H.%M.%S')"
VERSION="(${APP_VERSION}-${SHASH})-${COMMIT_DATE}"

IPA_SOURCE="./Application/Dopamine-roothide-${APP_VERSION}.ipa"
TIPA_SOURCE="./Application/Dopamine-roothide-${APP_VERSION}.tipa"
if [ ! -f "$IPA_SOURCE" ] || [ ! -f "$TIPA_SOURCE" ]; then
  echo "ERROR: Expected outputs not found: $IPA_SOURCE / $TIPA_SOURCE" >&2
  exit 1
fi

mkdir -p "$OUTPUT_DIR"
IPA_DEST="$OUTPUT_DIR/WeLoveJB-${VERSION}.ipa"
TIPA_DEST="$OUTPUT_DIR/WeLoveJB-${VERSION}.tipa"
mv -f "$IPA_SOURCE" "$IPA_DEST"
mv -f "$TIPA_SOURCE" "$TIPA_DEST"

step "8/8 Verifying built binaries and artifacts"
APP_BIN="$SCRIPT_DIR/Application/build/Build/Products/Debug-iphoneos/Dopamine.app/Dopamine"
if [ ! -f "$APP_BIN" ]; then
  echo "ERROR: Built app binary not found: $APP_BIN" >&2
  exit 1
fi

APP_ARCHS="$(lipo -archs "$APP_BIN")"
echo "Dopamine.app/Dopamine architectures: $APP_ARCHS"
case " $APP_ARCHS " in
  *" arm64 "*) ;;
  *)
    echo "ERROR: Dopamine binary is missing arm64 (found: $APP_ARCHS)" >&2
    exit 1
    ;;
esac

NESTED_DYLIBS="$(find "$SCRIPT_DIR/Application/build/Build/Products/Debug-iphoneos/Dopamine.app/Frameworks" -path '*/*.framework/Frameworks/*.dylib' -print)"
if [ -n "$NESTED_DYLIBS" ]; then
  echo "ERROR: Unexpected nested dylib(s) inside framework bundle:" >&2
  echo "$NESTED_DYLIBS" >&2
  exit 1
fi

for lib in libjailbreak.dylib libroothider.dylib libchoma.dylib libxpf.dylib; do
  LIB_PATH="$SCRIPT_DIR/BaseBin/.build/$lib"
  if [ ! -f "$LIB_PATH" ]; then
    echo "ERROR: Expected library not found: $LIB_PATH" >&2
    exit 1
  fi
  LIB_ARCHS="$(lipo -archs "$LIB_PATH")"
  echo "$lib architectures: $LIB_ARCHS"
  for arch in arm64 arm64e; do
    case " $LIB_ARCHS " in
      *" $arch "*) ;;
      *)
        echo "ERROR: $lib is missing $arch (found: $LIB_ARCHS)" >&2
        exit 1
        ;;
    esac
  done
done

echo ""
echo "BUILD SUCCEEDED!"
echo "Version: $VERSION"
ls -lh "$IPA_DEST" "$TIPA_DEST"
shasum -a 256 "$IPA_DEST" "$TIPA_DEST"
echo "Log saved to: $LOG_FILE"
