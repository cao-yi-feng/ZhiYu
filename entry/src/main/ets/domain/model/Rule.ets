export enum LogicType {
  AND = 'AND',
  OR = 'OR'
}

export enum OpType {
  GT = 'GT',
  GTE = 'GTE',
  LT = 'LT',
  LTE = 'LTE',
  EQ = 'EQ',
  NEQ = 'NEQ'
}

export class OpMeta {
  static label(op: OpType): string {
    switch (op) {
      case OpType.GT:
        return '高于';
      case OpType.GTE:
        return '不低于';
      case OpType.LT:
        return '低于';
      case OpType.LTE:
        return '不高于';
      case OpType.EQ:
        return '等于';
      case OpType.NEQ:
        return '不等于';
      default:
        return op;
    }
  }

  static all(): OpType[] {
    return [OpType.GT, OpType.GTE, OpType.LT, OpType.LTE, OpType.EQ, OpType.NEQ];
  }
}

/**
 * 判断条件。valueText 统一用字符串承载，求值时按目标字段的实际类型归一，
 * 这样规则 JSON 序列化不会因为联合类型来回丢失信息。
 */
export interface Condition {
  deviceId: string;
  field: string;
  op: OpType;
  valueText: string;
}

/** 执行动作：command 决定属性怎么改，param 是命令参数 */
export interface Action {
  deviceId: string;
  command: string;
  param: string;
}

export interface Rule {
  id: string;
  name: string;
  priority: number;
  enabled: boolean;
  logic: LogicType;
  conditions: Condition[];
  actions: Action[];
  cooldownMs: number;
  lastFiredAt: number;
}

export enum Command {
  POWER = 'POWER',
  SET_TEMP = 'SET_TEMP',
  SET_BRIGHTNESS = 'SET_BRIGHTNESS',
  SET_CURTAIN = 'SET_CURTAIN',
  SET_LEVEL = 'SET_LEVEL'
}

export class CommandMeta {
  static label(c: string): string {
    switch (c) {
      case Command.POWER:
        return '开关';
      case Command.SET_TEMP:
        return '制冷到';
      case Command.SET_BRIGHTNESS:
        return '调到亮度';
      case Command.SET_CURTAIN:
        return '窗户';
      case Command.SET_LEVEL:
        return '调到档位';
      default:
        return c;
    }
  }
}
