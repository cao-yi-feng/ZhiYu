export enum LogType {
  EXECUTED = 'EXECUTED',
  SKIPPED_CONDITION = 'SKIPPED_CONDITION',
  DROPPED_COOLDOWN = 'DROPPED_COOLDOWN',
  DROPPED_CONFLICT = 'DROPPED_CONFLICT',
  FAILED_DEVICE_OFFLINE = 'FAILED_DEVICE_OFFLINE',
  MANUAL = 'MANUAL'
}

export class LogTypeMeta {
  static label(t: LogType): string {
    switch (t) {
      case LogType.EXECUTED:
        return '已执行';
      case LogType.SKIPPED_CONDITION:
        return '条件不满足';
      case LogType.DROPPED_COOLDOWN:
        return '冷却中';
      case LogType.DROPPED_CONFLICT:
        return '被高优先级抢占';
      case LogType.FAILED_DEVICE_OFFLINE:
        return '设备离线';
      case LogType.MANUAL:
        return '手动操作';
      default:
        return t;
    }
  }

  /** 徽标底色：执行成功用青绿，丢弃类用琥珀，失败用红 */
  static color(t: LogType): string {
    switch (t) {
      case LogType.EXECUTED:
        return '#0E9384';
      case LogType.MANUAL:
        return '#4F6BED';
      case LogType.SKIPPED_CONDITION:
        return '#8A94A6';
      case LogType.DROPPED_COOLDOWN:
        return '#D97706';
      case LogType.DROPPED_CONFLICT:
        return '#B45309';
      case LogType.FAILED_DEVICE_OFFLINE:
        return '#DC2626';
      default:
        return '#8A94A6';
    }
  }
}

export interface RuleLog {
  id: number;
  ruleId: string;
  ruleName: string;
  type: LogType;
  message: string;
  firedAt: number;
}

export class LogClock {
  /** 日志列表上的时间显示：HH:mm:ss */
  static time(firedAt: number): string {
    const d = new Date(firedAt);
    const hh = d.getHours() < 10 ? `0${d.getHours()}` : `${d.getHours()}`;
    const mm = d.getMinutes() < 10 ? `0${d.getMinutes()}` : `${d.getMinutes()}`;
    const ss = d.getSeconds() < 10 ? `0${d.getSeconds()}` : `${d.getSeconds()}`;
    return `${hh}:${mm}:${ss}`;
  }
}
