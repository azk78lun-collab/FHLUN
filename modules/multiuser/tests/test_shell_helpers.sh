#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
SCRIPT="$ROOT/lun.sh"

eval "$(sed -n '/^multiuser_quota_g(){/,/^}/p' "$SCRIPT")"
for helper in \
  normalize_host \
  host_is_ipv6 \
  endpoint_kind \
  normalize_server_number \
  sanitize_server_place \
  address_variant_code \
  direct_node_suffix \
  direct_node_name \
  routed_node_name \
  uri_host \
  json_host \
  sed_escape \
  sed_replacement_escape \
  replace_link_addr \
  valid_port_value \
  valid_ptmap_pair \
  normalize_ptmap \
  valid_ipv4_value \
  valid_cdn_endpoint \
  clean_cdn_endpoint_token \
  normalize_cdn_ip_input \
  cloudflare_manual_rule_file \
  cloudflare_manual_rule_matches \
  cdn_first_endpoint \
  cdn_protocol_state_port \
  cdn_protocol_enabled \
  cdn_rewrite_active \
  is_cf_https_port \
  cdn_origin_tls_for_port \
  effective_address_mode \
  direct_mode_uses_domain \
  direct_domain_matches_rewrite_host \
  direct_domain_ip_guard_active \
  domain_is_cloudflare_proxy \
  direct_origin_ip_entries \
  direct_address_entries \
  address_mode_label \
  acme_stage_dir \
  lun_version_is_older \
  lun_script_version \
  lun_update_target \
  lun_install_update_stage; do
  eval "$(sed -n "/^${helper}(){/,/^}/p" "$SCRIPT")"
done

[[ $(acme_stage_dir 'Example.COM') == "$HOME/lun/acme-live/example.com" ]]
[[ $(acme_stage_dir '2001:db8::1') == "$HOME/lun/acme-live/2001_db8__1" ]]
[[ $(normalize_server_number 1) == 01 ]]
[[ $(normalize_server_number 07) == 07 ]]
[[ $(normalize_server_number 100) == 100 ]]
! normalize_server_number 0
[[ $(sanitize_server_place ' 德国 法兰克福 ') == 德国-法兰克福 ]]
[[ $(sanitize_server_place '日本-箕面') == 日本-大阪 ]]
[[ $(sanitize_server_place '日本-大阪1') == 日本-大阪1 ]]
server_number=01
node_name_prefix='[德国-法兰克福]'
direct_entry_count=1
node_name_suffix=$(direct_node_suffix IPv4)
[[ $(direct_node_name vless-xhttp-tls-tcp) == '[德国-法兰克福]vless-xhttp-tls-tcp-01' ]]
direct_entry_count=3
node_name_suffix=$(direct_node_suffix DOMAIN)
[[ $(direct_node_name vless-xhttp-tls-tcp) == '[德国-法兰克福]vless-xhttp-tls-tcp-D4-01' ]]
[[ $(routed_node_name 'vless-xhttp-tls-tcp-cdn-tcp-443-cf01') == '[德国-法兰克福]vless-xhttp-tls-tcp-cdn-tcp-443-cf01-01' ]]
direct_entry_count=2
client_addr_raw=direct.example.com
primary_name_suffix=DOMAIN
node_name_suffix=$(direct_node_suffix "$primary_name_suffix")
direct_link="vless://uuid@direct.example.com:443#$(direct_node_name vless-xhttp-tls-tcp)"
replaced_link=$(replace_link_addr "$direct_link" 192.0.2.10 IPv4)
[[ $replaced_link == 'vless://uuid@192.0.2.10:443#[德国-法兰克福]vless-xhttp-tls-tcp-V4-01' ]]
direct_entry_count=1
node_name_suffix=$(direct_node_suffix IPv4)
protocol_names=
for protocol in vless-tcp-reality vless-xhttp-reality vless-xhttp vless-ws shadowsocks-2022 anytls any-reality vmess-ws hysteria2 tuic vless-xhttp-tls-udp vless-xhttp-tls-tcp naive-h2 naive-h3; do
  protocol_names+="$(direct_node_name "$protocol")"$'\n'
