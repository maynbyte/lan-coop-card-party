#!/usr/bin/env bash
set -euo pipefail
# Export through Godot without any embedded signing credentials. Signing is a separate step.
mode=${1:?debug or release}
abi=${2:?arm64 or x86_64}
out=${3:?output APK}
code=${4:-}
[[ "$mode" == debug || "$mode" == release ]]
[[ "$abi" == arm64 || "$abi" == x86_64 ]]
[[ -z "$code" || "$code" =~ ^[1-9][0-9]*$ ]]
backup=$(mktemp)
cp export_presets.cfg "$backup"
trap 'cp "$backup" export_presets.cfg; rm -f "$backup"' EXIT
python3 - "$abi" "$code" <<'PY'
import pathlib, re, sys
p=pathlib.Path("export_presets.cfg")
s=p.read_text()
values={"package/signed":"false","architectures/arm64-v8a":str(sys.argv[1]=="arm64").lower(),
        "architectures/x86_64":str(sys.argv[1]=="x86_64").lower(),
        "architectures/armeabi-v7a":"false","architectures/x86":"false"}
if sys.argv[2]: values["version/code"]=sys.argv[2]
for k,v in values.items():
    s,n=re.subn(r"(?m)^"+re.escape(k)+r"=.*$",k+"="+v,s)
    if n!=1: raise SystemExit(f"Expected exactly one {k} setting")
p.write_text(s)
PY
mkdir -p "$(dirname "$out")"
"${GODOT_BIN:?}" --headless --path . "--export-$mode" Android "$out"
test -s "$out"
