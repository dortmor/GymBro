import 'package:flutter/foundation.dart';

class GlobalDataEvent extends ChangeNotifier {
  static final GlobalDataEvent instance = GlobalDataEvent._();
  GlobalDataEvent._();

  void notifyDataChanged() {
    notifyListeners();
  }
}
