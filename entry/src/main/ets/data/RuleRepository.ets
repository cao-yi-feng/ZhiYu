import { relationalStore } from '@kit.ArkData';
import { BizError, ErrorCode } from '../common/BizError';
import { Logger } from '../common/Logger';
import { Action, Condition, LogicType, Rule } from '../domain/model/Rule';
import { RuleGateway } from '../domain/port/Gateway';
import { RdbHelper, TABLE_RULE } from './RdbHelper';

const COLUMNS: string[] = ['id', 'name', 'priority', 'enabled', 'logic',
  'conditions', 'actions', 'cooldown_ms', 'last_fired_at'];

/**
 * 规则仓储。
 *
 * 排序在 SQL 层固定为 (priority DESC, id ASC)，业务层不再自己排——
 * 这是 5.3 节第 3 个问题（重启后规则顺序漂移）的修复点。
 */
export class RuleRepository implements RuleGateway {
  private helper: RdbHelper;

  constructor(helper: RdbHelper) {
    this.helper = helper;
  }

  async queryEnabled(): Promise<Rule[]> {
    return await this.query(true);
  }

  async queryAll(): Promise<Rule[]> {
    return await this.query(false);
  }

  async save(rule: Rule): Promise<void> {
    if (rule.name.length === 0) {
      throw new BizError(ErrorCode.INVALID_PARAM, '规则名称不能为空');
    }
    if (rule.actions.length === 0) {
      throw new BizError(ErrorCode.INVALID_PARAM, '至少需要一个执行动作');
    }
    const store = await this.helper.getStore();
    const bucket: relationalStore.ValuesBucket = {
      'id': rule.id,
      'name': rule.name,
      'priority': rule.priority,
      'enabled': rule.enabled ? 1 : 0,
      'logic': rule.logic,
      'conditions': JSON.stringify(rule.conditions),
      'actions': JSON.stringify(rule.actions),
      'cooldown_ms': rule.cooldownMs,
      'last_fired_at': rule.lastFiredAt
    };
    await store.insert(TABLE_RULE, bucket, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
    Logger.info(`规则已保存: ${rule.name}`);
  }

  async remove(ruleId: string): Promise<void> {
    const store = await this.helper.getStore();
    const pred = new relationalStore.RdbPredicates(TABLE_RULE);
    pred.equalTo('id', ruleId);
    await store.delete(pred);
  }

  async toggle(ruleId: string, enabled: boolean): Promise<void> {
    const store = await this.helper.getStore();
    const bucket: relationalStore.ValuesBucket = { 'enabled': enabled ? 1 : 0 };
    const pred = new relationalStore.RdbPredicates(TABLE_RULE);
    pred.equalTo('id', ruleId);
    await store.update(bucket, pred);
  }

  /** 事务内更新触发时间，保证冷却窗口在重启后依然有效 */
  async markFiredInTx(ruleIds: string[], now: number): Promise<void> {
    if (ruleIds.length === 0) {
      return;
    }
    const store = await this.helper.getStore();
    for (const id of ruleIds) {
      const bucket: relationalStore.ValuesBucket = { 'last_fired_at': now };
      const pred = new relationalStore.RdbPredicates(TABLE_RULE);
      pred.equalTo('id', id);
      await store.update(bucket, pred);
    }
  }

  async count(): Promise<number> {
    const store = await this.helper.getStore();
    const pred = new relationalStore.RdbPredicates(TABLE_RULE);
    const rs = await store.query(pred, ['id']);
    const n = rs.rowCount;
    rs.close();
    return n < 0 ? 0 : n;
  }

  private async query(onlyEnabled: boolean): Promise<Rule[]> {
    const store = await this.helper.getStore();
    const pred = new relationalStore.RdbPredicates(TABLE_RULE);
    if (onlyEnabled) {
      pred.equalTo('enabled', 1);
    }
    pred.orderByDesc('priority');
    pred.orderByAsc('id');
    const rs = await store.query(pred, COLUMNS);
    const list: Rule[] = [];
    while (rs.goToNextRow()) {
      list.push(RuleRepository.mapRow(rs));
    }
    rs.close();
    return list;
  }

  private static mapRow(rs: relationalStore.ResultSet): Rule {
    const id = rs.getString(rs.getColumnIndex('id'));
    const condText = rs.getString(rs.getColumnIndex('conditions'));
    const actText = rs.getString(rs.getColumnIndex('actions'));
    const rule: Rule = {
      id: id,
      name: rs.getString(rs.getColumnIndex('name')),
      priority: rs.getLong(rs.getColumnIndex('priority')),
      enabled: rs.getLong(rs.getColumnIndex('enabled')) === 1,
      logic: rs.getString(rs.getColumnIndex('logic')) as LogicType,
      conditions: RuleRepository.parseConditions(id, condText),
      actions: RuleRepository.parseActions(id, actText),
      cooldownMs: rs.getLong(rs.getColumnIndex('cooldown_ms')),
      lastFiredAt: rs.getLong(rs.getColumnIndex('last_fired_at'))
    };
    return rule;
  }

  private static parseConditions(ruleId: string, text: string): Condition[] {
    if (text.length === 0) {
      return [];
    }
    try {
      const arr = JSON.parse(text) as Condition[];
      return arr === null ? [] : arr;
    } catch (e) {
      throw new BizError(ErrorCode.RULE_PARSE_ERROR, `规则 ${ruleId} 的条件已损坏`);
    }
  }

  private static parseActions(ruleId: string, text: string): Action[] {
    if (text.length === 0) {
      return [];
    }
    try {
      const arr = JSON.parse(text) as Action[];
      return arr === null ? [] : arr;
    } catch (e) {
      throw new BizError(ErrorCode.RULE_PARSE_ERROR, `规则 ${ruleId} 的动作已损坏`);
    }
  }
}
