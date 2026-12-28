#!/usr/bin/env bash
set -euo pipefail

# Build, test, screenshot, archive, and optionally upload Penny AI iOS to TestFlight.
#
# Always invoke through the lease-aware Daytona Mac wrapper:
#   agy-daytona-mac --wrap-env PENNY_MAC_SANDBOX -- apps/ios/scripts/daytona-testflight.sh verify
#   agy-daytona-mac --wrap-env PENNY_MAC_SANDBOX -- apps/ios/scripts/daytona-testflight.sh e2e
#   agy-daytona-mac --wrap-env PENNY_MAC_SANDBOX -- apps/ios/scripts/daytona-testflight.sh upload
#   agy-daytona-mac --wrap-env PENNY_MAC_SANDBOX -- apps/ios/scripts/daytona-testflight.sh test-and-upload

MODE="${1:-verify}"
SBX="${PENNY_MAC_SANDBOX:?Must run via: agy-daytona-mac --wrap-env PENNY_MAC_SANDBOX -- $0 [verify|e2e|upload|test-and-upload]}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ASC_KEY_ID="${ASC_KEY_ID:-}"
ASC_ISSUER_ID="${ASC_ISSUER_ID:-}"
ASC_KEY_FILE="${ASC_KEY_FILE:-$HOME/.appstoreconnect/private_keys/AuthKey_${ASC_KEY_ID}.p8}"

OUT_SHOTS="${PENNY_SIM_SHOTS_DIR:-$ROOT_DIR/.sim-shots}"
OUT_VIDEO="${PENNY_E2E_VIDEO_PATH:-$OUT_SHOTS/penny_e2e_walkthrough.mp4}"
mkdir -p "$OUT_SHOTS" "$(dirname "$OUT_VIDEO")"

if [[ "$MODE" == "upload" || "$MODE" == "test-and-upload" ]]; then
  if [[ -z "$ASC_KEY_ID" || -z "$ASC_ISSUER_ID" ]]; then
    echo "ERROR: Set ASC_KEY_ID and ASC_ISSUER_ID before uploading." >&2
    exit 2
  fi
  if [[ ! -f "$ASC_KEY_FILE" ]]; then
    echo "ERROR: Missing App Store Connect private key at $ASC_KEY_FILE" >&2
    exit 2
  fi
fi

echo "[penny-mac] Exclusively leased Daytona M4 Mac: $SBX"

TMP_TAR="$(mktemp /tmp/penny-ios-XXXXXX)"
TMP_SHOTS_TAR="$(mktemp /tmp/penny-shots-XXXXXX)"
trap 'rm -f "$TMP_TAR" "$TMP_SHOTS_TAR"' EXIT

tar -czf "$TMP_TAR" -C "$ROOT_DIR" .
daytona sandbox cp "$TMP_TAR" "$SBX:/tmp/penny-ios.tgz" -y

if [[ "$MODE" == "upload" || "$MODE" == "test-and-upload" ]]; then
  daytona sandbox cp "$ASC_KEY_FILE" "$SBX:/tmp/AuthKey_${ASC_KEY_ID}.p8" -y
fi

