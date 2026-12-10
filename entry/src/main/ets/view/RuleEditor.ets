import { Rule, Condition, Action, LogicType, OpType, OpMeta } from '../domain/model/Rule';

interface FieldDef {
  label: string;
  deviceId: string;
  field: string;
  unit: string;
  isBool: boolean;
  hint: string;
}

const FIELDS: FieldDef[] = [
  { label: '卧室温度', deviceId: 'dev_th', field: 'temp', unit: '℃', isBool: false, hint: '如 30' },
  { label: '卧室湿度', deviceId: 'dev_th', field: 'humidity', unit: '%', isBool: false, hint: '如 40' },
  { label: '客厅有人', deviceId: 'dev_presence', field: 'presence', unit: '', isBool: true, hint: '' },
  { label: '卧室灯亮度', deviceId: 'dev_light', field: 'brightness', unit: '%', isBool: false, hint: '如 60' }
];

interface ActionDef {
  label: string;
  deviceId: string;
  command: string;
  needParam: boolean;
  fixedParam: string;
  hint: string;
}

const ACTIONS: ActionDef[] = [
  { label: '空调制冷', deviceId: 'dev_ac', command: 'SET_TEMP', needParam: true, fixedParam: '', hint: '16~30' },
  { label: '空调关闭', deviceId: 'dev_ac', command: 'POWER', needParam: false, fixedParam: 'off', hint: '' },
  { label: '顶灯调到亮度', deviceId: 'dev_light', command: 'SET_BRIGHTNESS', needParam: true, fixedParam: '', hint: '0~100' },
  { label: '顶灯关闭', deviceId: 'dev_light', command: 'POWER', needParam: false, fixedParam: 'off', hint: '' },
  { label: '窗帘打开', deviceId: 'dev_curtain', command: 'SET_CURTAIN', needParam: false, fixedParam: 'open', hint: '' },
  { label: '窗帘关闭', deviceId: 'dev_curtain', command: 'SET_CURTAIN', needParam: false, fixedParam: 'close', hint: '' },
  { label: '加湿器调档', deviceId: 'dev_humidifier', command: 'SET_LEVEL', needParam: true, fixedParam: '', hint: '1~5' },
  { label: '加湿器关闭', deviceId: 'dev_humidifier', command: 'POWER', needParam: false, fixedParam: 'off', hint: '' }
];

class CondDraft {
  fieldIdx: number;
  op: OpType;
  valueText: string;

  constructor(fieldIdx: number, op: OpType, valueText: string) {
    this.fieldIdx = fieldIdx;
    this.op = op;
    this.valueText = valueText;
  }
}

class ActDraft {
  idx: number;
  param: string;

  constructor(idx: number, param: string) {
    this.idx = idx;
    this.param = param;
  }
}

/**
 * 规则编辑器：全屏浮层。
 * 条件与动作都用「模板 + 参数」的方式编排，避免在手机上做拖拽式表达式树，
 * 但落库的结构仍然是完整的 Condition / Action 对象。
 */
@Component
export struct RuleEditor {
  @Link visible: boolean;
  initial: Rule | null = null;
  onSave: (rule: Rule) => void = () => {
  };
  @State name: string = '';
  @State priorityText: string = '5';
  @State cooldownText: string = '15';
  @State logicIdx: number = 0;
  @State conds: CondDraft[] = [];
  @State acts: ActDraft[] = [];
  @State err: string = '';

  aboutToAppear(): void {
    const init = this.initial;
    if (init === null) {
      this.name = '';
      this.priorityText = '5';
      this.cooldownText = '15';
      this.logicIdx = 0;
      const c: CondDraft[] = [new CondDraft(0, OpType.GTE, '30')];
      this.conds = c;
      const a: ActDraft[] = [new ActDraft(0, '24')];
      this.acts = a;
      return;
    }
    this.name = init.name;
    this.priorityText = `${init.priority}`;
    this.cooldownText = `${Math.round(init.cooldownMs / 1000)}`;
    this.logicIdx = init.logic === LogicType.OR ? 1 : 0;
    const cs: CondDraft[] = [];
    for (const c of init.conditions) {
      cs.push(new CondDraft(this.indexOfField(c.deviceId, c.field), c.op, c.valueText));
    }
    this.conds = cs;
    const as: ActDraft[] = [];
    for (const a of init.actions) {
      as.push(new ActDraft(this.indexOfAction(a.deviceId, a.command, a.param), a.param));
    }
    this.acts = as;
  }

