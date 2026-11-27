import XCTest
@testable import SimCardCore

final class ModemAPITests: XCTestCase {
    private func json(_ text: String) -> Data { Data(text.utf8) }

    func testGetPathEncodesFields() {
        XCTAssertEqual(ModemAPI.getPath(fields: ["a", "b"]),
                       "/goform/goform_get_cmd_process?isTest=false&cmd=a%2Cb&multi_data=1")
        XCTAssertFalse(ModemAPI.getPath(fields: ["station_list"], multiData: false).contains("multi_data"))
    }

    func testLoginBodyIsBase64() {
        let body = ModemAPI.body(ModemAPI.login(password: "test-password"))
        XCTAssertEqual(body, "isTest=false&goformId=LOGIN&password=dGVzdC1wYXNzd29yZA%3D%3D")
    }

    func testSimpleCommandBodies() {
        XCTAssertEqual(ModemAPI.body(ModemAPI.connect()), "isTest=false&goformId=CONNECT_NETWORK")
        XCTAssertEqual(ModemAPI.body(ModemAPI.disconnect()), "isTest=false&goformId=DISCONNECT_NETWORK")
        XCTAssertEqual(ModemAPI.body(ModemAPI.restart()), "isTest=false&goformId=REBOOT_DEVICE")
        XCTAssertEqual(ModemAPI.body(ModemAPI.turnOff()), "isTest=false&goformId=TURN_OFF_DEVICE")
        XCTAssertEqual(ModemAPI.body(ModemAPI.logout()), "isTest=false&goformId=LOGOUT")
    }

    func testWifiConnectionModeAndNetworkType() {
        XCTAssertEqual(ModemAPI.body(ModemAPI.wifi(on: false)), "isTest=false&goformId=SET_WIFI_INFO&wifiEnabled=0")
        XCTAssertEqual(ModemAPI.body(ModemAPI.roaming(on: true, keepingAutoDial: true)),
                       "isTest=false&goformId=SET_CONNECTION_MODE&ConnectionMode=auto_dial&roam_setting_option=on")
        XCTAssertEqual(ModemAPI.body(ModemAPI.dialMode(auto: false, keepingRoaming: false)),
                       "isTest=false&goformId=SET_CONNECTION_MODE&ConnectionMode=manual_dial&roam_setting_option=off")
        XCTAssertEqual(ModemAPI.networkType(.fourGOnly).fields["BearerPreference"], "Only_LTE")
        XCTAssertEqual(ModemAPI.networkType(.automatic).fields["BearerPreference"], "NETWORK_auto")
        XCTAssertEqual(ModemAPI.networkType(.threeGOnly).fields["BearerPreference"], "Only_WCDMA")
    }

    func testUSSDCommands() {
        XCTAssertEqual(ModemAPI.body(ModemAPI.ussdSend(code: "*#100#")),
                       "isTest=false&goformId=USSD_PROCESS&USSD_operator=ussd_send&USSD_send_number=%2A%23100%23")
        XCTAssertEqual(ModemAPI.ussdReply(text: "1").fields["USSD_reply_number"], "1")
        XCTAssertEqual(ModemAPI.ussdCancel().fields["USSD_operator"], "ussd_cancel")
    }

    func testSmsSendBody() {
        let zone = TimeZone(secondsFromGMT: 3600)!
        let date = Calendar(identifier: .gregorian).date(
            from: DateComponents(timeZone: zone, year: 2026, month: 11, day: 27, hour: 9, minute: 5, second: 7))!
        let c = ModemAPI.smsSend(to: "+34600000000", text: "Hej å", at: date, timeZone: zone)
        XCTAssertEqual(c.goformId, "SEND_SMS")
        XCTAssertEqual(c.fields["Number"], "+34600000000")
        XCTAssertEqual(c.fields["sms_time"], "26;11;27;09;05;07;+1")
        XCTAssertEqual(c.fields["MessageBody"], "00480065006A002000E5")
        XCTAssertEqual(c.fields["encode_type"], "GSM7_default")
        XCTAssertEqual(c.fields["ID"], "-1")
        XCTAssertEqual(ModemAPI.smsSend(to: "1", text: "Hi \u{1F600}", at: date, timeZone: zone).fields["encode_type"], "UNICODE")
        XCTAssertEqual(ModemAPI.smsSend(to: "1", text: "ok á", at: date, timeZone: zone).fields["encode_type"], "UNICODE")
    }

