package campus_ops

import std.env.*
import std.collection.*

class EndInput <: Exception {}
func ask(prompt: String): String {
    print(prompt + " > ")
    if (let Some(v) <- getStdIn().readln()) {return v.trimAscii()}
    throw EndInput()
}
func number(title: String): Int64 {
    while (true) {try {return idOf(ask(title + " (1–999999)"))} catch (e: RuleError) {println(e.message)}}
    return 0
}
func nonempty(title: String): String {
    while (true) {try {return required(ask(title))} catch (e: RuleError) {println(e.message)}}
    return ""
}
func choice<T>(title: String, options: Array<T>, label: (T)->String, optional: Bool): String {
    let names = ArrayList<String>()
    for (v in options) {names.add(label(v))}
    let hint = String.join(names.toArray(), delimiter: "/")
    while (true) {
        let s = ask(title + " [" + hint + "]" + if (optional) {"（可留空）"} else {""})
        if (optional && s.isEmpty()) {return s}
        for (name in names) {if (s == name) {return s}}
        println("请从列出的选项中输入。")
    }
    return ""
}
func readDevice(): Device {
    let id = number("设备编号"); let name = nonempty("设备名称")
    let kind = choice("设备类型",kinds,{v => v.label()},false)
    let b = choice("安装楼栋",buildings,{v => v.label()},false)
    let h = choice("设备状态",healths,{v => v.label()},false)
    while (true) {
        try {return Device([id.toString(),name,kind,b,h,dateOf(ask("安装日期 YYYY-MM-DD"))])}
        catch (e: RuleError) {println(e.message)}
    }
    throw EndInput()
}
func findDevices(r: Records): Unit {
    let k = choice("类型",kinds,{v => v.label()},true)
    let h = choice("状态",healths,{v => v.label()},true)
    let b = choice("楼栋",buildings,{v => v.label()},true)
    println("设备 ID  |  名称  |  类型  |  楼栋  |  状态  |  日期")
    var count = 0
    for (d in r.devices) {
        if ((k.isEmpty() || k == d.kind.label()) && (h.isEmpty() || h == d.health.label()) &&
            (b.isEmpty() || b == d.building.label())) {println(columns(d.fields())); count++}
    }
    println("匹配 " + count.toString() + " 台")
}
func readTicket(r: Records): Ticket {
    let id = number("工单编号")
    let d = number("关联设备编号"); r.get(d)
    let issue = nonempty("故障描述"); let who = nonempty("上报人")
    let p = choice("工单状态",phases,{v => v.label()},false)
    return Ticket([id.toString(),d.toString(),issue,who,p])
}
func menu(): Unit {
    var r = loadRecords(true)
    while (true) {
        println("\n设备  1 新增  2 修改  3 删除  4 组合查询")
        println("工单  5 新增  6 变更状态  7 查询  8 删除")
        println("数据  9 重新导入  10 导出 CSV  11 异常告警  12 统计报表  0 退出")
        try {
            match (ask("选择功能")) {
                case "1" => r.add(readDevice()); saveRecords(r); println("设备已保存")
                case "2" =>
                    let d = r.get(number("设备编号"))
                    let h = choice("新状态",healths,{v => v.label()},true)
                    let b = choice("新楼栋",buildings,{v => v.label()},true)
                    if (!h.isEmpty()) {d.health = pick(h,healths,{v => v.label()})}
                    if (!b.isEmpty()) {d.building = pick(b,buildings,{v => v.label()})}
                    saveRecords(r); println("设备已更新")
                case "3" =>
                    let id = number("删除设备编号"); r.get(id)
                    if (ask("同时移除该设备的终态工单，输入 Y 确认") == "Y") {
                        r.removeDevice(id); saveRecords(r); audit("operation.log","删除设备 " + id.toString()); println("设备已删除")
                    }
                case "4" => findDevices(r)
                case "5" => r.add(readTicket(r)); saveRecords(r); println("工单已保存")
                case "6" =>
                    let id = number("工单编号"); r.ticket(id)
                    let p = choice("新状态",phases,{v => v.label()},false)
                    r.change(id,pick(p,phases,{v => v.label()})); saveRecords(r); println("工单状态已更新")
                case "7" =>
                    let filter = ask("输入工单编号，留空列出全部")
                    println("工单 ID  |  设备 ID  |  故障描述  |  上报人  |  状态")
                    if (filter.isEmpty()) {for (t in r.tickets) {println(columns(t.fields()))}}
                    else {println(columns(r.ticket(idOf(filter)).fields()))}
                case "8" =>
                    let id = number("删除工单编号"); r.ticket(id)
                    if (ask("输入 Y 确认") == "Y") {r.removeTicket(id); saveRecords(r); audit("operation.log","删除工单 " + id.toString())}
                case "9" => r = loadRecords(false)
                case "10" => saveRecords(r); println("已导出 device.csv 和 workorder.csv")
                case "11" => writeAlerts(r)
                case "12" => report(r)
                case "0" => return
                case _ => println("无效菜单编号，请重新选择。")
            }
        } catch (e: RuleError) {println("业务提示：" + e.message)}
    }
}
main(args: Array<String>): Int64 {
    try {
        if (args.size == 1 && args[0] == "--report") {report(loadRecords(false))}
        else if (args.isEmpty()) {menu()}
        else {println("用法：campus_ops [--report]"); return 2}
        return 0
    } catch (_: EndInput) {println("输入结束，已退出。"); return 0}
    catch (e: Exception) {println("运行失败：" + e.message); return 1}
}