done
[[ $(printf '%s' "$protocol_names" | sed '/^$/d' | sort | uniq -d | wc -l) -eq 0 ]]

[[ $(multiuser_quota_g 6) == 6G ]]
[[ $(multiuser_quota_g 6.5) == 6.5G ]]
[[ $(multiuser_quota_g 500M) == 500M ]]
[[ $(multiuser_quota_g 2T) == 2T ]]
[[ $(multiuser_quota_g 0) == 0 ]]

# XHTTP TLS 可使用 HTTPS 回源，但未纳入 CDN 的 WS 必须保持明文供 Tunnel 使用。
test_home=$(mktemp -d)
original_home=$HOME
HOME=$test_home
mkdir -p "$HOME/lun"
cdnym=proxy.example.com
cf_dns=104.16.1.1
resolve_domain_ips(){ if [[ $1 == direct.example.com ]]; then echo 192.0.2.22; else printf '%s\n' "$cf_dns"; fi; }
cdnmode=rewrite
cdnproto=xhttp
port_xc=8443
port_vw=8080
cdn_client_port() { printf '443\n'; }
cdn_origin_tls_for_port 8443
! cdn_origin_tls_for_port 8080
HOME=$original_home
rm -rf "$test_home"

cdn_sample=$(cat <<'EOF'
**108.162.198.211:2083#JP 电信优选[64ms 160.85Mbps]**
162.159.38.68:443#JP 电信优选[66ms 168.07Mbps]
108.162.198.42:2096#JP 电信优选[67ms 159.52Mbps]
162.159.39.156:2083#JP 电信优选[68ms 163.97Mbps]
162.159.44.228:8443#JP 电信优选[69ms 164.93Mbps]
162.159.39.221:8443#JP 电信优选[69ms 205.15Mbps]
162.159.39.148:2096#JP 电信优选[83ms 153.88Mbps]
108.162.198.61:2083#JP 电信优选[85ms 161.34Mbps]
EOF
)
expected_cdn='108.162.198.211 162.159.38.68 108.162.198.42 162.159.39.156 162.159.44.228 162.159.39.221 162.159.39.148 108.162.198.61'
[[ $(normalize_cdn_ip_input "$cdn_sample") == "$expected_cdn" ]]
[[ $(normalize_cdn_ip_input '1.1.1.1 2.2.2.2') == '1.1.1.1 2.2.2.2' ]]
[[ $(normalize_cdn_ip_input '1.1.1.1:443#A 1.1.1.1:8443#B [2606:4700::1]:443 best.example.com:2053') == '1.1.1.1 2606:4700::1 best.example.com' ]]
[[ -z $(normalize_cdn_ip_input '999.1.1.1 160.85Mbps] JP') ]]
lun_version_is_older V26.7.29.1 V26.7.29.2
! lun_version_is_older V26.7.29.2 V26.7.29.2
! lun_version_is_older V26.7.30.1 V26.7.29.2

update_test=$(mktemp -d)
update_original_home=$HOME
update_original_path=$PATH
HOME="$update_test/home"
mkdir -p "$HOME/bin" "$update_test/path" "$update_test/system"
printf '#!/usr/bin/env bash\n# V26.8.5.10\n' > "$HOME/bin/lun"
printf '#!/usr/bin/env bash\n# V26.8.5.10\n' > "$update_test/system/lun"
chmod +x "$HOME/bin/lun" "$update_test/system/lun"
PATH="$update_test/path:$update_original_path"
if [[ ${LUN_TEST_SKIP_SYMLINK:-no} == yes ]]; then
  printf 'SKIP: native symlink resolution (must be verified on Linux)\n'
else
  ln -s "$update_test/system/lun" "$update_test/path/lun"
  [[ $(lun_update_target) == "$update_test/system/lun" ]]