  build() {
    Column() {
      this.Header()

      Scroll() {
        Column() {
          this.SectionTitle('基本信息')
          this.Label('规则名称')
          TextInput({ text: this.name, placeholder: '例如：高温自动制冷' })
            .fontSize(14)
            .height(42)
            .backgroundColor('#F4F6F8')
            .borderRadius(10)
            .onChange((v: string) => {
              this.name = v;
            })

          Row() {
            Column() {
              this.Label('优先级')
              TextInput({ text: this.priorityText })
                .type(InputType.Number)
                .fontSize(14)
                .height(42)
                .backgroundColor('#F4F6F8')
                .borderRadius(10)
                .onChange((v: string) => {
                  this.priorityText = v;
                })
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)

            Column() {
              this.Label('冷却（秒）')
              TextInput({ text: this.cooldownText })
                .type(InputType.Number)
                .fontSize(14)
                .height(42)
                .backgroundColor('#F4F6F8')
                .borderRadius(10)
                .onChange((v: string) => {
                  this.cooldownText = v;
                })
            }.layoutWeight(1).margin({ left: 12 }).alignItems(HorizontalAlign.Start)
          }.width('100%').margin({ top: 12 })

          this.SectionTitle('判断条件')
          Row() {
            Text('多条条件之间').fontSize(12).fontColor('#5B6676')
            Blank()
            Select(this.logicOptions())
              .selected(this.logicIdx)
              .font({ size: 13 })
              .onSelect((index: number) => {
                this.logicIdx = index;
              })
            Text('满足').fontSize(12).fontColor('#5B6676').margin({ left: 6 })
          }.width('100%')

          ForEach(this.conds, (item: CondDraft, index: number) => {
            this.CondRow(item, index)
          }, (item: CondDraft, index: number) => `c-${index}-${item.fieldIdx}-${item.op}`)

          Text('条件留空表示无条件直接执行').fontSize(11).fontColor('#9AA5B5').margin({ top: 6 })
          Text('+ 添加条件').fontSize(13).fontColor('#0E9384')
            .margin({ top: 8 })
            .onClick(() => {
              this.addCond();
            })

          this.SectionTitle('执行动作')
          ForEach(this.acts, (item: ActDraft, index: number) => {
            this.ActRow(item, index)
          }, (item: ActDraft, index: number) => `a-${index}-${item.idx}`)
          Text('+ 添加动作').fontSize(13).fontColor('#0E9384')
            .margin({ top: 8 })
            .onClick(() => {
              this.addAct();
            })

          if (this.err.length > 0) {
            Text(this.err).fontSize(12).fontColor('#DC2626').margin({ top: 14 })
          }
          Row().height(40)
        }
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 24 })
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
  }