    func testSmsDeleteReadAndCounters() {
        XCTAssertEqual(ModemAPI.smsDelete(ids: ["3", "5"]).fields["msg_id"], "3;5;")
        let read = ModemAPI.smsMarkRead(ids: ["7"])
        XCTAssertEqual(read.fields, ["msg_id": "7;", "tag": "0"])
        XCTAssertEqual(ModemAPI.dataLimit(.megabytes(5120, alertPercent: 90)).fields["data_volume_limit_size"], "5_1024")
        XCTAssertEqual(ModemAPI.dataLimit(.megabytes(500, alertPercent: 80)).fields["data_volume_limit_size"], "500_1")
        XCTAssertEqual(ModemAPI.dataLimit(.off).fields, ["data_volume_limit_switch": "0"])
        XCTAssertEqual(ModemAPI.resetCounters().fields["calibration_way"], "data")
    }

    func testMessageDecodingWithLettersAndEmoji() {
        // "Hej å ä ö ñ " + emoji, as hex UTF-16 units; the emoji is a surrogate pair.
        let text = "Hej åäö ñ \u{1F600}"
        XCTAssertEqual(Messages.decode(Messages.encode(text)), text)
        let sample = json("""
        {"messages":[
         {"id":"4","number":"+34600000000","content":"\(Messages.encode(text))","date":"26,11,27,09,05,07,+1","tag":"1","draft_group_id":"","received_all_concat_sms":"1"},
         {"id":"9","number":"+46700000000","content":"004F004B","date":"26,11,27,10,00,00,+1","tag":"2","draft_group_id":"","received_all_concat_sms":"1"}
        ]}
        """)
        let list = Messages.parse(sample)
        XCTAssertEqual(list.map(\.id), ["9", "4"])
        XCTAssertEqual(list[0].text, "OK")
        XCTAssertFalse(list[0].incoming)
        XCTAssertEqual(list[1].text, text)
        XCTAssertTrue(list[1].unread)
        XCTAssertTrue(list[1].incoming)
    }

    func testDateParsing() {
        let date = Messages.parseDate("26,11,27,09,05,07,+1")!
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let c = utc.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        XCTAssertEqual([c.year, c.month, c.day, c.hour, c.minute, c.second], [2026, 11, 27, 8, 5, 7])
        XCTAssertNil(Messages.parseDate("bad"))
    }

    func testUSSDParsing() {
        XCTAssertEqual(USSD.flag(["ussd_write_flag": "15"]), .waiting)
        XCTAssertEqual(USSD.flag(["ussd_write_flag": "16"]), .answered)
        XCTAssertEqual(USSD.flag(["ussd_write_flag": "4"]), .timedOut)
        let fields = ["ussd_data": Messages.encode("Balance 12 EUR"), "ussd_action": "1"]
        XCTAssertEqual(USSD.parseAnswer(fields), "Balance 12 EUR")
        XCTAssertTrue(USSD.needsReply(fields))
        XCTAssertNil(USSD.parseAnswer(["ussd_data": ""]))
    }

    func testDeviceList() {
        let list = ConnectedDevice.parse(json("""
        {"station_list":[{"mac_addr":"AA:BB:CC:00:00:01","hostname":"Kitchen iPad","ip_addr":"192.168.188.20"},
                         {"mac_addr":"AA:BB:CC:00:00:02","hostname":"","ip_addr":"192.168.188.21"}]}
        """))
        XCTAssertEqual(list.count, 2)
        XCTAssertEqual(list[0], ConnectedDevice(name: "Kitchen iPad", mac: "AA:BB:CC:00:00:01", ip: "192.168.188.20"))
        XCTAssertEqual(list[1].name, "Unknown")
    }

    func testSetAnswersAndLogin() {
        XCTAssertTrue(ModemAPI.succeeded(json(#"{"result":"success"}"#)))
        XCTAssertFalse(ModemAPI.succeeded(json(#"{"result":"failure"}"#)))
        XCTAssertFalse(ModemAPI.succeeded(json("not json")))
        XCTAssertEqual(ModemAPI.loginResult(json(#"{"result":"0"}"#)), .ok)
        XCTAssertEqual(ModemAPI.loginResult(json(#"{"result":"4"}"#)), .ok)
        XCTAssertEqual(ModemAPI.loginResult(json(#"{"result":"3"}"#)), .wrongPassword)
        XCTAssertEqual(ModemAPI.loginResult(json(#"{"result":"2"}"#)), .otherUser)
        XCTAssertEqual(ModemAPI.loginResult(json(#"{"result":"1"}"#)), .lockedOrFailed)
    }
}
