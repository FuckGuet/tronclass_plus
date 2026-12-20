import 'package:get/get.dart';

class ChangkeController extends GetxController {
  var greeting = "夜深了，请注意休息".obs;

  @override
  void onInit() {
    super.onInit();
    _updateGreeting();
  }

  void _updateGreeting() {
    final hour = DateTime.now().hour;

    if (hour >= 6 && hour < 12) {
      greeting.value = "早上好，今天也是充满活力的一天！";
    } else if (hour >= 12 && hour < 18) {
      greeting.value = "下午好，保持充实的一天！";
    } else if (hour >= 18 && hour < 24) {
      greeting.value = "晚上好，放松一下吧！";
    } else {
      greeting.value = "夜深了，请注意休息";
    }
  }
}
