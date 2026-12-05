// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'user_profile.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$UserProfile {

 String get uid; String get displayName; UserStatus get status; String? get email; String? get photoPath; ThemePreference get themeMode;/// The color scheme for the top screens and every team or group not
/// picked for (SET-2). Null: the one [themeMode] maps to.
 TeamScheme? get colorScheme;/// The candy color behind the icon's initials when there's no photo
/// (SET-8). Null: the hashed color from the name.
 AvatarColor? get avatarColor;/// The time zone every time shows in, wherever the person is (SET-7),
/// an IANA ID such as "America/Chicago". Null is Automatic: the
/// device's zone, which follows them as they travel.
 String? get timeZone;/// The one phone number on their profile (#157). No team sees it until
/// they share it there (TEAM-10); the server keeps it on every team
/// they share a phone with. Null: none.
 String? get phone; List<String> get signInMethods; DateTime? get adultConfirmedAt; DateTime? get acceptedTermsAt;/// An admin-added account that signed in by its setup link still has to
/// choose how to sign in from now on (AUTH-6).
 bool get chooseSignIn;/// Set by "Sign out of all devices": every session that signed in
/// before it ends at once (AUTH-9).
 DateTime? get sessionsRevokedAt;/// The global notification switches that are set (NOTIF-4). A missing
/// switch is on; use [notifies].
 Map<NotificationPref, bool> get notificationPrefs;
/// Create a copy of UserProfile
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UserProfileCopyWith<UserProfile> get copyWith => _$UserProfileCopyWithImpl<UserProfile>(this as UserProfile, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as UserProfile;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UserProfile&&(identical(other.uid, _this.uid) || other.uid == _this.uid)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.email, _this.email) || other.email == _this.email)&&(identical(other.photoPath, _this.photoPath) || other.photoPath == _this.photoPath)&&(identical(other.themeMode, _this.themeMode) || other.themeMode == _this.themeMode)&&(identical(other.colorScheme, _this.colorScheme) || other.colorScheme == _this.colorScheme)&&(identical(other.avatarColor, _this.avatarColor) || other.avatarColor == _this.avatarColor)&&(identical(other.timeZone, _this.timeZone) || other.timeZone == _this.timeZone)&&(identical(other.phone, _this.phone) || other.phone == _this.phone)&&const DeepCollectionEquality().equals(other.signInMethods, _this.signInMethods)&&(identical(other.adultConfirmedAt, _this.adultConfirmedAt) || other.adultConfirmedAt == _this.adultConfirmedAt)&&(identical(other.acceptedTermsAt, _this.acceptedTermsAt) || other.acceptedTermsAt == _this.acceptedTermsAt)&&(identical(other.chooseSignIn, _this.chooseSignIn) || other.chooseSignIn == _this.chooseSignIn)&&(identical(other.sessionsRevokedAt, _this.sessionsRevokedAt) || other.sessionsRevokedAt == _this.sessionsRevokedAt)&&const DeepCollectionEquality().equals(other.notificationPrefs, _this.notificationPrefs));
}


@override
int get hashCode {
  final _this = this as UserProfile;
  return Object.hash(runtimeType,_this.uid,_this.displayName,_this.status,_this.email,_this.photoPath,_this.themeMode,_this.colorScheme,_this.avatarColor,_this.timeZone,_this.phone,const DeepCollectionEquality().hash(_this.signInMethods),_this.adultConfirmedAt,_this.acceptedTermsAt,_this.chooseSignIn,_this.sessionsRevokedAt,const DeepCollectionEquality().hash(_this.notificationPrefs));
}

@override
String toString() {
  final _this = this as UserProfile;
  return 'UserProfile(uid: ${_this.uid}, displayName: ${_this.displayName}, status: ${_this.status}, email: ${_this.email}, photoPath: ${_this.photoPath}, themeMode: ${_this.themeMode}, colorScheme: ${_this.colorScheme}, avatarColor: ${_this.avatarColor}, timeZone: ${_this.timeZone}, phone: ${_this.phone}, signInMethods: ${_this.signInMethods}, adultConfirmedAt: ${_this.adultConfirmedAt}, acceptedTermsAt: ${_this.acceptedTermsAt}, chooseSignIn: ${_this.chooseSignIn}, sessionsRevokedAt: ${_this.sessionsRevokedAt}, notificationPrefs: ${_this.notificationPrefs})';
}


}

