import { relationalStore } from '@kit.ArkData';
import { Props, PropsCodec } from '../common/PropsCodec';
import { BizError, ErrorCode } from '../common/BizError';
import { Logger } from '../common/Logger';
import { Device, DeviceType } from '../domain/model/Device';
import { DeviceChange } from '../domain/model/DeviceChange';
import { DeviceSnapshot } from '../domain/model/Snapshot';
import { DeviceGateway } from '../domain/port/Gateway';
import { RdbHelper, TABLE_DEVICE } from './RdbHelper';

const COLUMNS: string[] = ['id', 'name', 'type', 'room', 'online', 'props', 'updated_at'];

/**
 * 设备仓储。
 *
 * 读写策略：库是唯一真相源，内存 cache 只是为了一次 tick 内不重复查库。
 * flush 成功后才更新 cache，保证「库里有、内存里才有」。
 */
export class DeviceRepository implements DeviceGateway {
  private helper: RdbHelper;
  private cache: Device[] = [];
  private loaded: boolean = false;

  constructor(helper: RdbHelper) {
    this.helper = helper;
  }

  async load(): Promise<Device[]> {
    const store = await this.helper.getStore();
    const pred = new relationalStore.RdbPredicates(TABLE_DEVICE);
    pred.orderByAsc('id');
    const rs = await store.query(pred, COLUMNS);
    const list: Device[] = [];
    while (rs.goToNextRow()) {
      list.push(this.mapRow(rs));
    }
    rs.close();
    this.cache = list;
    this.loaded = true;
    return this.cache;
  }

  async devices(): Promise<Device[]> {
    if (!this.loaded) {
      return await this.load();
    }
    return this.cache;
  }

  async find(deviceId: string): Promise<Device | undefined> {
    const all = await this.devices();
    for (const d of all) {
      if (d.id === deviceId) {
        return d;
      }
    }
    return undefined;
  }

  async snapshot(): Promise<DeviceSnapshot> {
    return DeviceSnapshot.from(await this.devices());
  }

  /** 手动控制：写库 → 更新 cache → 由调用方广播 */
  async applyManual(deviceId: string, props: Props, now: number): Promise<void> {
    const store = await this.helper.getStore();
    const bucket: relationalStore.ValuesBucket = {
      'props': PropsCodec.encode(props),
      'updated_at': now
    };
    const pred = new relationalStore.RdbPredicates(TABLE_DEVICE);
    pred.equalTo('id', deviceId);
    const rows = await store.update(bucket, pred);
    if (rows === 0) {
      throw new BizError(ErrorCode.DEVICE_NOT_FOUND, `设备不存在：${deviceId}`);
    }
    this.applyToCache(deviceId, props, now);
  }

  /** 事务内写回（由 WriteUnit 调用，本身不开事务） */
  async flushInTx(changes: DeviceChange[], now: number): Promise<void> {
    const store = await this.helper.getStore();
    for (const c of changes) {
      const bucket: relationalStore.ValuesBucket = {
        'props': PropsCodec.encode(c.props),
        'updated_at': now
      };
      const pred = new relationalStore.RdbPredicates(TABLE_DEVICE);
      pred.equalTo('id', c.deviceId);
      await store.update(bucket, pred);
    }
  }

  /** 事务提交成功后再同步内存 cache，避免「界面已变、库里没变」 */
  applyToCache(deviceId: string, props: Props, now: number): void {
    for (let i = 0; i < this.cache.length; i++) {
      if (this.cache[i].id === deviceId) {
        const old = this.cache[i];
        const updated: Device = {
          id: old.id,
          name: old.name,
          type: old.type,
          room: old.room,
          online: old.online,
          props: PropsCodec.copy(props),
          updatedAt: now
        };
        const next = this.cache.slice();
        next[i] = updated;
        this.cache = next;
        return;
      }
    }
  }

  async count(): Promise<number> {
    const store = await this.helper.getStore();
    const pred = new relationalStore.RdbPredicates(TABLE_DEVICE);
    const rs = await store.query(pred, ['id']);
    const n = rs.rowCount;
    rs.close();
    return n < 0 ? 0 : n;
  }

  async insert(device: Device): Promise<void> {
    const store = await this.helper.getStore();
    const bucket: relationalStore.ValuesBucket = {
      'id': device.id,
      'name': device.name,
      'type': device.type,
      'room': device.room,
      'online': device.online ? 1 : 0,
      'props': PropsCodec.encode(device.props),
      'updated_at': device.updatedAt
    };
    await store.insert(TABLE_DEVICE, bucket);
  }

  private mapRow(rs: relationalStore.ResultSet): Device {
    const id = rs.getString(rs.getColumnIndex('id'));
    let props: Props;
    try {
      props = PropsCodec.parse(rs.getString(rs.getColumnIndex('props')));
    } catch (e) {
      // 单条属性损坏不能让整个列表崩掉：降级为空属性，规则侧会记 SKIPPED_CONDITION
      props = PropsCodec.empty();
      Logger.warn(`设备 ${id} 的属性数据损坏，已降级为空属性`);
    }
    const device: Device = {
      id: id,
      name: rs.getString(rs.getColumnIndex('name')),
      type: rs.getString(rs.getColumnIndex('type')) as DeviceType,
      room: rs.getString(rs.getColumnIndex('room')),
      online: rs.getLong(rs.getColumnIndex('online')) === 1,
      props: props,
      updatedAt: rs.getLong(rs.getColumnIndex('updated_at'))
    };
    return device;
  }
}
