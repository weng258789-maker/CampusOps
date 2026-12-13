package campus_ops

import std.collection.*
import std.sort.*

class BuildingStats {
    let name: String
    var total: Int64 = 0
    var faults: Int64 = 0
    init(name: String) {this.name = name}
}
func columns(fields: Array<String>): String {String.join(fields, delimiter: "  |  ")}
func report(r: Records): Unit {
    let groups = ArrayList<BuildingStats>()
    let lookup = HashMap<String,BuildingStats>()
    let counts = HashMap<Int64,Int64>()
    let byPhase = HashMap<String,Int64>()
    for (b in buildings) {let g = BuildingStats(b.label()); groups.add(g); lookup[g.name] = g}
    for (p in phases) {byPhase[p.label()] = 0}
    for (d in r.devices) {
        let g = lookup[d.building.label()]; g.total++
        if (d.health.label() == "故障") {g.faults++}
        counts[d.id] = 0
    }
    for (t in r.tickets) {counts[t.device]++; byPhase[t.phase.label()]++}
    sort(groups, by: {a,b =>
        if (a.faults != b.faults) {b.faults.compare(a.faults)}
        else {a.name.compare(b.name)}
    })
    println("\n智慧校园设备运维统计报表")
    println("设备 " + r.devices.size.toString() + " 台 / 工单 " + r.tickets.size.toString() + " 张")
    println("\n楼栋  |  设备数  |  故障数")
    for (g in groups) {println(columns([g.name,g.total.toString(),g.faults.toString()]))}
    println("\n工单状态  |  数量")
    for (p in phases) {println(columns([p.label(),byPhase[p.label()].toString()]))}
    println("\n设备 ID  |  设备名称  |  上报工单数")
    let ranked = ArrayList<Device>(r.devices)
    sort(ranked, by: {a,b => if (counts[a.id] != counts[b.id]) {counts[b.id].compare(counts[a.id])} else {a.id.compare(b.id)}})
    for (d in ranked) {println(columns([d.id.toString(),d.name,counts[d.id].toString()]))}
}
