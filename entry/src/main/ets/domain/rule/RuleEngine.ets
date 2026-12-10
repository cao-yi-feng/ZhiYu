import { StateBus } from '../../common/StateBus';
import { DeviceChange } from '../model/DeviceChange';
import { LogType, RuleLog } from '../model/RuleLog';
import { Rule } from '../model/Rule';
import { ChangeWriter, DeviceGateway, RuleGateway } from '../port/Gateway';
import { ActionExecutor } from './ActionExecutor';
import { ConditionEvaluator } from './ConditionEvaluator';
import { ConflictResolver, DropRecord, RuleHit } from './ConflictResolver';

export class TickResult {
  hitRules: number;
  changedDevices: number;
  logCount: number;

  constructor(hitRules: number, changedDevices: number, logCount: number) {
    this.hitRules = hitRules;
    this.changedDevices = changedDevices;
    this.logCount = logCount;
  }

  static empty(): TickResult {
    return new TickResult(0, 0, 0);
  }
}

/**
 * 规则引擎：一次 tick 走完「筛选 → 求值 → 冷却 → 仲裁 → 执行 → 落库」。
 *
 * 四道闸门按执行代价从低到高排列：条件（纯内存比较）→ 冷却（一次减法）
 * → 仲裁（一次排序）→ 在线校验（真正要写库）。绝大多数不命中的规则
 * 在前两步就被过滤掉，不会产生任何 IO。
 */
export class RuleEngine {
  private devices: DeviceGateway;
  private rules: RuleGateway;
  private writer: ChangeWriter;
  private bus: StateBus;

  constructor(devices: DeviceGateway, rules: RuleGateway, writer: ChangeWriter, bus: StateBus) {
    this.devices = devices;
    this.rules = rules;
    this.writer = writer;
    this.bus = bus;
  }

  async tick(now: number): Promise<TickResult> {
    const snap = await this.devices.snapshot();
    if (snap.isEmpty()) {
      return TickResult.empty();
    }

    const rules = await this.rules.queryEnabled();
    const logs: RuleLog[] = [];
    const hits: RuleHit[] = [];

    // ①② 求值 + 冷却：全部是内存操作，命中才进入后续阶段
    for (const rule of rules) {
      const cond = ConditionEvaluator.evaluateAll(rule.conditions, snap, rule.logic);
      if (!cond.passed) {
        logs.push(RuleEngine.makeLog(rule.id, rule.name,
          LogType.SKIPPED_CONDITION, cond.reason, now));
        continue;
      }
      if (now - rule.lastFiredAt < rule.cooldownMs) {
        logs.push(RuleEngine.makeLog(rule.id, rule.name, LogType.DROPPED_COOLDOWN,
          `冷却窗口 ${rule.cooldownMs}ms 内`, now));
        continue;
      }
      hits.push(new RuleHit(rule, rule.actions));
    }

    // ③ 仲裁：同一台设备只留最高优先级的动作
    const resolved = ConflictResolver.resolve(hits);
    for (const d of resolved.drops) {
      const drop: DropRecord = d;
      logs.push(RuleEngine.makeLog(drop.ruleId, drop.ruleName, LogType.DROPPED_CONFLICT,
        `目标设备已被「${drop.winner}」抢占`, now));
    }

    // ④ 执行：单点失败只记日志，不中断整轮
    const outcome = ActionExecutor.executeAll(resolved.effective, snap);
    for (const f of outcome.failures) {
      logs.push(RuleEngine.makeLog(f.ruleId, f.ruleName, LogType.FAILED_DEVICE_OFFLINE,
        `${f.deviceId}：${f.reason}`, now));
    }

    const changedIds = new Set<string>();
    for (const c of outcome.changes) {
      changedIds.add(c.deviceId);
    }

    const firedIds: string[] = [];
    for (const hit of resolved.effective) {
      let touched = false;
      for (const act of hit.actions) {
        if (changedIds.has(act.deviceId)) {
          touched = true;
          break;
        }
      }
      if (touched) {
        firedIds.push(hit.rule.id);
        logs.push(RuleEngine.makeLog(hit.rule.id, hit.rule.name, LogType.EXECUTED,
          `执行 ${hit.actions.length} 个动作`, now));
      }
    }

    if (logs.length > 0 || outcome.changes.length > 0) {
      // ⑤ 设备属性、日志、规则的 lastFiredAt 同属一个事务
      await this.writer.commit(outcome.changes, logs, firedIds, now);
      this.bus.publish(outcome.changes);
    }
    return new TickResult(firedIds.length, outcome.changes.length, logs.length);
  }

  static makeLog(ruleId: string, ruleName: string, type: LogType,
                 message: string, now: number): RuleLog {
    const log: RuleLog = {
      id: 0,
      ruleId: ruleId,
      ruleName: ruleName,
      type: type,
      message: message,
      firedAt: now
    };
    return log;
  }
}
