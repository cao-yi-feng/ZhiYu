import { hilog } from '@kit.PerformanceAnalysisKit';

/** 统一日志出口，方便真机过滤：hdc shell hilog | grep ZhiYu */
export class Logger {
  private static readonly DOMAIN: number = 0x9527;
  private static readonly TAG: string = 'ZhiYu';

  static info(msg: string): void {
    hilog.info(Logger.DOMAIN, Logger.TAG, '%{public}s', msg);
  }

  static warn(msg: string): void {
    hilog.warn(Logger.DOMAIN, Logger.TAG, '%{public}s', msg);
  }

  static error(msg: string): void {
    hilog.error(Logger.DOMAIN, Logger.TAG, '%{public}s', msg);
  }
}
