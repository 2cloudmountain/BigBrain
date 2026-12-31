import 'package:go_router/go_router.dart';

extension CloseAllAndGo on GoRouter {
  /// Like [go], but first closes everything above the tabs.
  ///
  /// go only replaces the pages of the router. A dialog or the folder picker is
  /// not one of them: it would stay above the new screen, even if it was hidden
  /// under a page opened by a notification.
  void closeAllAndGo(String location) {
    routerDelegate.navigatorKey.currentState?.popUntil(
      (route) => route.isFirst,
    );
    go(location);
  }
}
