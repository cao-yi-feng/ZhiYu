import { describe, it, expect } from '@ohos/hypium';
import { RuleEngine } from '../main/ets/domain/rule/RuleEngine';
import { StateBus } from '../main/ets/common/StateBus';
import { OpType } from '../main/ets/domain/model/Rule';
import {
  MockDeviceGateway, MockRuleGateway, MockWriter,
  acDevice, act, cond, meterDevice, presenceDevice, rule
} from './Mocks';

const NOW: number = 1000000000000;

export default function engineTest() {
  describe('RuleEngine', () => {
    it('tick_executes_and_commits_once', 0, async () => {
      const devs = [meterDevice(32, 50, true), presenceDevice(true), acDevice(false, 26, true)];
      const r = rule('r1', 10, [cond('dev_th', 'temp', OpType.GTE, '30')],
        [act('dev_ac', 'SET_TEMP', '24')], 15000, 0);
      const writer = new MockWriter();
      const engine = new RuleEngine(new MockDeviceGateway(devs), new MockRuleGateway([r]),
        writer, StateBus.getInstance());
      const res = await engine.tick(NOW);
      expect(res.hitRules).assertEqual(1);
      expect(writer.commitCount).assertEqual(1);
      expect(writer.logCountOf('EXECUTED')).assertEqual(1);
      expect(writer.changes.length).assertEqual(1);
    });

    it('cooldown_blocks_repeat', 0, async () => {
      const devs = [meterDevice(32, 50, true), acDevice(false, 26, true)];
      const r = rule('r1', 10, [cond('dev_th', 'temp', OpType.GTE, '30')],
        [act('dev_ac', 'SET_TEMP', '24')], 15000, NOW - 5000);
      const writer = new MockWriter();
      const engine = new RuleEngine(new MockDeviceGateway(devs), new MockRuleGateway([r]),
        writer, StateBus.getInstance());
      const res = await engine.tick(NOW);
      expect(res.hitRules).assertEqual(0);
      expect(writer.logCountOf('DROPPED_COOLDOWN')).assertEqual(1);
    });

    it('cooldown_boundary_allows_after_window', 0, async () => {
      const devs = [meterDevice(32, 50, true), acDevice(false, 26, true)];
      const r = rule('r1', 10, [cond('dev_th', 'temp', OpType.GTE, '30')],
        [act('dev_ac', 'SET_TEMP', '24')], 15000, NOW - 15000);
      const writer = new MockWriter();
      const engine = new RuleEngine(new MockDeviceGateway(devs), new MockRuleGateway([r]),
        writer, StateBus.getInstance());
      const res = await engine.tick(NOW);
      expect(res.hitRules).assertEqual(1);
    });

    it('skipped_condition_is_logged', 0, async () => {
      const devs = [meterDevice(20, 50, true), acDevice(false, 26, true)];
      const r = rule('r1', 10, [cond('dev_th', 'temp', OpType.GTE, '30')],
        [act('dev_ac', 'SET_TEMP', '24')], 15000, 0);
      const writer = new MockWriter();
      const engine = new RuleEngine(new MockDeviceGateway(devs), new MockRuleGateway([r]),
        writer, StateBus.getInstance());
      const res = await engine.tick(NOW);
      expect(res.hitRules).assertEqual(0);
      expect(writer.logCountOf('SKIPPED_CONDITION')).assertEqual(1);
    });

    it('empty_snapshot_does_nothing', 0, async () => {
      const writer = new MockWriter();
      const engine = new RuleEngine(new MockDeviceGateway([]), new MockRuleGateway([]),
        writer, StateBus.getInstance());
      const res = await engine.tick(NOW);
      expect(res.hitRules).assertEqual(0);
      expect(writer.commitCount).assertEqual(0);
    });
  });
}
