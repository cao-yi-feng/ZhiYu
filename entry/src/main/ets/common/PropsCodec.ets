import { BizError, ErrorCode } from './BizError';

/** 设备属性只允许三种原子类型 */
export type PropValue = number | boolean | string;

/** 设备属性集合：字段名 → 属性值 */
export type Props = Map<string, PropValue>;

const FORMAT_VERSION: string = 'v1';

/**
 * 属性编解码与类型归一化。
 *
 * 存库格式：v1|on=b:true;brightness=n:80;mode=s:cool
 * 值前面带类型标记（n/b/s），这样布尔值取回来仍然是布尔值，
 * 不会退化成字符串 "true" —— 这是 5.3 节记录的一个真实踩坑。
 */
export class PropsCodec {
  static empty(): Props {
    return new Map<string, PropValue>();
  }

  static copy(src: Props): Props {
    const dst = new Map<string, PropValue>();
    src.forEach((v: PropValue, k: string) => {
      dst.set(k, v);
    });
    return dst;
  }

  static encode(p: Props): string {
    const parts: string[] = [];
    p.forEach((v: PropValue, k: string) => {
      if (typeof v === 'number') {
        parts.push(`${k}=n:${PropsCodec.trimNum(v)}`);
      } else if (typeof v === 'boolean') {
        parts.push(`${k}=b:${v ? 'true' : 'false'}`);
      } else {
        parts.push(`${k}=s:${PropsCodec.sanitize(v)}`);
      }
    });
    return `${FORMAT_VERSION}|${parts.join(';')}`;
  }

  static parse(text: string): Props {
    const p = new Map<string, PropValue>();
    if (text.length === 0) {
      return p;
    }
    if (!text.startsWith(`${FORMAT_VERSION}|`)) {
      throw new BizError(ErrorCode.RULE_PARSE_ERROR, `属性数据已损坏：${text.substring(0, 12)}`);
    }
    const body = text.substring(FORMAT_VERSION.length + 1);
    if (body.length === 0) {
      return p;
    }
    const items: string[] = body.split(';');
    for (const item of items) {
      const eq = item.indexOf('=');
      if (eq <= 0) {
        continue;
      }
      const key = item.substring(0, eq);
      const rest = item.substring(eq + 1);
      const colon = rest.indexOf(':');
      if (colon < 1) {
        continue;
      }
      const tag = rest.substring(0, colon);
      const val = rest.substring(colon + 1);
      if (tag === 'n') {
        const n = Number(val);
        p.set(key, isNaN(n) ? 0 : n);
      } else if (tag === 'b') {
        p.set(key, val === 'true');
      } else {
        p.set(key, val);
      }
    }
    return p;
  }

  /** 把任意属性值归一化成数字，不可转换时返回 NaN */
  static num(v: PropValue | undefined): number {
    if (v === undefined) {
      return NaN;
    }
    if (typeof v === 'number') {
      return v;
    }
    if (typeof v === 'boolean') {
      return v ? 1 : 0;
    }
    if (v.length === 0) {
      return NaN;
    }
    return Number(v);
  }

  /** 把任意属性值归一化成布尔，兼容 "true" / "1" / "on" 这类字符串 */
  static bool(v: PropValue | undefined): boolean {
    if (v === undefined) {
      return false;
    }
    if (typeof v === 'boolean') {
      return v;
    }
    if (typeof v === 'number') {
      return v !== 0;
    }
    return v === 'true' || v === '1' || v === 'on';
  }

  static text(v: PropValue | undefined): string {
    if (v === undefined) {
      return '';
    }
    if (typeof v === 'string') {
      return v;
    }
    return `${v}`;
  }

  /** 等值比较：先比类型语义，再做数值归一，避免 "80" !== 80 这类误判 */
  static eq(actual: PropValue, expect: PropValue): boolean {
    const bothNumeric = typeof actual !== 'string' || typeof expect !== 'string';
    if (bothNumeric) {
      const a = PropsCodec.num(actual);
      const b = PropsCodec.num(expect);
      if (!isNaN(a) && !isNaN(b)) {
        return a === b;
      }
    }
    const lb = typeof actual === 'boolean' || typeof expect === 'boolean';
    if (lb) {
      return PropsCodec.bool(actual) === PropsCodec.bool(expect);
    }
    return PropsCodec.text(actual) === PropsCodec.text(expect);
  }

  static show(v: PropValue | undefined, unit: string): string {
    if (v === undefined) {
      return '--';
    }
    if (typeof v === 'boolean') {
      return v ? '开' : '关';
    }
    if (typeof v === 'number') {
      const s = Number.isInteger(v) ? `${v}` : v.toFixed(1);
      return unit.length > 0 ? `${s}${unit}` : s;
    }
    return v;
  }

  private static trimNum(v: number): string {
    if (Number.isInteger(v)) {
      return `${v}`;
    }
    return v.toFixed(2);
  }

  private static sanitize(s: string): string {
    return s.replace(/[;=|]/g, '_');
  }
}