/// @nodoc
abstract mixin class $UserProfileCopyWith<$Res>  {
  factory $UserProfileCopyWith(UserProfile value, $Res Function(UserProfile) _then) = _$UserProfileCopyWithImpl;
@useResult
$Res call({
 String uid, String displayName, UserStatus status, String? email, String? photoPath, ThemePreference themeMode, TeamScheme? colorScheme, AvatarColor? avatarColor, String? timeZone, String? phone, List<String> signInMethods, DateTime? adultConfirmedAt, DateTime? acceptedTermsAt, bool chooseSignIn, DateTime? sessionsRevokedAt, Map<NotificationPref, bool> notificationPrefs
});




}
/// @nodoc
class _$UserProfileCopyWithImpl<$Res>
    implements $UserProfileCopyWith<$Res> {
  _$UserProfileCopyWithImpl(this._self, this._then);

  final UserProfile _self;
  final $Res Function(UserProfile) _then;

/// Create a copy of UserProfile
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? uid = null,Object? displayName = null,Object? status = null,Object? email = freezed,Object? photoPath = freezed,Object? themeMode = null,Object? colorScheme = freezed,Object? avatarColor = freezed,Object? timeZone = freezed,Object? phone = freezed,Object? signInMethods = null,Object? adultConfirmedAt = freezed,Object? acceptedTermsAt = freezed,Object? chooseSignIn = null,Object? sessionsRevokedAt = freezed,Object? notificationPrefs = null,}) {
  return _then(UserProfile(
uid: null == uid ? _self.uid : uid // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as UserStatus,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,photoPath: freezed == photoPath ? _self.photoPath : photoPath // ignore: cast_nullable_to_non_nullable
as String?,themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as ThemePreference,colorScheme: freezed == colorScheme ? _self.colorScheme : colorScheme // ignore: cast_nullable_to_non_nullable
as TeamScheme?,avatarColor: freezed == avatarColor ? _self.avatarColor : avatarColor // ignore: cast_nullable_to_non_nullable
as AvatarColor?,timeZone: freezed == timeZone ? _self.timeZone : timeZone // ignore: cast_nullable_to_non_nullable
as String?,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,signInMethods: null == signInMethods ? _self.signInMethods : signInMethods // ignore: cast_nullable_to_non_nullable
as List<String>,adultConfirmedAt: freezed == adultConfirmedAt ? _self.adultConfirmedAt : adultConfirmedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,acceptedTermsAt: freezed == acceptedTermsAt ? _self.acceptedTermsAt : acceptedTermsAt // ignore: cast_nullable_to_non_nullable
as DateTime?,chooseSignIn: null == chooseSignIn ? _self.chooseSignIn : chooseSignIn // ignore: cast_nullable_to_non_nullable
as bool,sessionsRevokedAt: freezed == sessionsRevokedAt ? _self.sessionsRevokedAt : sessionsRevokedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,notificationPrefs: null == notificationPrefs ? _self.notificationPrefs : notificationPrefs // ignore: cast_nullable_to_non_nullable
as Map<NotificationPref, bool>,
  ));
}

}


/// Adds pattern-matching-related methods to [UserProfile].
extension UserProfilePatterns on UserProfile {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _UserProfile value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _UserProfile() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _UserProfile value)  $default,){
final _that = this;
switch (_that) {
case _UserProfile():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _UserProfile value)?  $default,){
final _that = this;
switch (_that) {
case _UserProfile() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String uid,  String displayName,  UserStatus status,  String? email,  String? photoPath,  ThemePreference themeMode,  TeamScheme? colorScheme,  AvatarColor? avatarColor,  String? timeZone,  String? phone,  List<String> signInMethods,  DateTime? adultConfirmedAt,  DateTime? acceptedTermsAt,  bool chooseSignIn,  DateTime? sessionsRevokedAt,  Map<NotificationPref, bool> notificationPrefs)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _UserProfile() when $default != null:
return $default(_that.uid,_that.displayName,_that.status,_that.email,_that.photoPath,_that.themeMode,_that.colorScheme,_that.avatarColor,_that.timeZone,_that.phone,_that.signInMethods,_that.adultConfirmedAt,_that.acceptedTermsAt,_that.chooseSignIn,_that.sessionsRevokedAt,_that.notificationPrefs);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String uid,  String displayName,  UserStatus status,  String? email,  String? photoPath,  ThemePreference themeMode,  TeamScheme? colorScheme,  AvatarColor? avatarColor,  String? timeZone,  String? phone,  List<String> signInMethods,  DateTime? adultConfirmedAt,  DateTime? acceptedTermsAt,  bool chooseSignIn,  DateTime? sessionsRevokedAt,  Map<NotificationPref, bool> notificationPrefs)  $default,) {final _that = this;
switch (_that) {
case _UserProfile():
return $default(_that.uid,_that.displayName,_that.status,_that.email,_that.photoPath,_that.themeMode,_that.colorScheme,_that.avatarColor,_that.timeZone,_that.phone,_that.signInMethods,_that.adultConfirmedAt,_that.acceptedTermsAt,_that.chooseSignIn,_that.sessionsRevokedAt,_that.notificationPrefs);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String uid,  String displayName,  UserStatus status,  String? email,  String? photoPath,  ThemePreference themeMode,  TeamScheme? colorScheme,  AvatarColor? avatarColor,  String? timeZone,  String? phone,  List<String> signInMethods,  DateTime? adultConfirmedAt,  DateTime? acceptedTermsAt,  bool chooseSignIn,  DateTime? sessionsRevokedAt,  Map<NotificationPref, bool> notificationPrefs)?  $default,) {final _that = this;
switch (_that) {
case _UserProfile() when $default != null:
return $default(_that.uid,_that.displayName,_that.status,_that.email,_that.photoPath,_that.themeMode,_that.colorScheme,_that.avatarColor,_that.timeZone,_that.phone,_that.signInMethods,_that.adultConfirmedAt,_that.acceptedTermsAt,_that.chooseSignIn,_that.sessionsRevokedAt,_that.notificationPrefs);case _:
  return null;

}
}

}

