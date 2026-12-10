import { Props } from '../../common/PropsCodec';

export enum DeviceType {
  AC = 'ac',
  LIGHT = 'light',
  CURTAIN = 'curtain',
  HUMIDIFIER = 'humidifier',
  SENSOR = 'sensor',
  METER = 'meter'
}

/** 设备领域对象：只承载数据，行为集中在 Repository 与 ActionExecutor */
export interface Device {
  id: string;
  name: string;
  type: DeviceType;
  room: string;
  online: boolean;
  props: Props;
  updatedAt: number;
}

export class DeviceMeta {
  static typeLabel(t: DeviceType): string {
    switch (t) {
      case DeviceType.AC:
        return '空调';
      case DeviceType.LIGHT:
        return '灯光';
      case DeviceType.CURTAIN:
        return '窗帘';
      case DeviceType.HUMIDIFIER:
        return '加湿器';
      case DeviceType.SENSOR:
        return '人体感应';
      case DeviceType.METER:
        return '温湿度计';
      default:
        return '设备';
    }
  }

  /** 卡片上显示的主状态，例如「制冷 24℃」「亮度 80%」「无人」 */
  static primaryStatus(d: Device): string {
    const p = d.props;
    switch (d.type) {
      case DeviceType.AC: {
        const on = p.get('on') === true;
        if (!on) {
          return '已关闭';
        }
        return `制冷 ${p.get('targetTemp')}℃`;
      }
      case DeviceType.LIGHT: {
        const on = p.get('on') === true;
        return on ? `亮度 ${p.get('brightness')}%` : '已关闭';
      }
      case DeviceType.CURTAIN: {
        const open = p.get('open') === true;
        return open ? '已打开' : '已关闭';
      }
      case DeviceType.HUMIDIFIER: {
        const on = p.get('on') === true;
        return on ? `档位 ${p.get('level')}` : '已关闭';
      }
      case DeviceType.SENSOR: {
        return p.get('presence') === true ? '有人' : '无人';
      }
      case DeviceType.METER: {
        return `${p.get('temp')}℃ / ${p.get('humidity')}%`;
      }
      default:
        return '--';
    }
  }

  /** 视作「开」的设备，用于卡片上的强调色 */
  static isActive(d: Device): boolean {
    const p = d.props;
    if (d.type === DeviceType.SENSOR) {
      return p.get('presence') === true;
    }
    if (d.type === DeviceType.METER) {
      return true;
    }
    if (d.type === DeviceType.CURTAIN) {
      return p.get('open') === true;
    }
    return p.get('on') === true;
  }
}
