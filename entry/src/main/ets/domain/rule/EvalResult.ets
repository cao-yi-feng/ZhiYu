export class EvalResult {
  passed: boolean;
  reason: string;

  private constructor(passed: boolean, reason: string) {
    this.passed = passed;
    this.reason = reason;
  }

  static of(passed: boolean): EvalResult {
    return new EvalResult(passed, passed ? '' : '条件不成立');
  }

  static ok(): EvalResult {
    return new EvalResult(true, '');
  }

  static fail(reason: string): EvalResult {
    return new EvalResult(false, reason);
  }
}
