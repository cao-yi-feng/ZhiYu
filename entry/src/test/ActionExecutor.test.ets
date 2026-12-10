import { describe, it, expect } from '@ohos/hypium';
import { ActionExecutor } from '../main/ets/domain/rule/ActionExecutor';
import { RuleHit } from '../main/ets/domain/rule/ConflictResolver';
import { DeviceSnapshot } from '../main/ets/domain/model/Snapshot';
import { PropsCodec } from '../main/ets/common/PropsCodec';
import { acDevice, act, lightDevice, rule } from './Mocks';

export default function executorTest() {
  describe('ActionExecutor', () => {
    it('temp_is_clamped', 0, () => {
      const snap = DeviceSnapshot.from([acDevice(false, 26, true)]);
      const r = rule('r1', 10, [], [act('dev_ac', 'SET_TEMP', '99')], 0, 0);
      const out = ActionExecutor.executeAll([new RuleHit(r, r.actions)], snap);
      expect(out.changes.length).assertEqual(1);
      expect(PropsCodec.num(out.changes[0].props.get('targetTemp'))).assertEqual(30);
      expect(out.changes[0].props.get('on')).assertEqual(true);
    });

    it('offline_device_fails_without_breaking', 0, () => {
      const snap = DeviceSnapshot.from([acDevice(false, 26, false), lightDevice(false, 100)]);
      const r = rule('r1', 10, [], [act('dev_ac', 'SET_TEMP', '24'), act('dev_light', 'SET_BRIGHTNESS', '80')], 0, 0);
      const out = ActionExecutor.executeAll([new RuleHit(r, r.actions)], snap);
      expect(out.failures.length).assertEqual(1);
      expect(out.failures[0].reason).assertContain('离线');
      expect(out.changes.length).assertEqual(1);
      expect(out.changes[0].deviceId).assertEqual('dev_light');
    });

    it('zero_brightness_turns_off', 0, () => {
      const snap = DeviceSnapshot.from([lightDevice(true, 80)]);
      const r = rule('r1', 10, [], [act('dev_light', 'SET_BRIGHTNESS', '0')], 0, 0);
      const out = ActionExecutor.executeAll([new RuleHit(r, r.actions)], snap);
      expect(out.changes[0].props.get('brightness')).assertEqual(0);
      expect(out.changes[0].props.get('on')).assertEqual(false);
    });

    it('unknown_command_is_reported', 0, () => {
      const snap = DeviceSnapshot.from([lightDevice(true, 80)]);
      const r = rule('r1', 10, [], [act('dev_light', 'REBOOT', '')], 0, 0);
      const out = ActionExecutor.executeAll([new RuleHit(r, r.actions)], snap);
      expect(out.failures.length).assertEqual(1);
    });
  });
}
