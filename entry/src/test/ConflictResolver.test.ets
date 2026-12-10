import { describe, it, expect } from '@ohos/hypium';
import { ConflictResolver, RuleHit } from '../main/ets/domain/rule/ConflictResolver';
import { OpType } from '../main/ets/domain/model/Rule';
import { act, cond, rule } from './Mocks';

export default function conflictTest() {
  describe('ConflictResolver', () => {
    it('higher_priority_wins_device', 0, () => {
      const hi = rule('r1', 10, [cond('dev_th', 'temp', OpType.GT, '1')], [act('dev_ac', 'SET_TEMP', '24')], 0, 0);
      const lo = rule('r2', 5, [cond('dev_th', 'temp', OpType.GT, '1')], [act('dev_ac', 'SET_TEMP', '26')], 0, 0);
      const hits = [new RuleHit(lo, lo.actions), new RuleHit(hi, hi.actions)];
      const res = ConflictResolver.resolve(hits);
      expect(res.effective.length).assertEqual(1);
      expect(res.effective[0].rule.id).assertEqual('r1');
      expect(res.drops.length).assertEqual(1);
      expect(res.drops[0].ruleId).assertEqual('r2');
    });

    it('same_priority_is_stable', 0, () => {
      const a = rule('r1', 5, [], [act('dev_ac', 'SET_TEMP', '24')], 0, 0);
      const b = rule('r2', 5, [], [act('dev_ac', 'SET_TEMP', '26')], 0, 0);
      const order1 = ConflictResolver.resolve([new RuleHit(b, b.actions), new RuleHit(a, a.actions)]);
      const order2 = ConflictResolver.resolve([new RuleHit(a, a.actions), new RuleHit(b, b.actions)]);
      expect(order1.effective[0].rule.id).assertEqual('r1');
      expect(order2.effective[0].rule.id).assertEqual('r1');
    });

    it('different_devices_both_kept', 0, () => {
      const a = rule('r1', 5, [], [act('dev_ac', 'SET_TEMP', '24')], 0, 0);
      const b = rule('r2', 3, [], [act('dev_light', 'SET_BRIGHTNESS', '80')], 0, 0);
      const res = ConflictResolver.resolve([new RuleHit(a, a.actions), new RuleHit(b, b.actions)]);
      expect(res.effective.length).assertEqual(2);
      expect(res.drops.length).assertEqual(0);
    });
  });
}
