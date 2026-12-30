#!/usr/bin/env bash
set -eo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp"
dir="$HOME/lun/tsubasa"
mkdir -p "$dir"
LUN_TSUBASA_VERSION=$(sed -n 's/^LUN_TSUBASA_VERSION=//p' "$root/lun.sh")
eval "$(awk '
/^[a-zA-Z_][a-zA-Z_0-9]*\(\)\{/ {
  active=($1 ~ /^(tsubasa_[a-z_]+|lun_version_is_older|valid_port_value|mapped_public_port|protocol_label|protocol_var|protocol_current_port|protocol_capability_mark|protocol_count|clear_protocol_pick|legacy_protocol_pick_state|install_protocol_menu|firewall_append_file|firewall_append_port|collect_lun_firewall_ports)\(\)/)
}
active {print}' "$root/lun.sh")"
ip(){ echo '10.239.0.0/24 dev eth0'; }
if [[ ${1:-} == --fixture ]]; then
    tsubasa_write_config 15300
    exit
fi
[[ $(protocol_label 16) == Tsubasa && $(protocol_var 16) == tspt ]]
[[ $(protocol_capability_mark 16 direct) == ✓ ]]
for kind in cdn origin tunnel; do [[ $(protocol_capability_mark 16 "$kind") == — ]]; done
tspt=15300
[[ $(protocol_count) == 1 ]]
clear_protocol_pick 16
[[ $(protocol_count) == 0 ]]
ui_title(){ :; }
load_installed_protocol_flags(){ vlpt=443; snpt=25443; }
pick_protocols(){ tspt=15300; }
install_protocol_menu <<<2 >/dev/null
[[ $LUN_MENU_ACTION == tsubasa-apply ]]
pick_protocols(){ unset tspt; }
install_protocol_menu <<<2 >/dev/null
[[ $LUN_MENU_ACTION == tsubasa-apply ]]
pick_protocols(){ tspt=15300; vlpt=14443; }
install_protocol_menu <<<2 >/dev/null
[[ $LUN_MENU_ACTION == rep ]]

red_line(){ echo "$*" >&2; }
green_line(){ :; }
id(){ echo 0; }
flock(){ [[ $* == '-n 9' ]]; }
lun_python_ensure(){ :; }
is_nat_mode(){ return 0; }
ptmap='50123-15300'
pool_public_for_inner(){ return 1; }
v4v6(){ v4=192.0.2.1; }
normalize_host(){ echo "$1"; }
subscription_agent_enabled(){ return 1; }
ensure_server_identity(){ node_name_prefix='[日本]'; server_number=01; }
routed_node_name(){ printf '%s%s-%s\n' "$node_name_prefix" "$1" "$server_number"; }
cluster_push_event(){ echo push >> "$tmp/events"; }
tsubasa_preflight(){ mapped_public_port "$1" >/dev/null; }
tsubasa_service(){
    case $1 in
        available|install) : ;;
        start) touch "$tmp/live" ;;
        stop|remove) rm -f "$tmp/live" ;;
        status) [[ -e "$tmp/live" ]] ;;
        *) return 1 ;;
    esac
}
tsubasa_ready(){ [[ -f "$tmp/live" && $(tsubasa_version "$dir/tsubasa-tun") != "$fail_version" ]]; }
apply_lun_firewall_rules(){ [[ $1 == quiet || $fw == yes ]]; }
# Never contact a release server in CI.
curl(){ return 22; }
if tsubasa_download "$dir/unverified"; then exit 1; fi
tsubasa_download(){
    cat > "$1" <<'FAKE'
#!/usr/bin/env bash
version=313.33
case "$1" in
    -version) echo "tsubasa-tun $version (test)" ;;
    -update)
        [[ "$TEST_TARGET" != offline ]] || exit 1
        sed -i "s/^version=.*/version=$TEST_TARGET/" "$0" ;;
    -config)
        case "$3" in
            -check) [[ -s "$2" && "$version" != 313.36 ]] ;;
            -link) echo "tsubasa://dummy@$4?ip=10.239.1.0%2F24&obfs=tls#old" ;;
            *) exit 1 ;;
        esac ;;
    *) exit 1 ;;