fi
printf '#!/usr/bin/env bash\n# V26.8.8.3\nexit 0\n' > "$update_test/new-lun"
lun_install_update_stage "$update_test/new-lun" "$update_test/system/lun"
[[ $(lun_script_version "$update_test/system/lun") == V26.8.8.3 ]]
[[ $(lun_script_version "$update_test/system/lun.update-backup") == V26.8.5.10 ]]
[[ $(sha256sum "$update_test/new-lun" | awk '{print $1}') == $(sha256sum "$update_test/system/lun" | awk '{print $1}') ]]
PATH=$update_original_path
HOME=$update_original_home
rm -rf "$update_test"

test_home=$(mktemp -d)
original_home=$HOME
HOME=$test_home
mkdir -p "$HOME/lun"
cdnym=proxy.example.com
printf '%s\n' 'proxy.example.com|3|8080|56567|test-uuid-vx' > "$HOME/lun/cdn_cloudflare_manual"
cloudflare_manual_rule_matches 3 8080 56567 test-uuid-vx
! cloudflare_manual_rule_matches 3 443 56567 test-uuid-vx
[[ $(cdn_first_endpoint '-1 108.162.198.211 162.159.38.68') == 108.162.198.211 ]]
HOME=$original_home
rm -rf "$test_home"

address_test_home=$(mktemp -d)
HOME=$address_test_home
mkdir -p "$HOME/lun"
addrmode=domain
addym=proxy.example.com
domain=proxy.example.com
addout=replace
ippz=
cdnmode=rewrite
cdnym=proxy.example.com
v4=192.0.2.10
v6=
vpsmode=nat
ptmap='45126-12343 45201-12340'
[[ $(direct_address_entries) == '192.0.2.10|IPv4' ]]
[[ $(address_mode_label) == '源站 IP（CDN 代理保护）' ]]

# 普通 VPS 复用橙云回源 Host 时受到同样影响，也必须使用源站 IP。
vpsmode=normal
ptmap=
[[ $(direct_address_entries) == '192.0.2.10|IPv4' ]]

# 单独准备的 DNS-only 直连域名与回源 Host 不同，应继续保留域名输出。
addym=direct.example.com
[[ $(direct_address_entries) == 'direct.example.com|DOMAIN' ]]

# 即便未开启回源配置，实际经过 Cloudflare 的域名也不能作为直连入口。
addym=proxy.example.com
cdnmode=standard
[[ $(direct_address_entries) == '192.0.2.10|IPv4' ]]

# all 模式在端口回源保护下只保留源站 IP，不再混入橙云域名。
cdnmode=rewrite
addrmode=all
v6=2001:db8::10
expected_direct_addresses=$'192.0.2.10|IPv4\n2001:db8::10|IPv6'
[[ $(direct_address_entries) == "$expected_direct_addresses" ]]

# 公网探测失败时不得把旧缓存伪装为当前源站 IP。
addrmode=domain
v4=
v6=
printf '%s\n' '192.0.2.10' > "$HOME/lun/server_ip.log"
[[ -z $(direct_address_entries) ]]
rm -f "$HOME/lun/server_ip.log"
[[ -z $(direct_address_entries) ]]
# DNS-only dynamic NAT domain must not be replaced merely because rewrite is on.
cf_dns=192.0.2.22
v4=192.0.2.10
[[ $(direct_address_entries) == 'proxy.example.com|DOMAIN' ]]
[[ $(address_mode_label) == '仅域名' ]]
# Automatic selection also prefers a configured domain; explicit IP choice wins.
addrmode= addym= addout= ippz=
[[ $(direct_address_entries) == 'proxy.example.com|DOMAIN' ]]
addrmode=ipv4
[[ $(direct_address_entries) == '192.0.2.10|IPv4' ]]
cf_dns=2606:4700::1
domain_is_cloudflare_proxy proxy.example.com
cf_dns='::ffff:104.16.1.1'
domain_is_cloudflare_proxy proxy.example.com
cf_dns='::ffff:192.0.2.22'
! domain_is_cloudflare_proxy proxy.example.com
cf_dns=
! domain_is_cloudflare_proxy proxy.example.com
rm -rf "$address_test_home"
HOME=$original_home

