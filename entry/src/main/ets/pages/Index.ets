import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { describeError } from '../common/BizError';
import { PropValue, PropsCodec } from '../common/PropsCodec';
import { StateBus, ChangeListener } from '../common/StateBus';
import { Prefs } from '../common/Prefs';
import { Logger } from '../common/Logger';
import { Device, DeviceMeta, DeviceType } from '../domain/model/Device';
import { Rule, LogicType, OpMeta } from '../domain/model/Rule';
import { LogType, LogTypeMeta, LogClock, RuleLog } from '../domain/model/RuleLog';
import { DeviceChange } from '../domain/model/DeviceChange';
import { RuleEngine } from '../domain/rule/RuleEngine';
import { Simulator } from '../domain/sim/Simulator';
import { RdbHelper } from '../data/RdbHelper';
import { DeviceRepository } from '../data/DeviceRepository';
import { RuleRepository } from '../data/RuleRepository';
import { LogRepository } from '../data/LogRepository';
import { WriteUnit } from '../data/WriteUnit';
import { SeedData } from '../data/SeedData';
import { RuleEditor } from '../view/RuleEditor';

const BG: string = '#F4F6F8';
const CARD: string = '#FFFFFF';
const INK: string = '#1B2430';
const MUTED: string = '#7A8797';
const LINE: string = '#EDF0F4';
const ACCENT: string = '#0E9384';
const ACCENT_SOFT: string = '#E7F4F1';

@Entry
@Component
struct Index {
  @State devices: Device[] = [];
  @State rules: Rule[] = [];
  @State logs: RuleLog[] = [];
  @State logTotal: number = 0;
  @State room: string = '全部';
  @State tab: number = 0;
  @State running: boolean = false;
  @State speed: number = 1;
  @State tickCount: number = 0;
  @State busy: boolean = false;
  @State ready: boolean = false;
  @State editorVisible: boolean = false;
  @State editingRule: Rule | null = null;

  private helper: RdbHelper = RdbHelper.getInstance();
  private deviceRepo: DeviceRepository = new DeviceRepository(RdbHelper.getInstance());
  private ruleRepo: RuleRepository = new RuleRepository(RdbHelper.getInstance());
  private logRepo: LogRepository = new LogRepository(RdbHelper.getInstance());
  private engine: RuleEngine | null = null;
  private simulator: Simulator | null = null;
  private bus: StateBus = StateBus.getInstance();
  private timerId: number = -1;
  private listener: ChangeListener | null = null;
  private pageSize: number = 30;
  private rooms: string[] = ['全部', '卧室', '客厅'];
  private speeds: number[] = [1, 2, 4];

  aboutToAppear(): void {
    const l: ChangeListener = (changes: DeviceChange[]) => {
      this.reload();
    };
    this.listener = l;
    this.bus.subscribe(l);
    this.bootstrap();
  }

  aboutToDisappear(): void {
    this.stopTimer();
    const l = this.listener;
    if (l !== null) {
      this.bus.unsubscribe(l);
    }
  }

