import { Action, Rule } from '../model/Rule';

/** 一条规则命中后，携带它仍然有效的动作 */
export class RuleHit {
  rule: Rule;
  actions: Action[];

  constructor(rule: Rule, actions: Action[]) {
    this.rule = rule;
    this.actions = actions;
  }
}

/** 因冲突被丢弃的动作 */
export class DropRecord {
  ruleId: string;
  ruleName: string;
  deviceId: string;
  winner: string;

  constructor(ruleId: string, ruleName: string, deviceId: string, winner: string) {
    this.ruleId = ruleId;
    this.ruleName = ruleName;
    this.deviceId = deviceId;
    this.winner = winner;
  }
}

export class ResolveResult {
  effective: RuleHit[] = [];
  drops: DropRecord[] = [];
}

/**
 * 冲突仲裁。
 *
 * 同一台设备在同一轮里被多条规则命中时，只有优先级最高的那条生效，
 * 其余记为 DROPPED_CONFLICT。优先级相同时按 id 升序，保证结果稳定可复现
 * ——这一条是 5.3 节第 3 个问题的直接产物。
 */
export class ConflictResolver {
  static resolve(hits: RuleHit[]): ResolveResult {
    const sorted = hits.slice().sort((a: RuleHit, b: RuleHit): number => {
      if (a.rule.priority !== b.rule.priority) {
        return b.rule.priority - a.rule.priority;
      }
      return a.rule.id < b.rule.id ? -1 : (a.rule.id > b.rule.id ? 1 : 0);
    });

    const claimed = new Map<string, string>();
    const result = new ResolveResult();

    for (const hit of sorted) {
      const keep: Action[] = [];
      for (const act of hit.actions) {
        const owner = claimed.get(act.deviceId);
        if (owner === undefined) {
          claimed.set(act.deviceId, hit.rule.name);
          keep.push(act);
        } else {
          result.drops.push(new DropRecord(hit.rule.id, hit.rule.name, act.deviceId, owner));
        }
      }
      if (keep.length > 0) {
        result.effective.push(new RuleHit(hit.rule, keep));
      }
    }
    return result;
  }
}
