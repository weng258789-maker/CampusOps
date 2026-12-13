import { util } from '@kit.ArkTS';

interface Device {
  id: number;
  name: string;
  kind: string;
  building: string;
  status: string;
  installed: string;
}

function fields(line: string): string[] {
  const result: string[] = [];
  let value = '';
  let quoted = false;
  let closed = false;
  for (let i = 0; i < line.length; i++) {
    let ch = line[i];
    if (quoted) {
      if (ch !== '"') { value += ch; }
      else if (line[i + 1] === '"') { value += '"'; i++; }
      else { quoted = false; closed = true; }
    } else if (ch === ',') {
      result.push(value.trim()); value = ''; closed = false;
    } else if (ch === '"' && value === '' && !closed) { quoted = true; }
    else if (closed || ch === '"') { return []; }
    else { value += ch; }
  }
  if (quoted) { return []; }
  result.push(value.trim());
  return result;
}

@Entry
@Component
struct Index {
  @State devices: Device[] = [];
  @State filter: string = '全部';
  @State editing: boolean = false;
  @State draft: string = '';
  @State message: string = '';

  async aboutToAppear(): Promise<void> {
    try {
      const bytes = await this.getUIContext().getHostContext()!.resourceManager.getRawFileContent('device.csv');
      this.load(util.TextDecoder.create('utf-8').decodeToString(bytes));
    } catch (_) { this.message = '示例数据读取失败，可手动导入设备 CSV。'; }
  }

  private load(text: string): void {
    const lines = text.trim().split(/\r?\n/);
    if (lines[0].replace(/^\uFEFF/, '') !== 'id,name,type,building,status,installed') {
      this.message = '表头与 device.csv 不匹配，请检查后重试。'; return;
    }
    const devices: Device[] = [];
    const ids = new Set<number>();
    let invalid = 0;
    for (let i = 1; i < lines.length; i++) {
      const f = fields(lines[i]);
      const id = Number(f[0]);
      if (f.length !== 6 || !f.every((v: string) => v.length > 0) ||
        !Number.isInteger(id) || id < 1 || id > 999999 || ids.has(id) ||
        !['正常','故障','离线'].includes(f[4]) || !['门禁','摄像头','温湿度传感器','广播设备'].includes(f[2]) ||
        !['教学楼','图书馆','实验楼','宿舍楼'].includes(f[3])) { invalid++; continue; }
      ids.add(id);
      devices.push({id: id, name: f[1], kind: f[2], building: f[3], status: f[4], installed: f[5]});
    }
    this.devices = devices;
    this.message = '已读取 ' + devices.length + ' 台设备，跳过 ' + invalid + ' 行';
    this.editing = false;
  }

  build() {
    Scroll() {
      Column({space: 16}) {
        Text('智慧校园设备运维').fontSize(30).fontWeight(FontWeight.Bold).fontColor('#173E40')
        Text(this.message).fontSize(15).fontColor('#466762')
        Row({space: 8}) {
          ForEach(['全部','故障','离线','正常'], (s: string) => {
            Button(s).fontSize(15).backgroundColor(this.filter === s ? '#18685F' : '#607770')
              .onClick(() => { this.filter = s; })
          })
        }
        Button(this.editing ? '收起导入' : '导入设备 CSV').onClick(() => { this.editing = !this.editing; })
        if (this.editing) {
          TextArea({placeholder: '粘贴控制台导出的 device.csv，保留表头', text: this.draft})
            .height(120).onChange((v: string) => { this.draft = v; })
          Button('读取数据').onClick(() => { this.load(this.draft); })
        }
        ForEach(this.devices.filter((d: Device) => this.filter === '全部' || d.status === this.filter),
          (d: Device) => {
            Row() {
              Column({space: 5}) {
                Text(d.name).fontSize(19).fontWeight(FontWeight.Bold)
                Text(d.building + ' · ' + d.kind + ' · ' + d.id).fontSize(14).fontColor('#546761')
              }.alignItems(HorizontalAlign.Start)
              Blank()
              Text(d.status).fontColor(d.status === '正常' ? '#17654F' : '#A1432B')
            }.width('100%').padding(16).backgroundColor(Color.White).borderRadius(12)
          }, (d: Device) => d.id + ':' + d.name + ':' + d.building + ':' + d.kind + ':' + d.status)
      }.alignItems(HorizontalAlign.Start).padding(20).width('100%')
    }.width('100%').height('100%').backgroundColor('#F0F4EF')
  }
}