  build() {
    Stack() {
      Column() {
        this.HeaderBar()
        this.SimBar()

        Tabs({ barPosition: BarPosition.End, index: this.tab }) {
          TabContent() {
            this.DevicePane()
          }.tabBar(this.TabItem('设备', 0))

          TabContent() {
            this.RulePane()
          }.tabBar(this.TabItem('规则', 1))

          TabContent() {
            this.LogPane()
          }.tabBar(this.TabItem('日志', 2))
        }
        .barHeight(58)
        .barMode(BarMode.Fixed)
        .layoutWeight(1)
        .onChange((index: number) => {
          this.tab = index;
        })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(BG)

      if (this.editorVisible) {
        RuleEditor({
          visible: $editorVisible,
          initial: this.editingRule,
          onSave: (rule: Rule) => {
            this.saveRule(rule);
          }
        })
      }

      if (!this.ready) {
        Column() {
          LoadingProgress().width(46).height(46).color(ACCENT)
          Text('正在初始化本地数据库…')
            .fontSize(13)
            .fontColor(MUTED)
            .margin({ top: 12 })
        }
        .width('100%')
        .height('100%')
        .backgroundColor(BG)
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
  }

  // ------------------------------------------------------------ 顶层结构

  @Builder
  HeaderBar() {
    Row() {
      Column() {
        Text('智寓')
          .fontSize(26)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
        Text('智能宿舍场景编排与仿真')
          .fontSize(12)
          .fontColor('#D3F1EB')
          .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Column() {
        Text(`${this.tickCount}`)
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
        Text('仿真步数')
          .fontSize(10)
          .fontColor('#D3F1EB')
      }
      .alignItems(HorizontalAlign.End)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 18, bottom: 18 })
    .linearGradient({
      angle: 135,
      colors: [['#0E9384', 0.0], ['#12A594', 0.55], ['#22B8A6', 1.0]]
    })
    .borderRadius({ bottomLeft: 24, bottomRight: 24 })
  }

  @Builder
  SimBar() {
    Row() {
      Row() {
        Circle()
          .width(8)
          .height(8)
          .fill(this.running ? '#22C55E' : '#C3CBD6')
        Text(this.running ? '仿真运行中' : '已暂停')
          .fontSize(12)
          .fontColor(INK)
          .margin({ left: 6 })
      }
      .layoutWeight(1)

      ForEach(this.speeds, (s: number) => {
        Text(`${s}x`)
          .fontSize(12)
          .fontColor(this.speed === s ? '#FFFFFF' : MUTED)
          .backgroundColor(this.speed === s ? ACCENT : '#F0F3F7')
          .borderRadius(12)
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .margin({ left: 6 })
          .onClick(() => {
            this.changeSpeed(s);
          })
      }, (s: number) => `sp-${s}`)

      Text(this.running ? '暂停' : '开始')
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor(this.running ? '#5B6676' : ACCENT)
        .borderRadius(16)
        .padding({ left: 16, right: 16, top: 7, bottom: 7 })
        .margin({ left: 10 })
        .onClick(() => {
          this.toggleRun();
        })
    }
    .width('100%')
    .padding({ left: 20, right: 16, top: 4, bottom: 10 })
  }

  @Builder
  TabItem(title: string, idx: number) {
    Column() {
      Text(title)
        .fontSize(13)
        .fontWeight(this.tab === idx ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.tab === idx ? ACCENT : '#8A94A6')
      Row()
        .width(18)
        .height(3)
        .borderRadius(2)
        .backgroundColor(this.tab === idx ? ACCENT : '#00000000')
        .margin({ top: 5 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  PaneHead(title: string, sub: string) {
    Column() {
      Text(title).fontSize(17).fontWeight(FontWeight.Bold).fontColor(INK)
      Text(sub).fontSize(11).fontColor(MUTED).margin({ top: 3 })
    }
    .alignItems(HorizontalAlign.Start)
    .layoutWeight(1)
  }

  // ------------------------------------------------------------ 设备页

  @Builder
  DevicePane() {
    Column() {
      Row() {
        ForEach(this.rooms, (r: string) => {
          Text(r)
            .fontSize(12)
            .fontColor(this.room === r ? '#FFFFFF' : MUTED)
            .backgroundColor(this.room === r ? ACCENT : '#FFFFFF')
            .borderRadius(14)
            .padding({ left: 14, right: 14, top: 6, bottom: 6 })
            .margin({ right: 8 })
            .onClick(() => {
              this.changeRoom(r);
            })
        }, (r: string) => `rm-${r}`)
        Blank()
        Text(`${this.visibleDevices().length} 台`)
          .fontSize(11)
          .fontColor(MUTED)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      if (this.visibleDevices().length === 0) {
        this.EmptyTip('该房间下暂无设备')
      } else {
        List({ space: 12 }) {
          ForEach(this.visibleDevices(), (d: Device) => {
            ListItem() {
              this.DeviceCard(d)
            }
          }, (d: Device) => `${d.id}-${d.updatedAt}`)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  DeviceCard(d: Device) {
    Column() {
      Row() {
        Column() {
          Row() {
            Text(d.name).fontSize(15).fontWeight(FontWeight.Bold).fontColor(INK)
            if (!d.online) {
              Text('离线')
                .fontSize(10)
                .fontColor('#DC2626')
                .backgroundColor('#FDECEC')
                .borderRadius(6)
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .margin({ left: 8 })
            }
          }

          Text(`${d.room} · ${DeviceMeta.typeLabel(d.type)}`)
            .fontSize(11)
            .fontColor(MUTED)
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text(DeviceMeta.primaryStatus(d))
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(DeviceMeta.isActive(d) ? ACCENT : MUTED)
          .backgroundColor(DeviceMeta.isActive(d) ? ACCENT_SOFT : '#F2F4F7')
          .borderRadius(8)
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
      }
      .width('100%')

      if (d.type === DeviceType.AC) {
        this.SwitchRow(d, '电源', 'on')
        this.StepperRow(d, 'targetTemp', '目标温度', 1, 16, 30, '℃')
      } else if (d.type === DeviceType.LIGHT) {
        this.SwitchRow(d, '电源', 'on')
        this.StepperRow(d, 'brightness', '亮度', 10, 0, 100, '%')
      } else if (d.type === DeviceType.HUMIDIFIER) {
        this.SwitchRow(d, '电源', 'on')
        this.StepperRow(d, 'level', '档位', 1, 1, 5, '')
      } else if (d.type === DeviceType.CURTAIN) {
        Row() {
          Text('帘布').fontSize(12).fontColor('#5B6676')
          Blank()
          Text(d.props.get('open') === true ? '打开中' : '已关闭')
            .fontSize(12)
            .fontColor(d.props.get('open') === true ? ACCENT : MUTED)
          Text(d.props.get('open') === true ? '收起' : '打开')
            .fontSize(12)
            .fontColor(INK)
            .backgroundColor('#EEF2F6')
            .borderRadius(14)
            .padding({ left: 12, right: 12, top: 5, bottom: 5 })
            .margin({ left: 12 })
            .onClick(() => {
              this.setProp(d, 'open', d.props.get('open') !== true);
            })
        }
        .width('100%')
        .margin({ top: 12 })
      } else {
        Row() {
          Text(d.type === DeviceType.SENSOR ? '人体状态' : '环境读数')
            .fontSize(12)
            .fontColor('#5B6676')
          Blank()
          Text('只读设备，由仿真的环境变化驱动')
            .fontSize(11)
            .fontColor('#9AA5B5')
        }
        .width('100%')
        .margin({ top: 12 })
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor(CARD)
    .borderRadius(16)
  }

  @Builder
  SwitchRow(d: Device, label: string, key: string) {
    Row() {
      Text(label).fontSize(12).fontColor('#5B6676')
      Blank()
      Toggle({ type: ToggleType.Switch, isOn: d.props.get(key) === true })
        .selectedColor(ACCENT)
        .onChange((isOn: boolean) => {
          this.setProp(d, key, isOn);
        })
    }
    .width('100%')
    .margin({ top: 10 })
  }

  @Builder
  StepperRow(d: Device, key: string, label: string, step: number,
             lo: number, hi: number, unit: string) {
    Row() {
      Text(label).fontSize(12).fontColor('#5B6676')
      Blank()
      Text('−')
        .fontSize(16)
        .fontColor(INK)
        .width(28)
        .height(28)
        .textAlign(TextAlign.Center)
        .backgroundColor('#EEF2F6')
        .borderRadius(14)
        .onClick(() => {
          this.bump(d, key, -step, lo, hi);
        })
      Text(PropsCodec.show(d.props.get(key), unit))
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(INK)
        .width(62)
        .textAlign(TextAlign.Center)
      Text('+')
        .fontSize(16)
        .fontColor(INK)
        .width(28)
        .height(28)
        .textAlign(TextAlign.Center)
        .backgroundColor('#EEF2F6')
        .borderRadius(14)
        .onClick(() => {
          this.bump(d, key, step, lo, hi);
        })
    }
    .width('100%')
    .margin({ top: 10 })
  }

  // ------------------------------------------------------------ 规则页

  @Builder
  RulePane() {
    Column() {
      Row() {
        this.PaneHead('自动化规则', `${this.rules.length} 条规则 · 按优先级从高到低执行`)

        Text('+ 新建')
          .fontSize(12)
          .fontColor(ACCENT)
          .backgroundColor(ACCENT_SOFT)
          .borderRadius(14)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .onClick(() => {
            this.openEditor(null);
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 10 })

      if (this.rules.length === 0) {
        this.EmptyTip('还没有规则，点右上角新建一条')
      } else {
        List({ space: 10 }) {
          ForEach(this.rules, (r: Rule) => {
            ListItem() {
              this.RuleCard(r)
            }
          }, (r: Rule) => `${r.id}-${r.enabled}-${r.priority}-${r.lastFiredAt}`)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  RuleCard(r: Rule) {
    Column() {
      Row() {
        Text(r.name).fontSize(14).fontWeight(FontWeight.Bold).fontColor(INK)
        Text(`P${r.priority}`)
          .fontSize(10)
          .fontColor(ACCENT)
          .backgroundColor(ACCENT_SOFT)
          .borderRadius(6)
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .margin({ left: 8 })
        Blank()
        Toggle({ type: ToggleType.Switch, isOn: r.enabled })
          .selectedColor(ACCENT)
          .onChange((isOn: boolean) => {
            this.toggleRule(r, isOn);
          })
      }
      .width('100%')

      Text(this.describeRule(r))
        .fontSize(11)
        .fontColor(MUTED)
        .lineHeight(17)
        .margin({ top: 8 })
        .width('100%')

      Divider().color(LINE).margin({ top: 10, bottom: 8 })

      Row() {
        Text(`冷却 ${Math.round(r.cooldownMs / 1000)}s`)
          .fontSize(11)
          .fontColor('#9AA5B5')
        Blank()
        Text('编辑')
          .fontSize(12)
          .fontColor(ACCENT)
          .onClick(() => {
            this.openEditor(r);
          })
        Text('删除')
          .fontSize(12)
          .fontColor('#B4433A')
          .margin({ left: 16 })
          .onClick(() => {
            this.removeRule(r);
          })
      }
      .width('100%')
    }
    .width('100%')
    .padding(14)
    .backgroundColor(CARD)
    .borderRadius(14)
    .opacity(r.enabled ? 1.0 : 0.6)
  }

  // ------------------------------------------------------------ 日志页

  @Builder
  LogPane() {
    Column() {
      Row() {
        this.PaneHead('规则日志', `共 ${this.logTotal} 条 · 倒序`)

        Text('清空')
          .fontSize(12)
          .fontColor('#B4433A')
          .backgroundColor('#FBEDEC')
          .borderRadius(14)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .onClick(() => {
            this.clearLogs();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 10 })

      if (this.logs.length === 0) {
        this.EmptyTip('点「开始」跑几步仿真，这里会记录每条规则的执行结果')
      } else {
        List({ space: 8 }) {
          ForEach(this.logs, (l: RuleLog) => {
            ListItem() {
              this.LogRow(l)
            }
          }, (l: RuleLog) => `lg-${l.id}`)

          if (this.logs.length < this.logTotal) {
            ListItem() {
              Row() {
                Text('加载更多')
                  .fontSize(12)
                  .fontColor(ACCENT)
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
              .padding(12)
              .onClick(() => {
                this.loadMore();
              })
            }
          }
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  LogRow(l: RuleLog) {
    Row() {
      Text(LogTypeMeta.label(l.type))
        .fontSize(10)
        .fontColor('#FFFFFF')
        .backgroundColor(LogTypeMeta.color(l.type))
        .borderRadius(6)
        .padding({ left: 7, right: 7, top: 3, bottom: 3 })
        .width(84)
        .textAlign(TextAlign.Center)

      Column() {
        Text(l.ruleName)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(INK)
        Text(l.message)
          .fontSize(11)
          .fontColor(MUTED)
          .margin({ top: 2 })
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 10 })

      Text(LogClock.time(l.firedAt))
        .fontSize(10)
        .fontColor('#9AA5B5')
    }
    .width('100%')
    .padding(12)
    .backgroundColor(CARD)
    .borderRadius(12)
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  EmptyTip(text: string) {
    Column() {
      Text(text)
        .fontSize(12)
        .fontColor('#9AA5B5')
        .textAlign(TextAlign.Center)
        .lineHeight(20)
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding(24)
  }

  // ------------------------------------------------------------ 业务动作

  private async bootstrap(): Promise<void> {
    const ctx = getContext(this) as common.UIAbilityContext;
    try {
      await this.helper.init(ctx);
      await Prefs.init(ctx);
      await SeedData.ensure(this.deviceRepo, this.ruleRepo);
      const writer = new WriteUnit(this.helper, this.deviceRepo, this.logRepo, this.ruleRepo);
      this.engine = new RuleEngine(this.deviceRepo, this.ruleRepo, writer, this.bus);
      this.simulator = new Simulator(this.deviceRepo);
      this.speed = Prefs.getSpeed();
      this.room = Prefs.getRoom();
      await this.deviceRepo.load();
      await this.reload();
      this.ready = true;
    } catch (e) {
      Logger.error(`初始化失败: ${describeError(e as Object)}`);
      this.toast(`初始化失败：${describeError(e as Object)}`);
    }
  }

  private async reload(): Promise<void> {
    try {
      this.devices = await this.deviceRepo.devices();
      this.rules = await this.ruleRepo.queryAll();
      this.logs = await this.logRepo.page(0, this.pageSize);
      this.logTotal = await this.logRepo.count();
    } catch (e) {
      Logger.error(`刷新失败: ${describeError(e as Object)}`);
    }
  }

  private toggleRun(): void {
    if (this.running) {
      this.running = false;
      this.stopTimer();
    } else {
      this.running = true;
      this.startTimer();
    }
  }

  private changeSpeed(s: number): void {
    this.speed = s;
    Prefs.setSpeed(s);
    if (this.running) {
      this.startTimer();
    }
  }

  private startTimer(): void {
    this.stopTimer();
    const interval = Math.round(1000 / this.speed);
    this.timerId = setInterval(() => {
      this.tickOnce();
    }, interval);
  }

  private stopTimer(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private async tickOnce(): Promise<void> {
    const e = this.engine;
    const sim = this.simulator;
    if (e === null || sim === null || this.busy) {
      return;
    }
    this.busy = true;
    try {
      const now = Date.now();
      await sim.drift(now);
      await e.tick(now);
      this.tickCount++;
    } catch (err) {
      Logger.error(`仿真步长失败: ${describeError(err as Object)}`);
    } finally {
      this.busy = false;
    }
  }

  private async setProp(d: Device, key: string, value: PropValue): Promise<void> {
    try {
      const props = PropsCodec.copy(d.props);
      props.set(key, value);
      const now = Date.now();
      await this.deviceRepo.applyManual(d.id, props, now);
      const log: RuleLog = {
        id: 0,
        ruleId: 'manual',
        ruleName: '手动控制',
        type: LogType.MANUAL,
        message: `${d.name}：${key} → ${value}`,
        firedAt: now
      };
      await this.logRepo.append(log);
      this.bus.publish([]);
    } catch (e) {
      this.toast(`操作失败：${describeError(e as Object)}`);
    }
  }

  private bump(d: Device, key: string, delta: number,
               lo: number, hi: number): void {
    const cur = PropsCodec.num(d.props.get(key));
    let next = (isNaN(cur) ? lo : cur) + delta;
    if (next < lo) {
      next = lo;
    }
    if (next > hi) {
      next = hi;
    }
    this.setProp(d, key, next);
  }

  private async saveRule(rule: Rule): Promise<void> {
    try {
      await this.ruleRepo.save(rule);
      await this.reload();
      if (this.running) {
        this.startTimer();
      }
      this.toast(`规则「${rule.name}」已保存`);
    } catch (e) {
      this.toast(`保存失败：${describeError(e as Object)}`);
    }
  }

  private async toggleRule(r: Rule, enabled: boolean): Promise<void> {
    try {
      await this.ruleRepo.toggle(r.id, enabled);
      await this.reload();
    } catch (e) {
      this.toast(`切换失败：${describeError(e as Object)}`);
    }
  }

  private async removeRule(r: Rule): Promise<void> {
    try {
      await this.ruleRepo.remove(r.id);
      await this.reload();
      this.toast('规则已删除');
    } catch (e) {
      this.toast(`删除失败：${describeError(e as Object)}`);
    }
  }

  private async clearLogs(): Promise<void> {
    try {
      await this.logRepo.clear();
      await this.reload();
    } catch (e) {
      this.toast(`清空失败：${describeError(e as Object)}`);
    }
  }

  private async loadMore(): Promise<void> {
    try {
      const more = await this.logRepo.page(this.logs.length, this.pageSize);
      const all = this.logs.slice();
      for (const l of more) {
        all.push(l);
      }
      this.logs = all;
    } catch (e) {
      this.toast(`加载失败：${describeError(e as Object)}`);
    }
  }

  private openEditor(r: Rule | null): void {
    this.editingRule = r;
    this.editorVisible = true;
  }

  private changeRoom(r: string): void {
    this.room = r;
    Prefs.setRoom(r);
  }

  private toast(msg: string): void {
    promptAction.showToast({ message: msg, duration: 2200 });
  }

  private visibleDevices(): Device[] {
    if (this.room === '全部') {
      return this.devices;
    }
    const out: Device[] = [];
    for (const d of this.devices) {
      if (d.room === this.room) {
        out.push(d);
      }
    }
    return out;
  }

  private deviceName(id: string): string {
    for (const d of this.devices) {
      if (d.id === id) {
        return d.name;
      }
    }
    return '未知设备';
  }

  private fieldLabel(field: string): string {
    if (field === 'temp') {
      return '温度';
    }
    if (field === 'humidity') {
      return '湿度';
    }
    if (field === 'presence') {
      return '有人';
    }
    if (field === 'brightness') {
      return '亮度';
    }
    return field;
  }

  private commandText(cmd: string, param: string): string {
    if (cmd === 'SET_TEMP') {
      return `制冷 ${param}℃`;
    }
    if (cmd === 'POWER') {
      return param === 'off' ? '关闭' : '打开';
    }
    if (cmd === 'SET_BRIGHTNESS') {
      return `亮度 ${param}%`;
    }
    if (cmd === 'SET_CURTAIN') {
      return param === 'open' ? '打开' : '关闭';
    }
    if (cmd === 'SET_LEVEL') {
      return `档位 ${param}`;
    }
    return cmd;
  }

  private describeRule(r: Rule): string {
    const parts: string[] = [];
    for (const c of r.conditions) {
      const val = c.field === 'presence' ? (c.valueText === 'true' ? '有人' : '无人') : `${c.valueText}`;
      parts.push(`${this.deviceName(c.deviceId)}·${this.fieldLabel(c.field)} ${OpMeta.label(c.op)} ${val}`);
    }
    const join = r.logic === LogicType.AND ? ' 且 ' : ' 或 ';
    const condText = parts.length === 0 ? '无条件' : parts.join(join);
    const acts: string[] = [];
    for (const a of r.actions) {
      acts.push(`${this.deviceName(a.deviceId)} ${this.commandText(a.command, a.param)}`);
    }
    return `${condText} → ${acts.join('，')}`;
  }
}
