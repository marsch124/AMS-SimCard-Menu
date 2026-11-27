#!/usr/bin/env python3
"""A pretend 4G pocket modem for checks. Invented values only. Standard library only.

  python3 Tools/fake-modem.py [--port 8188] [--state low-battery|offline|nearly-used]

Password for LOGIN: test-password. Protected fields are blank until logged in.
"""
import argparse, base64, json, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

PASSWORD = "test-password"
LOCK = threading.Lock()

def enc(text):
    return "".join("%04X" % u for u in
                   __import__("struct").unpack("<%dH" % (len(text.encode("utf-16-le")) // 2), text.encode("utf-16-le")))

def dec(hexs):
    raw = bytes(int(hexs[i:i + 2], 16) for i in range(0, len(hexs) - len(hexs) % 2, 2))
    return raw.decode("utf-16-be", errors="replace")

STATE = {
    "signalbar": "4", "network_type": "LTE", "sub_network_type": "LTE", "network_provider": "Invented Mobile",
    "ppp_status": "ppp_connected", "battery_charging": "0", "battery_vol_percent": "72", "battery_pers": "3",
    "realtime_tx_bytes": "1048576", "realtime_rx_bytes": "10485760", "realtime_tx_thrpt": "2048",
    "realtime_rx_thrpt": "20480", "realtime_time": "600", "monthly_tx_bytes": "524288000",
    "monthly_rx_bytes": "2147483648", "monthly_time": "86400", "sta_count": "3", "wifi_cur_state": "1",
    "simcard_roam": "Home", "sms_unread_num": "1", "lte_rsrp": "-95", "detail_cell_rsrq": "-10",
    "detail_cell_sinr": "12", "detail_cell_id": "12345678", "detail_cell_pci": "101", "rssi": "-65",
    "imei": "350000000000000", "msisdn": "+34600000000", "wan_ipaddr": "10.20.30.40",
    "cr_version": "FAKE_V1.0", "hw_version": "HW1", "modem_main_state": "modem_init_complete",
    "SSID1": "FakeModem-1234", "m_ssid_enable": "0", "dial_mode": "auto_dial", "ConnectionMode": "auto_dial",
    "roam_setting_option": "off", "BearerPreference": "NETWORK_auto", "lan_ipaddr": "192.168.188.1",
    "data_volume_limit_switch": "1", "data_volume_limit_unit": "data", "data_volume_limit_size": "5_1024",
    "data_volume_alert_percent": "90", "date_month": "11", "pin_status": "0",
    "psw_fail_num_str": "5", "login_lock_time": "0", "ussd_write_flag": "13",
}
PROTECTED = {"imei", "msisdn", "wan_ipaddr", "sms_unread_num", "lte_rsrp", "detail_cell_rsrq", "detail_cell_sinr",
             "detail_cell_id", "detail_cell_pci", "rssi", "SSID1", "lan_ipaddr", "realtime_tx_bytes",
             "realtime_rx_bytes", "monthly_tx_bytes", "monthly_rx_bytes", "monthly_time", "realtime_time",
             "realtime_tx_thrpt", "realtime_rx_thrpt"}
SESSION = {"logged_in": False, "unreachable_until": 0.0, "fails": 0, "lock_until": 0.0, "ussd_action": "0",
           "ussd_data": ""}
MESSAGES = [
    {"id": "3", "number": "+34600000000", "text": "Your data pack renews on Friday. Ångström café ñ", "date": "26,11,26,18,30,00,+1", "tag": "1"},
    {"id": "2", "number": "+46700000000", "text": "Hej! Ses vi ikväll? \U0001F600", "date": "26,11,25,09,15,30,+1", "tag": "0"},
    {"id": "1", "number": "+34600000000", "text": "Thanks, got it", "date": "26,11,24,12,00,00,+1", "tag": "2"},
]
DEVICES = [
    {"mac_addr": "AA:BB:CC:00:00:01", "hostname": "Kitchen iPad", "ip_addr": "192.168.188.20"},
    {"mac_addr": "AA:BB:CC:00:00:02", "hostname": "Living room Mac", "ip_addr": "192.168.188.21"},
    {"mac_addr": "AA:BB:CC:00:00:03", "hostname": "", "ip_addr": "192.168.188.22"},
]

def apply_preset(name):
    if name == "low-battery":
        STATE.update(battery_vol_percent="9", battery_pers="1", battery_charging="0")
    elif name == "offline":
        STATE.update(ppp_status="ppp_disconnected", signalbar="0", network_type="no_service", sub_network_type="")
    elif name == "nearly-used":
        STATE.update(monthly_rx_bytes="5100000000", monthly_tx_bytes="100000000")

def tick():
    if STATE["ppp_status"] == "ppp_connected":
        STATE["realtime_tx_bytes"] = str(int(STATE["realtime_tx_bytes"]) + 4096)
        STATE["realtime_rx_bytes"] = str(int(STATE["realtime_rx_bytes"]) + 40960)
        STATE["monthly_tx_bytes"] = str(int(STATE["monthly_tx_bytes"]) + 4096)
        STATE["monthly_rx_bytes"] = str(int(STATE["monthly_rx_bytes"]) + 40960)
        STATE["realtime_time"] = str(int(STATE["realtime_time"]) + 2)

def get_values(fields):
    out = {}
    for f in fields:
        if f == "loginfo":
            out[f] = "ok" if SESSION["logged_in"] else ""
        elif f in PROTECTED and not SESSION["logged_in"]:
            out[f] = ""
        else:
            out[f] = STATE.get(f, "")
    return out

class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def reply(self, obj, code=200):
        data = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def refused(self):
        self.send_response(503); self.send_header("Content-Length", "0"); self.end_headers()

    def do_GET(self):
        url = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(url.query, keep_blank_values=True).items()}
        with LOCK:
            print("GET ", url.path, q.get("cmd", ""), flush=True)
            if time.time() < SESSION["unreachable_until"]:
                return self.refused()
            if url.path != "/goform/goform_get_cmd_process":
                return self.reply({"error": "not found"}, 404)
            if "index.html" not in self.headers.get("Referer", ""):
                return self.reply({"result": "failure"}, 403)
            tick()
            cmd = q.get("cmd", "")
            if cmd == "sms_data_total":
                if not SESSION["logged_in"]:
                    return self.reply({"messages": []})
                return self.reply({"messages": [
                    {"id": m["id"], "number": m["number"], "content": enc(m["text"]), "date": m["date"],
                     "tag": m["tag"], "draft_group_id": "", "received_all_concat_sms": "1"} for m in MESSAGES]})
            if cmd in ("station_list", "lan_station_list", "hostNameList"):
                return self.reply({cmd: DEVICES if SESSION["logged_in"] else []})
            if cmd == "ussd_data_info":
                return self.reply({"ussd_data": enc(SESSION["ussd_data"]), "ussd_action": SESSION["ussd_action"],
                                   "ussd_dcs": "72"})
            if cmd == "sms_cmd_status_info":
                return self.reply({"sms_cmd": q.get("sms_cmd", ""), "sms_cmd_status_result": "3"})
            fields = [f for f in cmd.split(",") if f]
            if "login_lock_time" in fields:
                STATE["login_lock_time"] = str(max(0, int(SESSION["lock_until"] - time.time())))
            if "sms_unread_num" in fields:
                STATE["sms_unread_num"] = str(sum(1 for m in MESSAGES if m["tag"] == "1"))
            STATE["psw_fail_num_str"] = str(5 - SESSION["fails"])
            self.reply(get_values(fields))

    def do_POST(self):
        url = urlparse(self.path)
        length = int(self.headers.get("Content-Length", "0") or 0)
        form = {k: v[0] for k, v in parse_qs(self.rfile.read(length).decode(), keep_blank_values=True).items()}
        gid = form.get("goformId", "")
        with LOCK:
            print("POST", url.path, gid, {k: v for k, v in form.items() if k not in ("password", "isTest", "goformId")}, flush=True)
            if time.time() < SESSION["unreachable_until"]:
                return self.refused()
            ok = {"result": "success"}
            if gid == "LOGIN":
                if time.time() < SESSION["lock_until"]:
                    return self.reply({"result": "1"})
                try:
                    good = base64.b64decode(form.get("password", "")).decode() == PASSWORD
                except Exception:
                    good = False
                if good:
                    SESSION["logged_in"] = True; SESSION["fails"] = 0
                    return self.reply({"result": "0"})
                SESSION["fails"] += 1
                if SESSION["fails"] >= 5:
                    SESSION["lock_until"] = time.time() + 300
                return self.reply({"result": "3"})
            if not SESSION["logged_in"]:
                return self.reply({"result": "failure"})
            if gid == "LOGOUT":
                SESSION["logged_in"] = False
            elif gid == "CONNECT_NETWORK":
                STATE["ppp_status"] = "ppp_connected"; STATE["signalbar"] = "4"
            elif gid == "DISCONNECT_NETWORK":
                STATE["ppp_status"] = "ppp_disconnected"
            elif gid == "REBOOT_DEVICE":
                SESSION["unreachable_until"] = time.time() + 8; SESSION["logged_in"] = False
            elif gid == "TURN_OFF_DEVICE":
                SESSION["unreachable_until"] = time.time() + 3600; SESSION["logged_in"] = False
            elif gid == "SET_WIFI_INFO":
                STATE["wifi_cur_state"] = form.get("wifiEnabled", STATE["wifi_cur_state"])
                if "m_ssid_enable" in form: STATE["m_ssid_enable"] = form["m_ssid_enable"]
            elif gid == "SET_CONNECTION_MODE":
                STATE["ConnectionMode"] = STATE["dial_mode"] = form.get("ConnectionMode", "auto_dial")
                STATE["roam_setting_option"] = form.get("roam_setting_option", "off")
            elif gid == "SET_BEARER_PREFERENCE":
                STATE["BearerPreference"] = form.get("BearerPreference", "NETWORK_auto")
                STATE["network_type"] = {"Only_LTE": "LTE", "Only_WCDMA": "WCDMA", "Only_GSM": "GSM"}.get(
                    STATE["BearerPreference"], "LTE")
            elif gid == "USSD_PROCESS":
                op = form.get("USSD_operator", "")
                if op == "ussd_cancel":
                    STATE["ussd_write_flag"] = "13"
                else:
                    code = form.get("USSD_send_number") or form.get("USSD_reply_number", "")
                    STATE["ussd_write_flag"] = "16"
                    SESSION["ussd_data"] = "Balance: 12.50 EUR. Reply 1 for details" if op == "ussd_send" else "Details for " + code
                    SESSION["ussd_action"] = "1" if op == "ussd_send" else "0"
            elif gid == "SEND_SMS":
                MESSAGES.insert(0, {"id": str(max(int(m["id"]) for m in MESSAGES) + 1), "number": form.get("Number", ""),
                                    "text": dec(form.get("MessageBody", "")), "date": form.get("sms_time", "").replace(";", ","), "tag": "2"})
            elif gid == "DELETE_SMS":
                gone = [i for i in form.get("msg_id", "").split(";") if i]
                MESSAGES[:] = [m for m in MESSAGES if m["id"] not in gone]
            elif gid == "SET_MSG_READ":
                ids = [i for i in form.get("msg_id", "").split(";") if i]
                for m in MESSAGES:
                    if m["id"] in ids and m["tag"] == "1": m["tag"] = "0"
            elif gid == "DATA_LIMIT_SETTING":
                STATE["data_volume_limit_switch"] = form.get("data_volume_limit_switch", "0")
                for k in ("data_volume_limit_unit", "data_volume_limit_size", "data_volume_alert_percent"):
                    if k in form: STATE[k] = form[k]
            elif gid == "FLOW_CALIBRATION_MANUAL":
                if form.get("calibration_way") == "data":
                    mb = int(form.get("data", "0") or 0)
                    STATE["monthly_rx_bytes"] = str(mb * 1048576); STATE["monthly_tx_bytes"] = "0"
                else:
                    STATE["monthly_time"] = form.get("time", "0")
            else:
                ok = {"result": "failure"}
            self.reply(ok)

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--port", type=int, default=8188)
    p.add_argument("--state", choices=["low-battery", "offline", "nearly-used"])
    a = p.parse_args()
    if a.state:
        apply_preset(a.state)
    print("fake modem on http://127.0.0.1:%d  (password: %s)" % (a.port, PASSWORD), flush=True)
    ThreadingHTTPServer(("127.0.0.1", a.port), Handler).serve_forever()

if __name__ == "__main__":
    main()