/// @nodoc


class _UserProfile extends UserProfile {
  const _UserProfile({required this.uid, required this.displayName, required this.status, this.email, this.photoPath, this.themeMode = ThemePreference.system, this.colorScheme, this.avatarColor, this.timeZone, this.phone,  List<String> signInMethods = const <String>[], this.adultConfirmedAt, this.acceptedTermsAt, this.chooseSignIn = false, this.sessionsRevokedAt,  Map<NotificationPref, bool> notificationPrefs = const <NotificationPref, bool>{}}): _signInMethods = signInMethods,_notificationPrefs = notificationPrefs,super._();
  

@override final  String uid;
@override final  String displayName;
@override final  UserStatus status;
@override final  String? email;
@override final  String? photoPath;
@override@JsonKey() final  ThemePreference themeMode;
/// The color scheme for the top screens and every team or group not
/// picked for (SET-2). Null: the one [themeMode] maps to.
@override final  TeamScheme? colorScheme;
/// The candy color behind the icon's initials when there's no photo
/// (SET-8). Null: the hashed color from the name.
@override final  AvatarColor? avatarColor;
/// The time zone every time shows in, wherever the person is (SET-7),
/// an IANA ID such as "America/Chicago". Null is Automatic: the
/// device's zone, which follows them as they travel.
@override final  String? timeZone;
/// The one phone number on their profile (#157). No team sees it until
/// they share it there (TEAM-10); the server keeps it on every team
/// they share a phone with. Null: none.
@override final  String? phone;
 final  List<String> _signInMethods;
@override@JsonKey() List<String> get signInMethods {
  if (_signInMethods is EqualUnmodifiableListView) return _signInMethods;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_signInMethods);
}

@override final  DateTime? adultConfirmedAt;
@override final  DateTime? acceptedTermsAt;
/// An admin-added account that signed in by its setup link still has to
/// choose how to sign in from now on (AUTH-6).
@override@JsonKey() final  bool chooseSignIn;
/// Set by "Sign out of all devices": every session that signed in
/// before it ends at once (AUTH-9).
@override final  DateTime? sessionsRevokedAt;
/// The global notification switches that are set (NOTIF-4). A missing
/// switch is on; use [notifies].
 final  Map<NotificationPref, bool> _notificationPrefs;
/// The global notification switches that are set (NOTIF-4). A missing
/// switch is on; use [notifies].
@override@JsonKey() Map<NotificationPref, bool> get notificationPrefs {
  if (_notificationPrefs is EqualUnmodifiableMapView) return _notificationPrefs;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_notificationPrefs);
}


/// Create a copy of UserProfile
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UserProfileCopyWith<_UserProfile> get copyWith => __$UserProfileCopyWithImpl<_UserProfile>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _UserProfile&&(identical(other.uid, uid) || other.uid == uid)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.status, status) || other.status == status)&&(identical(other.email, email) || other.email == email)&&(identical(other.photoPath, photoPath) || other.photoPath == photoPath)&&(identical(other.themeMode, themeMode) || other.themeMode == themeMode)&&(identical(other.colorScheme, colorScheme) || other.colorScheme == colorScheme)&&(identical(other.avatarColor, avatarColor) || other.avatarColor == avatarColor)&&(identical(other.timeZone, timeZone) || other.timeZone == timeZone)&&(identical(other.phone, phone) || other.phone == phone)&&const DeepCollectionEquality().equals(other.signInMethods, _signInMethods)&&(identical(other.adultConfirmedAt, adultConfirmedAt) || other.adultConfirmedAt == adultConfirmedAt)&&(identical(other.acceptedTermsAt, acceptedTermsAt) || other.acceptedTermsAt == acceptedTermsAt)&&(identical(other.chooseSignIn, chooseSignIn) || other.chooseSignIn == chooseSignIn)&&(identical(other.sessionsRevokedAt, sessionsRevokedAt) || other.sessionsRevokedAt == sessionsRevokedAt)&&const DeepCollectionEquality().equals(other.notificationPrefs, _notificationPrefs));
}


