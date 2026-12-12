import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/version.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'min_versions.freezed.dart';

/// No minimum (ADMIN-13): what an app compares its version with until
/// Remote Config says otherwise, so every version may open.
const noMinimumVersion = '0.0.0';

/// The platforms with a minimum of their own, in the order the page lists
/// them.
const List<DevicePlatform> minVersionPlatforms = [
  DevicePlatform.ios,
  DevicePlatform.android,
  DevicePlatform.web,
];

/// Whether the minimum versions can be read and changed here (ADMIN-13).
enum MinVersionsStatus {
  ok,

  /// The server isn't allowed to use Firebase Remote Config yet.
  notSetUp,

  /// This environment has no Remote Config: the local emulators.
  unavailable,
}

/// A version a platform's minimum may be set to, and how many people
/// opened it lately (ADMIN-13).
@freezed
abstract class MinVersionChoice with _$MinVersionChoice {
  const factory({required String version, @Default(0) int people}) =
      _MinVersionChoice;
}

/// The oldest version of each app that may still open (ADMIN-13, #193),
/// and what each may be set to. An app older than its platform's minimum
/// shows Update required and nothing else.
@freezed
abstract class MinVersionSettings with _$MinVersionSettings {
  const factory({
    @Default(MinVersionsStatus.ok) MinVersionsStatus status,

    /// Each platform's minimum, [noMinimumVersion] for none.
    @Default({}) Map<DevicePlatform, String> versions,

    /// What each may be set to, newest first: none, its minimum as it
    /// stands, and the versions people opened lately.
    @Default({}) Map<DevicePlatform, List<MinVersionChoice>> choices,

    /// How many days "lately" is.
    @Default(30) int days,
  }) = _MinVersionSettings;

  const new _();

  /// [platform]'s minimum, [noMinimumVersion] for none.
  String versionOf(DevicePlatform platform) =>
      versions[platform] ?? noMinimumVersion;

  /// How many people lately opened a version of [platform]'s app older
  /// than [version]: the ones a minimum of [version] sends to update.
  int olderPeople(DevicePlatform platform, String version) {
    var people = 0;
    for (final choice in choices[platform] ?? const <MinVersionChoice>[]) {
      if (compareVersions(choice.version, version) < 0) people += choice.people;
    }
    return people;
  }
}
