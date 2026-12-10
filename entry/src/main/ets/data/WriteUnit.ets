import { BizError, ErrorCode, describeError } from '../common/BizError';
import { DeviceChange } from '../domain/model/DeviceChange';
import { RuleLog } from '../domain/model/RuleLog';
import { ChangeWriter } from '../domain/port/Gateway';
import { DeviceRepository } from './DeviceRepository';
import { LogRepository } from './LogRepository';
import { RdbHelper } from './RdbHelper';
import { RuleRepository } from './RuleRepository';

/**
 * 一次仿真步长的写回单元。
 *
 * 四条写操作（设备属性、命中日志、规则的 lastFiredAt）包在同一个事务里，
 * 要么全生效、要么全不生效。内存 cache 只在 commit 成功之后才更新，
 * 避免出现「界面已经变了、库里其实没写进去」。
 */
export class WriteUnit implements ChangeWriter {
  private helper: RdbHelper;
  private devices: DeviceRepository;
  private logs: LogRepository;
  private rules: RuleRepository;

  constructor(helper: RdbHelper, devices: DeviceRepository,
              logs: LogRepository, rules: RuleRepository) {
    this.helper = helper;
    this.devices = devices;
    this.logs = logs;
    this.rules = rules;
  }

  async commit(changes: DeviceChange[], logs: RuleLog[],
               firedRuleIds: string[], now: number): Promise<void> {
    const store = await this.helper.getStore();
    store.beginTransaction();
    try {
      await this.devices.flushInTx(changes, now);
      for (const log of logs) {
        await this.logs.appendInTx(log);
      }
      await this.rules.markFiredInTx(firedRuleIds, now);
      store.commit();
    } catch (e) {
      store.rollBack();
      const msg = describeError(e as Object);
      throw new BizError(ErrorCode.WRITE_FAILED, `写回失败: ${msg}`);
    }
    for (const c of changes) {
      this.devices.applyToCache(c.deviceId, c.props, now);
    }
  }
}