  @Builder
  Header() {
    Row() {
      Text('取消')
        .fontSize(14)
        .fontColor('#5B6676')
        .onClick(() => {
          this.visible = false;
        })
      Blank()
      Text(this.initial === null ? '新建规则' : '编辑规则')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1B2430')
      Blank()
      Text('保存')
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor('#0E9384')
        .onClick(() => {
          this.submit();
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 18, bottom: 12 })
  }

  @Builder
  SectionTitle(text: string) {
    Text(text)
      .fontSize(13)
      .fontWeight(FontWeight.Bold)
      .fontColor('#8894A6')
      .margin({ top: 20, bottom: 8 })
  }

  @Builder
  Label(text: string) {
    Text(text).fontSize(12).fontColor('#5B6676').margin({ bottom: 6 })
  }

  @Builder
  CondRow(item: CondDraft, index: number) {
    Row() {
      Select(this.fieldOptions())
        .selected(item.fieldIdx)
        .font({ size: 12 })
        .layoutWeight(3)
        .onSelect((idx: number) => {
          this.setField(index, idx);
        })

      if (FIELDS[item.fieldIdx].isBool) {
        Select(this.boolOptions())
          .selected(item.valueText === 'false' ? 1 : 0)
          .font({ size: 12 })
          .layoutWeight(2)
          .margin({ left: 6 })
          .onSelect((idx: number) => {
            this.setValue(index, idx === 0 ? 'true' : 'false');
          })
      } else {
        Select(this.opOptions())
          .selected(this.opIndex(item.op))
          .font({ size: 12 })
          .layoutWeight(2)
          .margin({ left: 6 })
          .onSelect((idx: number) => {
            this.setOp(index, idx);
          })
        TextInput({ text: item.valueText, placeholder: FIELDS[item.fieldIdx].hint })
          .type(InputType.NUMBER_DECIMAL)
          .fontSize(12)
          .height(34)
          .layoutWeight(2)
          .margin({ left: 6 })
          .backgroundColor('#F4F6F8')
          .borderRadius(8)
          .onChange((v: string) => {
            this.setValue(index, v);
          })
      }

      Text('删除')
        .fontSize(11)
        .fontColor('#B4433A')
        .margin({ left: 8 })
        .onClick(() => {
          this.removeCond(index);
        })
    }
    .width('100%')
    .margin({ top: 8 })
  }

  @Builder
  ActRow(item: ActDraft, index: number) {
    Row() {
      Select(this.actionOptions())
        .selected(item.idx)
        .font({ size: 12 })
        .layoutWeight(3)
        .onSelect((idx: number) => {
          this.setAct(index, idx);
        })
      if (ACTIONS[item.idx].needParam) {
        TextInput({ text: item.param, placeholder: ACTIONS[item.idx].hint })
          .type(InputType.NUMBER_DECIMAL)
          .fontSize(12)
          .height(34)
          .layoutWeight(2)
          .margin({ left: 6 })
          .backgroundColor('#F4F6F8')
          .borderRadius(8)
          .onChange((v: string) => {
            this.setActParam(index, v);
          })
      }
      Text('删除')
        .fontSize(11)
        .fontColor('#B4433A')
        .margin({ left: 8 })
        .onClick(() => {
          this.removeAct(index);
        })
    }
    .width('100%')
    .margin({ top: 8 })
  }

  private fieldOptions(): SelectOption[] {
    const opts: SelectOption[] = [];
    for (const f of FIELDS) {
      opts.push({ value: f.label });
    }
    return opts;
  }

  private opOptions(): SelectOption[] {
    const opts: SelectOption[] = [];
    for (const op of OpMeta.all()) {
      opts.push({ value: OpMeta.label(op) });
    }
    return opts;
  }

  private boolOptions(): SelectOption[] {
    const opts: SelectOption[] = [{ value: '有人' }, { value: '无人' }];
    return opts;
  }

  private actionOptions(): SelectOption[] {
    const opts: SelectOption[] = [];
    for (const a of ACTIONS) {
      opts.push({ value: a.label });
    }
    return opts;
  }

  private logicOptions(): SelectOption[] {
    const opts: SelectOption[] = [{ value: '同时' }, { value: '任意一条' }];
    return opts;
  }

  private opIndex(op: OpType): number {
    const all = OpMeta.all();
    for (let i = 0; i < all.length; i++) {
      if (all[i] === op) {
        return i;
      }
    }
    return 0;
  }

  private setField(i: number, idx: number): void {
    const old = this.conds[i];
    const next = this.conds.slice();
    next[i] = new CondDraft(idx, old.op, FIELDS[idx].isBool ? 'true' : old.valueText);
    this.conds = next;
  }

  private setOp(i: number, idx: number): void {
    const old = this.conds[i];
    const next = this.conds.slice();
    next[i] = new CondDraft(old.fieldIdx, OpMeta.all()[idx], old.valueText);
    this.conds = next;
  }

  private setValue(i: number, v: string): void {
    const old = this.conds[i];
    this.conds[i] = new CondDraft(old.fieldIdx, old.op, v);
  }

  private addCond(): void {
    const next = this.conds.slice();
    next.push(new CondDraft(0, OpType.GTE, '30'));
    this.conds = next;
  }

  private removeCond(i: number): void {
    const next: CondDraft[] = [];
    for (let k = 0; k < this.conds.length; k++) {
      if (k !== i) {
        next.push(this.conds[k]);
      }
    }
    this.conds = next;
  }

  private setAct(i: number, idx: number): void {
    const old = this.acts[i];
    const next = this.acts.slice();
    next[i] = new ActDraft(idx, ACTIONS[idx].needParam ? old.param : '');
    this.acts = next;
  }

  private setActParam(i: number, v: string): void {
    const old = this.acts[i];
    this.acts[i] = new ActDraft(old.idx, v);
  }

  private addAct(): void {
    const next = this.acts.slice();
    next.push(new ActDraft(0, '24'));
    this.acts = next;
  }

  private removeAct(i: number): void {
    const next: ActDraft[] = [];
    for (let k = 0; k < this.acts.length; k++) {
      if (k !== i) {
        next.push(this.acts[k]);
      }
    }
    this.acts = next;
  }

  private indexOfField(deviceId: string, field: string): number {
    for (let i = 0; i < FIELDS.length; i++) {
      if (FIELDS[i].deviceId === deviceId && FIELDS[i].field === field) {
        return i;
      }
    }
    return 0;
  }

  private indexOfAction(deviceId: string, command: string, param: string): number {
    for (let i = 0; i < ACTIONS.length; i++) {
      const d = ACTIONS[i];
      if (d.deviceId !== deviceId || d.command !== command) {
        continue;
      }
      if (d.needParam || d.fixedParam === param) {
        return i;
      }
    }
    return 0;
  }

  private submit(): void {
    const name = this.name.trim();
    if (name.length === 0) {
      this.err = '请填写规则名称';
      return;
    }
    const pr = Number(this.priorityText);
    if (isNaN(pr)) {
      this.err = '优先级需要填写数字';
      return;
    }
    const cd = Number(this.cooldownText);
    if (isNaN(cd) || cd < 0) {
      this.err = '冷却时间需要填写非负数字';
      return;
    }
    if (this.acts.length === 0) {
      this.err = '至少需要一个执行动作';
      return;
    }
    for (const a of this.acts) {
      const def = ACTIONS[a.idx];
      if (def.needParam && a.param.trim().length === 0) {
        this.err = `「${def.label}」需要填写参数`;
        return;
      }
    }
    for (const c of this.conds) {
      const f = FIELDS[c.fieldIdx];
      if (!f.isBool && c.valueText.trim().length === 0) {
        this.err = `「${f.label}」的条件值不能为空`;
        return;
      }
    }
    this.err = '';
    this.onSave(this.buildRule(name, pr, cd));
    this.visible = false;
  }

  private buildRule(name: string, priority: number, cooldownSec: number): Rule {
    const init = this.initial;
    const conds: Condition[] = [];
    for (const c of this.conds) {
      const f = FIELDS[c.fieldIdx];
      const cond: Condition = {
        deviceId: f.deviceId,
        field: f.field,
        op: f.isBool ? OpType.EQ : c.op,
        valueText: f.isBool ? (c.valueText.length === 0 ? 'true' : c.valueText) : c.valueText.trim()
      };
      conds.push(cond);
    }
    const acts: Action[] = [];
    for (const a of this.acts) {
      const def = ACTIONS[a.idx];
      const act: Action = {
        deviceId: def.deviceId,
        command: def.command,
        param: def.needParam ? a.param.trim() : def.fixedParam
      };
      acts.push(act);
    }
    const rule: Rule = {
      id: init === null ? `r${Date.now()}` : init.id,
      name: name,
      priority: priority,
      enabled: init === null ? true : init.enabled,
      logic: this.logicIdx === 0 ? LogicType.AND : LogicType.OR,
      conditions: conds,
      actions: acts,
      cooldownMs: Math.round(cooldownSec * 1000),
      lastFiredAt: init === null ? 0 : init.lastFiredAt
    };
    return rule;
  }
}
