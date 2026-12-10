import { Props } from '../../common/PropsCodec';
import { Action, Command } from '../model/Rule';
import { DeviceSnapshot } from '../model/Snapshot';
import { DeviceChange, FailRecord } from '../model/DeviceChange';
import { RuleHit } from './ConflictResolver';

export class ExecOutcome {
  changes: DeviceChange[] = [];
  failures: FailRecord[] = [];
}

/**
 * 动作执行器。
 *
 * 「失败不中断」是这里的核心约定：单台设备离线或参数越界只产生一条
 * FailRecord，同一规则的其他动作、以及其他规则的动作都继续执行。
 */
export class ActionExecutor {
  static executeAll(hits: RuleHit[], snap: DeviceSnapshot): ExecOutcome {
    const outcome = new ExecOutcome();
    const work = new Map<string, Props>();

    for (const hit of hits) {
      for (const act of hit.actions) {
        if (!snap.has(act.deviceId)) {
          outcome.failures.push(new FailRecord(hit.rule.id, hit.rule.name, act.deviceId, '设备不存在'));
          continue;
        }
        if (!snap.isOnline(act.deviceId)) {
          outcome.failures.push(new FailRecord(hit.rule.id, hit.rule.name, act.deviceId, '设备离线'));
          continue;
        }
        let bucket = work.get(act.deviceId);
        if (bucket === undefined) {
          const base = snap.propsOf(act.deviceId);
          if (base === undefined) {
            continue;
          }
          bucket = base;
          work.set(act.deviceId, bucket);
        }
        const err = ActionExecutor.apply(act, bucket);
        if (err.length > 0) {
          outcome.failures.push(new FailRecord(hit.rule.id, hit.rule.name, act.deviceId, err));
        }
      }
    }

    work.forEach((p: Props, id: string) => {
      outcome.changes.push(new DeviceChange(id, p));
    });
    return outcome;
  }

  /** 把一条动作作用到属性集合上，返回空串表示成功 */
  private static apply(act: Action, props: Props): string {
    switch (act.command) {
      case Command.POWER:
        props.set('on', act.param === 'on' || act.param === 'true');
        return '';
      case Command.SET_TEMP: {
        const n = Number(act.param);
        if (isNaN(n)) {
          return '温度参数非法';
        }
        props.set('targetTemp', ActionExecutor.clamp(n, 16, 30));
        props.set('mode', 'cool');
        props.set('on', true);
        return '';
      }
      case Command.SET_BRIGHTNESS: {
        const n = Number(act.param);
        if (isNaN(n)) {
          return '亮度参数非法';
        }
        const v = ActionExecutor.clamp(n, 0, 100);
        props.set('brightness', v);
        props.set('on', v > 0);
        return '';
      }
      case Command.SET_CURTAIN: {
        const open = act.param === 'open';
        props.set('open', open);
        props.set('percent', open ? 100 : 0);
        return '';
      }
      case Command.SET_LEVEL: {
        const n = Number(act.param);
        if (isNaN(n)) {
          return '档位参数非法';
        }
        props.set('level', ActionExecutor.clamp(n, 1, 5));
        props.set('on', true);
        return '';
      }
      default:
        return `不支持的命令: ${act.command}`;
    }
  }

  private static clamp(v: number, lo: number, hi: number): number {
    if (v < lo) {
      return lo;
    }
    return v > hi ? hi : v;
  }
}