@override
int get hashCode {
    return Object.hash(runtimeType,uid,displayName,status,email,photoPath,themeMode,colorScheme,avatarColor,timeZone,phone,const DeepCollectionEquality().hash(_signInMethods),adultConfirmedAt,acceptedTermsAt,chooseSignIn,sessionsRevokedAt,const DeepCollectionEquality().hash(_notificationPrefs));
}

@override
String toString() {
    return 'UserProfile(uid: $uid, displayName: $displayName, status: $status, email: $email, photoPath: $photoPath, themeMode: $themeMode, colorScheme: $colorScheme, avatarColor: $avatarColor, timeZone: $timeZone, phone: $phone, signInMethods: $signInMethods, adultConfirmedAt: $adultConfirmedAt, acceptedTermsAt: $acceptedTermsAt, chooseSignIn: $chooseSignIn, sessionsRevokedAt: $sessionsRevokedAt, notificationPrefs: $notificationPrefs)';
}


}

/// @nodoc
abstract mixin class _$UserProfileCopyWith<$Res> implements $UserProfileCopyWith<$Res> {
  factory _$UserProfileCopyWith(_UserProfile value, $Res Function(_UserProfile) _then) = __$UserProfileCopyWithImpl;
@override @useResult
$Res call({
 String uid, String displayName, UserStatus status, String? email, String? photoPath, ThemePreference themeMode, TeamScheme? colorScheme, AvatarColor? avatarColor, String? timeZone, String? phone, List<String> signInMethods, DateTime? adultConfirmedAt, DateTime? acceptedTermsAt, bool chooseSignIn, DateTime? sessionsRevokedAt, Map<NotificationPref, bool> notificationPrefs
});




}
/// @nodoc
class __$UserProfileCopyWithImpl<$Res>
    implements _$UserProfileCopyWith<$Res> {
  __$UserProfileCopyWithImpl(this._self, this._then);

  final _UserProfile _self;
  final $Res Function(_UserProfile) _then;

/// Create a copy of UserProfile
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? uid = null,Object? displayName = null,Object? status = null,Object? email = freezed,Object? photoPath = freezed,Object? themeMode = null,Object? colorScheme = freezed,Object? avatarColor = freezed,Object? timeZone = freezed,Object? phone = freezed,Object? signInMethods = null,Object? adultConfirmedAt = freezed,Object? acceptedTermsAt = freezed,Object? chooseSignIn = null,Object? sessionsRevokedAt = freezed,Object? notificationPrefs = null,}) {
  return _then(_UserProfile(
uid: null == uid ? _self.uid : uid // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as UserStatus,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,photoPath: freezed == photoPath ? _self.photoPath : photoPath // ignore: cast_nullable_to_non_nullable
as String?,themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as ThemePreference,colorScheme: freezed == colorScheme ? _self.colorScheme : colorScheme // ignore: cast_nullable_to_non_nullable
as TeamScheme?,avatarColor: freezed == avatarColor ? _self.avatarColor : avatarColor // ignore: cast_nullable_to_non_nullable
as AvatarColor?,timeZone: freezed == timeZone ? _self.timeZone : timeZone // ignore: cast_nullable_to_non_nullable
as String?,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,signInMethods: null == signInMethods ? _self._signInMethods : signInMethods // ignore: cast_nullable_to_non_nullable
as List<String>,adultConfirmedAt: freezed == adultConfirmedAt ? _self.adultConfirmedAt : adultConfirmedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,acceptedTermsAt: freezed == acceptedTermsAt ? _self.acceptedTermsAt : acceptedTermsAt // ignore: cast_nullable_to_non_nullable
as DateTime?,chooseSignIn: null == chooseSignIn ? _self.chooseSignIn : chooseSignIn // ignore: cast_nullable_to_non_nullable
as bool,sessionsRevokedAt: freezed == sessionsRevokedAt ? _self.sessionsRevokedAt : sessionsRevokedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,notificationPrefs: null == notificationPrefs ? _self._notificationPrefs : notificationPrefs // ignore: cast_nullable_to_non_nullable
as Map<NotificationPref, bool>,
  ));
}


}

// dart format on