grep -q '输入协议代码（输入 0 返回）' "$SCRIPT"
grep -q '设备 ID（输入 0 返回）' "$SCRIPT"
grep -q '输入用户 ID（输入 0 返回）' "$SCRIPT"
grep -q '每月额度（只输入数字按 G 计算' "$SCRIPT"
grep -q '正在检查 Lun 更新，请稍候' "$SCRIPT"
grep -q '当前已是最新版' "$SCRIPT"
! grep -q 'update_lun_script; exit' "$SCRIPT"
grep -q '已自动使用 HTTP 继续安装' "$SCRIPT"
grep -q 'mu_ss_port=$(random_nat_port' "$SCRIPT"
! grep -q '输入 HTTP 才继续' "$SCRIPT"
grep -q '手动登记已设置的规则（无需 API' "$SCRIPT"
grep -q '粘贴 Token（输入会显示，0 返回）' "$SCRIPT"
grep -q '最大可用编辑权限' "$SCRIPT"
grep -q '缺少账户级 Cloudflare Tunnel 编辑权限' "$SCRIPT"
grep -q '不提供无副作用的写权限预检' "$SCRIPT"
! grep -q '粘贴 Token（输入隐藏' "$SCRIPT"
grep -Eq '当前版本：V[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' "$SCRIPT"
grep -q '^lun_update_target(){' "$SCRIPT"
grep -q 'download_lun_script "$update_stage" official' "$SCRIPT"
grep -q '一键更新所有 VPS 代理脚本' "$SCRIPT"
grep -q 'cluster_cmd update-all --script-payload' "$SCRIPT"
grep -q '当前是同端口 CDN，不需要 Origin Rule' "$SCRIPT"
grep -q '按需配置（域名证书 / CDN / 隧道 / 端口回源）' "$SCRIPT"
grep -q '^oneclick_full_setup(){' "$SCRIPT"
grep -q '^oneclick_full_finalize(){' "$SCRIPT"
grep -q '^oneclick_full_complete(){' "$SCRIPT"
grep -q 'SUBSCRIPTION_HTTP=verified' "$SCRIPT"
grep -q 'CERT_TRUST=public' "$SCRIPT"
grep -q '\${ONECLICK_FORCE_CERT:-no}' "$SCRIPT"
grep -q 'export .* ONECLICK_FORCE_CERT' "$SCRIPT"
grep -q '^subject=$(public_cert_subject) || return 1$' "$SCRIPT"
grep -q '! cert_publicly_trusted_for_domain "\$HOME/lun/cert.crt" "\$host"' "$SCRIPT"
grep -q 'python3 .* tunnel-deploy' "$SCRIPT"
grep -q '^ensure_lun_base_dependencies(){' "$SCRIPT"
grep -Fq 'lun_install_packages "${packages[@]}" || return 1' "$SCRIPT"
grep -q '^lun_python_ensure(){' "$SCRIPT"
grep -Fq 'dnf install -y "$@"' "$SCRIPT"
grep -Fq 'yum install -y "$@"' "$SCRIPT"
! grep -q 'apk add --no-cache bash busybox-extras curl gcompat' "$SCRIPT"
! grep -q 'apt install -y busybox coreutils curl util-linux' "$SCRIPT"
grep -q '7. %s网站访问监控%s' "$SCRIPT"
grep -q '8. %s分布式服务器集群%s' "$SCRIPT"
grep -q '9. 使用说明 / 协议特点' "$SCRIPT"
grep -q '3. %s刷新并查看聚合订阅%s' "$SCRIPT"
grep -q '4444-80' "$SCRIPT"
grep -q 'Lun Cloudflare 端口回源操作' "$SCRIPT"
grep -q 'cluster-service-control' "$SCRIPT"
grep -q '下发当前 Lun 主脚本' "$SCRIPT"
grep -q '一键开启 / 修复监控' "$SCRIPT"
grep -q 'ExecStart=.* visit-serve' "$SCRIPT"
grep -q 'set-subscription-port --port' "$SCRIPT"
grep -q 'sync-subscription-state' "$SCRIPT"
grep -q 'show-local-subscription' "$SCRIPT"
grep -q 'token：按设备独立管理' "$SCRIPT"
grep -q '服务器身份 / 节点命名' "$SCRIPT"
grep -q '未能自动识别服务器地区' "$SCRIPT"
grep -q 'vless-xhttp-tls-tcp-cdn-tcp-${edge_port}-cf${cdn_no}' "$SCRIPT"
grep -q '^lun_splash(){' "$SCRIPT"
grep -q '^lun_panel_header(){' "$SCRIPT"
grep -q '^lun_banner_render_ascii(){' "$SCRIPT"
grep -q '多协议统一接入 · 多 VPS 集群联动 · 多用户精细管理' "$SCRIPT"
grep -q '正在准备主面板，完成后自动进入' "$SCRIPT"
grep -q '^lun_menu_prepare(){' "$SCRIPT"
grep -q '^lun_menu_screen(){' "$SCRIPT"
! grep -q '^lun_banner_send_kitty(){' "$SCRIPT"
! grep -q '^lun_banner_send_wezterm(){' "$SCRIPT"
! grep -q 'download_lun_banner_asset' "$SCRIPT"
! grep -q '欢迎界面模式' "$SCRIPT"
! grep -q '^lun_banner_mode_menu(){' "$SCRIPT"
grep -q 'banner_cols=${LUN_BANNER_TEST_COLS:-$(tput cols' "$SCRIPT"
! grep -q ' _      _   _ _   _            ___' "$SCRIPT"
! grep -q 'F I R E W H E E L // MULTI-PROTOCOL' "$SCRIPT"
if grep -q '主 VPS / 子 VPS 角色互换' "$SCRIPT"; then
  echo "legacy cluster role switch is still visible" >&2
  exit 1