set +e
daytona sandbox exec --timeout 15m "$SBX" -- env \
  PENNY_MODE="$MODE" \
  PENNY_ASC_KEY_ID="$ASC_KEY_ID" \
  PENNY_ASC_ISSUER_ID="$ASC_ISSUER_ID" \
  bash -lc '
  set -euo pipefail
  export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
  if [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
  fi
  echo "[penny-mac] Host: $(hostname) · $(xcodebuild -version | tr "\n" " ")"

  WORK="$HOME/penny-ios-build"
  rm -rf "$WORK" && mkdir -p "$WORK"
  tar -xzf /tmp/penny-ios.tgz -C "$WORK"
  cd "$WORK"

  if ! command -v xcodegen >/dev/null 2>&1; then
    echo "[penny-mac] Installing xcodegen via Homebrew..."
    brew install xcodegen
  fi

  xcodegen generate

  if [[ "$PENNY_MODE" == "test-and-upload" ]]; then
    SIM_UDID="$(xcrun simctl list devices available -j | python3 -c "
import json, sys
d = json.load(sys.stdin)
cands = []
for rt, devs in d.get(\"devices\", {}).items():
    if \"iOS\" not in rt: continue
    for dev in devs:
        if dev.get(\"isAvailable\") and \"iPhone\" in dev.get(\"name\", \"\"):
            cands.append((dev.get(\"state\") == \"Booted\", rt, dev[\"name\"], dev[\"udid\"]))
cands.sort(key=lambda x: (x[0], x[1]))
pref = [c for c in cands if c[0]] or [c for c in cands if \"iPhone 17\" in c[2] or \"iPhone 16\" in c[2]] or cands
print(pref[-1][3])
")"
    echo "[penny-mac] Running 8 unit tests + UI test compile check on Simulator $SIM_UDID..."
    set +e
    xcodebuild test \
      -project Penny.xcodeproj \
      -scheme Penny \
      -only-testing:PennyTests \
      -destination "id=$SIM_UDID" \
      -derivedDataPath "$WORK/DerivedData" \
      CODE_SIGN_IDENTITY="-" \
      CODE_SIGNING_REQUIRED=NO \
      DEVELOPMENT_TEAM="" \
      > /tmp/penny-test.log 2>&1
    TEST_RC=$?
    set -e
    grep -E "error:|TEST SUCCEEDED|TEST FAILED|Executed [0-9]+ test|Test Case .* (passed|failed)" /tmp/penny-test.log | sort -u | head -n 50 || true
    if [[ "$TEST_RC" -ne 0 ]]; then
      echo "[penny-mac] UNIT TEST FAILED (exit $TEST_RC). Tail:"
      tail -n 60 /tmp/penny-test.log
      exit "$TEST_RC"
    fi

    echo "[penny-mac] Verifying PennyUITests compiles cleanly..."
    xcodebuild build-for-testing \
      -project Penny.xcodeproj \
      -scheme Penny \
      -only-testing:PennyUITests \
      -destination "id=$SIM_UDID" \
      -derivedDataPath "$WORK/DerivedData" \
      CODE_SIGN_IDENTITY="-" \
      CODE_SIGNING_REQUIRED=NO \
      DEVELOPMENT_TEAM="" \
      > /tmp/penny-ui-compile.log 2>&1 || { tail -n 60 /tmp/penny-ui-compile.log; exit 1; }
    echo "[penny-mac] PennyUITests compiled cleanly! Proceeding to signed TestFlight upload..."
    PENNY_MODE="upload"
  fi

  # Fast-path: signed Release Archive + TestFlight upload (skip simulator screenshots)
  if [[ "$PENNY_MODE" == "upload" ]]; then
    mkdir -p "$HOME/.appstoreconnect/private_keys"
    chmod 700 "$HOME/.appstoreconnect" "$HOME/.appstoreconnect/private_keys"
    KEY_DST="$HOME/.appstoreconnect/private_keys/AuthKey_${PENNY_ASC_KEY_ID}.p8"
    mv "/tmp/AuthKey_${PENNY_ASC_KEY_ID}.p8" "$KEY_DST"
    chmod 600 "$KEY_DST"
    trap "rm -f \"$KEY_DST\" /tmp/AuthKey_*.p8" EXIT
    export API_PRIVATE_KEYS_DIR="$HOME/.appstoreconnect/private_keys"

    echo "[penny-mac] Archiving Penny AI (Release, Cloud Signing, your Apple Team)..."
    set +e
    xcodebuild archive \
      -project Penny.xcodeproj \
      -scheme Penny \
      -configuration Release \
      -destination "generic/platform=iOS" \
      -archivePath "$WORK/Penny.xcarchive" \
      -allowProvisioningUpdates \
      -authenticationKeyPath "$KEY_DST" \
      -authenticationKeyID "$PENNY_ASC_KEY_ID" \
      -authenticationKeyIssuerID "$PENNY_ASC_ISSUER_ID" \
      > /tmp/penny-archive.log 2>&1
    ARCH_RC=$?
    set -e
    grep -E "error:|ARCHIVE SUCCEEDED|ARCHIVE FAILED|Signing" /tmp/penny-archive.log | tail -n 30 || true
    if [[ "$ARCH_RC" -ne 0 ]]; then
      echo "[penny-mac] ARCHIVE FAILED (exit $ARCH_RC). Tail:"
      tail -n 80 /tmp/penny-archive.log
      exit "$ARCH_RC"
    fi

    cat > "$WORK/ExportOptions-Export.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>destination</key><string>export</string>
  <key>method</key><string>app-store-connect</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>YOUR_APPLE_TEAM_ID</string>
  <key>uploadSymbols</key><true/>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
EOF

    echo "[penny-mac] Exporting signed App Store IPA..."
    set +e
    xcodebuild -exportArchive \
      -archivePath "$WORK/Penny.xcarchive" \
      -exportPath "$WORK/export" \
      -exportOptionsPlist "$WORK/ExportOptions-Export.plist" \
      -allowProvisioningUpdates \
      -authenticationKeyPath "$KEY_DST" \
      -authenticationKeyID "$PENNY_ASC_KEY_ID" \
      -authenticationKeyIssuerID "$PENNY_ASC_ISSUER_ID" \
      > /tmp/penny-export.log 2>&1
    EXP_RC=$?
    set -e
    grep -E "error:|EXPORT SUCCEEDED|EXPORT FAILED" /tmp/penny-export.log | tail -n 20 || true
    if [[ "$EXP_RC" -ne 0 ]]; then
      echo "[penny-mac] EXPORT FAILED (exit $EXP_RC). Tail:"
      tail -n 80 /tmp/penny-export.log
      exit "$EXP_RC"
    fi

    IPA_PATH="$(find "$WORK/export" -maxdepth 2 -name "*.ipa" | head -n 1)"
    test -n "$IPA_PATH" || { echo "FAIL: No .ipa produced"; exit 1; }
    ls -lh "$IPA_PATH"

    echo "[penny-mac] Uploading signed IPA to App Store Connect (TestFlight)..."
    xcrun altool --upload-app \
      -f "$IPA_PATH" \
      -t ios \
      --apiKey "$PENNY_ASC_KEY_ID" \
      --apiIssuer "$PENNY_ASC_ISSUER_ID"

    echo "[penny-mac] TESTFLIGHT UPLOAD COMPLETE"
    exit 0
  fi

  SIM_UDID="$(xcrun simctl list devices available -j | python3 -c "
import json, sys
d = json.load(sys.stdin)
cands = []
for rt, devs in d.get(\"devices\", {}).items():
    if \"iOS\" not in rt: continue
    for dev in devs:
        if dev.get(\"isAvailable\") and \"iPhone\" in dev.get(\"name\", \"\"):
            cands.append((rt, dev[\"name\"], dev[\"udid\"]))
cands.sort(key=lambda x: x[0])
pref = [c for c in cands if \"iPhone 16 Pro\" in c[1] or \"iPhone 17 Pro\" in c[1] or \"iPhone 16\" in c[1] or \"iPhone 17\" in c[1]]
pick = pref[-1] if pref else cands[-1]
print(pick[2])
")"
  echo "[penny-mac] Using Simulator: $SIM_UDID"
  xcrun simctl shutdown all 2>/dev/null || true
  xcrun simctl boot "$SIM_UDID" || {
    echo "[penny-mac] First simctl boot timed out; restarting CoreSimulatorService and retrying..."
    killall -9 com.apple.CoreSimulator.CoreSimulatorService 2>/dev/null || true
    sleep 3
    xcrun simctl boot "$SIM_UDID"
  }
  xcrun simctl bootstatus "$SIM_UDID" -b
  xcrun simctl status_bar "$SIM_UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 2>/dev/null || true

  # 1. Build & Run Unit Tests (ad-hoc simulator signing so iOS 26.5 test host launches cleanly)
  set +e
  xcodebuild test \
    -project Penny.xcodeproj \
    -scheme Penny \
    -only-testing:PennyTests \
    -destination "id=$SIM_UDID" \
    -derivedDataPath "$WORK/DerivedData" \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGNING_REQUIRED=NO \
    DEVELOPMENT_TEAM="" \
    > /tmp/penny-test.log 2>&1
  TEST_RC=$?
  set -e
  grep -E "error:|TEST SUCCEEDED|TEST FAILED|Executed [0-9]+ test|Test Case .* (passed|failed)" /tmp/penny-test.log | sort -u | head -n 50 || true
  if [[ "$TEST_RC" -ne 0 ]]; then
    echo "[penny-mac] UNIT TEST FAILED (exit $TEST_RC). Tail of log:"
    tail -n 60 /tmp/penny-test.log
    exit "$TEST_RC"
  fi

  if [[ "$PENNY_MODE" == "e2e" ]]; then
    echo "[penny-mac] Pre-building PennyUITests runner before starting screen recording..."

    # Pre-build UI test runner before starting screen recording so the MP4 captures pure product interaction
    set +e
    xcodebuild build-for-testing \
      -project Penny.xcodeproj \
      -scheme Penny \
      -only-testing:PennyUITests \
      -destination "id=$SIM_UDID" \
      -derivedDataPath "$WORK/DerivedData" \
      CODE_SIGN_IDENTITY="-" \
      CODE_SIGNING_REQUIRED=NO \
      DEVELOPMENT_TEAM="" \
      > /tmp/penny-e2e-build.log 2>&1
    BUILD_RC=$?
    set -e
    if [[ "$BUILD_RC" -ne 0 ]]; then
      echo "[penny-mac] E2E BUILD FAILED (exit $BUILD_RC):"
      grep -E "error:" /tmp/penny-e2e-build.log | head -n 40 || true
      tail -n 60 /tmp/penny-e2e-build.log
      exit "$BUILD_RC"
    fi

    rm -f /tmp/penny-e2e.mp4
    xcrun simctl io "$SIM_UDID" recordVideo --codec=h264 --force /tmp/penny-e2e.mp4 > /tmp/penny-rec.log 2>&1 &
    REC_PID=$!
    sleep 1.5

    set +e
    xcodebuild test-without-building \
      -project Penny.xcodeproj \
      -scheme Penny \
      -only-testing:PennyUITests \
      -destination "id=$SIM_UDID" \
      -derivedDataPath "$WORK/DerivedData" \
      CODE_SIGN_IDENTITY="-" \
      CODE_SIGNING_REQUIRED=NO \
      DEVELOPMENT_TEAM="" \
      > /tmp/penny-e2e-run.log 2>&1
    E2E_RC=$?
    set -e

    kill -INT "$REC_PID" 2>/dev/null || true
    wait "$REC_PID" 2>/dev/null || true
    xcrun simctl shutdown "$SIM_UDID" 2>/dev/null || true

    grep -E "error:|TEST SUCCEEDED|TEST FAILED|Executed [0-9]+ test|Test Case .* (passed|failed)|Assertion Failure" /tmp/penny-e2e-run.log | head -n 60 || true
    ls -lh /tmp/penny-e2e.mp4 || true
    if [[ "$E2E_RC" -ne 0 ]]; then
      echo "[penny-mac] E2E UI TEST FAILED (exit $E2E_RC). Tail of log:"
      tail -n 80 /tmp/penny-e2e-run.log
      exit "$E2E_RC"
    fi
    exit 0
  fi

  APP_PATH="$(find "$WORK/DerivedData/Build/Products/Debug-iphonesimulator" -maxdepth 2 -name "Penny.app" | head -n 1)"
  test -n "$APP_PATH" || { echo "FAIL: Penny.app not found"; exit 1; }
  echo "[penny-mac] Built Penny.app: $APP_PATH"

  # 2. Clean-reboot Simulator (clears any stale SpringBoard alerts) & Capture Live SwiftUI Screenshots
  xcrun simctl shutdown "$SIM_UDID" 2>/dev/null || true
  xcrun simctl boot "$SIM_UDID"
  xcrun simctl bootstatus "$SIM_UDID" -b
  xcrun simctl status_bar "$SIM_UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 2>/dev/null || true
  xcrun simctl install "$SIM_UDID" "$APP_PATH"

  mkdir -p /tmp/penny-shots
  rm -f /tmp/penny-shots/*.png

  capture() {
    local name="$1"; shift
    xcrun simctl terminate "$SIM_UDID" bot.askpenny.penny 2>/dev/null || true
    xcrun simctl launch "$SIM_UDID" bot.askpenny.penny "$@" >/dev/null
    sleep 2.5
    xcrun simctl io "$SIM_UDID" screenshot "/tmp/penny-shots/${name}.png"
    echo "[penny-mac] Captured ${name}.png"
  }

  capture "0_welcome"
  capture "1_home" --tab home
  capture "2_budget" --tab budget
  capture "3_bills" --tab bills
  capture "4_hulu_sheet" --sheet-hulu
  capture "5_ask_penny" --tab penny
  capture "6_family" --tab family

  xcrun simctl shutdown "$SIM_UDID" 2>/dev/null || true
  tar -czf /tmp/penny-shots.tgz -C /tmp/penny-shots .

  # 3. Release Archive Verification (or signed TestFlight upload)
  if [[ "$PENNY_MODE" == "upload" ]]; then
    mkdir -p "$HOME/.appstoreconnect/private_keys"
    mv "/tmp/AuthKey_${PENNY_ASC_KEY_ID}.p8" "$HOME/.appstoreconnect/private_keys/AuthKey_${PENNY_ASC_KEY_ID}.p8"
    chmod 600 "$HOME/.appstoreconnect/private_keys/AuthKey_${PENNY_ASC_KEY_ID}.p8"

    xcodebuild archive \
      -project Penny.xcodeproj \
      -scheme Penny \
      -configuration Release \
      -destination "generic/platform=iOS" \
      -archivePath "$WORK/Penny.xcarchive" \
      -allowProvisioningUpdates \
      -authenticationKeyPath "$HOME/.appstoreconnect/private_keys/AuthKey_${PENNY_ASC_KEY_ID}.p8" \
      -authenticationKeyID "$PENNY_ASC_KEY_ID" \
      -authenticationKeyIssuerID "$PENNY_ASC_ISSUER_ID"

    xcodebuild -exportArchive \
      -archivePath "$WORK/Penny.xcarchive" \
      -exportPath "$WORK/export" \
      -exportOptionsPlist "$WORK/ExportOptions-TestFlight.plist" \
      -allowProvisioningUpdates \
      -authenticationKeyPath "$HOME/.appstoreconnect/private_keys/AuthKey_${PENNY_ASC_KEY_ID}.p8" \
      -authenticationKeyID "$PENNY_ASC_KEY_ID" \
      -authenticationKeyIssuerID "$PENNY_ASC_ISSUER_ID"

    echo "[penny-mac] TESTFLIGHT UPLOAD COMPLETE"
  else
    set +e
    xcodebuild archive \
      -project Penny.xcodeproj \
      -scheme Penny \
      -configuration Release \
      -destination "generic/platform=iOS" \
      -archivePath "$WORK/Penny.xcarchive" \
      CODE_SIGNING_ALLOWED=NO \
      > /tmp/penny-archive.log 2>&1
    ARCH_RC=$?
    set -e
    grep -E "error:|ARCHIVE SUCCEEDED|ARCHIVE FAILED" /tmp/penny-archive.log | sort -u | head -n 30 || true
    if [[ "$ARCH_RC" -ne 0 ]]; then
      tail -n 50 /tmp/penny-archive.log
      exit "$ARCH_RC"
    fi
    echo "[penny-mac] Release Archive Verified: $WORK/Penny.xcarchive"
  fi
'

REMOTE_RC=$?
set -e

if [[ "$MODE" == "e2e" ]]; then
  daytona sandbox cp "$SBX:/tmp/penny-e2e.mp4" "$OUT_VIDEO" -y 2>/dev/null || true
  ls -lh "$OUT_VIDEO" 2>/dev/null || true
  exit "$REMOTE_RC"
elif [[ "$MODE" == "upload" || "$MODE" == "test-and-upload" ]]; then
  exit "$REMOTE_RC"
else
  if [[ "$REMOTE_RC" -ne 0 ]]; then exit "$REMOTE_RC"; fi
  daytona sandbox cp "$SBX:/tmp/penny-shots.tgz" "$TMP_SHOTS_TAR" -y
  tar -xzf "$TMP_SHOTS_TAR" -C "$OUT_SHOTS"
  ls -lh "$OUT_SHOTS"
fi
