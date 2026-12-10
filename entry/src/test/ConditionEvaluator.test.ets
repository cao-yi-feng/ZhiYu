import { describe, it, expect } from '@ohos/hypium';
import { ConditionEvaluator } from '../main/ets/domain/rule/ConditionEvaluator';
import { DeviceSnapshot } from '../main/ets/domain/model/Snapshot';
import { LogicType, OpType } from '../main/ets/domain/model/Rule';
import { cond, meterDevice, presenceDevice } from './Mocks';

function snapOf(temp: number, humidity: number, present: boolean): DeviceSnapshot {
  return DeviceSnapshot.from([meterDevice(temp, humidity, true), presenceDevice(present)]);
}

export default function conditionTest() {
  describe('ConditionEvaluator', () => {
    it('gte_hits_when_equal', 0, () => {
      const r = ConditionEvaluator.evaluate(cond('dev_th', 'temp', OpType.GTE, '30'), snapOf(30, 50, true));
      expect(r.passed).assertTrue();
    });

    it('gt_misses_when_equal', 0, () => {
      const r = ConditionEvaluator.evaluate(cond('dev_th', 'temp', OpType.GT, '30'), snapOf(30, 50, true));
      expect(r.passed).assertFalse();
    });

    it('missing_field_fails_with_reason', 0, () => {
      const r = ConditionEvaluator.evaluate(cond('dev_th', 'no_such_field', OpType.GT, '1'), snapOf(28, 50, true));
      expect(r.passed).assertFalse();
      expect(r.reason).assertContain('字段不存在');
    });

    it('deleted_device_fails', 0, () => {
      const r = ConditionEvaluator.evaluate(cond('dev_gone', 'temp', OpType.GT, '1'), snapOf(28, 50, true));
      expect(r.passed).assertFalse();
    });

    it('empty_conditions_always_true', 0, () => {
      const r = ConditionEvaluator.evaluateAll([], snapOf(20, 80, false), LogicType.AND);
      expect(r.passed).assertTrue();
    });

    it('and_requires_all', 0, () => {
      const conds = [
        cond('dev_th', 'temp', OpType.GTE, '30'),
        cond('dev_presence', 'presence', OpType.EQ, 'true')
      ];
      const ok = ConditionEvaluator.evaluateAll(conds, snapOf(31, 50, true), LogicType.AND);
      const bad = ConditionEvaluator.evaluateAll(conds, snapOf(31, 50, false), LogicType.AND);
      expect(ok.passed).assertTrue();
      expect(bad.passed).assertFalse();
    });

    it('or_needs_any', 0, () => {
      const conds = [
        cond('dev_th', 'temp', OpType.GTE, '35'),
        cond('dev_presence', 'presence', OpType.EQ, 'true')
      ];
      const r = ConditionEvaluator.evaluateAll(conds, snapOf(20, 50, true), LogicType.OR);
      expect(r.passed).assertTrue();
    });

    it('boolean_eq_works', 0, () => {
      const r = ConditionEvaluator.evaluate(cond('dev_presence', 'presence', OpType.EQ, 'true'), snapOf(20, 50, true));
      const r2 = ConditionEvaluator.evaluate(cond('dev_presence', 'presence', OpType.EQ, 'false'), snapOf(20, 50, true));
      expect(r.passed).assertTrue();
      expect(r2.passed).assertFalse();
    });
  });
}
