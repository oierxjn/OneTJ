import 'package:onetj/app/presentation/ui_event.dart';

/// 登录成功、令牌已写入本机。
///
/// 登录页是通过 `context.push` 打开的覆盖层：go_router 的
/// `refreshListenable` 只重新求值底层位置（如 `/home`），不会重算被 push 的
/// `/login`，因此路由守卫的「已登录离开登录页」规则对 push 场景不可见。
/// 由视图监听本事件完成退场导航，视图模型不携带路由知识。
class LoginSucceededEvent extends UiEvent {
  const LoginSucceededEvent();
}
