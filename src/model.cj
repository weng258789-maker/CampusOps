package campus_ops

import std.collection.*
import std.convert.*

class RuleError <: Exception {
    init(message: String) { super(message) }
}

enum Kind { | Gate | Camera | Sensor | Broadcast
    func label(): String { match (this) {
        case Gate => "门禁"
        case Camera => "摄像头"
        case Sensor => "温湿度传感器"
        case Broadcast => "广播设备"
    } }
}
enum Building { | Teaching | Library | Lab | Dorm
    func label(): String { match (this) {
        case Teaching => "教学楼"
        case Library => "图书馆"
        case Lab => "实验楼"
        case Dorm => "宿舍楼"
    } }
}
enum Health { | Normal | Fault | Offline
    func label(): String { match (this) {
        case Normal => "正常"
        case Fault => "故障"
        case Offline => "离线"
    } }
}
enum Phase { | Pending | Active | Done | VoidOrder
    func label(): String { match (this) {
        case Pending => "待处理"
        case Active => "处理中"
        case Done => "已完结"
        case VoidOrder => "已作废"
    } }
    func terminal(): Bool { label() == "已完结" || label() == "已作废" }
}
let kinds = [Kind.Gate, Kind.Camera, Kind.Sensor, Kind.Broadcast]
let buildings = [Building.Teaching, Building.Library, Building.Lab, Building.Dorm]
let healths = [Health.Normal, Health.Fault, Health.Offline]
let phases = [Phase.Pending, Phase.Active, Phase.Done, Phase.VoidOrder]

func pick<T>(s: String, values: Array<T>, label: (T)->String): T {
    for (v in values) { if (label(v) == s) { return v } }
    throw RuleError("无效枚举值：" + s)
}
func idOf(s: String): Int64 {
    if (let Some(n) <- Int64.tryParse(s)) {
        if (n >= 1 && n <= 999999) { return n }
    }
    throw RuleError("编号必须是 1–999999 的整数：" + s)
}
func required(s: String): String {
    let t = s.trimAscii()
    if (t.isEmpty()) { throw RuleError("必填字段为空") }
    return t
}
func dateOf(s: String): String {
    let p = s.split("-")
    if (p.size != 3 || p[0].size != 4 || p[1].size != 2 || p[2].size != 2) {
        throw RuleError("日期格式应为 YYYY-MM-DD")
    }
    for (ch in s.toRuneArray()) {
        if (ch != r'-' && (ch < r'0' || ch > r'9')) { throw RuleError("日期含非法字符") }
    }
    let y = Int64.parse(p[0]); let m = Int64.parse(p[1]); let d = Int64.parse(p[2])
    let leap = y % 400 == 0 || (y % 4 == 0 && y % 100 != 0)
    let days: Array<Int64> = [31, if (leap) {29} else {28},31,30,31,30,31,31,30,31,30,31]
    if (y < 1 || m < 1 || m > 12 || d < 1 || d > days[m-1]) { throw RuleError("日期无效：" + s) }
    return s
}
class Device {
    let id: Int64; let name: String; let kind: Kind
    var building: Building; var health: Health; let installed: String
    init(fields: Array<String>) {
        if (fields.size != 6) {throw RuleError("设备需要 6 个字段")}
        id = idOf(fields[0]); name = required(fields[1])
        kind = pick(fields[2], kinds, {v => v.label()})
        building = pick(fields[3], buildings, {v => v.label()})
        health = pick(fields[4], healths, {v => v.label()}); installed = dateOf(fields[5])
    }
    func fields(): Array<String> { [id.toString(),name,kind.label(),building.label(),health.label(),installed] }
}
class Ticket {
    let id: Int64; let device: Int64; let issue: String; let reporter: String; var phase: Phase
    init(fields: Array<String>) {
        if (fields.size != 5) {throw RuleError("工单需要 5 个字段")}
        id = idOf(fields[0]); device = idOf(fields[1]); issue = required(fields[2])
        reporter = required(fields[3]); phase = pick(fields[4], phases, {v => v.label()})
    }
    func fields(): Array<String> { [id.toString(),device.toString(),issue,reporter,phase.label()] }
}
class Records {
    let devices = ArrayList<Device>()
    let tickets = ArrayList<Ticket>()
    let index = HashMap<Int64,Device>()
    let ticketIds = HashSet<Int64>()
    func add(d: Device): Unit {
        if (index.contains(d.id)) {throw RuleError("设备编号重复")}
        devices.add(d); index[d.id] = d
    }
    func add(t: Ticket): Unit {
        if (!index.contains(t.device)) {throw RuleError("关联设备不存在")}
        if (!ticketIds.add(t.id)) {throw RuleError("工单编号重复")}
        tickets.add(t)
    }
    func get(id: Int64): Device {
        if (let Some(d) <- index.get(id)) {return d}
        throw RuleError("设备不存在")
    }
    func ticket(id: Int64): Ticket {
        for (t in tickets) { if (t.id == id) {return t} }
        throw RuleError("工单不存在")
    }
    func change(id: Int64, phase: Phase): Unit {
        let t = ticket(id)
        if (phase.label() == "已完结" && t.phase.label() != "已完结") { get(t.device).health = Health.Normal }
        t.phase = phase
    }
    func removeDevice(id: Int64): Unit {
        get(id)
        for (t in tickets) {
            if (t.device == id && !t.phase.terminal()) {throw RuleError("存在未完结工单，禁止删除设备")}
        }
        // 同步移除终态工单，避免下次导入出现悬空的设备引用。
        tickets.removeIf({t => t.device == id})
        ticketIds.clear()
        for (t in tickets) {ticketIds.add(t.id)}
        devices.removeIf({d => d.id == id}); index.remove(id)
    }
    func removeTicket(id: Int64): Unit {
        ticket(id); tickets.removeIf({t => t.id == id}); ticketIds.remove(id)
    }
}
