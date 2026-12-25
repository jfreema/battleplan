// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'membership.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Membership {

 GroupId get groupId; UserId get uid; MemberRole get role; String get displayName; NotificationLevel get notificationLevel; DateTime? get mutedUntil; DateTime? get lastReadAt; String? get title;/// Their profile photo's Storage path, copied onto the membership, for
/// the roster (TEAM-3).
 String? get photoPath;/// Their icon's candy color, copied from the profile (SET-8), or null
/// for the hashed one.
 AvatarColor? get avatarColor;/// The color scheme this member picked for the team (SET-2), seen only
/// by them. Null follows their default.
 TeamScheme? get colorScheme;/// The special edition scheme [colorScheme] was picked over (#200):
/// the time the team's was turned on (`Group.specialSchemeSince`), in
/// milliseconds, written with a pick made while one is on. A pick
/// without it, or over an earlier one, is overridden while a special
/// edition scheme is on (`SpecialEdition.pickOf`).
 int? get colorSchemeOver;/// Who's who from their player links (PLAYER-8): "Emma #7, Liam #23"
/// for a guardian, "#12" for a member who is a player (number first
/// when both), or null.
 String? get playerSummary;/// Added by email and hasn't signed in yet: "Not joined yet" (AUTH-6).
 bool get pending;/// A phone number and email they shared with this team (TEAM-10), as
/// memberships carried them before #45 moved them to their own record
/// ([SharedContact]). Read only until the one-time move clears them:
/// the card shows them when there's no record yet.
 String? get contactPhone; String? get contactEmail;/// A coach of the team (TEAM-3), set by its admins: on the roster's
/// Coaches, and answering for themselves on events (PLAYER-6). Unset,
/// the owner counts as one ([isCoach]).
 bool? get coach;/// A play maker (BOARD-4, #63), set by its admins: draws, saves,
/// changes, and deletes the team's plays as its admins do, without
/// being an admin. Admins don't need it.
 bool get playMaker;/// Read-only (TEAM-18, #218), set by the team's admins: they see what
/// any member sees and change nothing on the team. As stored; what the
/// app goes by is [isReadOnly].
 bool get readOnly;/// What they said to "Who are you here for?" without picking a player
/// (PLAYER-3), so the team stops asking: `later` for Not now on the
/// chat's card, `nobody` for "I'm a coach or another adult". Null until
/// they say. Theirs to write, and it follows them to every device.
 HereFor? get hereFor;/// An admin put away the team's setup card (TEAM-1, #3): its X, its
/// Done, or leaving the chat once it said the team is ready. Theirs to
/// write; it follows them to every device.
 bool get setupClosed;/// In a direct conversation (CHAT-19, role participant): the other
/// person, and when it last had a message, which orders Messages.
 String? get otherUid; DateTime? get lastMessageAt;/// The team was archived from the Super Admin Panel (#203, ADMIN-17):
/// it's gone for everyone on it, as if deleted, until a super admin
/// restores it, and the rules refuse them the team itself. Only the
/// server writes it, on every membership while the team is archived,
/// so the app leaves the team out (`myMemberships`) without reading it.
 bool get teamHidden;
/// Create a copy of Membership
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MembershipCopyWith<Membership> get copyWith => _$MembershipCopyWithImpl<Membership>(this as Membership, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Membership;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Membership&&(identical(other.groupId, _this.groupId) || other.groupId == _this.groupId)&&(identical(other.uid, _this.uid) || other.uid == _this.uid)&&(identical(other.role, _this.role) || other.role == _this.role)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.notificationLevel, _this.notificationLevel) || other.notificationLevel == _this.notificationLevel)&&(identical(other.mutedUntil, _this.mutedUntil) || other.mutedUntil == _this.mutedUntil)&&(identical(other.lastReadAt, _this.lastReadAt) || other.lastReadAt == _this.lastReadAt)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.photoPath, _this.photoPath) || other.photoPath == _this.photoPath)&&(identical(other.avatarColor, _this.avatarColor) || other.avatarColor == _this.avatarColor)&&(identical(other.colorScheme, _this.colorScheme) || other.colorScheme == _this.colorScheme)&&(identical(other.colorSchemeOver, _this.colorSchemeOver) || other.colorSchemeOver == _this.colorSchemeOver)&&(identical(other.playerSummary, _this.playerSummary) || other.playerSummary == _this.playerSummary)&&(identical(other.pending, _this.pending) || other.pending == _this.pending)&&(identical(other.contactPhone, _this.contactPhone) || other.contactPhone == _this.contactPhone)&&(identical(other.contactEmail, _this.contactEmail) || other.contactEmail == _this.contactEmail)&&(identical(other.coach, _this.coach) || other.coach == _this.coach)&&(identical(other.playMaker, _this.playMaker) || other.playMaker == _this.playMaker)&&(identical(other.readOnly, _this.readOnly) || other.readOnly == _this.readOnly)&&(identical(other.hereFor, _this.hereFor) || other.hereFor == _this.hereFor)&&(identical(other.setupClosed, _this.setupClosed) || other.setupClosed == _this.setupClosed)&&(identical(other.otherUid, _this.otherUid) || other.otherUid == _this.otherUid)&&(identical(other.lastMessageAt, _this.lastMessageAt) || other.lastMessageAt == _this.lastMessageAt)&&(identical(other.teamHidden, _this.teamHidden) || other.teamHidden == _this.teamHidden));
}


