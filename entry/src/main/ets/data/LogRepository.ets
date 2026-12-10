import { relationalStore } from '@kit.ArkData';
import { LogType, RuleLog } from '../domain/model/RuleLog';
import { RdbHelper, TABLE_LOG } from './RdbHelper';

const COLUMNS: string[] = ['id', 'rule_id', 'rule_name', 'type', 'message', 'fired_at'];

/** 规则命中日志：只追加，不修改，按时间倒序分页读取 */
export class LogRepository {
  private helper: RdbHelper;

  constructor(helper: RdbHelper) {
    this.helper = helper;
  }

  /** 事务内追加（由 WriteUnit 调用，本身不开事务） */
  async appendInTx(log: RuleLog): Promise<void> {
    const store = await this.helper.getStore();
    const bucket: relationalStore.ValuesBucket = {
      'rule_id': log.ruleId,
      'rule_name': log.ruleName,
      'type': log.type,
      'message': log.message,
      'fired_at': log.firedAt
    };
    await store.insert(TABLE_LOG, bucket);
  }

  /** 独立追加：手动操作这类不参与仿真事务的日志 */
  async append(log: RuleLog): Promise<void> {
    await this.appendInTx(log);
  }

  async page(offset: number, size: number): Promise<RuleLog[]> {
    const store = await this.helper.getStore();
    const pred = new relationalStore.RdbPredicates(TABLE_LOG);
    pred.orderByDesc('fired_at');
    pred.orderByDesc('id');
    pred.limitAs(size);
    pred.offsetAs(offset);
    const rs = await store.query(pred, COLUMNS);
    const list: RuleLog[] = [];
    while (rs.goToNextRow()) {
      const log: RuleLog = {
        id: rs.getLong(rs.getColumnIndex('id')),
        ruleId: rs.getString(rs.getColumnIndex('rule_id')),
        ruleName: rs.getString(rs.getColumnIndex('rule_name')),
        type: rs.getString(rs.getColumnIndex('type')) as LogType,
        message: rs.getString(rs.getColumnIndex('message')),
        firedAt: rs.getLong(rs.getColumnIndex('fired_at'))
      };
      list.push(log);
    }
    rs.close();
    return list;
  }

  async count(): Promise<number> {
    const store = await this.helper.getStore();
    const pred = new relationalStore.RdbPredicates(TABLE_LOG);
    const rs = await store.query(pred, ['id']);
    const n = rs.rowCount;
    rs.close();
    return n < 0 ? 0 : n;
  }

  async clear(): Promise<void> {
    const store = await this.helper.getStore();
    const pred = new relationalStore.RdbPredicates(TABLE_LOG);
    pred.notEqualTo('id', -1);
    await store.delete(pred);
  }
}