fi
! grep -q 'switch-master --node-id' "$SCRIPT"
! grep -q 'sxname' "$SCRIPT"
! grep -q '\$hostname\$node_name_suffix' "$SCRIPT"
grep -q 'multiuser_clear_legacy_subscription_autostart' "$SCRIPT"
! grep -q 'ps -ef 2>/dev/null | grep "$showsubport"' "$SCRIPT"
! grep -q '输入 ENABLE 确认启用' "$SCRIPT"
! grep -q '启用 / 修改保留时间' "$SCRIPT"
grep -q '今日智能活动（过滤并合并）' "$SCRIPT"
grep -q '今日原始连接明细' "$SCRIPT"
grep -q '记录代理连接，不是浏览历史' "$SCRIPT"
grep -q 'visit-recent --days 1 --limit 100 --view smart --noise auto' "$SCRIPT"
grep -q 'visit-filter --mode standard' "$SCRIPT"
! grep -q '今日最近访问' "$SCRIPT"

# 子机必须在最终订阅生成和 Cloudflare 待处理刷新之后再推送快照。
final_cip_line=$(grep -n '^cip$' "$SCRIPT" | tail -n 1 | cut -d: -f1)
final_cf_line=$(grep -n '^cloudflare_origin_finalize_pending || true$' "$SCRIPT" | tail -n 1 | cut -d: -f1)
final_oneclick_line=$(grep -n '^if ! oneclick_full_complete; then$' "$SCRIPT" | tail -n 1 | cut -d: -f1)
final_push_line=$(grep -n '^cluster_push_event$' "$SCRIPT" | tail -n 1 | cut -d: -f1)
[[ $final_cip_line -lt $final_cf_line && $final_cf_line -lt $final_oneclick_line && $final_oneclick_line -lt $final_push_line ]]

