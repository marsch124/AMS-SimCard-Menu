# The modem's web interface (reference)

Modem: 4G pocket modem, web title "4G Hostless Modem", ZTE-style "goform" firmware (Skyworth/SZXF).
Source: the modem's own page scripts (facts only). Code: `Core/Sources/SimCardCore/ModemAPI.swift`.
A pretend modem for checks: `python3 Tools/fake-modem.py` (port 8188, password `test-password`).

## Reading
`GET /goform/goform_get_cmd_process?isTest=false&cmd=a,b,c&multi_data=1` with header
`Referer: http://<modem>/index.html`. Answer: flat JSON of strings. Some names are asked alone
without `multi_data` (as the page does): `sms_data_total`, `station_list`, `lan_station_list`,
`hostNameList`, `ussd_write_flag`, `ussd_data_info`, `sms_cmd_status_info`.

## Changing
`POST /goform/goform_set_cmd_process`, form-encoded: `isTest=false&goformId=NAME&...`.
Answer `{"result":"success"}` (other words the scripts know: `failure`, `fail`, `processing`, `noexist`, `exist`).

## Sign-in
`goformId=LOGIN&password=<Base64>`. Result `0` or `4` = in, `1` = failed, `2` = another user is in,
`3` = wrong password. A read of `loginfo` is `ok` when signed in. After 5 wrong tries the modem
locks sign-ins for 300 s (`psw_fail_num_str` = tries left, `login_lock_time` = seconds left).
Protected fields read as blank strings before sign-in.

