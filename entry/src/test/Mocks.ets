import { PropValue } from '../main/ets/common/PropsCodec';
import { Device, DeviceType } from '../main/ets/domain/model/Device';
import { Action, Condition, LogicType, OpType, Rule } from '../main/ets/domain/model/Rule';
import { RuleLog } from '../main/ets/domain/model/RuleLog';
import { DeviceChange } from '../main/ets/domain/model/DeviceChange';
import { DeviceSnapshot } from '../main/ets/domain/model/Snapshot';
import { ChangeWriter, DeviceGateway, RuleGateway } from '../main/ets/domain/port/Gateway';

/** 构造属性集合，避免每个用例都写一堆 set */
export function makeProps(entries: Array<Array<PropValue>>): Map<string, PropValue> {
  const m = new Map<string, PropValue>();
  for (const e of entries) {
    m.set(`${e[0]}`, e[1]);
  }
  return m;
}

export function meterDevice(temp: number, humidity: number, online: boolean): Device {
  const d: Device = {
    id: 'dev_th',
    name: '卧室温湿度计',
    type: DeviceType.METER,
    room: '卧室',
    online: online,
    updatedAt: 0,
    props: makeProps([['temp', temp], ['humidity', humidity]])
  };
  return d;
}

export function presenceDevice(on: boolean): Device {
  const d: Device = {
    id: 'dev_presence',
    name: '客厅人体感应',
    type: DeviceType.SENSOR,
    room: '客厅',
    online: true,
    updatedAt: 0,
    props: makeProps([['presence', on]])
  };
  return d;
}

export function acDevice(on: boolean, targetTemp: number, online: boolean): Device {
  const d: Device = {
    id: 'dev_ac',
    name: '卧室空调',
    type: DeviceType.AC,
    room: '卧室',
    online: online,
    updatedAt: 0,
    props: makeProps([['on', on], ['mode', 'cool'], ['targetTemp', targetTemp]])
  };
  return d;
}

export function lightDevice(on: boolean, brightness: number): Device {
  const d: Device = {
    id: 'dev_light',
    name: '卧室顶灯',
    type: DeviceType.LIGHT,
    room: '卧室',
    online: true,
    updatedAt: 0,
    props: makeProps([['on', on], ['brightness', brightness]])
  };
  return d;
}

export function cond(deviceId: string, field: string, op: OpType, valueText: string): Condition {
  const c: Condition = {
    deviceId: deviceId,
    field: field,
    op: op,
    valueText: valueText
  };
  return c;
}

export function act(deviceId: string, command: string, param: string): Action {
  const a: Action = {
    deviceId: deviceId,
    command: command,
    param: param
  };
  return a;
}

export function rule(id: string, priority: number, conds: Condition[],
                     acts: Action[], cooldownMs: number, lastFiredAt: number): Rule {
  const r: Rule = {
    id: id,
    name: `规则${id}`,
    priority: priority,
    enabled: true,
    logic: LogicType.AND,
    conditions: conds,
    actions: acts,
    cooldownMs: cooldownMs,
    lastFiredAt: lastFiredAt
  };
  return r;
}

export class MockDeviceGateway implements DeviceGateway {
  private devices: Device[];

  constructor(devices: Device[]) {
    this.devices = devices;
  }

  async snapshot(): Promise<DeviceSnapshot> {
    return DeviceSnapshot.from(this.devices);
  }
}

export class MockRuleGateway implements RuleGateway {
  private rules: Rule[];

  constructor(rules: Rule[]) {
    this.rules = rules;
  }

  async queryEnabled(): Promise<Rule[]> {
    return this.rules;
  }
}

/** 用内存数组代替数据库，用例结束后直接断言写回内容 */
export class MockWriter implements ChangeWriter {
  changes: DeviceChange[] = [];
  logs: RuleLog[] = [];
  firedIds: string[] = [];
  commitCount: number = 0;

  async commit(changes: DeviceChange[], logs: RuleLog[],
               firedRuleIds: string[], now: number): Promise<void> {
    this.changes = changes;
    this.logs = logs;
    this.firedIds = firedRuleIds;
    this.commitCount++;
  }

  logCountOf(type: string): number {
    let n = 0;
    for (const l of this.logs) {
      if (l.type === type) {
        n++;
      }
    }
    return n;
  }
}