@override
int get hashCode {
  final _this = this as Membership;
  return Object.hashAll([runtimeType,_this.groupId,_this.uid,_this.role,_this.displayName,_this.notificationLevel,_this.mutedUntil,_this.lastReadAt,_this.title,_this.photoPath,_this.avatarColor,_this.colorScheme,_this.colorSchemeOver,_this.playerSummary,_this.pending,_this.contactPhone,_this.contactEmail,_this.coach,_this.playMaker,_this.readOnly,_this.hereFor,_this.setupClosed,_this.otherUid,_this.lastMessageAt,_this.teamHidden]);
}

@override
String toString() {
  final _this = this as Membership;
  return 'Membership(groupId: ${_this.groupId}, uid: ${_this.uid}, role: ${_this.role}, displayName: ${_this.displayName}, notificationLevel: ${_this.notificationLevel}, mutedUntil: ${_this.mutedUntil}, lastReadAt: ${_this.lastReadAt}, title: ${_this.title}, photoPath: ${_this.photoPath}, avatarColor: ${_this.avatarColor}, colorScheme: ${_this.colorScheme}, colorSchemeOver: ${_this.colorSchemeOver}, playerSummary: ${_this.playerSummary}, pending: ${_this.pending}, contactPhone: ${_this.contactPhone}, contactEmail: ${_this.contactEmail}, coach: ${_this.coach}, playMaker: ${_this.playMaker}, readOnly: ${_this.readOnly}, hereFor: ${_this.hereFor}, setupClosed: ${_this.setupClosed}, otherUid: ${_this.otherUid}, lastMessageAt: ${_this.lastMessageAt}, teamHidden: ${_this.teamHidden})';
}


}

