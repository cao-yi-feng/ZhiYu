import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { Logger } from './Logger';

/**
 * 轻量偏好设置：只存「仿真倍速」和「上次选中的房间」这类小配置，
 * 业务数据一律走 RDB，避免把两张存储混用。
 */
export class Prefs {
  private static readonly NAME: string = 'zhiyu_cfg';
  private static readonly KEY_SPEED: string = 'sim_speed';
  private static readonly KEY_ROOM: string = 'last_room';
  private static store: preferences.Preferences | null = null;

  static async init(ctx: common.Context): Promise<void> {
    if (Prefs.store !== null) {
      return;
    }
    try {
      Prefs.store = await preferences.getPreferences(ctx, Prefs.NAME);
    } catch (e) {
      Logger.error(`首选项初始化失败: ${e}`);
    }
  }

  static getSpeed(): number {
    const s = Prefs.store;
    if (s === null) {
      return 1;
    }
    const raw = s.getSync(Prefs.KEY_SPEED, '1') as string;
    const n = Number(raw);
    return isNaN(n) || n <= 0 ? 1 : n;
  }

  static async setSpeed(speed: number): Promise<void> {
    const s = Prefs.store;
    if (s === null) {
      return;
    }
    await s.put(Prefs.KEY_SPEED, `${speed}`);
    await s.flush();
  }

  static getRoom(): string {
    const s = Prefs.store;
    if (s === null) {
      return '全部';
    }
    return s.getSync(Prefs.KEY_ROOM, '全部') as string;
  }

  static async setRoom(room: string): Promise<void> {
    const s = Prefs.store;
    if (s === null) {
      return;
    }
    await s.put(Prefs.KEY_ROOM, room);
    await s.flush();
  }
}
