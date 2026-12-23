#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="$HOME/Applications/ClipHarbor.app"
identity=C657A8954A2144284082FAF18C45E5178B55436F
keychain="$HOME/Library/Keychains/ClipHarbor.keychain-db"
fingerprint=$(echo "$identity" | tr A-F a-f)
requirement="identifier \"com.clipharbor.app\" and certificate leaf = H\"$fingerprint\""
version=1.1.0
build=2
verify() {
    codesign --verify --strict -R="$requirement" "$1" || return 1
    [[ "$(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist")" == com.clipharbor.app ]] &&
    [[ "$(codesign -dr - "$1" 2>&1 | sed -n 's/^designated => //p')" == "$requirement" ]]
}
verify_previous() {
    if ! plutil -extract CFBundleVersion raw "$1/Contents/Info.plist" >/dev/null 2>&1; then
        local requirement='identifier "com.clipharbor.app" and certificate leaf = H"9d64aa962c904ccd4a3cfaf8c74df837ac0f450a"'
    fi
    verify "$1"
}
control() { .build/control "$1" "$app"; }
check() {
    verify_previous "$app" || return 1
    if ! plutil -extract CFBundleVersion raw "$app/Contents/Info.plist" >/dev/null 2>&1; then
        echo "旧版签名验证通过，尚不支持权限自检。"
        control running
        return
    fi
    echo "签名验证通过，版本 $(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
    control check
}
case "${1:-}" in
    --check|"") ;;
    *) echo "用法：./run.sh [--check]" >&2; exit 1 ;;
esac
mkdir -p .build
mkdir .build/upgrade.lock || { echo "请检查是否已有升级任务。" >&2; exit 1; }
stage=""
backup=""
restore=0
cleanup() {
    result=$?
    trap - EXIT INT TERM
    if [[ $restore == 1 && -d "$backup" ]]; then
        echo "升级失败，尝试恢复旧版。备份位于 $backup" >&2
        if control stop && { [[ ! -e "$app" ]] || mv "$app" "$stage/failed.app"; } &&
            ditto "$backup" "$app" &&
            verify_previous "$app" && open "$app" && sleep 2 && control running; then
            echo "旧版已恢复并启动。" >&2
        else
            echo "未能确认恢复，请检查安装目录和备份。" >&2
        fi
    fi
    if [[ -n "$stage" ]]; then rm -rf "$stage"; fi
    rmdir .build/upgrade.lock
    exit "$result"
}
trap cleanup EXIT
trap 'exit 1' INT TERM
swiftc scripts/control.swift -o .build/control
if [[ ${1:-} == --check ]]; then check; exit 0; fi
[[ -d "$app" && ! -L "$app" ]] || { echo "仅支持升级现有安装 $app" >&2; exit 1; }
verify_previous "$app"
./test.sh
swift build -c release
stage=$(mktemp -d "$HOME/Applications/.clipharbor.XXXXXXXX")
new="$stage/ClipHarbor.app"
mkdir -p "$new/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/ClipHarbor" "$new/Contents/MacOS/"
plist="$new/Contents/Info.plist"
cp scripts/Info.plist "$plist"
plutil -insert CFBundleShortVersionString -string "$version" "$plist"
plutil -insert CFBundleVersion -string "$build" "$plist"
.build/control unlock "$keychain"
if ! codesign --force --keychain "$keychain" --sign "$identity" "$new"; then
    echo "签名失败，请检查固定签名私钥的钥匙串授权。原应用未变更。" >&2
    exit 1
fi
verify "$new"
mkdir -p "$HOME/Library/Application Support/ClipHarbor/Backups"
backup=$(mktemp -d "$HOME/Library/Application Support/ClipHarbor/Backups/$(date +%Y%m%d-%H%M%S).XXXXXXXX")/ClipHarbor.backup
ditto "$app" "$backup"
verify_previous "$backup"
control stop
restore=1
mv "$app" "$stage/previous"
mv "$new" "$app"
verify "$app"
open "$app"
check
restore=0
echo "升级完成，旧版备份 $backup"
