/**
 * 统一错误码与业务异常。
 * 约定：数据层与领域层只抛 BizError，不返回 null 让上层猜。
 */
export enum ErrorCode {
  OK = 0,
  DEVICE_NOT_FOUND = 1001,
  RULE_PARSE_ERROR = 1002,
  WRITE_FAILED = 1003,
  DB_NOT_READY = 1004,
  INVALID_PARAM = 1005,
  RULE_NOT_FOUND = 1006
}

export class BizError extends Error {
  code: ErrorCode;

  constructor(code: ErrorCode, message: string) {
    super(message);
    this.name = 'BizError';
    this.code = code;
  }

  toString(): string {
    return `[${this.code}] ${this.message}`;
  }
}

/** 把任意 catch 到的异常转成一句可展示的中文提示 */
export function describeError(e: Object): string {
  if (e instanceof BizError) {
    return e.message;
  }
  if (e instanceof Error) {
    return e.message;
  }
  return '未知错误';
}