## Status fields
| Field | Meaning |
|---|---|
| signalbar | signal bars, 0 to 5 (page draws bars; exact max not in the scripts) |
| network_type, sub_network_type | kind of network: "LTE", "WCDMA", "HSPA", "HSPA+", "UMTS", "GSM", "EDGE", "no_service", "limited_service" |
| network_provider, network_provider_spn, spn_name_data | operator name |
| ppp_status | `ppp_disconnected`, `ppp_connecting`, `ppp_connected`, `ppp_disconnecting` |
| internet_status, connect_status, dial_mode, ethwan_mode | wired/other connection state; dial_mode `auto_dial` / `manual_dial` |
| battery_charging | "0" not charging, anything else charging |
| battery_vol_percent | battery percent (page uses 100 when blank) |
| battery_pers | battery level for the icon when not charging: 1, 2, 3 = one, two, three bars, 4 = full, other = empty. 0 = empty |
| realtime_tx_bytes / realtime_rx_bytes | bytes sent / received since this connection started (page shows 1024-based KB/MB/GB) |
| realtime_tx_thrpt / realtime_rx_thrpt | speed in bytes per second (page multiplies by 8 for bits) |
| realtime_time | seconds connected in this session |
| monthly_tx_bytes / monthly_rx_bytes | bytes this month (the modem's own counter) |
| monthly_time | seconds connected this month |
| date_month | month number the counter belongs to |
| traffic_alined_delta | correction added by manual calibration |
| data_volume_limit_switch | "1" allowance on |
| data_volume_limit_unit | "data" or "time" |
| data_volume_limit_size | data: "<number>_<factor>", factor 1 = MB, 1024 = GB ("5_1024" = 5 GB); time: hours |
| data_volume_alert_percent | warn at this percent of the allowance |
| sta_count / m_sta_count | devices on Wi-Fi network 1 / network 2 |
| wifi_cur_state | "1" Wi-Fi radio on |
| m_ssid_enable | second Wi-Fi network on ("1") |
| SSID1 | Wi-Fi name (protected) |
| simcard_roam | "Internal" or "International" means roaming (only when there is service and a SIM) |
| roam_setting_option | "on"/"off": data allowed when roaming (also `ConnectionMode` read gives `connectionMode`, `autoConnectWhenRoaming`) |
| sms_unread_num | unread texts (the page reads `sms_dev_unread_num` too) |
| sms_received_flag | above 0 when a new text arrived |
| lte_rsrp, rssi, rscp | signal strength in dBm for 4G, "rssi" (2G), "rscp" (3G) |
| detail_cell_rsrq, detail_cell_sinr, detail_cell_id, detail_cell_pci, detail_cell_rssi | cell details (dB, dB, cell number, physical cell id, dBm) |
| imei, imsi, msisdn, ziccid | modem id, SIM id, own phone number (may be blank), SIM card number |
| wan_ipaddr, lan_ipaddr | address on the mobile side / on the modem's own network |
| cr_version, hw_version | firmware / hardware version |
| modem_main_state | `modem_init_complete` ok; `modem_sim_undetected`, `modem_waitpin`, `modem_waitpuk`, `modem_sim_destroy`, `modem_undetected`, `modem_imsi_waitnck` problems |
| pin_status | PIN state |
| WPAPSK1_encode | the Wi-Fi password as Base64 (protected; do not show or log) |

## Commands
| goformId | Parameters |
|---|---|
| LOGIN | password (Base64) |
| LOGOUT | none |
| CONNECT_NETWORK / DISCONNECT_NETWORK | none; then poll ppp_status (page waits up to 10 s) |
| REBOOT_DEVICE / TURN_OFF_DEVICE | none |
| SET_WIFI_INFO | wifiEnabled = 1 or 0 (off sends only this; on, the page also sends m_ssid_enable) |
| SET_CONNECTION_MODE | ConnectionMode = auto_dial / manual_dial, roam_setting_option = on / off (page sends both) |
| SET_BEARER_PREFERENCE | BearerPreference = NETWORK_auto, Only_LTE, Only_WCDMA, Only_GSM |
| USSD_PROCESS | USSD_operator = ussd_send + USSD_send_number; ussd_reply + USSD_reply_number; ussd_cancel |
| SEND_SMS | Number, sms_time (yy;MM;dd;HH;mm;ss;+hours), MessageBody (hex UTF-16), ID=-1, encode_type (GSM7_default / UNICODE) |
| DELETE_SMS | msg_id = "id;id;" |
| SET_MSG_READ | msg_id = "id;id;", tag = 0 |
| DATA_LIMIT_SETTING | data_volume_limit_switch; if "1": data_volume_limit_unit, data_volume_limit_size, data_volume_alert_percent |
| FLOW_CALIBRATION_MANUAL | calibration_way = data or time, data (MB), time |

Other ids exist in the scripts and are NOT used by the app: APN_PROC_EX, SET_NETWORK, SCAN_NETWORK,
RESTORE_FACTORY_SETTINGS, WIFI_MAC_FILTER, WLAN_SET_STA_DISCON, ADD_DEVICE, DEL_DEVICE, EDIT_HOSTNAME, SAVE_SMS, ALL_DELETE_SMS and others.

### Text messages
`cmd=sms_data_total&page=0&data_per_page=500&mem_store=1&tags=10&order_by=order by id desc`
(mem_store 0 = SIM, 1 = modem memory; tags 10 = all). Answer `{"messages":[{id, number, content, date, tag, draft_group_id, received_all_concat_sms}]}`.
`content` = hex, 4 digits per UTF-16 unit (tab and NUL are dropped by the page). `date` = `yy,MM,dd,HH,mm,ss,+tz` (page shows it as 20yy/MM/dd, tz ignored).
Tags: 0 read, 1 unread, 2 sent, 3 sent (treated as sent; likely failed), 4 draft. The firmware joins long messages itself
(`received_all_concat_sms` "0" = not all parts yet). After SEND_SMS / DELETE_SMS the page polls
`sms_cmd_status_info&sms_cmd=4` (send) or `6` (delete): `sms_cmd_status_result` "3" done, "2" failed.

### USSD
After USSD_PROCESS success, poll `ussd_write_flag` every second: 15 waiting, 16 answered, 13 cancelled, 1 no service,
3 / 4 / unknown timeout, 10 retry, 99 unsupported, 41 operation not supported, 2 ended by network.
On 16 read `ussd_data_info`: `ussd_data` (hex UTF-16), `ussd_action`, `ussd_dcs`.

### Devices
`station_list` and `lan_station_list`: `[{mac_addr, hostname, ip_addr}]` (station_list also has timestamp, duration, rx, tx).
Blank hostname = unknown.

## Not found in the scripts / uncertain
- Max of `signalbar` (assumed 5) and exact scale of `battery_pers` 0 (assumed empty).
- `ussd_action` values: assumed 3GPP (0 done, 1 reply wanted, 2 ended by network); the page's HTML is not in the scripts.
- `ussd_dcs` is ignored by the page; it always decodes `ussd_data` as hex UTF-16.
- Emoji when sending: the page writes a letter outside the basic plane as ONE 5-digit hex number, which its own reader cannot decode.
  The app writes standard surrogate pairs (two 4-digit units); unproven on the real modem.
- GSM7_default texts are still sent as hex UTF-16; the modem converts. Counting of 160/70 letter limits is not modelled.
- Unit of the `time` value in FLOW_CALIBRATION_MANUAL (the page divides by 60 for one unit).
- Tag 3 meaning, and the exact list format of `hostNameList` (the page reads `hostNameList` or `devices`).
- `wifiEnabled` alone worked in the page for off; for on the page also sends `m_ssid_enable` — whether it is required is unknown.
- Whether `ussd_data_info` and the device lists accept `multi_data=1` (the page does not send it).
- Time zone in `sms_time`: whole hours as the page writes them; half-hour zones untested.
