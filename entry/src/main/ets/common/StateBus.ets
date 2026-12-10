import { DeviceChange } from '../domain/model/DeviceChange';

export type ChangeListener = (changes: DeviceChange[]) => void;

/**
 * 极简状态总线：领域层写回成功后广播一次，界面层订阅后重新拉取快照。
 *
 * 之所以不让领域层直接持有 @State，是为了让规则引擎能在没有 UI 的
 * 单元测试里跑起来（见 5.3 节第 4 个问题的修复）。
 */
export class StateBus {
  private static instance: StateBus | null = null;
  private listeners: ChangeListener[] = [];
  private revision: number = 0;

  static getInstance(): StateBus {
    if (StateBus.instance === null) {
      StateBus.instance = new StateBus();
    }
    return StateBus.instance;
  }

  subscribe(listener: ChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unsubscribe(listener: ChangeListener): void {
    const i = this.listeners.indexOf(listener);
    if (i >= 0) {
      this.listeners.splice(i, 1);
    }
  }

  publish(changes: DeviceChange[]): void {
    this.revision++;
    for (const l of this.listeners) {
      l(changes);
    }
  }

  /** 供界面在订阅建立后立即对齐一次，避免错过订阅前的事件 */
  getRevision(): number {
    return this.revision;
  }
}
