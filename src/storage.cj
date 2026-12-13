package campus_ops

import std.collection.*
import std.fs.*
import std.io.*
import std.time.*

let devFile = "device.csv"
let jobFile = "workorder.csv"
let devHeader = "id,name,type,building,status,installed"
let jobHeader = "id,device_id,description,reporter,status"

// 每条记录占一行，双引号内允许逗号，两个双引号还原为一个。
func parseRow(line: String): Array<String> {
    let fields = ArrayList<String>()
    var value = ""; var quoted = false; var closed = false
    let chars = line.toRuneArray()
    var i: Int64 = 0
    while (i < chars.size) {
        let c = chars[i]
        if (quoted) {
            if (c == r'"') {
                if (i + 1 < chars.size && chars[i+1] == r'"') {value += "\""; i++}
                else {quoted = false; closed = true}
            } else { value += c.toString() }
        } else if (c == r',') {
            fields.add(value.trimAscii()); value = ""; closed = false
        } else if (c == r'"' && value.isEmpty() && !closed) { quoted = true }
        else if (closed || c == r'"') {throw RuleError("引号位置不合法")}
        else {value += c.toString()}
        i++
    }
    if (quoted) {throw RuleError("字段引号未闭合")}
    fields.add(value.trimAscii())
    return fields.toArray()
}

func encode(fields: Array<String>): String {
    let out = ArrayList<String>()
    for (f in fields) {out.add("\"" + f.replace("\"", "\"\"") + "\"")}
    return String.join(out.toArray(), delimiter: ",")
}

func importRows(path: String, header: String, accept: (Array<String>)->Unit): Unit {
    var ok = 0; var bad = 0; var lineNo = 1
    try (f = File(path, OpenMode.Read)) {
        let reader = StringReader(f)
        let first = reader.readln() ?? ""
        if (first.replace("\u{FEFF}", "").trimAscii() != header) {throw RuleError(path + "：缺少或不匹配的表头")}
        while (let Some(line) <- reader.readln()) {
            lineNo++
            try {accept(parseRow(line)); ok++}
            catch (e: RuleError) {bad++; println("丢弃 " + path + " 第 " + lineNo.toString() + " 行：" + e.message)}
        }
    }
    println(path + "：成功 " + ok.toString() + "，丢弃 " + bad.toString())
}

// 两张表均写好才发布提交标记。若替换中断，下次启动先完成剩余替换。
let commitMarker = ".campus-commit"
func finishCommit(): Unit {
    if (exists(commitMarker)) {
        for (p in [devFile, jobFile]) {
            if (exists(p + ".new")) {rename(p + ".new", to: p, overwrite: true)}
        }
        remove(commitMarker)
    }
}
func loadRecords(emptyAllowed: Bool): Records {
    finishCommit()
    let r = Records()
    if (emptyAllowed && !exists(devFile) && !exists(jobFile)) {return r}
    importRows(devFile, devHeader, {fields => r.add(Device(fields))})
    importRows(jobFile, jobHeader, {fields => r.add(Ticket(fields))})
    return r
}
func saveRecords(r: Records): Unit {
    finishCommit()
    try (f = File(devFile + ".new", OpenMode.Write)) {
        f.write((devHeader + "\n").toArray())
        for (d in r.devices) {f.write((encode(d.fields()) + "\n").toArray())}
    }
    try (f = File(jobFile + ".new", OpenMode.Write)) {
        f.write((jobHeader + "\n").toArray())
        for (t in r.tickets) {f.write((encode(t.fields()) + "\n").toArray())}
    }
    File.writeTo(commitMarker, "ready".toArray())
    finishCommit()
}
func audit(path: String, message: String): Unit {
    try (f = File(path, OpenMode.Append)) {
        f.write((DateTime.now().toString() + " | " + message + "\n").toArray())
    }
}
func writeAlerts(r: Records): Unit {
    var count = 0
    for (d in r.devices) {
        if (d.health.label() != "正常") {
            let message = encode(d.fields()); audit("alert.log", message)
            println(message); count++
        }
    }
    println("已记录异常设备：" + count.toString())
}

