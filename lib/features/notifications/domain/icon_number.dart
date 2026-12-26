/// The number on BattlePlan's icon: how many answers are waiting on this
/// person (#228, NOTIF-12). The server counts them, and sends the number
/// with reminders and whenever it changes; the app only puts it right when
/// it's opened.
abstract interface class IconNumber {
  /// Whether this device keeps one: iPhones and iPads, so far.
  bool get shown;

  /// Tells the phone's side that Firebase is running, so Going, Maybe and
  /// Can't go on a reminder work when the app isn't (ARCH §6.15).
  Future<void> start();

  /// How many answers are waiting now, from the server.
  Future<int> waiting();

  /// Puts [number] on the icon; 0 takes it off.
  Future<void> show(int number);
}
