import { PropValue } from '../common/PropsCodec';
import { Logger } from '../common/Logger';
import { Device, DeviceType } from '../domain/model/Device';
import { Action, Condition, LogicType, OpType, Rule } from '../domain/model/Rule';
import { DeviceRepository } from './DeviceRepository';
import { RuleRepository } from './RuleRepository';

/**
 * 首次启动的初始数据：6 台设备 + 3 条内置规则。
 * 不依赖真实硬件，全部是模拟设备，但属性结构与真实设备一致。
 */
export class SeedData {
  static async ensure(devices: DeviceRepository, rules: RuleRepository): Promise<void> {
    const deviceCount = await devices.count();
    if (deviceCount === 0) {
      const now = Date.now();
      for (const d of SeedData.buildDevices(now)) {
        await devices.insert(d);
      }
      Logger.info('初始化设备数据完成');
    }
    const ruleCount = await rules.count();
    if (ruleCount === 0) {
      for (const r of SeedData.buildRules()) {
        await rules.save(r);
      }
      Logger.info('初始化规则数据完成');
    }
  }

  static buildDevices(now: number): Device[] {
    const ac: Device = {
      id: 'dev_ac', name: '卧室空调', type: DeviceType.AC, room: '卧室',
      online: true, updatedAt: now,
      props: SeedData.propsOf([
        ['on', false], ['mode', 'cool'], ['targetTemp', 26]
      ])
    };
    const light: Device = {
      id: 'dev_light', name: '卧室顶灯', type: DeviceType.LIGHT, room: '卧室',
      online: true, updatedAt: now,
      props: SeedData.propsOf([
        ['on', false], ['brightness', 80]
      ])
    };
    const curtain: Device = {
      id: 'dev_curtain', name: '客厅窗帘', type: DeviceType.CURTAIN, room: '客厅',
      online: true, updatedAt: now,
      props: SeedData.propsOf([
        ['open', false], ['percent', 0]
      ])
    };
    const humidifier: Device = {
      id: 'dev_humidifier', name: '客厅加湿器', type: DeviceType.HUMIDIFIER, room: '客厅',
      online: true, updatedAt: now,
      props: SeedData.propsOf([
        ['on', false], ['level', 2]
      ])
    };
    const presence: Device = {
      id: 'dev_presence', name: '客厅人体感应', type: DeviceType.SENSOR, room: '客厅',
      online: true, updatedAt: now,
      props: SeedData.propsOf([
        ['presence', true]
      ])
    };
    const meter: Device = {
      id: 'dev_th', name: '卧室温湿度计', type: DeviceType.METER, room: '卧室',
      online: true, updatedAt: now,
      props: SeedData.propsOf([
        ['temp', 28.4], ['humidity', 52]
      ])
    };
    return [ac, light, curtain, humidifier, presence, meter];
  }

  static buildRules(): Rule[] {
    const r1: Rule = {
      id: 'r1', name: '高温自动制冷', priority: 10, enabled: true,
      logic: LogicType.AND,
      conditions: [
        SeedData.cond('dev_th', 'temp', OpType.GTE, '30'),
        SeedData.cond('dev_presence', 'presence', OpType.EQ, 'true')
      ],
      actions: [SeedData.act('dev_ac', 'SET_TEMP', '24')],
      cooldownMs: 15000, lastFiredAt: 0
    };
    const r2: Rule = {
      id: 'r2', name: '光线不足补光', priority: 6, enabled: true,
      logic: LogicType.AND,
      conditions: [
        SeedData.cond('dev_light', 'brightness', OpType.LT, '60'),
        SeedData.cond('dev_presence', 'presence', OpType.EQ, 'true')
      ],
      actions: [SeedData.act('dev_light', 'SET_BRIGHTNESS', '80')],
      cooldownMs: 20000, lastFiredAt: 0
    };
    const r3: Rule = {
      id: 'r3', name: '空气干燥加湿', priority: 3, enabled: true,
      logic: LogicType.AND,
      conditions: [
        SeedData.cond('dev_th', 'humidity', OpType.LT, '40')
      ],
      actions: [SeedData.act('dev_humidifier', 'SET_LEVEL', '3')],
      cooldownMs: 30000, lastFiredAt: 0
    };
    return [r1, r2, r3];
  }

  private static propsOf(pairs: Array<Array<PropValue>>): Map<string, PropValue> {
    const m = new Map<string, PropValue>();
    for (const kv of pairs) {
      m.set(`${kv[0]}`, kv[1]);
    }
    return m;
  }

  private static cond(deviceId: string, field: string, op: OpType, valueText: string): Condition {
    const c: Condition = {
      deviceId: deviceId,
      field: field,
      op: op,
      valueText: valueText
    };
    return c;
  }

  private static act(deviceId: string, command: string, param: string): Action {
    const a: Action = {
      deviceId: deviceId,
      command: command,
      param: param
    };
    return a;
  }
}
