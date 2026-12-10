import { Props, PropsCodec } from '../../common/PropsCodec';
import { Device, DeviceType } from '../model/Device';
import { DeviceRepository } from '../../data/DeviceRepository';

/**
 * 环境仿真器：每步让温湿度缓慢漂移、偶尔翻转「有人/无人」，
 * 让规则有真实的触发机会，而不是只能靠手动改属性演示。
 */
export class Simulator {
  private devices: DeviceRepository;

  constructor(devices: DeviceRepository) {
    this.devices = devices;
  }

  async drift(now: number): Promise<void> {
    const list = await this.devices.devices();
    let acOn = false;
    let humidifierOn = false;
    for (const d of list) {
      if (d.type === DeviceType.AC && d.props.get('on') === true) {
        acOn = true;
      }
      if (d.type === DeviceType.HUMIDIFIER && d.props.get('on') === true) {
        humidifierOn = true;
      }
    }

    for (const d of list) {
      if (!d.online) {
        continue;
      }
      if (d.type === DeviceType.METER) {
        const props: Props = PropsCodec.copy(d.props);
        let t = PropsCodec.num(props.get('temp')) + (Math.random() * 1.6 - 0.4);
        if (acOn) {
          t -= 1.2;
        }
        let h = PropsCodec.num(props.get('humidity')) + (Math.random() * 1.2 - 1.0);
        if (humidifierOn) {
          h += 2.4;
        }
        props.set('temp', Simulator.round1(Simulator.clamp(t, 18, 38)));
        props.set('humidity', Math.round(Simulator.clamp(h, 20, 88)));
        await this.devices.applyManual(d.id, props, now);
      } else if (d.type === DeviceType.SENSOR) {
        if (Math.random() < 0.12) {
          const props: Props = PropsCodec.copy(d.props);
          props.set('presence', props.get('presence') !== true);
          await this.devices.applyManual(d.id, props, now);
        }
      }
    }
  }

  private static clamp(v: number, lo: number, hi: number): number {
    if (v < lo) {
      return lo;
    }
    return v > hi ? hi : v;
  }

  private static round1(v: number): number {
    return Math.round(v * 10) / 10;
  }
}