extract_shell_function() {
  awk -v target="$1" '
    $0 ~ "^" target "\\(\\)\\{" { capture=1 }
    capture {
      print
      line=$0
      opens=gsub(/\{/, "{", line)
      closes=gsub(/\}/, "}", line)
      depth+=opens-closes
      if (started && depth==0) exit
      started=1
    }
  ' "$SCRIPT"
}

# 证书来源标签不能掩盖实际证书类型：Origin CA 即使状态文件写着 dns，也必须纠正为 origin。
eval "$(extract_shell_function sync_cert_metadata)"
cert_meta_home=$(mktemp -d)
HOME=$cert_meta_home
mkdir -p "$HOME/lun"
touch "$HOME/lun/cert.crt" "$HOME/lun/private.key"
printf '%s\n' dns > "$HOME/lun/cert_mode"
cert_key_matches() { return 0; }
cert_detect_mode() { printf '%s\n' origin; }
cert_subject_from_file() { printf '%s\n' proxy.example.com; }
cert_hash_update() { :; }
domain=proxy.example.com
sync_cert_metadata
[[ $(cat "$HOME/lun/cert_mode") == origin ]]
cert_detect_mode() { printf '%s\n' ca; }
printf '%s\n' dns > "$HOME/lun/cert_mode"
sync_cert_metadata
[[ $(cat "$HOME/lun/cert_mode") == dns ]]
unset -f cert_key_matches cert_detect_mode cert_subject_from_file cert_hash_update
rm -rf "$cert_meta_home"
HOME=$original_home

eval "$(extract_shell_function oneclick_collect_ports)"
oneclick_port_safe() { return 0; }
yellow_line() { :; }
red_line() { :; }
green_line() { :; }
ONECLICK_MODE=normal
oneclick_collect_ports <<< '21001 21002 21003 21004'
[[ $ONECLICK_PROFILE == full && $ONECLICK_CDN_PORT == 21001 && $ONECLICK_WS_PORT == 21002 && $ONECLICK_REALITY_PORT == 21003 && $ONECLICK_SUB_PORT == 21004 ]]
ONECLICK_MODE=nat
ptmap=
oneclick_collect_ports <<< '41001-22001 41002-22002'
[[ $ONECLICK_PROFILE == shared-ws && $ONECLICK_CDN_PORT == 22001 && $ONECLICK_WS_PORT == 22001 && $ONECLICK_SUB_PORT == 22002 ]]

eval "$(extract_shell_function oneclick_full_complete)"
oneclick_test_home=$(mktemp -d)
HOME=$oneclick_test_home
mkdir -p "$HOME/lun"
cat > "$HOME/lun/oneclick_full_pending" <<'EOF'
PROFILE=full
HOST=cdn.example.com
TUNNEL_HOST=argo.example.com
EOF
touch "$HOME/lun/oneclick_cloud_verified" "$HOME/lun/oneclick_origin_deployed"
printf '%s\n' dns > "$HOME/lun/cert_mode"
printf '%s\n' cdn.example.com > "$HOME/lun/cert_subject"
printf '%s\n' 12347 > "$HOME/lun/subport.log"
printf '%s\n' test-token > "$HOME/lun/subtoken.log"
curl() { printf '%s\n' 'vless://cdn.example.com/node' 'vless://argo.example.com/node'; }
lun_has_systemd() { return 0; }
systemctl() { return 0; }
cert_key_matches() { return 0; }
cert_publicly_trusted_for_domain() { return 0; }
oneclick_full_complete
grep -q '^SUBSCRIPTION_HTTP=verified$' "$HOME/lun/oneclick_full_report.txt"
grep -q '^CERT_TRUST=public$' "$HOME/lun/oneclick_full_report.txt"
grep -q '^RESULT=PASS$' "$HOME/lun/oneclick_full_report.txt"
[[ ! -e $HOME/lun/oneclick_full_pending ]]
unset -f curl lun_has_systemd systemctl cert_key_matches cert_publicly_trusted_for_domain
rm -rf "$oneclick_test_home"
HOME=$original_home

