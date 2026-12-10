import { PropValue, PropsCodec } from '../../common/PropsCodec';
import { Condition, LogicType, OpType } from '../model/Rule';
import { DeviceSnapshot } from '../model/Snapshot';
import { EvalResult } from './EvalResult';

/**
 * 条件求值器。
 *
 * 设计要点：
 * 1) 算子用字符串枚举，跟随规则一起序列化入库，不用函数指针；
 * 2) 字段不存在时返回 fail 而不是抛异常——「规则引用了已删除的设备」
 *    是很常见的情况，应该平稳降级成一条 SKIPPED_CONDITION 日志；
 * 3) 空条件视为恒真，让「无条件直接执行」的规则也能表达。
 */
export class ConditionEvaluator {
  static evaluate(cond: Condition, snap: DeviceSnapshot): EvalResult {
    const v: PropValue | undefined = snap.valueOf(cond.deviceId, cond.field);
    if (v === undefined) {
      return EvalResult.fail(`字段不存在: ${cond.deviceId}.${cond.field}`);
    }
    switch (cond.op) {
      case OpType.GT:
        return EvalResult.of(PropsCodec.num(v) > PropsCodec.num(cond.valueText));
      case OpType.GTE:
        return EvalResult.of(PropsCodec.num(v) >= PropsCodec.num(cond.valueText));
      case OpType.LT:
        return EvalResult.of(PropsCodec.num(v) < PropsCodec.num(cond.valueText));
      case OpType.LTE:
        return EvalResult.of(PropsCodec.num(v) <= PropsCodec.num(cond.valueText));
      case OpType.EQ:
        return EvalResult.of(PropsCodec.eq(v, cond.valueText));
      case OpType.NEQ:
        return EvalResult.of(!PropsCodec.eq(v, cond.valueText));
      default:
        return EvalResult.fail(`不支持的算子: ${cond.op}`);
    }
  }

  static evaluateAll(conds: Condition[], snap: DeviceSnapshot,
                     logic: LogicType): EvalResult {
    if (conds.length === 0) {
      return EvalResult.of(true);
    }
    let hit = 0;
    let firstFail = '';
    for (const c of conds) {
      const r = ConditionEvaluator.evaluate(c, snap);
      if (r.passed) {
        hit++;
        if (logic === LogicType.OR) {
          return EvalResult.of(true);
        }
      } else if (firstFail.length === 0) {
        firstFail = r.reason;
      }
    }
    const ok = logic === LogicType.OR ? hit > 0 : hit === conds.length;
    return ok ? EvalResult.of(true) : EvalResult.fail(firstFail);
  }
}