esac
FAKE
    chmod 700 "$1"
}
fw=yes fail_version=313.35
bin="$dir/tsubasa-tun"
if tsubasa_change apply 55555; then exit 1; fi
[[ ! -f "$bin" ]]
generic="$HOME/lun/jhsub.txt"
echo "vless://example@example.org:443#other" > "$generic"
tspt=15300
tsubasa_apply_selection
[[ $(cat "$dir/port") == 15300 && -f "$tmp/live" ]]
grep -Fq 'tun-addr = "10.239.1.1/24"' "$dir/server.toml"
grep -Fq 'firewall = false' "$dir/server.toml"
[[ $(tsubasa_export) == 'tsubasa://dummy@192.0.2.1:50123?ip=10.239.1.0%2F24&obfs=tls#old' ]]
grep -Fxq 'tsubasa://dummy@192.0.2.1:50123?ip=10.239.1.0%2F24&obfs=tls#%5B%E6%97%A5%E6%9C%AC%5Dtsubasa-01' "$generic"
tsubasa_sync_generic
[[ $(grep -c '^tsubasa://' "$generic") == 1 && $(cat "$tmp/events") == push ]]
cp "$generic" "$tmp/good"
if (v4v6(){ v4=; v6=; }; tsubasa_sync_generic); then exit 1; fi
cmp "$tmp/good" "$generic"
(
    tsubasa_service(){ return 1; }
    yellow_line(){ :; }
    echo "vless://example@example.org:443#other" > "$generic"
    tsubasa_append_if_available
    [[ $(cat "$generic") == "vless://example@example.org:443#other" ]]
)
tsubasa_sync_generic
cmp "$tmp/good" "$generic"
collect_lun_firewall_ports "$HOME/lun" "$tmp/ports"
[[ $(cat "$tmp/ports") == udp:15300 ]]
cp "$dir/server.toml" "$tmp/before"
ptmap='50123-15300 50124-15301'
fw=no
if tsubasa_change apply 15301; then exit 1; fi
cmp "$tmp/good" "$generic"
cmp "$dir/server.toml" "$tmp/before"
[[ $(cat "$dir/port") == 15300 && -f "$tmp/live" ]]
fw=yes
tsubasa_change apply 15301
grep -q ':50124?' "$generic"
! grep -q ':50123?' "$generic"
grep -q '^vless://' "$generic"
tsubasa_sync_generic standalone
[[ $(wc -l < "$generic") == 1 ]]
echo "vless://example@example.org:443#other" >> "$generic"
grep -Fq 'listen = ":15301"' "$dir/server.toml"
cmp <(grep password "$tmp/before") <(grep password "$dir/server.toml")
cp "$dir/server.toml" "$tmp/after"
export TEST_TARGET=313.34
tsubasa_change update
[[ $(tsubasa_version "$bin") == 313.34 && $(tsubasa_version "$dir/previous") == 313.33 ]]
tsubasa_change update
for TEST_TARGET in offline 313.01 313.36 313.35; do
    if tsubasa_change update; then exit 1; fi
    [[ $(tsubasa_version "$bin") == 313.34 && -e "$tmp/live" ]]
    [[ $(tsubasa_version "$dir/previous") == 313.33 ]]
done
tsubasa_change rollback
[[ $(tsubasa_version "$bin") == 313.33 && -e "$tmp/live" ]]
(
    LUN_TSUBASA_VERSION=313.34
    TEST_TARGET=offline
    tsubasa_download(){ cp "$dir/previous" "$1"; }
    tsubasa_change update pinned > "$tmp/receipt"
    grep -Fxq 'LUN_TSUBASA updated 313.34' "$tmp/receipt"
    [[ $(tsubasa_version "$bin") == 313.34 && -e "$tmp/live" ]]
    tsubasa_download(){ return 1; }
    for LUN_TSUBASA_VERSION in 313.34 313.32; do
        tsubasa_change update pinned > "$tmp/receipt"
        grep -Fxq 'LUN_TSUBASA unchanged 313.34' "$tmp/receipt"
    done
    LUN_TSUBASA_VERSION=313.37
    if tsubasa_change update pinned; then exit 1; fi
    [[ $(tsubasa_version "$bin") == 313.34 && -e "$tmp/live" ]]
    tsubasa_change rollback
)
tsubasa_service stop
TEST_TARGET=313.34
tsubasa_change update
[[ $(tsubasa_version "$bin") == 313.34 && ! -e "$tmp/live" ]]
cmp "$dir/server.toml" "$tmp/after"
tsubasa_change remove
[[ $(cat "$generic") == "vless://example@example.org:443#other" ]]
[[ ! -e "$dir/port" && ! -e "$dir/server.toml" ]]
echo 'ok - isolated Tsubasa setup, NAT link, UDP reservations, update and rollback'
