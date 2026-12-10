import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BizError, ErrorCode } from '../common/BizError';
import { Logger } from '../common/Logger';

export const TABLE_DEVICE: string = 'device';
export const TABLE_RULE: string = 'rule';
export const TABLE_LOG: string = 'rule_log';

const DB_NAME: string = 'zhiyu.db';
const DB_VERSION: number = 1;

const SQL_DEVICE: string =
  'CREATE TABLE IF NOT EXISTS device (' +
  'id TEXT PRIMARY KEY, ' +
  'name TEXT NOT NULL, ' +
  'type TEXT NOT NULL, ' +
  'room TEXT NOT NULL, ' +
  'online INTEGER NOT NULL DEFAULT 1, ' +
  'props TEXT NOT NULL DEFAULT \'\', ' +
  'updated_at INTEGER NOT NULL DEFAULT 0)';

const SQL_RULE: string =
  'CREATE TABLE IF NOT EXISTS rule (' +
  'id TEXT PRIMARY KEY, ' +
  'name TEXT NOT NULL, ' +
  'priority INTEGER NOT NULL DEFAULT 0, ' +
  'enabled INTEGER NOT NULL DEFAULT 1, ' +
  'logic TEXT NOT NULL DEFAULT \'AND\', ' +
  'conditions TEXT NOT NULL DEFAULT \'[]\', ' +
  'actions TEXT NOT NULL DEFAULT \'[]\', ' +
  'cooldown_ms INTEGER NOT NULL DEFAULT 0, ' +
  'last_fired_at INTEGER NOT NULL DEFAULT 0)';

const SQL_LOG: string =
  'CREATE TABLE IF NOT EXISTS rule_log (' +
  'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
  'rule_id TEXT NOT NULL, ' +
  'rule_name TEXT NOT NULL, ' +
  'type TEXT NOT NULL, ' +
  'message TEXT NOT NULL, ' +
  'fired_at INTEGER NOT NULL)';

const SQL_IDX_LOG: string = 'CREATE INDEX IF NOT EXISTS idx_log_fired ON rule_log(fired_at DESC)';

/**
 * RDB 单例。建表、版本号与连接管理集中在这里，
 * 上层只通过 getStore() 拿连接，不关心初始化时序。
 */
export class RdbHelper {
  private static instance: RdbHelper | null = null;
  private store: relationalStore.RdbStore | null = null;
  private ready: boolean = false;

  static getInstance(): RdbHelper {
    if (RdbHelper.instance === null) {
      RdbHelper.instance = new RdbHelper();
    }
    return RdbHelper.instance;
  }

  isReady(): boolean {
    return this.ready;
  }

  async init(context: common.Context): Promise<void> {
    if (this.ready) {
      return;
    }
    const config: relationalStore.StoreConfig = {
      name: DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S1
    };
    const store = await relationalStore.getRdbStore(context, config);
    await store.executeSql(SQL_DEVICE);
    await store.executeSql(SQL_RULE);
    await store.executeSql(SQL_LOG);
    await store.executeSql(SQL_IDX_LOG);
    if (store.version === 0) {
      store.version = DB_VERSION;
    }
    this.store = store;
    this.ready = true;
    Logger.info(`数据库就绪，version=${store.version}`);
  }

  async getStore(): Promise<relationalStore.RdbStore> {
    if (this.store === null) {
      throw new BizError(ErrorCode.DB_NOT_READY, '数据库尚未初始化');
    }
    return this.store;
  }
}
