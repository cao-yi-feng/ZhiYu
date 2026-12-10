import { Props } from '../../common/PropsCodec';

/** 待写回的设备状态变更（内存态，尚未落库） */
export class DeviceChange {
  deviceId: string;
  props: Props;

  constructor(deviceId: string, props: Props) {
    this.deviceId = deviceId;
    this.props = props;
  }
}

/** 动作执行失败的记录，最终会变成一条 FAILED_DEVICE_OFFLINE 日志 */
export class FailRecord {
  ruleId: string;
  ruleName: string;
  deviceId: string;
  reason: string;

  constructor(ruleId: string, ruleName: string, deviceId: string, reason: string) {
    this.ruleId = ruleId;
    this.ruleName = ruleName;
    this.deviceId = deviceId;
    this.reason = reason;
  }
}
