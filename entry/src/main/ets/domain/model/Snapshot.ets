import { Props, PropValue, PropsCodec } from '../../common/PropsCodec';
import { Device } from './Device';

/**
 * 一次仿真步长内的只读设备快照。
 *
 * 关键约束：tick 过程中规则只能读、不能写。所有写操作都先攒在
 * DeviceChange 里，事务落库成功后再统一生效。这样同一份数据 +
 * 同一个时间戳必然得到同一结果，仿真可复现、测试可断言。
 */
export class DeviceSnapshot {
  private propsIndex: Map<string, Props> = new Map<string, Props>();
  private onlineIndex: Map<string, boolean> = new Map<string, boolean>();
  private size: number = 0;

  static from(devices: Device[]): DeviceSnapshot {
    const s = new DeviceSnapshot();
    for (const d of devices) {
      s.propsIndex.set(d.id, PropsCodec.copy(d.props));
      s.onlineIndex.set(d.id, d.online);
    }
    s.size = devices.length;
    return s;
  }

  isEmpty(): boolean {
    return this.size === 0;
  }

  has(deviceId: string): boolean {
    return this.propsIndex.has(deviceId);
  }

  isOnline(deviceId: string): boolean {
    const v = this.onlineIndex.get(deviceId);
    return v === true;
  }

  valueOf(deviceId: string, field: string): PropValue | undefined {
    const p = this.propsIndex.get(deviceId);
    if (p === undefined) {
      return undefined;
    }
    return p.get(field);
  }

  propsOf(deviceId: string): Props | undefined {
    const p = this.propsIndex.get(deviceId);
    if (p === undefined) {
      return undefined;
    }
    return PropsCodec.copy(p);
  }

  deviceIds(): string[] {
    return Array.from(this.propsIndex.keys());
  }
}