/// @nodoc
abstract mixin class $MembershipCopyWith<$Res>  {
  factory $MembershipCopyWith(Membership value, $Res Function(Membership) _then) = _$MembershipCopyWithImpl;
@useResult
$Res call({
 GroupId groupId, UserId uid, MemberRole role, String displayName, NotificationLevel notificationLevel, DateTime? mutedUntil, DateTime? lastReadAt, String? title, String? photoPath, AvatarColor? avatarColor, TeamScheme? colorScheme, int? colorSchemeOver, String? playerSummary, bool pending, String? contactPhone, String? contactEmail, bool? coach, bool playMaker, bool readOnly, HereFor? hereFor, bool setupClosed, String? otherUid, DateTime? lastMessageAt, bool teamHidden
});




}
/// @nodoc
class _$MembershipCopyWithImpl<$Res>
    implements $MembershipCopyWith<$Res> {
  _$MembershipCopyWithImpl(this._self, this._then);

  final Membership _self;
  final $Res Function(Membership) _then;

/// Create a copy of Membership
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? groupId = null,Object? uid = null,Object? role = null,Object? displayName = null,Object? notificationLevel = null,Object? mutedUntil = freezed,Object? lastReadAt = freezed,Object? title = freezed,Object? photoPath = freezed,Object? avatarColor = freezed,Object? colorScheme = freezed,Object? colorSchemeOver = freezed,Object? playerSummary = freezed,Object? pending = null,Object? contactPhone = freezed,Object? contactEmail = freezed,Object? coach = freezed,Object? playMaker = null,Object? readOnly = null,Object? hereFor = freezed,Object? setupClosed = null,Object? otherUid = freezed,Object? lastMessageAt = freezed,Object? teamHidden = null,}) {
  return _then(Membership(
groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,uid: null == uid ? _self.uid : uid // ignore: cast_nullable_to_non_nullable
as UserId,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as MemberRole,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,notificationLevel: null == notificationLevel ? _self.notificationLevel : notificationLevel // ignore: cast_nullable_to_non_nullable
as NotificationLevel,mutedUntil: freezed == mutedUntil ? _self.mutedUntil : mutedUntil // ignore: cast_nullable_to_non_nullable
as DateTime?,lastReadAt: freezed == lastReadAt ? _self.lastReadAt : lastReadAt // ignore: cast_nullable_to_non_nullable
as DateTime?,title: freezed == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String?,photoPath: freezed == photoPath ? _self.photoPath : photoPath // ignore: cast_nullable_to_non_nullable
as String?,avatarColor: freezed == avatarColor ? _self.avatarColor : avatarColor // ignore: cast_nullable_to_non_nullable
as AvatarColor?,colorScheme: freezed == colorScheme ? _self.colorScheme : colorScheme // ignore: cast_nullable_to_non_nullable
as TeamScheme?,colorSchemeOver: freezed == colorSchemeOver ? _self.colorSchemeOver : colorSchemeOver // ignore: cast_nullable_to_non_nullable
as int?,playerSummary: freezed == playerSummary ? _self.playerSummary : playerSummary // ignore: cast_nullable_to_non_nullable
as String?,pending: null == pending ? _self.pending : pending // ignore: cast_nullable_to_non_nullable
as bool,contactPhone: freezed == contactPhone ? _self.contactPhone : contactPhone // ignore: cast_nullable_to_non_nullable
as String?,contactEmail: freezed == contactEmail ? _self.contactEmail : contactEmail // ignore: cast_nullable_to_non_nullable
as String?,coach: freezed == coach ? _self.coach : coach // ignore: cast_nullable_to_non_nullable
as bool?,playMaker: null == playMaker ? _self.playMaker : playMaker // ignore: cast_nullable_to_non_nullable
as bool,readOnly: null == readOnly ? _self.readOnly : readOnly // ignore: cast_nullable_to_non_nullable
as bool,hereFor: freezed == hereFor ? _self.hereFor : hereFor // ignore: cast_nullable_to_non_nullable
as HereFor?,setupClosed: null == setupClosed ? _self.setupClosed : setupClosed // ignore: cast_nullable_to_non_nullable
as bool,otherUid: freezed == otherUid ? _self.otherUid : otherUid // ignore: cast_nullable_to_non_nullable
as String?,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as DateTime?,teamHidden: null == teamHidden ? _self.teamHidden : teamHidden // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Membership].
extension MembershipPatterns on Membership {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Membership value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Membership() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Membership value)  $default,){
final _that = this;
switch (_that) {
case _Membership():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Membership value)?  $default,){
final _that = this;
switch (_that) {
case _Membership() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( GroupId groupId,  UserId uid,  MemberRole role,  String displayName,  NotificationLevel notificationLevel,  DateTime? mutedUntil,  DateTime? lastReadAt,  String? title,  String? photoPath,  AvatarColor? avatarColor,  TeamScheme? colorScheme,  int? colorSchemeOver,  String? playerSummary,  bool pending,  String? contactPhone,  String? contactEmail,  bool? coach,  bool playMaker,  bool readOnly,  HereFor? hereFor,  bool setupClosed,  String? otherUid,  DateTime? lastMessageAt,  bool teamHidden)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Membership() when $default != null:
return $default(_that.groupId,_that.uid,_that.role,_that.displayName,_that.notificationLevel,_that.mutedUntil,_that.lastReadAt,_that.title,_that.photoPath,_that.avatarColor,_that.colorScheme,_that.colorSchemeOver,_that.playerSummary,_that.pending,_that.contactPhone,_that.contactEmail,_that.coach,_that.playMaker,_that.readOnly,_that.hereFor,_that.setupClosed,_that.otherUid,_that.lastMessageAt,_that.teamHidden);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( GroupId groupId,  UserId uid,  MemberRole role,  String displayName,  NotificationLevel notificationLevel,  DateTime? mutedUntil,  DateTime? lastReadAt,  String? title,  String? photoPath,  AvatarColor? avatarColor,  TeamScheme? colorScheme,  int? colorSchemeOver,  String? playerSummary,  bool pending,  String? contactPhone,  String? contactEmail,  bool? coach,  bool playMaker,  bool readOnly,  HereFor? hereFor,  bool setupClosed,  String? otherUid,  DateTime? lastMessageAt,  bool teamHidden)  $default,) {final _that = this;
switch (_that) {
case _Membership():
return $default(_that.groupId,_that.uid,_that.role,_that.displayName,_that.notificationLevel,_that.mutedUntil,_that.lastReadAt,_that.title,_that.photoPath,_that.avatarColor,_that.colorScheme,_that.colorSchemeOver,_that.playerSummary,_that.pending,_that.contactPhone,_that.contactEmail,_that.coach,_that.playMaker,_that.readOnly,_that.hereFor,_that.setupClosed,_that.otherUid,_that.lastMessageAt,_that.teamHidden);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( GroupId groupId,  UserId uid,  MemberRole role,  String displayName,  NotificationLevel notificationLevel,  DateTime? mutedUntil,  DateTime? lastReadAt,  String? title,  String? photoPath,  AvatarColor? avatarColor,  TeamScheme? colorScheme,  int? colorSchemeOver,  String? playerSummary,  bool pending,  String? contactPhone,  String? contactEmail,  bool? coach,  bool playMaker,  bool readOnly,  HereFor? hereFor,  bool setupClosed,  String? otherUid,  DateTime? lastMessageAt,  bool teamHidden)?  $default,) {final _that = this;
switch (_that) {
case _Membership() when $default != null:
return $default(_that.groupId,_that.uid,_that.role,_that.displayName,_that.notificationLevel,_that.mutedUntil,_that.lastReadAt,_that.title,_that.photoPath,_that.avatarColor,_that.colorScheme,_that.colorSchemeOver,_that.playerSummary,_that.pending,_that.contactPhone,_that.contactEmail,_that.coach,_that.playMaker,_that.readOnly,_that.hereFor,_that.setupClosed,_that.otherUid,_that.lastMessageAt,_that.teamHidden);case _:
  return null;

}
}

}

/// @nodoc


class _Membership extends Membership {
  const _Membership({required this.groupId, required this.uid, required this.role, required this.displayName, this.notificationLevel = NotificationLevel.all, this.mutedUntil, this.lastReadAt, this.title, this.photoPath, this.avatarColor, this.colorScheme, this.colorSchemeOver, this.playerSummary, this.pending = false, this.contactPhone, this.contactEmail, this.coach, this.playMaker = false, this.readOnly = false, this.hereFor, this.setupClosed = false, this.otherUid, this.lastMessageAt, this.teamHidden = false}): super._();
  

@override final  GroupId groupId;
@override final  UserId uid;
@override final  MemberRole role;
@override final  String displayName;
@override@JsonKey() final  NotificationLevel notificationLevel;
@override final  DateTime? mutedUntil;
@override final  DateTime? lastReadAt;
@override final  String? title;
/// Their profile photo's Storage path, copied onto the membership, for
/// the roster (TEAM-3).
@override final  String? photoPath;
/// Their icon's candy color, copied from the profile (SET-8), or null
/// for the hashed one.
@override final  AvatarColor? avatarColor;
/// The color scheme this member picked for the team (SET-2), seen only
/// by them. Null follows their default.
@override final  TeamScheme? colorScheme;
/// The special edition scheme [colorScheme] was picked over (#200):
/// the time the team's was turned on (`Group.specialSchemeSince`), in
/// milliseconds, written with a pick made while one is on. A pick
/// without it, or over an earlier one, is overridden while a special
/// edition scheme is on (`SpecialEdition.pickOf`).
@override final  int? colorSchemeOver;
/// Who's who from their player links (PLAYER-8): "Emma #7, Liam #23"
/// for a guardian, "#12" for a member who is a player (number first
/// when both), or null.
@override final  String? playerSummary;
/// Added by email and hasn't signed in yet: "Not joined yet" (AUTH-6).
@override@JsonKey() final  bool pending;
/// A phone number and email they shared with this team (TEAM-10), as
/// memberships carried them before #45 moved them to their own record
/// ([SharedContact]). Read only until the one-time move clears them:
/// the card shows them when there's no record yet.
@override final  String? contactPhone;
@override final  String? contactEmail;
/// A coach of the team (TEAM-3), set by its admins: on the roster's
/// Coaches, and answering for themselves on events (PLAYER-6). Unset,
/// the owner counts as one ([isCoach]).
@override final  bool? coach;
/// A play maker (BOARD-4, #63), set by its admins: draws, saves,
/// changes, and deletes the team's plays as its admins do, without
/// being an admin. Admins don't need it.
@override@JsonKey() final  bool playMaker;
/// Read-only (TEAM-18, #218), set by the team's admins: they see what
/// any member sees and change nothing on the team. As stored; what the
/// app goes by is [isReadOnly].
@override@JsonKey() final  bool readOnly;
/// What they said to "Who are you here for?" without picking a player
/// (PLAYER-3), so the team stops asking: `later` for Not now on the
/// chat's card, `nobody` for "I'm a coach or another adult". Null until
/// they say. Theirs to write, and it follows them to every device.
@override final  HereFor? hereFor;
/// An admin put away the team's setup card (TEAM-1, #3): its X, its
/// Done, or leaving the chat once it said the team is ready. Theirs to
/// write; it follows them to every device.
@override@JsonKey() final  bool setupClosed;
/// In a direct conversation (CHAT-19, role participant): the other
/// person, and when it last had a message, which orders Messages.
@override final  String? otherUid;
@override final  DateTime? lastMessageAt;
/// The team was archived from the Super Admin Panel (#203, ADMIN-17):
/// it's gone for everyone on it, as if deleted, until a super admin
/// restores it, and the rules refuse them the team itself. Only the
/// server writes it, on every membership while the team is archived,
/// so the app leaves the team out (`myMemberships`) without reading it.
@override@JsonKey() final  bool teamHidden;

/// Create a copy of Membership
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MembershipCopyWith<_Membership> get copyWith => __$MembershipCopyWithImpl<_Membership>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Membership&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.uid, uid) || other.uid == uid)&&(identical(other.role, role) || other.role == role)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.notificationLevel, notificationLevel) || other.notificationLevel == notificationLevel)&&(identical(other.mutedUntil, mutedUntil) || other.mutedUntil == mutedUntil)&&(identical(other.lastReadAt, lastReadAt) || other.lastReadAt == lastReadAt)&&(identical(other.title, title) || other.title == title)&&(identical(other.photoPath, photoPath) || other.photoPath == photoPath)&&(identical(other.avatarColor, avatarColor) || other.avatarColor == avatarColor)&&(identical(other.colorScheme, colorScheme) || other.colorScheme == colorScheme)&&(identical(other.colorSchemeOver, colorSchemeOver) || other.colorSchemeOver == colorSchemeOver)&&(identical(other.playerSummary, playerSummary) || other.playerSummary == playerSummary)&&(identical(other.pending, pending) || other.pending == pending)&&(identical(other.contactPhone, contactPhone) || other.contactPhone == contactPhone)&&(identical(other.contactEmail, contactEmail) || other.contactEmail == contactEmail)&&(identical(other.coach, coach) || other.coach == coach)&&(identical(other.playMaker, playMaker) || other.playMaker == playMaker)&&(identical(other.readOnly, readOnly) || other.readOnly == readOnly)&&(identical(other.hereFor, hereFor) || other.hereFor == hereFor)&&(identical(other.setupClosed, setupClosed) || other.setupClosed == setupClosed)&&(identical(other.otherUid, otherUid) || other.otherUid == otherUid)&&(identical(other.lastMessageAt, lastMessageAt) || other.lastMessageAt == lastMessageAt)&&(identical(other.teamHidden, teamHidden) || other.teamHidden == teamHidden));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,groupId,uid,role,displayName,notificationLevel,mutedUntil,lastReadAt,title,photoPath,avatarColor,colorScheme,colorSchemeOver,playerSummary,pending,contactPhone,contactEmail,coach,playMaker,readOnly,hereFor,setupClosed,otherUid,lastMessageAt,teamHidden]);
}

