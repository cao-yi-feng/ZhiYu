import propsCodecTest from './PropsCodec.test';
import conditionTest from './ConditionEvaluator.test';
import conflictTest from './ConflictResolver.test';
import executorTest from './ActionExecutor.test';
import engineTest from './RuleEngine.test';

export default function testsuite() {
  propsCodecTest();
  conditionTest();
  conflictTest();
  executorTest();
  engineTest();
}