eval "$(extract_shell_function multiuser_prepare_service_port)"
eval "$(extract_shell_function multiuser_subscription_tcp_port_in_use)"
service_test_home=$(mktemp -d)
HOME=$service_test_home
mkdir -p "$HOME/lun"
multiuser_enabled() { return 0; }
subscription_agent_enabled() { return 0; }
multiuser_clear_legacy_subscription_autostart() { :; }
multiuser_config_value() { printf '443\n'; }
valid_port_value() { return 0; }
sleep() { :; }
yellow_line() { :; }
green_line() { :; }
red_line() { :; }
apply_lun_firewall_rules() { :; }

owned_busybox_stopped=no
mapped_public_port() { printf '%s\n' "$1"; }
port_reserved() { return 1; }
stop_subscription_service() { owned_busybox_stopped=yes; }
port_owner_lines() { if [[ $owned_busybox_stopped != yes ]]; then printf 'tcp LISTEN\n'; fi; }
multiuser_prepare_service_port
port_owner_lines() { printf 'udp UNCONN\n'; }
multiuser_prepare_service_port

stop_subscription_service() { :; }
port_owner_lines() { printf 'tcp LISTEN\n'; }
select_subscription_port() { printf '12344\n'; }
mapped_public_port() { printf '51286\n'; }
is_nat_mode() { return 0; }
captured_port_update=
multiuser_cmd() { captured_port_update="$*"; }
multiuser_prepare_service_port
[[ $captured_port_update == "set-subscription-port --port 12344 --public-port 51286" ]]
multiuser_prepare_service_port staged-core-upgrade
[[ $captured_port_update == "set-subscription-port --port 12344 --public-port 51286 --staged-core-upgrade" ]]

select_subscription_port() { return 1; }
! multiuser_prepare_service_port
rm -rf "$service_test_home"
HOME=$original_home

eval "$(extract_shell_function cluster_show_subscription_links)"
cluster_refresh_profiles() { :; }
cluster_refresh_profiles_async() { :; }
multiuser_enabled() { return 1; }
subscription_agent_enabled() { return 1; }
subscription_direct_domain() { :; }
client_port() { [[ $1 == 443 ]] && printf '50000\n' || printf '%s\n' "$1"; }
cluster_cmd() {
  [[ $* == "--json profiles" ]] || return 1
  printf '%s\n' '[{"name":"全部节点","token":"test-token"}]'
}
HOME=$(mktemp -d)
mkdir -p "$HOME/lun"
printf '%s\n' '192.0.2.10' > "$HOME/lun/server_ip.log"
printf '%s\n' '443' > "$HOME/lun/subport.log"
cluster_links=$(cluster_show_subscription_links)
[[ $cluster_links == *'http://192.0.2.10:50000/test-token/jhsub.txt'* ]]
rm -rf "$HOME"
HOME=$original_home

# 清空记录仅接受显式回车；取消、其他文字和输入中断均不得执行清空。
(
  eval "$(extract_shell_function visit_monitor_maintenance_ui)"
  LUN_RED= LUN_RESET=
  ui_title() { :; }
  visit_monitor_status_ui() { :; }
  yellow_line() { :; }
  red_line() { :; }
  ui_pause() { :; }
  clear_calls=0
  multiuser_cmd() {
    [[ $* == 'visit-clear --confirm CLEAR' ]]
    clear_calls=$((clear_calls + 1))
  }
  visit_monitor_maintenance_ui <<< $'3\n\n0' > /dev/null
  [[ $clear_calls -eq 1 ]]
  clear_calls=0
  visit_monitor_maintenance_ui <<< $'3\n0\n0' > /dev/null
  visit_monitor_maintenance_ui <<< $'3\nwrong\n0' > /dev/null
  visit_monitor_maintenance_ui < <(printf '3\n') > /dev/null
  [[ $clear_calls -eq 0 ]]
)

echo "multi-user shell helper tests passed"
