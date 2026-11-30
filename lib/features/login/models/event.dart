import 'package:onetj/app/presentation/ui_event.dart';

/// 登录成功、令牌已写入本机。
///
/// 由登录页在成功回调后发出，表示这次登录流程已经完成；视图收到后关闭
/// 登录页，后续跳转由视图决定。
class LoginSucceededEvent extends UiEvent {
  const LoginSucceededEvent();
}
