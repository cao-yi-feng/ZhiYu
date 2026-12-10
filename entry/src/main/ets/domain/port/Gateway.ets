import { DeviceSnapshot } from '../model/Snapshot';
import { Rule } from '../model/Rule';
import { RuleLog } from '../model/RuleLog';
import { DeviceChange } from '../model/DeviceChange';

/**
 * 领域层只依赖这几个端口，不依赖 RDB 实现。
 * 好处：写单元测试时可以直接替换成内存实现，不需要模拟器也不需要数据库。
 */
export interface DeviceGateway {
  snapshot(): Promise<DeviceSnapshot>;
}

export interface RuleGateway {
  queryEnabled(): Promise<Rule[]>;
}

export interface ChangeWriter {
  commit(changes: DeviceChange[], logs: RuleLog[],
         firedRuleIds: string[], now: number): Promise<void>;
}
