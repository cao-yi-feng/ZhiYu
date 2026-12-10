import { describe, it, expect } from '@ohos/hypium';
import { PropsCodec } from '../main/ets/common/PropsCodec';
import { BizError, ErrorCode } from '../main/ets/common/BizError';
import { makeProps } from './Mocks';

export default function propsCodecTest() {
  describe('PropsCodec', () => {
    it('round_trip_keeps_types', 0, () => {
      const src = makeProps([['on', true], ['brightness', 80], ['mode', 'cool']]);
      const decoded = PropsCodec.parse(PropsCodec.encode(src));
      expect(decoded.get('on')).assertEqual(true);
      expect(decoded.get('brightness')).assertEqual(80);
      expect(decoded.get('mode')).assertEqual('cool');
    });

    it('false_is_still_boolean', 0, () => {
      const src = makeProps([['open', false]]);
      const decoded = PropsCodec.parse(PropsCodec.encode(src));
      expect(decoded.get('open')).assertEqual(false);
    });

    it('corrupt_text_throws', 0, () => {
      let code = ErrorCode.OK;
      try {
        PropsCodec.parse('{bad');
      } catch (e) {
        code = (e as BizError).code;
      }
      expect(code).assertEqual(ErrorCode.RULE_PARSE_ERROR);
    });

    it('num_normalizes_string', 0, () => {
      expect(PropsCodec.num('80')).assertEqual(80);
      expect(PropsCodec.num(true)).assertEqual(1);
    });

    it('eq_ignores_string_number_gap', 0, () => {
      expect(PropsCodec.eq(80, '80')).assertTrue();
      expect(PropsCodec.eq(true, 'true')).assertTrue();
      expect(PropsCodec.eq('cool', 'cool')).assertTrue();
      expect(PropsCodec.eq(30, '31')).assertFalse();
    });
  });
}
