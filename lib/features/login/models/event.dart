import 'package:onetj/app/presentation/ui_event.dart';

/// 登录成功、令牌已写入本机。
///
/// 登录页是通过 `context.push` 打开的页面，位于路由栈顶：go_router 的
/// `refreshListenable` 只按基础 location（如 `/home`）重新求值，不会重新求值
/// 这个被 push 的 `/login`，因此路由守卫的「已登录离开登录页」规则对通过
/// `context.push` 打开的登录页不生效。由视图监听本事件完成离开登录页的跳转，
/// 视图模型不携带路由知识。
class LoginSucceededEvent extends UiEvent {
  const LoginSucceededEvent();
}