@override
String toString() {
    return 'Membership(groupId: $groupId, uid: $uid, role: $role, displayName: $displayName, notificationLevel: $notificationLevel, mutedUntil: $mutedUntil, lastReadAt: $lastReadAt, title: $title, photoPath: $photoPath, avatarColor: $avatarColor, colorScheme: $colorScheme, colorSchemeOver: $colorSchemeOver, playerSummary: $playerSummary, pending: $pending, contactPhone: $contactPhone, contactEmail: $contactEmail, coach: $coach, playMaker: $playMaker, readOnly: $readOnly, hereFor: $hereFor, setupClosed: $setupClosed, otherUid: $otherUid, lastMessageAt: $lastMessageAt, teamHidden: $teamHidden)';
}


}

/// @nodoc
abstract mixin class _$MembershipCopyWith<$Res> implements $MembershipCopyWith<$Res> {
  factory _$MembershipCopyWith(_Membership value, $Res Function(_Membership) _then) = __$MembershipCopyWithImpl;
@override @useResult
$Res call({
 GroupId groupId, UserId uid, MemberRole role, String displayName, NotificationLevel notificationLevel, DateTime? mutedUntil, DateTime? lastReadAt, String? title, String? photoPath, AvatarColor? avatarColor, TeamScheme? colorScheme, int? colorSchemeOver, String? playerSummary, bool pending, String? contactPhone, String? contactEmail, bool? coach, bool playMaker, bool readOnly, HereFor? hereFor, bool setupClosed, String? otherUid, DateTime? lastMessageAt, bool teamHidden
});




}
/// @nodoc
class __$MembershipCopyWithImpl<$Res>
    implements _$MembershipCopyWith<$Res> {
  __$MembershipCopyWithImpl(this._self, this._then);

  final _Membership _self;
  final $Res Function(_Membership) _then;

/// Create a copy of Membership
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? groupId = null,Object? uid = null,Object? role = null,Object? displayName = null,Object? notificationLevel = null,Object? mutedUntil = freezed,Object? lastReadAt = freezed,Object? title = freezed,Object? photoPath = freezed,Object? avatarColor = freezed,Object? colorScheme = freezed,Object? colorSchemeOver = freezed,Object? playerSummary = freezed,Object? pending = null,Object? contactPhone = freezed,Object? contactEmail = freezed,Object? coach = freezed,Object? playMaker = null,Object? readOnly = null,Object? hereFor = freezed,Object? setupClosed = null,Object? otherUid = freezed,Object? lastMessageAt = freezed,Object? teamHidden = null,}) {
  return _then(_Membership(
groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,uid: null == uid ? _self.uid : uid // ignore: cast_nullable_to_non_nullable
as UserId,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as MemberRole,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,notificationLevel: null == notificationLevel ? _self.notificationLevel : notificationLevel // ignore: cast_nullable_to_non_nullable
as NotificationLevel,mutedUntil: freezed == mutedUntil ? _self.mutedUntil : mutedUntil // ignore: cast_nullable_to_non_nullable
as DateTime?,lastReadAt: freezed == lastReadAt ? _self.lastReadAt : lastReadAt // ignore: cast_nullable_to_non_nullable
as DateTime?,title: freezed == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String?,photoPath: freezed == photoPath ? _self.photoPath : photoPath // ignore: cast_nullable_to_non_nullable
as String?,avatarColor: freezed == avatarColor ? _self.avatarColor : avatarColor // ignore: cast_nullable_to_non_nullable
as AvatarColor?,colorScheme: freezed == colorScheme ? _self.colorScheme : colorScheme // ignore: cast_nullable_to_non_nullable
as TeamScheme?,colorSchemeOver: freezed == colorSchemeOver ? _self.colorSchemeOver : colorSchemeOver // ignore: cast_nullable_to_non_nullable
as int?,playerSummary: freezed == playerSummary ? _self.playerSummary : playerSummary // ignore: cast_nullable_to_non_nullable
as String?,pending: null == pending ? _self.pending : pending // ignore: cast_nullable_to_non_nullable
as bool,contactPhone: freezed == contactPhone ? _self.contactPhone : contactPhone // ignore: cast_nullable_to_non_nullable
as String?,contactEmail: freezed == contactEmail ? _self.contactEmail : contactEmail // ignore: cast_nullable_to_non_nullable
as String?,coach: freezed == coach ? _self.coach : coach // ignore: cast_nullable_to_non_nullable
as bool?,playMaker: null == playMaker ? _self.playMaker : playMaker // ignore: cast_nullable_to_non_nullable
as bool,readOnly: null == readOnly ? _self.readOnly : readOnly // ignore: cast_nullable_to_non_nullable
as bool,hereFor: freezed == hereFor ? _self.hereFor : hereFor // ignore: cast_nullable_to_non_nullable
as HereFor?,setupClosed: null == setupClosed ? _self.setupClosed : setupClosed // ignore: cast_nullable_to_non_nullable
as bool,otherUid: freezed == otherUid ? _self.otherUid : otherUid // ignore: cast_nullable_to_non_nullable
as String?,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as DateTime?,teamHidden: null == teamHidden ? _self.teamHidden : teamHidden // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
