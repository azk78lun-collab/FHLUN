#!/usr/bin/env bash
set -eo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp"
mkdir -p "$HOME/lun"
for fn in valid_port_value is_nat_mode client_port mapped_public_port inner_port_from_public \
  plain_port_pool_candidates port_pool_inner_candidates port_pool_outer_candidates \
  pool_public_for_inner pool_inner_for_public port_valid protocol_port_reserved port_reserved \
  subscription_port_available subscription_port_preferred random_subscription_port \
  select_subscription_port subscription_agent_init_single_user subscription_httpd_ready; do
  eval "$(awk -v name="$fn" '$0 ~ "^" name "\\(\\)\\{" {on=1;print;next}
      on && /^[A-Za-z_][A-Za-z_0-9]*\(\)\{/ {exit} on {print}' "$root/lun.sh")"
done
cluster_config_value(){ echo 31001; }
stop_subscription_service(){ :; }
sleep(){ :; }
port_in_use(){ return 1; }
green_line(){ :; }
cert_key_matches(){ return 1; }
multiuser_cmd(){ saved="$*"; }
echo fixture > "$HOME/lun/uuid"
echo fixture > "$HOME/lun/subtoken.log"
echo example.com > "$HOME/lun/domain"
echo 31000 > "$HOME/lun/subport.log"
vpsmode=nat ptmap='' inpool='31000 31001' outpool='51000 51001'
subscription_agent_init_single_user
[[ $saved == *'--port 31000 --public-port 51000 '* ]]
[[ $(select_subscription_port 51000) == 31000 ]]
[[ $(select_subscription_port 31001) == 31000 ]]
[[ $(select_subscription_port 31002) == 31000 ]]
port_in_use(){ [[ $1 == 31000 ]]; }
if subscription_port_available 31000; then exit 1; fi
port_in_use(){ return 1; }
if subscription_port_available 31001 || subscription_port_available 31002; then exit 1; fi
echo 31000 > "$HOME/lun/port_chain_fixture"
if select_subscription_port "" 2>/dev/null; then exit 1; fi
rm "$HOME/lun/port_chain_fixture"
ptmap='31000-31000' inpool='' outpool=''
subscription_agent_init_single_user
[[ $saved == *'--port 31000 --public-port 31000 '* ]]
vpsmode=normal
subscription_port_available 31000
if subscription_port_available 31001; then exit 1; fi
curl(){ printf '%s' "$body_fixture"; }
body_fixture=''
if subscription_httpd_ready 31000 fixture; then exit 1; fi
body_fixture='non-empty'
subscription_httpd_ready 31000 fixture
echo "Verified NAT pool, explicit identity mapping, reservations and nonempty HTTP response"
