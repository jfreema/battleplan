// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'admin.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AdminTotals {

 int get users; int get teams;/// Teams created in the last 7 days.
 int get newTeams;/// Teams with a message in the last 7 days.
 int get activeTeams;/// Messages sent in the last 7 days.
 int get messages;/// Bytes stored across every team.
 int get storageBytes; int get openReports;/// Emails that failed in the last 7 days (ADMIN-14, #39); 0 from a
/// server before it.
 int get emailProblems;/// Emails so far today (UTC), of the day's budget, and where bulk
/// emails (invites, "added to team" notes, RSVP emails) stop (#47).
 int get emailsToday; int get emailBudget; int get emailBulkLimit;/// Today's address lookups at Google (#165), counted by the server,
/// and the day's most; 0 from a server before #166. A day here is
/// Google's: midnight to midnight Pacific.
 int get placeLookups; int get placeLookupsMax;/// Today's place searches as Google counts them, a few minutes
/// behind, and the day's most (#166); null when Google's count can't
/// be read.
 int? get placeSearches; int get placeSearchesMax;/// Each version of each app people opened in the last 30 days, and how
/// many (#169): Android, iOS, then Web, each newest first. Null from a
/// server before it.
 List<AdminVersionCount>? get versions;
/// Create a copy of AdminTotals
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminTotalsCopyWith<AdminTotals> get copyWith => _$AdminTotalsCopyWithImpl<AdminTotals>(this as AdminTotals, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminTotals;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminTotals&&(identical(other.users, _this.users) || other.users == _this.users)&&(identical(other.teams, _this.teams) || other.teams == _this.teams)&&(identical(other.newTeams, _this.newTeams) || other.newTeams == _this.newTeams)&&(identical(other.activeTeams, _this.activeTeams) || other.activeTeams == _this.activeTeams)&&(identical(other.messages, _this.messages) || other.messages == _this.messages)&&(identical(other.storageBytes, _this.storageBytes) || other.storageBytes == _this.storageBytes)&&(identical(other.openReports, _this.openReports) || other.openReports == _this.openReports)&&(identical(other.emailProblems, _this.emailProblems) || other.emailProblems == _this.emailProblems)&&(identical(other.emailsToday, _this.emailsToday) || other.emailsToday == _this.emailsToday)&&(identical(other.emailBudget, _this.emailBudget) || other.emailBudget == _this.emailBudget)&&(identical(other.emailBulkLimit, _this.emailBulkLimit) || other.emailBulkLimit == _this.emailBulkLimit)&&(identical(other.placeLookups, _this.placeLookups) || other.placeLookups == _this.placeLookups)&&(identical(other.placeLookupsMax, _this.placeLookupsMax) || other.placeLookupsMax == _this.placeLookupsMax)&&(identical(other.placeSearches, _this.placeSearches) || other.placeSearches == _this.placeSearches)&&(identical(other.placeSearchesMax, _this.placeSearchesMax) || other.placeSearchesMax == _this.placeSearchesMax)&&const DeepCollectionEquality().equals(other.versions, _this.versions));
}


@override
int get hashCode {
  final _this = this as AdminTotals;
  return Object.hash(runtimeType,_this.users,_this.teams,_this.newTeams,_this.activeTeams,_this.messages,_this.storageBytes,_this.openReports,_this.emailProblems,_this.emailsToday,_this.emailBudget,_this.emailBulkLimit,_this.placeLookups,_this.placeLookupsMax,_this.placeSearches,_this.placeSearchesMax,const DeepCollectionEquality().hash(_this.versions));
}

@override
String toString() {
  final _this = this as AdminTotals;
  return 'AdminTotals(users: ${_this.users}, teams: ${_this.teams}, newTeams: ${_this.newTeams}, activeTeams: ${_this.activeTeams}, messages: ${_this.messages}, storageBytes: ${_this.storageBytes}, openReports: ${_this.openReports}, emailProblems: ${_this.emailProblems}, emailsToday: ${_this.emailsToday}, emailBudget: ${_this.emailBudget}, emailBulkLimit: ${_this.emailBulkLimit}, placeLookups: ${_this.placeLookups}, placeLookupsMax: ${_this.placeLookupsMax}, placeSearches: ${_this.placeSearches}, placeSearchesMax: ${_this.placeSearchesMax}, versions: ${_this.versions})';
}


}

/// @nodoc
abstract mixin class $AdminTotalsCopyWith<$Res>  {
  factory $AdminTotalsCopyWith(AdminTotals value, $Res Function(AdminTotals) _then) = _$AdminTotalsCopyWithImpl;
@useResult
$Res call({
 int users, int teams, int newTeams, int activeTeams, int messages, int storageBytes, int openReports, int emailProblems, int emailsToday, int emailBudget, int emailBulkLimit, int placeLookups, int placeLookupsMax, int? placeSearches, int placeSearchesMax, List<AdminVersionCount>? versions
});




}
/// @nodoc
class _$AdminTotalsCopyWithImpl<$Res>
    implements $AdminTotalsCopyWith<$Res> {
  _$AdminTotalsCopyWithImpl(this._self, this._then);

  final AdminTotals _self;
  final $Res Function(AdminTotals) _then;

/// Create a copy of AdminTotals
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? users = null,Object? teams = null,Object? newTeams = null,Object? activeTeams = null,Object? messages = null,Object? storageBytes = null,Object? openReports = null,Object? emailProblems = null,Object? emailsToday = null,Object? emailBudget = null,Object? emailBulkLimit = null,Object? placeLookups = null,Object? placeLookupsMax = null,Object? placeSearches = freezed,Object? placeSearchesMax = null,Object? versions = freezed,}) {
  return _then(AdminTotals(
users: null == users ? _self.users : users // ignore: cast_nullable_to_non_nullable
as int,teams: null == teams ? _self.teams : teams // ignore: cast_nullable_to_non_nullable
as int,newTeams: null == newTeams ? _self.newTeams : newTeams // ignore: cast_nullable_to_non_nullable
as int,activeTeams: null == activeTeams ? _self.activeTeams : activeTeams // ignore: cast_nullable_to_non_nullable
as int,messages: null == messages ? _self.messages : messages // ignore: cast_nullable_to_non_nullable
as int,storageBytes: null == storageBytes ? _self.storageBytes : storageBytes // ignore: cast_nullable_to_non_nullable
as int,openReports: null == openReports ? _self.openReports : openReports // ignore: cast_nullable_to_non_nullable
as int,emailProblems: null == emailProblems ? _self.emailProblems : emailProblems // ignore: cast_nullable_to_non_nullable
as int,emailsToday: null == emailsToday ? _self.emailsToday : emailsToday // ignore: cast_nullable_to_non_nullable
as int,emailBudget: null == emailBudget ? _self.emailBudget : emailBudget // ignore: cast_nullable_to_non_nullable
as int,emailBulkLimit: null == emailBulkLimit ? _self.emailBulkLimit : emailBulkLimit // ignore: cast_nullable_to_non_nullable
as int,placeLookups: null == placeLookups ? _self.placeLookups : placeLookups // ignore: cast_nullable_to_non_nullable
as int,placeLookupsMax: null == placeLookupsMax ? _self.placeLookupsMax : placeLookupsMax // ignore: cast_nullable_to_non_nullable
as int,placeSearches: freezed == placeSearches ? _self.placeSearches : placeSearches // ignore: cast_nullable_to_non_nullable
as int?,placeSearchesMax: null == placeSearchesMax ? _self.placeSearchesMax : placeSearchesMax // ignore: cast_nullable_to_non_nullable
as int,versions: freezed == versions ? _self.versions : versions // ignore: cast_nullable_to_non_nullable
as List<AdminVersionCount>?,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminTotals].
extension AdminTotalsPatterns on AdminTotals {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminTotals value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminTotals() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminTotals value)  $default,){
final _that = this;
switch (_that) {
case _AdminTotals():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminTotals value)?  $default,){
final _that = this;
switch (_that) {
case _AdminTotals() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int users,  int teams,  int newTeams,  int activeTeams,  int messages,  int storageBytes,  int openReports,  int emailProblems,  int emailsToday,  int emailBudget,  int emailBulkLimit,  int placeLookups,  int placeLookupsMax,  int? placeSearches,  int placeSearchesMax,  List<AdminVersionCount>? versions)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminTotals() when $default != null:
return $default(_that.users,_that.teams,_that.newTeams,_that.activeTeams,_that.messages,_that.storageBytes,_that.openReports,_that.emailProblems,_that.emailsToday,_that.emailBudget,_that.emailBulkLimit,_that.placeLookups,_that.placeLookupsMax,_that.placeSearches,_that.placeSearchesMax,_that.versions);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int users,  int teams,  int newTeams,  int activeTeams,  int messages,  int storageBytes,  int openReports,  int emailProblems,  int emailsToday,  int emailBudget,  int emailBulkLimit,  int placeLookups,  int placeLookupsMax,  int? placeSearches,  int placeSearchesMax,  List<AdminVersionCount>? versions)  $default,) {final _that = this;
switch (_that) {
case _AdminTotals():
return $default(_that.users,_that.teams,_that.newTeams,_that.activeTeams,_that.messages,_that.storageBytes,_that.openReports,_that.emailProblems,_that.emailsToday,_that.emailBudget,_that.emailBulkLimit,_that.placeLookups,_that.placeLookupsMax,_that.placeSearches,_that.placeSearchesMax,_that.versions);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int users,  int teams,  int newTeams,  int activeTeams,  int messages,  int storageBytes,  int openReports,  int emailProblems,  int emailsToday,  int emailBudget,  int emailBulkLimit,  int placeLookups,  int placeLookupsMax,  int? placeSearches,  int placeSearchesMax,  List<AdminVersionCount>? versions)?  $default,) {final _that = this;
switch (_that) {
case _AdminTotals() when $default != null:
return $default(_that.users,_that.teams,_that.newTeams,_that.activeTeams,_that.messages,_that.storageBytes,_that.openReports,_that.emailProblems,_that.emailsToday,_that.emailBudget,_that.emailBulkLimit,_that.placeLookups,_that.placeLookupsMax,_that.placeSearches,_that.placeSearchesMax,_that.versions);case _:
  return null;

}
}

}

/// @nodoc


class _AdminTotals implements AdminTotals {
  const _AdminTotals({this.users = 0, this.teams = 0, this.newTeams = 0, this.activeTeams = 0, this.messages = 0, this.storageBytes = 0, this.openReports = 0, this.emailProblems = 0, this.emailsToday = 0, this.emailBudget = 0, this.emailBulkLimit = 0, this.placeLookups = 0, this.placeLookupsMax = 0, this.placeSearches, this.placeSearchesMax = 0,  List<AdminVersionCount>? versions}): _versions = versions;
  

@override@JsonKey() final  int users;
@override@JsonKey() final  int teams;
/// Teams created in the last 7 days.
@override@JsonKey() final  int newTeams;
/// Teams with a message in the last 7 days.
@override@JsonKey() final  int activeTeams;
/// Messages sent in the last 7 days.
@override@JsonKey() final  int messages;
/// Bytes stored across every team.
@override@JsonKey() final  int storageBytes;
@override@JsonKey() final  int openReports;
/// Emails that failed in the last 7 days (ADMIN-14, #39); 0 from a
/// server before it.
@override@JsonKey() final  int emailProblems;
/// Emails so far today (UTC), of the day's budget, and where bulk
/// emails (invites, "added to team" notes, RSVP emails) stop (#47).
@override@JsonKey() final  int emailsToday;
@override@JsonKey() final  int emailBudget;
@override@JsonKey() final  int emailBulkLimit;
/// Today's address lookups at Google (#165), counted by the server,
/// and the day's most; 0 from a server before #166. A day here is
/// Google's: midnight to midnight Pacific.
@override@JsonKey() final  int placeLookups;
@override@JsonKey() final  int placeLookupsMax;
/// Today's place searches as Google counts them, a few minutes
/// behind, and the day's most (#166); null when Google's count can't
/// be read.
@override final  int? placeSearches;
@override@JsonKey() final  int placeSearchesMax;
/// Each version of each app people opened in the last 30 days, and how
/// many (#169): Android, iOS, then Web, each newest first. Null from a
/// server before it.
 final  List<AdminVersionCount>? _versions;
/// Each version of each app people opened in the last 30 days, and how
/// many (#169): Android, iOS, then Web, each newest first. Null from a
/// server before it.
@override List<AdminVersionCount>? get versions {
  final value = _versions;
  if (value == null) return null;
  if (_versions is EqualUnmodifiableListView) return _versions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}


/// Create a copy of AdminTotals
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminTotalsCopyWith<_AdminTotals> get copyWith => __$AdminTotalsCopyWithImpl<_AdminTotals>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminTotals&&(identical(other.users, users) || other.users == users)&&(identical(other.teams, teams) || other.teams == teams)&&(identical(other.newTeams, newTeams) || other.newTeams == newTeams)&&(identical(other.activeTeams, activeTeams) || other.activeTeams == activeTeams)&&(identical(other.messages, messages) || other.messages == messages)&&(identical(other.storageBytes, storageBytes) || other.storageBytes == storageBytes)&&(identical(other.openReports, openReports) || other.openReports == openReports)&&(identical(other.emailProblems, emailProblems) || other.emailProblems == emailProblems)&&(identical(other.emailsToday, emailsToday) || other.emailsToday == emailsToday)&&(identical(other.emailBudget, emailBudget) || other.emailBudget == emailBudget)&&(identical(other.emailBulkLimit, emailBulkLimit) || other.emailBulkLimit == emailBulkLimit)&&(identical(other.placeLookups, placeLookups) || other.placeLookups == placeLookups)&&(identical(other.placeLookupsMax, placeLookupsMax) || other.placeLookupsMax == placeLookupsMax)&&(identical(other.placeSearches, placeSearches) || other.placeSearches == placeSearches)&&(identical(other.placeSearchesMax, placeSearchesMax) || other.placeSearchesMax == placeSearchesMax)&&const DeepCollectionEquality().equals(other.versions, _versions));
}


@override
int get hashCode {
    return Object.hash(runtimeType,users,teams,newTeams,activeTeams,messages,storageBytes,openReports,emailProblems,emailsToday,emailBudget,emailBulkLimit,placeLookups,placeLookupsMax,placeSearches,placeSearchesMax,const DeepCollectionEquality().hash(_versions));
}

@override
String toString() {
    return 'AdminTotals(users: $users, teams: $teams, newTeams: $newTeams, activeTeams: $activeTeams, messages: $messages, storageBytes: $storageBytes, openReports: $openReports, emailProblems: $emailProblems, emailsToday: $emailsToday, emailBudget: $emailBudget, emailBulkLimit: $emailBulkLimit, placeLookups: $placeLookups, placeLookupsMax: $placeLookupsMax, placeSearches: $placeSearches, placeSearchesMax: $placeSearchesMax, versions: $versions)';
}


}

/// @nodoc
abstract mixin class _$AdminTotalsCopyWith<$Res> implements $AdminTotalsCopyWith<$Res> {
  factory _$AdminTotalsCopyWith(_AdminTotals value, $Res Function(_AdminTotals) _then) = __$AdminTotalsCopyWithImpl;
@override @useResult
$Res call({
 int users, int teams, int newTeams, int activeTeams, int messages, int storageBytes, int openReports, int emailProblems, int emailsToday, int emailBudget, int emailBulkLimit, int placeLookups, int placeLookupsMax, int? placeSearches, int placeSearchesMax, List<AdminVersionCount>? versions
});




}
/// @nodoc
class __$AdminTotalsCopyWithImpl<$Res>
    implements _$AdminTotalsCopyWith<$Res> {
  __$AdminTotalsCopyWithImpl(this._self, this._then);

  final _AdminTotals _self;
  final $Res Function(_AdminTotals) _then;

/// Create a copy of AdminTotals
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? users = null,Object? teams = null,Object? newTeams = null,Object? activeTeams = null,Object? messages = null,Object? storageBytes = null,Object? openReports = null,Object? emailProblems = null,Object? emailsToday = null,Object? emailBudget = null,Object? emailBulkLimit = null,Object? placeLookups = null,Object? placeLookupsMax = null,Object? placeSearches = freezed,Object? placeSearchesMax = null,Object? versions = freezed,}) {
  return _then(_AdminTotals(
users: null == users ? _self.users : users // ignore: cast_nullable_to_non_nullable
as int,teams: null == teams ? _self.teams : teams // ignore: cast_nullable_to_non_nullable
as int,newTeams: null == newTeams ? _self.newTeams : newTeams // ignore: cast_nullable_to_non_nullable
as int,activeTeams: null == activeTeams ? _self.activeTeams : activeTeams // ignore: cast_nullable_to_non_nullable
as int,messages: null == messages ? _self.messages : messages // ignore: cast_nullable_to_non_nullable
as int,storageBytes: null == storageBytes ? _self.storageBytes : storageBytes // ignore: cast_nullable_to_non_nullable
as int,openReports: null == openReports ? _self.openReports : openReports // ignore: cast_nullable_to_non_nullable
as int,emailProblems: null == emailProblems ? _self.emailProblems : emailProblems // ignore: cast_nullable_to_non_nullable
as int,emailsToday: null == emailsToday ? _self.emailsToday : emailsToday // ignore: cast_nullable_to_non_nullable
as int,emailBudget: null == emailBudget ? _self.emailBudget : emailBudget // ignore: cast_nullable_to_non_nullable
as int,emailBulkLimit: null == emailBulkLimit ? _self.emailBulkLimit : emailBulkLimit // ignore: cast_nullable_to_non_nullable
as int,placeLookups: null == placeLookups ? _self.placeLookups : placeLookups // ignore: cast_nullable_to_non_nullable
as int,placeLookupsMax: null == placeLookupsMax ? _self.placeLookupsMax : placeLookupsMax // ignore: cast_nullable_to_non_nullable
as int,placeSearches: freezed == placeSearches ? _self.placeSearches : placeSearches // ignore: cast_nullable_to_non_nullable
as int?,placeSearchesMax: null == placeSearchesMax ? _self.placeSearchesMax : placeSearchesMax // ignore: cast_nullable_to_non_nullable
as int,versions: freezed == versions ? _self._versions : versions // ignore: cast_nullable_to_non_nullable
as List<AdminVersionCount>?,
  ));
}


}

/// @nodoc
mixin _$AdminAppSeen {

 DevicePlatform get platform;/// "1.5.4"
 String get version;/// "661", or blank for a build that has none.
 String get build; DateTime? get at;
/// Create a copy of AdminAppSeen
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminAppSeenCopyWith<AdminAppSeen> get copyWith => _$AdminAppSeenCopyWithImpl<AdminAppSeen>(this as AdminAppSeen, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminAppSeen;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminAppSeen&&(identical(other.platform, _this.platform) || other.platform == _this.platform)&&(identical(other.version, _this.version) || other.version == _this.version)&&(identical(other.build, _this.build) || other.build == _this.build)&&(identical(other.at, _this.at) || other.at == _this.at));
}


@override
int get hashCode {
  final _this = this as AdminAppSeen;
  return Object.hash(runtimeType,_this.platform,_this.version,_this.build,_this.at);
}

@override
String toString() {
  final _this = this as AdminAppSeen;
  return 'AdminAppSeen(platform: ${_this.platform}, version: ${_this.version}, build: ${_this.build}, at: ${_this.at})';
}


}

/// @nodoc
abstract mixin class $AdminAppSeenCopyWith<$Res>  {
  factory $AdminAppSeenCopyWith(AdminAppSeen value, $Res Function(AdminAppSeen) _then) = _$AdminAppSeenCopyWithImpl;
@useResult
$Res call({
 DevicePlatform platform, String version, String build, DateTime? at
});




}
/// @nodoc
class _$AdminAppSeenCopyWithImpl<$Res>
    implements $AdminAppSeenCopyWith<$Res> {
  _$AdminAppSeenCopyWithImpl(this._self, this._then);

  final AdminAppSeen _self;
  final $Res Function(AdminAppSeen) _then;

/// Create a copy of AdminAppSeen
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? platform = null,Object? version = null,Object? build = null,Object? at = freezed,}) {
  return _then(AdminAppSeen(
platform: null == platform ? _self.platform : platform // ignore: cast_nullable_to_non_nullable
as DevicePlatform,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,build: null == build ? _self.build : build // ignore: cast_nullable_to_non_nullable
as String,at: freezed == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminAppSeen].
extension AdminAppSeenPatterns on AdminAppSeen {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminAppSeen value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminAppSeen() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminAppSeen value)  $default,){
final _that = this;
switch (_that) {
case _AdminAppSeen():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminAppSeen value)?  $default,){
final _that = this;
switch (_that) {
case _AdminAppSeen() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DevicePlatform platform,  String version,  String build,  DateTime? at)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminAppSeen() when $default != null:
return $default(_that.platform,_that.version,_that.build,_that.at);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DevicePlatform platform,  String version,  String build,  DateTime? at)  $default,) {final _that = this;
switch (_that) {
case _AdminAppSeen():
return $default(_that.platform,_that.version,_that.build,_that.at);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DevicePlatform platform,  String version,  String build,  DateTime? at)?  $default,) {final _that = this;
switch (_that) {
case _AdminAppSeen() when $default != null:
return $default(_that.platform,_that.version,_that.build,_that.at);case _:
  return null;

}
}

}

/// @nodoc


class _AdminAppSeen implements AdminAppSeen {
  const _AdminAppSeen({required this.platform, required this.version, this.build = '', this.at});
  

@override final  DevicePlatform platform;
/// "1.5.4"
@override final  String version;
/// "661", or blank for a build that has none.
@override@JsonKey() final  String build;
@override final  DateTime? at;

/// Create a copy of AdminAppSeen
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminAppSeenCopyWith<_AdminAppSeen> get copyWith => __$AdminAppSeenCopyWithImpl<_AdminAppSeen>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminAppSeen&&(identical(other.platform, platform) || other.platform == platform)&&(identical(other.version, version) || other.version == version)&&(identical(other.build, build) || other.build == build)&&(identical(other.at, at) || other.at == at));
}


@override
int get hashCode {
    return Object.hash(runtimeType,platform,version,build,at);
}

@override
String toString() {
    return 'AdminAppSeen(platform: $platform, version: $version, build: $build, at: $at)';
}


}

/// @nodoc
abstract mixin class _$AdminAppSeenCopyWith<$Res> implements $AdminAppSeenCopyWith<$Res> {
  factory _$AdminAppSeenCopyWith(_AdminAppSeen value, $Res Function(_AdminAppSeen) _then) = __$AdminAppSeenCopyWithImpl;
@override @useResult
$Res call({
 DevicePlatform platform, String version, String build, DateTime? at
});




}
/// @nodoc
class __$AdminAppSeenCopyWithImpl<$Res>
    implements _$AdminAppSeenCopyWith<$Res> {
  __$AdminAppSeenCopyWithImpl(this._self, this._then);

  final _AdminAppSeen _self;
  final $Res Function(_AdminAppSeen) _then;

/// Create a copy of AdminAppSeen
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? platform = null,Object? version = null,Object? build = null,Object? at = freezed,}) {
  return _then(_AdminAppSeen(
platform: null == platform ? _self.platform : platform // ignore: cast_nullable_to_non_nullable
as DevicePlatform,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,build: null == build ? _self.build : build // ignore: cast_nullable_to_non_nullable
as String,at: freezed == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$AdminVersionCount {

 DevicePlatform get platform; String get version; String get build; int get people;
/// Create a copy of AdminVersionCount
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminVersionCountCopyWith<AdminVersionCount> get copyWith => _$AdminVersionCountCopyWithImpl<AdminVersionCount>(this as AdminVersionCount, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminVersionCount;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminVersionCount&&(identical(other.platform, _this.platform) || other.platform == _this.platform)&&(identical(other.version, _this.version) || other.version == _this.version)&&(identical(other.build, _this.build) || other.build == _this.build)&&(identical(other.people, _this.people) || other.people == _this.people));
}


@override
int get hashCode {
  final _this = this as AdminVersionCount;
  return Object.hash(runtimeType,_this.platform,_this.version,_this.build,_this.people);
}

@override
String toString() {
  final _this = this as AdminVersionCount;
  return 'AdminVersionCount(platform: ${_this.platform}, version: ${_this.version}, build: ${_this.build}, people: ${_this.people})';
}


}

/// @nodoc
abstract mixin class $AdminVersionCountCopyWith<$Res>  {
  factory $AdminVersionCountCopyWith(AdminVersionCount value, $Res Function(AdminVersionCount) _then) = _$AdminVersionCountCopyWithImpl;
@useResult
$Res call({
 DevicePlatform platform, String version, String build, int people
});




}
/// @nodoc
class _$AdminVersionCountCopyWithImpl<$Res>
    implements $AdminVersionCountCopyWith<$Res> {
  _$AdminVersionCountCopyWithImpl(this._self, this._then);

  final AdminVersionCount _self;
  final $Res Function(AdminVersionCount) _then;

/// Create a copy of AdminVersionCount
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? platform = null,Object? version = null,Object? build = null,Object? people = null,}) {
  return _then(AdminVersionCount(
platform: null == platform ? _self.platform : platform // ignore: cast_nullable_to_non_nullable
as DevicePlatform,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,build: null == build ? _self.build : build // ignore: cast_nullable_to_non_nullable
as String,people: null == people ? _self.people : people // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminVersionCount].
extension AdminVersionCountPatterns on AdminVersionCount {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminVersionCount value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminVersionCount() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminVersionCount value)  $default,){
final _that = this;
switch (_that) {
case _AdminVersionCount():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminVersionCount value)?  $default,){
final _that = this;
switch (_that) {
case _AdminVersionCount() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DevicePlatform platform,  String version,  String build,  int people)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminVersionCount() when $default != null:
return $default(_that.platform,_that.version,_that.build,_that.people);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DevicePlatform platform,  String version,  String build,  int people)  $default,) {final _that = this;
switch (_that) {
case _AdminVersionCount():
return $default(_that.platform,_that.version,_that.build,_that.people);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DevicePlatform platform,  String version,  String build,  int people)?  $default,) {final _that = this;
switch (_that) {
case _AdminVersionCount() when $default != null:
return $default(_that.platform,_that.version,_that.build,_that.people);case _:
  return null;

}
}

}

/// @nodoc


class _AdminVersionCount implements AdminVersionCount {
  const _AdminVersionCount({required this.platform, required this.version, this.build = '', this.people = 0});
  

@override final  DevicePlatform platform;
@override final  String version;
@override@JsonKey() final  String build;
@override@JsonKey() final  int people;

/// Create a copy of AdminVersionCount
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminVersionCountCopyWith<_AdminVersionCount> get copyWith => __$AdminVersionCountCopyWithImpl<_AdminVersionCount>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminVersionCount&&(identical(other.platform, platform) || other.platform == platform)&&(identical(other.version, version) || other.version == version)&&(identical(other.build, build) || other.build == build)&&(identical(other.people, people) || other.people == people));
}


@override
int get hashCode {
    return Object.hash(runtimeType,platform,version,build,people);
}

@override
String toString() {
    return 'AdminVersionCount(platform: $platform, version: $version, build: $build, people: $people)';
}


}

/// @nodoc
abstract mixin class _$AdminVersionCountCopyWith<$Res> implements $AdminVersionCountCopyWith<$Res> {
  factory _$AdminVersionCountCopyWith(_AdminVersionCount value, $Res Function(_AdminVersionCount) _then) = __$AdminVersionCountCopyWithImpl;
@override @useResult
$Res call({
 DevicePlatform platform, String version, String build, int people
});




}
/// @nodoc
class __$AdminVersionCountCopyWithImpl<$Res>
    implements _$AdminVersionCountCopyWith<$Res> {
  __$AdminVersionCountCopyWithImpl(this._self, this._then);

  final _AdminVersionCount _self;
  final $Res Function(_AdminVersionCount) _then;

/// Create a copy of AdminVersionCount
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? platform = null,Object? version = null,Object? build = null,Object? people = null,}) {
  return _then(_AdminVersionCount(
platform: null == platform ? _self.platform : platform // ignore: cast_nullable_to_non_nullable
as DevicePlatform,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,build: null == build ? _self.build : build // ignore: cast_nullable_to_non_nullable
as String,people: null == people ? _self.people : people // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$AdminTag {

 String get tag; int get count;
/// Create a copy of AdminTag
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminTagCopyWith<AdminTag> get copyWith => _$AdminTagCopyWithImpl<AdminTag>(this as AdminTag, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminTag;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminTag&&(identical(other.tag, _this.tag) || other.tag == _this.tag)&&(identical(other.count, _this.count) || other.count == _this.count));
}


@override
int get hashCode {
  final _this = this as AdminTag;
  return Object.hash(runtimeType,_this.tag,_this.count);
}

@override
String toString() {
  final _this = this as AdminTag;
  return 'AdminTag(tag: ${_this.tag}, count: ${_this.count})';
}


}

/// @nodoc
abstract mixin class $AdminTagCopyWith<$Res>  {
  factory $AdminTagCopyWith(AdminTag value, $Res Function(AdminTag) _then) = _$AdminTagCopyWithImpl;
@useResult
$Res call({
 String tag, int count
});




}
/// @nodoc
class _$AdminTagCopyWithImpl<$Res>
    implements $AdminTagCopyWith<$Res> {
  _$AdminTagCopyWithImpl(this._self, this._then);

  final AdminTag _self;
  final $Res Function(AdminTag) _then;

/// Create a copy of AdminTag
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? tag = null,Object? count = null,}) {
  return _then(AdminTag(
tag: null == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String,count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminTag].
extension AdminTagPatterns on AdminTag {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminTag value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminTag() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminTag value)  $default,){
final _that = this;
switch (_that) {
case _AdminTag():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminTag value)?  $default,){
final _that = this;
switch (_that) {
case _AdminTag() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String tag,  int count)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminTag() when $default != null:
return $default(_that.tag,_that.count);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String tag,  int count)  $default,) {final _that = this;
switch (_that) {
case _AdminTag():
return $default(_that.tag,_that.count);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String tag,  int count)?  $default,) {final _that = this;
switch (_that) {
case _AdminTag() when $default != null:
return $default(_that.tag,_that.count);case _:
  return null;

}
}

}

/// @nodoc


class _AdminTag implements AdminTag {
  const _AdminTag({required this.tag, this.count = 0});
  

@override final  String tag;
@override@JsonKey() final  int count;

/// Create a copy of AdminTag
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminTagCopyWith<_AdminTag> get copyWith => __$AdminTagCopyWithImpl<_AdminTag>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminTag&&(identical(other.tag, tag) || other.tag == tag)&&(identical(other.count, count) || other.count == count));
}


@override
int get hashCode {
    return Object.hash(runtimeType,tag,count);
}

@override
String toString() {
    return 'AdminTag(tag: $tag, count: $count)';
}


}

/// @nodoc
abstract mixin class _$AdminTagCopyWith<$Res> implements $AdminTagCopyWith<$Res> {
  factory _$AdminTagCopyWith(_AdminTag value, $Res Function(_AdminTag) _then) = __$AdminTagCopyWithImpl;
@override @useResult
$Res call({
 String tag, int count
});




}
/// @nodoc
class __$AdminTagCopyWithImpl<$Res>
    implements _$AdminTagCopyWith<$Res> {
  __$AdminTagCopyWithImpl(this._self, this._then);

  final _AdminTag _self;
  final $Res Function(_AdminTag) _then;

/// Create a copy of AdminTag
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? tag = null,Object? count = null,}) {
  return _then(_AdminTag(
tag: null == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String,count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$AdminOwnerEmail {

 GroupId get groupId; String get name; String get ownerName;/// Null when the owner has no email the server knows.
 String? get email;
/// Create a copy of AdminOwnerEmail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminOwnerEmailCopyWith<AdminOwnerEmail> get copyWith => _$AdminOwnerEmailCopyWithImpl<AdminOwnerEmail>(this as AdminOwnerEmail, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminOwnerEmail;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminOwnerEmail&&(identical(other.groupId, _this.groupId) || other.groupId == _this.groupId)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.ownerName, _this.ownerName) || other.ownerName == _this.ownerName)&&(identical(other.email, _this.email) || other.email == _this.email));
}


@override
int get hashCode {
  final _this = this as AdminOwnerEmail;
  return Object.hash(runtimeType,_this.groupId,_this.name,_this.ownerName,_this.email);
}

@override
String toString() {
  final _this = this as AdminOwnerEmail;
  return 'AdminOwnerEmail(groupId: ${_this.groupId}, name: ${_this.name}, ownerName: ${_this.ownerName}, email: ${_this.email})';
}


}

/// @nodoc
abstract mixin class $AdminOwnerEmailCopyWith<$Res>  {
  factory $AdminOwnerEmailCopyWith(AdminOwnerEmail value, $Res Function(AdminOwnerEmail) _then) = _$AdminOwnerEmailCopyWithImpl;
@useResult
$Res call({
 GroupId groupId, String name, String ownerName, String? email
});




}
/// @nodoc
class _$AdminOwnerEmailCopyWithImpl<$Res>
    implements $AdminOwnerEmailCopyWith<$Res> {
  _$AdminOwnerEmailCopyWithImpl(this._self, this._then);

  final AdminOwnerEmail _self;
  final $Res Function(AdminOwnerEmail) _then;

/// Create a copy of AdminOwnerEmail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? groupId = null,Object? name = null,Object? ownerName = null,Object? email = freezed,}) {
  return _then(AdminOwnerEmail(
groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,ownerName: null == ownerName ? _self.ownerName : ownerName // ignore: cast_nullable_to_non_nullable
as String,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminOwnerEmail].
extension AdminOwnerEmailPatterns on AdminOwnerEmail {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminOwnerEmail value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminOwnerEmail() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminOwnerEmail value)  $default,){
final _that = this;
switch (_that) {
case _AdminOwnerEmail():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminOwnerEmail value)?  $default,){
final _that = this;
switch (_that) {
case _AdminOwnerEmail() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( GroupId groupId,  String name,  String ownerName,  String? email)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminOwnerEmail() when $default != null:
return $default(_that.groupId,_that.name,_that.ownerName,_that.email);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( GroupId groupId,  String name,  String ownerName,  String? email)  $default,) {final _that = this;
switch (_that) {
case _AdminOwnerEmail():
return $default(_that.groupId,_that.name,_that.ownerName,_that.email);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( GroupId groupId,  String name,  String ownerName,  String? email)?  $default,) {final _that = this;
switch (_that) {
case _AdminOwnerEmail() when $default != null:
return $default(_that.groupId,_that.name,_that.ownerName,_that.email);case _:
  return null;

}
}

}

/// @nodoc


class _AdminOwnerEmail implements AdminOwnerEmail {
  const _AdminOwnerEmail({required this.groupId, this.name = '', this.ownerName = '', this.email});
  

@override final  GroupId groupId;
@override@JsonKey() final  String name;
@override@JsonKey() final  String ownerName;
/// Null when the owner has no email the server knows.
@override final  String? email;

/// Create a copy of AdminOwnerEmail
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminOwnerEmailCopyWith<_AdminOwnerEmail> get copyWith => __$AdminOwnerEmailCopyWithImpl<_AdminOwnerEmail>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminOwnerEmail&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.name, name) || other.name == name)&&(identical(other.ownerName, ownerName) || other.ownerName == ownerName)&&(identical(other.email, email) || other.email == email));
}


@override
int get hashCode {
    return Object.hash(runtimeType,groupId,name,ownerName,email);
}

@override
String toString() {
    return 'AdminOwnerEmail(groupId: $groupId, name: $name, ownerName: $ownerName, email: $email)';
}


}

/// @nodoc
abstract mixin class _$AdminOwnerEmailCopyWith<$Res> implements $AdminOwnerEmailCopyWith<$Res> {
  factory _$AdminOwnerEmailCopyWith(_AdminOwnerEmail value, $Res Function(_AdminOwnerEmail) _then) = __$AdminOwnerEmailCopyWithImpl;
@override @useResult
$Res call({
 GroupId groupId, String name, String ownerName, String? email
});




}
/// @nodoc
class __$AdminOwnerEmailCopyWithImpl<$Res>
    implements _$AdminOwnerEmailCopyWith<$Res> {
  __$AdminOwnerEmailCopyWithImpl(this._self, this._then);

  final _AdminOwnerEmail _self;
  final $Res Function(_AdminOwnerEmail) _then;

/// Create a copy of AdminOwnerEmail
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? groupId = null,Object? name = null,Object? ownerName = null,Object? email = freezed,}) {
  return _then(_AdminOwnerEmail(
groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,ownerName: null == ownerName ? _self.ownerName : ownerName // ignore: cast_nullable_to_non_nullable
as String,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$AdminTeamQuery {

/// A name prefix; blank lists every team.
 String get query; AdminTeamSort get sort; bool get ascending;/// Null shows every status.
 TeamStatus? get status;/// Only teams with this tag (#203); null shows every team.
 String? get tag;
/// Create a copy of AdminTeamQuery
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminTeamQueryCopyWith<AdminTeamQuery> get copyWith => _$AdminTeamQueryCopyWithImpl<AdminTeamQuery>(this as AdminTeamQuery, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminTeamQuery;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminTeamQuery&&(identical(other.query, _this.query) || other.query == _this.query)&&(identical(other.sort, _this.sort) || other.sort == _this.sort)&&(identical(other.ascending, _this.ascending) || other.ascending == _this.ascending)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.tag, _this.tag) || other.tag == _this.tag));
}


@override
int get hashCode {
  final _this = this as AdminTeamQuery;
  return Object.hash(runtimeType,_this.query,_this.sort,_this.ascending,_this.status,_this.tag);
}

@override
String toString() {
  final _this = this as AdminTeamQuery;
  return 'AdminTeamQuery(query: ${_this.query}, sort: ${_this.sort}, ascending: ${_this.ascending}, status: ${_this.status}, tag: ${_this.tag})';
}


}

/// @nodoc
abstract mixin class $AdminTeamQueryCopyWith<$Res>  {
  factory $AdminTeamQueryCopyWith(AdminTeamQuery value, $Res Function(AdminTeamQuery) _then) = _$AdminTeamQueryCopyWithImpl;
@useResult
$Res call({
 String query, AdminTeamSort sort, bool ascending, TeamStatus? status, String? tag
});




}
/// @nodoc
class _$AdminTeamQueryCopyWithImpl<$Res>
    implements $AdminTeamQueryCopyWith<$Res> {
  _$AdminTeamQueryCopyWithImpl(this._self, this._then);

  final AdminTeamQuery _self;
  final $Res Function(AdminTeamQuery) _then;

/// Create a copy of AdminTeamQuery
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? query = null,Object? sort = null,Object? ascending = null,Object? status = freezed,Object? tag = freezed,}) {
  return _then(AdminTeamQuery(
query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as AdminTeamSort,ascending: null == ascending ? _self.ascending : ascending // ignore: cast_nullable_to_non_nullable
as bool,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as TeamStatus?,tag: freezed == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminTeamQuery].
extension AdminTeamQueryPatterns on AdminTeamQuery {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminTeamQuery value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminTeamQuery() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminTeamQuery value)  $default,){
final _that = this;
switch (_that) {
case _AdminTeamQuery():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminTeamQuery value)?  $default,){
final _that = this;
switch (_that) {
case _AdminTeamQuery() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String query,  AdminTeamSort sort,  bool ascending,  TeamStatus? status,  String? tag)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminTeamQuery() when $default != null:
return $default(_that.query,_that.sort,_that.ascending,_that.status,_that.tag);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String query,  AdminTeamSort sort,  bool ascending,  TeamStatus? status,  String? tag)  $default,) {final _that = this;
switch (_that) {
case _AdminTeamQuery():
return $default(_that.query,_that.sort,_that.ascending,_that.status,_that.tag);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String query,  AdminTeamSort sort,  bool ascending,  TeamStatus? status,  String? tag)?  $default,) {final _that = this;
switch (_that) {
case _AdminTeamQuery() when $default != null:
return $default(_that.query,_that.sort,_that.ascending,_that.status,_that.tag);case _:
  return null;

}
}

}

/// @nodoc


class _AdminTeamQuery implements AdminTeamQuery {
  const _AdminTeamQuery({this.query = '', this.sort = AdminTeamSort.created, this.ascending = false, this.status, this.tag});
  

/// A name prefix; blank lists every team.
@override@JsonKey() final  String query;
@override@JsonKey() final  AdminTeamSort sort;
@override@JsonKey() final  bool ascending;
/// Null shows every status.
@override final  TeamStatus? status;
/// Only teams with this tag (#203); null shows every team.
@override final  String? tag;

/// Create a copy of AdminTeamQuery
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminTeamQueryCopyWith<_AdminTeamQuery> get copyWith => __$AdminTeamQueryCopyWithImpl<_AdminTeamQuery>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminTeamQuery&&(identical(other.query, query) || other.query == query)&&(identical(other.sort, sort) || other.sort == sort)&&(identical(other.ascending, ascending) || other.ascending == ascending)&&(identical(other.status, status) || other.status == status)&&(identical(other.tag, tag) || other.tag == tag));
}


@override
int get hashCode {
    return Object.hash(runtimeType,query,sort,ascending,status,tag);
}

@override
String toString() {
    return 'AdminTeamQuery(query: $query, sort: $sort, ascending: $ascending, status: $status, tag: $tag)';
}


}

/// @nodoc
abstract mixin class _$AdminTeamQueryCopyWith<$Res> implements $AdminTeamQueryCopyWith<$Res> {
  factory _$AdminTeamQueryCopyWith(_AdminTeamQuery value, $Res Function(_AdminTeamQuery) _then) = __$AdminTeamQueryCopyWithImpl;
@override @useResult
$Res call({
 String query, AdminTeamSort sort, bool ascending, TeamStatus? status, String? tag
});




}
/// @nodoc
class __$AdminTeamQueryCopyWithImpl<$Res>
    implements _$AdminTeamQueryCopyWith<$Res> {
  __$AdminTeamQueryCopyWithImpl(this._self, this._then);

  final _AdminTeamQuery _self;
  final $Res Function(_AdminTeamQuery) _then;

/// Create a copy of AdminTeamQuery
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? query = null,Object? sort = null,Object? ascending = null,Object? status = freezed,Object? tag = freezed,}) {
  return _then(_AdminTeamQuery(
query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as AdminTeamSort,ascending: null == ascending ? _self.ascending : ascending // ignore: cast_nullable_to_non_nullable
as bool,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as TeamStatus?,tag: freezed == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$AdminTeamRow {

 GroupId get id; String get name; Sport get sport; String? get ownerId; String get ownerName; int get memberCount; DateTime? get lastMessageAt; int get storageBytes; int get storageQuotaBytes; TeamStatus get status; DateTime? get createdAt;/// The team's plan (#201), which decides whether a special edition
/// color scheme can be turned on for it.
 TeamPlan get plan;/// A super admin's tags on the team (#203), A to Z.
 List<String> get tags;/// The owner's email (#204), or null when the server knows none, or
/// is from before it sent one.
 String? get ownerEmail;/// Whether the owner's email looks like one of Google Play's test
/// accounts (#204), as the server judges it with the same rule as
/// likelyPlayTestAccount, never for the App Review demo's teams. A
/// label only: the team is like any other.
 bool get playTest;
/// Create a copy of AdminTeamRow
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminTeamRowCopyWith<AdminTeamRow> get copyWith => _$AdminTeamRowCopyWithImpl<AdminTeamRow>(this as AdminTeamRow, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminTeamRow;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminTeamRow&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.sport, _this.sport) || other.sport == _this.sport)&&(identical(other.ownerId, _this.ownerId) || other.ownerId == _this.ownerId)&&(identical(other.ownerName, _this.ownerName) || other.ownerName == _this.ownerName)&&(identical(other.memberCount, _this.memberCount) || other.memberCount == _this.memberCount)&&(identical(other.lastMessageAt, _this.lastMessageAt) || other.lastMessageAt == _this.lastMessageAt)&&(identical(other.storageBytes, _this.storageBytes) || other.storageBytes == _this.storageBytes)&&(identical(other.storageQuotaBytes, _this.storageQuotaBytes) || other.storageQuotaBytes == _this.storageQuotaBytes)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.plan, _this.plan) || other.plan == _this.plan)&&const DeepCollectionEquality().equals(other.tags, _this.tags)&&(identical(other.ownerEmail, _this.ownerEmail) || other.ownerEmail == _this.ownerEmail)&&(identical(other.playTest, _this.playTest) || other.playTest == _this.playTest));
}


@override
int get hashCode {
  final _this = this as AdminTeamRow;
  return Object.hash(runtimeType,_this.id,_this.name,_this.sport,_this.ownerId,_this.ownerName,_this.memberCount,_this.lastMessageAt,_this.storageBytes,_this.storageQuotaBytes,_this.status,_this.createdAt,_this.plan,const DeepCollectionEquality().hash(_this.tags),_this.ownerEmail,_this.playTest);
}

@override
String toString() {
  final _this = this as AdminTeamRow;
  return 'AdminTeamRow(id: ${_this.id}, name: ${_this.name}, sport: ${_this.sport}, ownerId: ${_this.ownerId}, ownerName: ${_this.ownerName}, memberCount: ${_this.memberCount}, lastMessageAt: ${_this.lastMessageAt}, storageBytes: ${_this.storageBytes}, storageQuotaBytes: ${_this.storageQuotaBytes}, status: ${_this.status}, createdAt: ${_this.createdAt}, plan: ${_this.plan}, tags: ${_this.tags}, ownerEmail: ${_this.ownerEmail}, playTest: ${_this.playTest})';
}


}

/// @nodoc
abstract mixin class $AdminTeamRowCopyWith<$Res>  {
  factory $AdminTeamRowCopyWith(AdminTeamRow value, $Res Function(AdminTeamRow) _then) = _$AdminTeamRowCopyWithImpl;
@useResult
$Res call({
 GroupId id, String name, Sport sport, String? ownerId, String ownerName, int memberCount, DateTime? lastMessageAt, int storageBytes, int storageQuotaBytes, TeamStatus status, DateTime? createdAt, TeamPlan plan, List<String> tags, String? ownerEmail, bool playTest
});




}
/// @nodoc
class _$AdminTeamRowCopyWithImpl<$Res>
    implements $AdminTeamRowCopyWith<$Res> {
  _$AdminTeamRowCopyWithImpl(this._self, this._then);

  final AdminTeamRow _self;
  final $Res Function(AdminTeamRow) _then;

/// Create a copy of AdminTeamRow
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? sport = null,Object? ownerId = freezed,Object? ownerName = null,Object? memberCount = null,Object? lastMessageAt = freezed,Object? storageBytes = null,Object? storageQuotaBytes = null,Object? status = null,Object? createdAt = freezed,Object? plan = null,Object? tags = null,Object? ownerEmail = freezed,Object? playTest = null,}) {
  return _then(AdminTeamRow(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as GroupId,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,sport: null == sport ? _self.sport : sport // ignore: cast_nullable_to_non_nullable
as Sport,ownerId: freezed == ownerId ? _self.ownerId : ownerId // ignore: cast_nullable_to_non_nullable
as String?,ownerName: null == ownerName ? _self.ownerName : ownerName // ignore: cast_nullable_to_non_nullable
as String,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as DateTime?,storageBytes: null == storageBytes ? _self.storageBytes : storageBytes // ignore: cast_nullable_to_non_nullable
as int,storageQuotaBytes: null == storageQuotaBytes ? _self.storageQuotaBytes : storageQuotaBytes // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as TeamStatus,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,plan: null == plan ? _self.plan : plan // ignore: cast_nullable_to_non_nullable
as TeamPlan,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,ownerEmail: freezed == ownerEmail ? _self.ownerEmail : ownerEmail // ignore: cast_nullable_to_non_nullable
as String?,playTest: null == playTest ? _self.playTest : playTest // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminTeamRow].
extension AdminTeamRowPatterns on AdminTeamRow {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminTeamRow value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminTeamRow() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminTeamRow value)  $default,){
final _that = this;
switch (_that) {
case _AdminTeamRow():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminTeamRow value)?  $default,){
final _that = this;
switch (_that) {
case _AdminTeamRow() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( GroupId id,  String name,  Sport sport,  String? ownerId,  String ownerName,  int memberCount,  DateTime? lastMessageAt,  int storageBytes,  int storageQuotaBytes,  TeamStatus status,  DateTime? createdAt,  TeamPlan plan,  List<String> tags,  String? ownerEmail,  bool playTest)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminTeamRow() when $default != null:
return $default(_that.id,_that.name,_that.sport,_that.ownerId,_that.ownerName,_that.memberCount,_that.lastMessageAt,_that.storageBytes,_that.storageQuotaBytes,_that.status,_that.createdAt,_that.plan,_that.tags,_that.ownerEmail,_that.playTest);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( GroupId id,  String name,  Sport sport,  String? ownerId,  String ownerName,  int memberCount,  DateTime? lastMessageAt,  int storageBytes,  int storageQuotaBytes,  TeamStatus status,  DateTime? createdAt,  TeamPlan plan,  List<String> tags,  String? ownerEmail,  bool playTest)  $default,) {final _that = this;
switch (_that) {
case _AdminTeamRow():
return $default(_that.id,_that.name,_that.sport,_that.ownerId,_that.ownerName,_that.memberCount,_that.lastMessageAt,_that.storageBytes,_that.storageQuotaBytes,_that.status,_that.createdAt,_that.plan,_that.tags,_that.ownerEmail,_that.playTest);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( GroupId id,  String name,  Sport sport,  String? ownerId,  String ownerName,  int memberCount,  DateTime? lastMessageAt,  int storageBytes,  int storageQuotaBytes,  TeamStatus status,  DateTime? createdAt,  TeamPlan plan,  List<String> tags,  String? ownerEmail,  bool playTest)?  $default,) {final _that = this;
switch (_that) {
case _AdminTeamRow() when $default != null:
return $default(_that.id,_that.name,_that.sport,_that.ownerId,_that.ownerName,_that.memberCount,_that.lastMessageAt,_that.storageBytes,_that.storageQuotaBytes,_that.status,_that.createdAt,_that.plan,_that.tags,_that.ownerEmail,_that.playTest);case _:
  return null;

}
}

}

/// @nodoc


class _AdminTeamRow implements AdminTeamRow {
  const _AdminTeamRow({required this.id, required this.name, this.sport = Sport.other, this.ownerId, this.ownerName = '', this.memberCount = 0, this.lastMessageAt, this.storageBytes = 0, this.storageQuotaBytes = 0, this.status = TeamStatus.active, this.createdAt, this.plan = TeamPlan.free,  List<String> tags = const <String>[], this.ownerEmail, this.playTest = false}): _tags = tags;
  

@override final  GroupId id;
@override final  String name;
@override@JsonKey() final  Sport sport;
@override final  String? ownerId;
@override@JsonKey() final  String ownerName;
@override@JsonKey() final  int memberCount;
@override final  DateTime? lastMessageAt;
@override@JsonKey() final  int storageBytes;
@override@JsonKey() final  int storageQuotaBytes;
@override@JsonKey() final  TeamStatus status;
@override final  DateTime? createdAt;
/// The team's plan (#201), which decides whether a special edition
/// color scheme can be turned on for it.
@override@JsonKey() final  TeamPlan plan;
/// A super admin's tags on the team (#203), A to Z.
 final  List<String> _tags;
/// A super admin's tags on the team (#203), A to Z.
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

/// The owner's email (#204), or null when the server knows none, or
/// is from before it sent one.
@override final  String? ownerEmail;
/// Whether the owner's email looks like one of Google Play's test
/// accounts (#204), as the server judges it with the same rule as
/// likelyPlayTestAccount, never for the App Review demo's teams. A
/// label only: the team is like any other.
@override@JsonKey() final  bool playTest;

/// Create a copy of AdminTeamRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminTeamRowCopyWith<_AdminTeamRow> get copyWith => __$AdminTeamRowCopyWithImpl<_AdminTeamRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminTeamRow&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.sport, sport) || other.sport == sport)&&(identical(other.ownerId, ownerId) || other.ownerId == ownerId)&&(identical(other.ownerName, ownerName) || other.ownerName == ownerName)&&(identical(other.memberCount, memberCount) || other.memberCount == memberCount)&&(identical(other.lastMessageAt, lastMessageAt) || other.lastMessageAt == lastMessageAt)&&(identical(other.storageBytes, storageBytes) || other.storageBytes == storageBytes)&&(identical(other.storageQuotaBytes, storageQuotaBytes) || other.storageQuotaBytes == storageQuotaBytes)&&(identical(other.status, status) || other.status == status)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.plan, plan) || other.plan == plan)&&const DeepCollectionEquality().equals(other.tags, _tags)&&(identical(other.ownerEmail, ownerEmail) || other.ownerEmail == ownerEmail)&&(identical(other.playTest, playTest) || other.playTest == playTest));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,sport,ownerId,ownerName,memberCount,lastMessageAt,storageBytes,storageQuotaBytes,status,createdAt,plan,const DeepCollectionEquality().hash(_tags),ownerEmail,playTest);
}

@override
String toString() {
    return 'AdminTeamRow(id: $id, name: $name, sport: $sport, ownerId: $ownerId, ownerName: $ownerName, memberCount: $memberCount, lastMessageAt: $lastMessageAt, storageBytes: $storageBytes, storageQuotaBytes: $storageQuotaBytes, status: $status, createdAt: $createdAt, plan: $plan, tags: $tags, ownerEmail: $ownerEmail, playTest: $playTest)';
}


}

/// @nodoc
abstract mixin class _$AdminTeamRowCopyWith<$Res> implements $AdminTeamRowCopyWith<$Res> {
  factory _$AdminTeamRowCopyWith(_AdminTeamRow value, $Res Function(_AdminTeamRow) _then) = __$AdminTeamRowCopyWithImpl;
@override @useResult
$Res call({
 GroupId id, String name, Sport sport, String? ownerId, String ownerName, int memberCount, DateTime? lastMessageAt, int storageBytes, int storageQuotaBytes, TeamStatus status, DateTime? createdAt, TeamPlan plan, List<String> tags, String? ownerEmail, bool playTest
});




}
/// @nodoc
class __$AdminTeamRowCopyWithImpl<$Res>
    implements _$AdminTeamRowCopyWith<$Res> {
  __$AdminTeamRowCopyWithImpl(this._self, this._then);

  final _AdminTeamRow _self;
  final $Res Function(_AdminTeamRow) _then;

/// Create a copy of AdminTeamRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? sport = null,Object? ownerId = freezed,Object? ownerName = null,Object? memberCount = null,Object? lastMessageAt = freezed,Object? storageBytes = null,Object? storageQuotaBytes = null,Object? status = null,Object? createdAt = freezed,Object? plan = null,Object? tags = null,Object? ownerEmail = freezed,Object? playTest = null,}) {
  return _then(_AdminTeamRow(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as GroupId,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,sport: null == sport ? _self.sport : sport // ignore: cast_nullable_to_non_nullable
as Sport,ownerId: freezed == ownerId ? _self.ownerId : ownerId // ignore: cast_nullable_to_non_nullable
as String?,ownerName: null == ownerName ? _self.ownerName : ownerName // ignore: cast_nullable_to_non_nullable
as String,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as DateTime?,storageBytes: null == storageBytes ? _self.storageBytes : storageBytes // ignore: cast_nullable_to_non_nullable
as int,storageQuotaBytes: null == storageQuotaBytes ? _self.storageQuotaBytes : storageQuotaBytes // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as TeamStatus,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,plan: null == plan ? _self.plan : plan // ignore: cast_nullable_to_non_nullable
as TeamPlan,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,ownerEmail: freezed == ownerEmail ? _self.ownerEmail : ownerEmail // ignore: cast_nullable_to_non_nullable
as String?,playTest: null == playTest ? _self.playTest : playTest // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$AdminSpecialTeam {

 GroupId get id; String get name; TeamScheme get scheme; DateTime? get since;
/// Create a copy of AdminSpecialTeam
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminSpecialTeamCopyWith<AdminSpecialTeam> get copyWith => _$AdminSpecialTeamCopyWithImpl<AdminSpecialTeam>(this as AdminSpecialTeam, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminSpecialTeam;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminSpecialTeam&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.scheme, _this.scheme) || other.scheme == _this.scheme)&&(identical(other.since, _this.since) || other.since == _this.since));
}


@override
int get hashCode {
  final _this = this as AdminSpecialTeam;
  return Object.hash(runtimeType,_this.id,_this.name,_this.scheme,_this.since);
}

@override
String toString() {
  final _this = this as AdminSpecialTeam;
  return 'AdminSpecialTeam(id: ${_this.id}, name: ${_this.name}, scheme: ${_this.scheme}, since: ${_this.since})';
}


}

/// @nodoc
abstract mixin class $AdminSpecialTeamCopyWith<$Res>  {
  factory $AdminSpecialTeamCopyWith(AdminSpecialTeam value, $Res Function(AdminSpecialTeam) _then) = _$AdminSpecialTeamCopyWithImpl;
@useResult
$Res call({
 GroupId id, String name, TeamScheme scheme, DateTime? since
});




}
/// @nodoc
class _$AdminSpecialTeamCopyWithImpl<$Res>
    implements $AdminSpecialTeamCopyWith<$Res> {
  _$AdminSpecialTeamCopyWithImpl(this._self, this._then);

  final AdminSpecialTeam _self;
  final $Res Function(AdminSpecialTeam) _then;

/// Create a copy of AdminSpecialTeam
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? scheme = null,Object? since = freezed,}) {
  return _then(AdminSpecialTeam(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as GroupId,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,scheme: null == scheme ? _self.scheme : scheme // ignore: cast_nullable_to_non_nullable
as TeamScheme,since: freezed == since ? _self.since : since // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminSpecialTeam].
extension AdminSpecialTeamPatterns on AdminSpecialTeam {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminSpecialTeam value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminSpecialTeam() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminSpecialTeam value)  $default,){
final _that = this;
switch (_that) {
case _AdminSpecialTeam():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminSpecialTeam value)?  $default,){
final _that = this;
switch (_that) {
case _AdminSpecialTeam() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( GroupId id,  String name,  TeamScheme scheme,  DateTime? since)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminSpecialTeam() when $default != null:
return $default(_that.id,_that.name,_that.scheme,_that.since);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( GroupId id,  String name,  TeamScheme scheme,  DateTime? since)  $default,) {final _that = this;
switch (_that) {
case _AdminSpecialTeam():
return $default(_that.id,_that.name,_that.scheme,_that.since);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( GroupId id,  String name,  TeamScheme scheme,  DateTime? since)?  $default,) {final _that = this;
switch (_that) {
case _AdminSpecialTeam() when $default != null:
return $default(_that.id,_that.name,_that.scheme,_that.since);case _:
  return null;

}
}

}

/// @nodoc


class _AdminSpecialTeam implements AdminSpecialTeam {
  const _AdminSpecialTeam({required this.id, required this.name, required this.scheme, this.since});
  

@override final  GroupId id;
@override final  String name;
@override final  TeamScheme scheme;
@override final  DateTime? since;

/// Create a copy of AdminSpecialTeam
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminSpecialTeamCopyWith<_AdminSpecialTeam> get copyWith => __$AdminSpecialTeamCopyWithImpl<_AdminSpecialTeam>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminSpecialTeam&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.scheme, scheme) || other.scheme == scheme)&&(identical(other.since, since) || other.since == since));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,scheme,since);
}

@override
String toString() {
    return 'AdminSpecialTeam(id: $id, name: $name, scheme: $scheme, since: $since)';
}


}

/// @nodoc
abstract mixin class _$AdminSpecialTeamCopyWith<$Res> implements $AdminSpecialTeamCopyWith<$Res> {
  factory _$AdminSpecialTeamCopyWith(_AdminSpecialTeam value, $Res Function(_AdminSpecialTeam) _then) = __$AdminSpecialTeamCopyWithImpl;
@override @useResult
$Res call({
 GroupId id, String name, TeamScheme scheme, DateTime? since
});




}
/// @nodoc
class __$AdminSpecialTeamCopyWithImpl<$Res>
    implements _$AdminSpecialTeamCopyWith<$Res> {
  __$AdminSpecialTeamCopyWithImpl(this._self, this._then);

  final _AdminSpecialTeam _self;
  final $Res Function(_AdminSpecialTeam) _then;

/// Create a copy of AdminSpecialTeam
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? scheme = null,Object? since = freezed,}) {
  return _then(_AdminSpecialTeam(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as GroupId,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,scheme: null == scheme ? _self.scheme : scheme // ignore: cast_nullable_to_non_nullable
as TeamScheme,since: freezed == since ? _self.since : since // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$AdminInvite {

 String get code;/// True for the team's reusable link, false for an email invite.
 bool get isLink; String? get email; int get useCount; int? get maxUses; DateTime? get expiresAt; DateTime? get createdAt;
/// Create a copy of AdminInvite
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminInviteCopyWith<AdminInvite> get copyWith => _$AdminInviteCopyWithImpl<AdminInvite>(this as AdminInvite, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminInvite;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminInvite&&(identical(other.code, _this.code) || other.code == _this.code)&&(identical(other.isLink, _this.isLink) || other.isLink == _this.isLink)&&(identical(other.email, _this.email) || other.email == _this.email)&&(identical(other.useCount, _this.useCount) || other.useCount == _this.useCount)&&(identical(other.maxUses, _this.maxUses) || other.maxUses == _this.maxUses)&&(identical(other.expiresAt, _this.expiresAt) || other.expiresAt == _this.expiresAt)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as AdminInvite;
  return Object.hash(runtimeType,_this.code,_this.isLink,_this.email,_this.useCount,_this.maxUses,_this.expiresAt,_this.createdAt);
}

@override
String toString() {
  final _this = this as AdminInvite;
  return 'AdminInvite(code: ${_this.code}, isLink: ${_this.isLink}, email: ${_this.email}, useCount: ${_this.useCount}, maxUses: ${_this.maxUses}, expiresAt: ${_this.expiresAt}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $AdminInviteCopyWith<$Res>  {
  factory $AdminInviteCopyWith(AdminInvite value, $Res Function(AdminInvite) _then) = _$AdminInviteCopyWithImpl;
@useResult
$Res call({
 String code, bool isLink, String? email, int useCount, int? maxUses, DateTime? expiresAt, DateTime? createdAt
});




}
/// @nodoc
class _$AdminInviteCopyWithImpl<$Res>
    implements $AdminInviteCopyWith<$Res> {
  _$AdminInviteCopyWithImpl(this._self, this._then);

  final AdminInvite _self;
  final $Res Function(AdminInvite) _then;

/// Create a copy of AdminInvite
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? code = null,Object? isLink = null,Object? email = freezed,Object? useCount = null,Object? maxUses = freezed,Object? expiresAt = freezed,Object? createdAt = freezed,}) {
  return _then(AdminInvite(
code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,isLink: null == isLink ? _self.isLink : isLink // ignore: cast_nullable_to_non_nullable
as bool,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,useCount: null == useCount ? _self.useCount : useCount // ignore: cast_nullable_to_non_nullable
as int,maxUses: freezed == maxUses ? _self.maxUses : maxUses // ignore: cast_nullable_to_non_nullable
as int?,expiresAt: freezed == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminInvite].
extension AdminInvitePatterns on AdminInvite {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminInvite value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminInvite() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminInvite value)  $default,){
final _that = this;
switch (_that) {
case _AdminInvite():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminInvite value)?  $default,){
final _that = this;
switch (_that) {
case _AdminInvite() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String code,  bool isLink,  String? email,  int useCount,  int? maxUses,  DateTime? expiresAt,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminInvite() when $default != null:
return $default(_that.code,_that.isLink,_that.email,_that.useCount,_that.maxUses,_that.expiresAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String code,  bool isLink,  String? email,  int useCount,  int? maxUses,  DateTime? expiresAt,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _AdminInvite():
return $default(_that.code,_that.isLink,_that.email,_that.useCount,_that.maxUses,_that.expiresAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String code,  bool isLink,  String? email,  int useCount,  int? maxUses,  DateTime? expiresAt,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _AdminInvite() when $default != null:
return $default(_that.code,_that.isLink,_that.email,_that.useCount,_that.maxUses,_that.expiresAt,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _AdminInvite implements AdminInvite {
  const _AdminInvite({required this.code, this.isLink = true, this.email, this.useCount = 0, this.maxUses, this.expiresAt, this.createdAt});
  

@override final  String code;
/// True for the team's reusable link, false for an email invite.
@override@JsonKey() final  bool isLink;
@override final  String? email;
@override@JsonKey() final  int useCount;
@override final  int? maxUses;
@override final  DateTime? expiresAt;
@override final  DateTime? createdAt;

/// Create a copy of AdminInvite
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminInviteCopyWith<_AdminInvite> get copyWith => __$AdminInviteCopyWithImpl<_AdminInvite>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminInvite&&(identical(other.code, code) || other.code == code)&&(identical(other.isLink, isLink) || other.isLink == isLink)&&(identical(other.email, email) || other.email == email)&&(identical(other.useCount, useCount) || other.useCount == useCount)&&(identical(other.maxUses, maxUses) || other.maxUses == maxUses)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,code,isLink,email,useCount,maxUses,expiresAt,createdAt);
}

@override
String toString() {
    return 'AdminInvite(code: $code, isLink: $isLink, email: $email, useCount: $useCount, maxUses: $maxUses, expiresAt: $expiresAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$AdminInviteCopyWith<$Res> implements $AdminInviteCopyWith<$Res> {
  factory _$AdminInviteCopyWith(_AdminInvite value, $Res Function(_AdminInvite) _then) = __$AdminInviteCopyWithImpl;
@override @useResult
$Res call({
 String code, bool isLink, String? email, int useCount, int? maxUses, DateTime? expiresAt, DateTime? createdAt
});




}
/// @nodoc
class __$AdminInviteCopyWithImpl<$Res>
    implements _$AdminInviteCopyWith<$Res> {
  __$AdminInviteCopyWithImpl(this._self, this._then);

  final _AdminInvite _self;
  final $Res Function(_AdminInvite) _then;

/// Create a copy of AdminInvite
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? code = null,Object? isLink = null,Object? email = freezed,Object? useCount = null,Object? maxUses = freezed,Object? expiresAt = freezed,Object? createdAt = freezed,}) {
  return _then(_AdminInvite(
code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,isLink: null == isLink ? _self.isLink : isLink // ignore: cast_nullable_to_non_nullable
as bool,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,useCount: null == useCount ? _self.useCount : useCount // ignore: cast_nullable_to_non_nullable
as int,maxUses: freezed == maxUses ? _self.maxUses : maxUses // ignore: cast_nullable_to_non_nullable
as int?,expiresAt: freezed == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$AdminMessage {

 String get id; String get authorName; String get text; int get photoCount; DateTime? get createdAt;
/// Create a copy of AdminMessage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminMessageCopyWith<AdminMessage> get copyWith => _$AdminMessageCopyWithImpl<AdminMessage>(this as AdminMessage, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminMessage;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminMessage&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.authorName, _this.authorName) || other.authorName == _this.authorName)&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.photoCount, _this.photoCount) || other.photoCount == _this.photoCount)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as AdminMessage;
  return Object.hash(runtimeType,_this.id,_this.authorName,_this.text,_this.photoCount,_this.createdAt);
}

@override
String toString() {
  final _this = this as AdminMessage;
  return 'AdminMessage(id: ${_this.id}, authorName: ${_this.authorName}, text: ${_this.text}, photoCount: ${_this.photoCount}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $AdminMessageCopyWith<$Res>  {
  factory $AdminMessageCopyWith(AdminMessage value, $Res Function(AdminMessage) _then) = _$AdminMessageCopyWithImpl;
@useResult
$Res call({
 String id, String authorName, String text, int photoCount, DateTime? createdAt
});




}
/// @nodoc
class _$AdminMessageCopyWithImpl<$Res>
    implements $AdminMessageCopyWith<$Res> {
  _$AdminMessageCopyWithImpl(this._self, this._then);

  final AdminMessage _self;
  final $Res Function(AdminMessage) _then;

/// Create a copy of AdminMessage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? authorName = null,Object? text = null,Object? photoCount = null,Object? createdAt = freezed,}) {
  return _then(AdminMessage(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorName: null == authorName ? _self.authorName : authorName // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,photoCount: null == photoCount ? _self.photoCount : photoCount // ignore: cast_nullable_to_non_nullable
as int,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminMessage].
extension AdminMessagePatterns on AdminMessage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminMessage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminMessage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminMessage value)  $default,){
final _that = this;
switch (_that) {
case _AdminMessage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminMessage value)?  $default,){
final _that = this;
switch (_that) {
case _AdminMessage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String authorName,  String text,  int photoCount,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminMessage() when $default != null:
return $default(_that.id,_that.authorName,_that.text,_that.photoCount,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String authorName,  String text,  int photoCount,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _AdminMessage():
return $default(_that.id,_that.authorName,_that.text,_that.photoCount,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String authorName,  String text,  int photoCount,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _AdminMessage() when $default != null:
return $default(_that.id,_that.authorName,_that.text,_that.photoCount,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _AdminMessage implements AdminMessage {
  const _AdminMessage({required this.id, this.authorName = '', this.text = '', this.photoCount = 0, this.createdAt});
  

@override final  String id;
@override@JsonKey() final  String authorName;
@override@JsonKey() final  String text;
@override@JsonKey() final  int photoCount;
@override final  DateTime? createdAt;

/// Create a copy of AdminMessage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminMessageCopyWith<_AdminMessage> get copyWith => __$AdminMessageCopyWithImpl<_AdminMessage>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminMessage&&(identical(other.id, id) || other.id == id)&&(identical(other.authorName, authorName) || other.authorName == authorName)&&(identical(other.text, text) || other.text == text)&&(identical(other.photoCount, photoCount) || other.photoCount == photoCount)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,authorName,text,photoCount,createdAt);
}

@override
String toString() {
    return 'AdminMessage(id: $id, authorName: $authorName, text: $text, photoCount: $photoCount, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$AdminMessageCopyWith<$Res> implements $AdminMessageCopyWith<$Res> {
  factory _$AdminMessageCopyWith(_AdminMessage value, $Res Function(_AdminMessage) _then) = __$AdminMessageCopyWithImpl;
@override @useResult
$Res call({
 String id, String authorName, String text, int photoCount, DateTime? createdAt
});




}
/// @nodoc
class __$AdminMessageCopyWithImpl<$Res>
    implements _$AdminMessageCopyWith<$Res> {
  __$AdminMessageCopyWithImpl(this._self, this._then);

  final _AdminMessage _self;
  final $Res Function(_AdminMessage) _then;

/// Create a copy of AdminMessage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? authorName = null,Object? text = null,Object? photoCount = null,Object? createdAt = freezed,}) {
  return _then(_AdminMessage(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorName: null == authorName ? _self.authorName : authorName // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,photoCount: null == photoCount ? _self.photoCount : photoCount // ignore: cast_nullable_to_non_nullable
as int,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$AdminTeamDetail {

 GroupId get id; String get ownerName;/// The owner's email (#203): their profile's, else their sign-in's;
/// null when there's none.
 String? get ownerEmail; TeamStatus get status; DateTime? get createdAt;/// A super admin's tags on the team (#203), A to Z.
 List<String> get tags;/// Everyone on the team, with their roles.
 List<Membership> get members;/// The players (active and pending) and their links, as the player or
/// a guardian.
 List<Player> get players; List<GuardianLink> get guardians; List<AdminInvite> get invites;/// The latest messages, newest first, to review (ADMIN-3 Content).
 List<AdminMessage> get recentMessages; int get eventCount; int get documentCount; int get pollCount;
/// Create a copy of AdminTeamDetail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminTeamDetailCopyWith<AdminTeamDetail> get copyWith => _$AdminTeamDetailCopyWithImpl<AdminTeamDetail>(this as AdminTeamDetail, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminTeamDetail;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminTeamDetail&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.ownerName, _this.ownerName) || other.ownerName == _this.ownerName)&&(identical(other.ownerEmail, _this.ownerEmail) || other.ownerEmail == _this.ownerEmail)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&const DeepCollectionEquality().equals(other.tags, _this.tags)&&const DeepCollectionEquality().equals(other.members, _this.members)&&const DeepCollectionEquality().equals(other.players, _this.players)&&const DeepCollectionEquality().equals(other.guardians, _this.guardians)&&const DeepCollectionEquality().equals(other.invites, _this.invites)&&const DeepCollectionEquality().equals(other.recentMessages, _this.recentMessages)&&(identical(other.eventCount, _this.eventCount) || other.eventCount == _this.eventCount)&&(identical(other.documentCount, _this.documentCount) || other.documentCount == _this.documentCount)&&(identical(other.pollCount, _this.pollCount) || other.pollCount == _this.pollCount));
}


@override
int get hashCode {
  final _this = this as AdminTeamDetail;
  return Object.hash(runtimeType,_this.id,_this.ownerName,_this.ownerEmail,_this.status,_this.createdAt,const DeepCollectionEquality().hash(_this.tags),const DeepCollectionEquality().hash(_this.members),const DeepCollectionEquality().hash(_this.players),const DeepCollectionEquality().hash(_this.guardians),const DeepCollectionEquality().hash(_this.invites),const DeepCollectionEquality().hash(_this.recentMessages),_this.eventCount,_this.documentCount,_this.pollCount);
}

@override
String toString() {
  final _this = this as AdminTeamDetail;
  return 'AdminTeamDetail(id: ${_this.id}, ownerName: ${_this.ownerName}, ownerEmail: ${_this.ownerEmail}, status: ${_this.status}, createdAt: ${_this.createdAt}, tags: ${_this.tags}, members: ${_this.members}, players: ${_this.players}, guardians: ${_this.guardians}, invites: ${_this.invites}, recentMessages: ${_this.recentMessages}, eventCount: ${_this.eventCount}, documentCount: ${_this.documentCount}, pollCount: ${_this.pollCount})';
}


}

/// @nodoc
abstract mixin class $AdminTeamDetailCopyWith<$Res>  {
  factory $AdminTeamDetailCopyWith(AdminTeamDetail value, $Res Function(AdminTeamDetail) _then) = _$AdminTeamDetailCopyWithImpl;
@useResult
$Res call({
 GroupId id, String ownerName, String? ownerEmail, TeamStatus status, DateTime? createdAt, List<String> tags, List<Membership> members, List<Player> players, List<GuardianLink> guardians, List<AdminInvite> invites, List<AdminMessage> recentMessages, int eventCount, int documentCount, int pollCount
});




}
/// @nodoc
class _$AdminTeamDetailCopyWithImpl<$Res>
    implements $AdminTeamDetailCopyWith<$Res> {
  _$AdminTeamDetailCopyWithImpl(this._self, this._then);

  final AdminTeamDetail _self;
  final $Res Function(AdminTeamDetail) _then;

/// Create a copy of AdminTeamDetail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? ownerName = null,Object? ownerEmail = freezed,Object? status = null,Object? createdAt = freezed,Object? tags = null,Object? members = null,Object? players = null,Object? guardians = null,Object? invites = null,Object? recentMessages = null,Object? eventCount = null,Object? documentCount = null,Object? pollCount = null,}) {
  return _then(AdminTeamDetail(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as GroupId,ownerName: null == ownerName ? _self.ownerName : ownerName // ignore: cast_nullable_to_non_nullable
as String,ownerEmail: freezed == ownerEmail ? _self.ownerEmail : ownerEmail // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as TeamStatus,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,members: null == members ? _self.members : members // ignore: cast_nullable_to_non_nullable
as List<Membership>,players: null == players ? _self.players : players // ignore: cast_nullable_to_non_nullable
as List<Player>,guardians: null == guardians ? _self.guardians : guardians // ignore: cast_nullable_to_non_nullable
as List<GuardianLink>,invites: null == invites ? _self.invites : invites // ignore: cast_nullable_to_non_nullable
as List<AdminInvite>,recentMessages: null == recentMessages ? _self.recentMessages : recentMessages // ignore: cast_nullable_to_non_nullable
as List<AdminMessage>,eventCount: null == eventCount ? _self.eventCount : eventCount // ignore: cast_nullable_to_non_nullable
as int,documentCount: null == documentCount ? _self.documentCount : documentCount // ignore: cast_nullable_to_non_nullable
as int,pollCount: null == pollCount ? _self.pollCount : pollCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminTeamDetail].
extension AdminTeamDetailPatterns on AdminTeamDetail {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminTeamDetail value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminTeamDetail() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminTeamDetail value)  $default,){
final _that = this;
switch (_that) {
case _AdminTeamDetail():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminTeamDetail value)?  $default,){
final _that = this;
switch (_that) {
case _AdminTeamDetail() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( GroupId id,  String ownerName,  String? ownerEmail,  TeamStatus status,  DateTime? createdAt,  List<String> tags,  List<Membership> members,  List<Player> players,  List<GuardianLink> guardians,  List<AdminInvite> invites,  List<AdminMessage> recentMessages,  int eventCount,  int documentCount,  int pollCount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminTeamDetail() when $default != null:
return $default(_that.id,_that.ownerName,_that.ownerEmail,_that.status,_that.createdAt,_that.tags,_that.members,_that.players,_that.guardians,_that.invites,_that.recentMessages,_that.eventCount,_that.documentCount,_that.pollCount);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( GroupId id,  String ownerName,  String? ownerEmail,  TeamStatus status,  DateTime? createdAt,  List<String> tags,  List<Membership> members,  List<Player> players,  List<GuardianLink> guardians,  List<AdminInvite> invites,  List<AdminMessage> recentMessages,  int eventCount,  int documentCount,  int pollCount)  $default,) {final _that = this;
switch (_that) {
case _AdminTeamDetail():
return $default(_that.id,_that.ownerName,_that.ownerEmail,_that.status,_that.createdAt,_that.tags,_that.members,_that.players,_that.guardians,_that.invites,_that.recentMessages,_that.eventCount,_that.documentCount,_that.pollCount);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( GroupId id,  String ownerName,  String? ownerEmail,  TeamStatus status,  DateTime? createdAt,  List<String> tags,  List<Membership> members,  List<Player> players,  List<GuardianLink> guardians,  List<AdminInvite> invites,  List<AdminMessage> recentMessages,  int eventCount,  int documentCount,  int pollCount)?  $default,) {final _that = this;
switch (_that) {
case _AdminTeamDetail() when $default != null:
return $default(_that.id,_that.ownerName,_that.ownerEmail,_that.status,_that.createdAt,_that.tags,_that.members,_that.players,_that.guardians,_that.invites,_that.recentMessages,_that.eventCount,_that.documentCount,_that.pollCount);case _:
  return null;

}
}

}

/// @nodoc


class _AdminTeamDetail implements AdminTeamDetail {
  const _AdminTeamDetail({required this.id, this.ownerName = '', this.ownerEmail, this.status = TeamStatus.active, this.createdAt,  List<String> tags = const <String>[],  List<Membership> members = const <Membership>[],  List<Player> players = const <Player>[],  List<GuardianLink> guardians = const <GuardianLink>[],  List<AdminInvite> invites = const <AdminInvite>[],  List<AdminMessage> recentMessages = const <AdminMessage>[], this.eventCount = 0, this.documentCount = 0, this.pollCount = 0}): _tags = tags,_members = members,_players = players,_guardians = guardians,_invites = invites,_recentMessages = recentMessages;
  

@override final  GroupId id;
@override@JsonKey() final  String ownerName;
/// The owner's email (#203): their profile's, else their sign-in's;
/// null when there's none.
@override final  String? ownerEmail;
@override@JsonKey() final  TeamStatus status;
@override final  DateTime? createdAt;
/// A super admin's tags on the team (#203), A to Z.
 final  List<String> _tags;
/// A super admin's tags on the team (#203), A to Z.
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

/// Everyone on the team, with their roles.
 final  List<Membership> _members;
/// Everyone on the team, with their roles.
@override@JsonKey() List<Membership> get members {
  if (_members is EqualUnmodifiableListView) return _members;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_members);
}

/// The players (active and pending) and their links, as the player or
/// a guardian.
 final  List<Player> _players;
/// The players (active and pending) and their links, as the player or
/// a guardian.
@override@JsonKey() List<Player> get players {
  if (_players is EqualUnmodifiableListView) return _players;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_players);
}

 final  List<GuardianLink> _guardians;
@override@JsonKey() List<GuardianLink> get guardians {
  if (_guardians is EqualUnmodifiableListView) return _guardians;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_guardians);
}

 final  List<AdminInvite> _invites;
@override@JsonKey() List<AdminInvite> get invites {
  if (_invites is EqualUnmodifiableListView) return _invites;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_invites);
}

/// The latest messages, newest first, to review (ADMIN-3 Content).
 final  List<AdminMessage> _recentMessages;
/// The latest messages, newest first, to review (ADMIN-3 Content).
@override@JsonKey() List<AdminMessage> get recentMessages {
  if (_recentMessages is EqualUnmodifiableListView) return _recentMessages;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_recentMessages);
}

@override@JsonKey() final  int eventCount;
@override@JsonKey() final  int documentCount;
@override@JsonKey() final  int pollCount;

/// Create a copy of AdminTeamDetail
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminTeamDetailCopyWith<_AdminTeamDetail> get copyWith => __$AdminTeamDetailCopyWithImpl<_AdminTeamDetail>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminTeamDetail&&(identical(other.id, id) || other.id == id)&&(identical(other.ownerName, ownerName) || other.ownerName == ownerName)&&(identical(other.ownerEmail, ownerEmail) || other.ownerEmail == ownerEmail)&&(identical(other.status, status) || other.status == status)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&const DeepCollectionEquality().equals(other.tags, _tags)&&const DeepCollectionEquality().equals(other.members, _members)&&const DeepCollectionEquality().equals(other.players, _players)&&const DeepCollectionEquality().equals(other.guardians, _guardians)&&const DeepCollectionEquality().equals(other.invites, _invites)&&const DeepCollectionEquality().equals(other.recentMessages, _recentMessages)&&(identical(other.eventCount, eventCount) || other.eventCount == eventCount)&&(identical(other.documentCount, documentCount) || other.documentCount == documentCount)&&(identical(other.pollCount, pollCount) || other.pollCount == pollCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,ownerName,ownerEmail,status,createdAt,const DeepCollectionEquality().hash(_tags),const DeepCollectionEquality().hash(_members),const DeepCollectionEquality().hash(_players),const DeepCollectionEquality().hash(_guardians),const DeepCollectionEquality().hash(_invites),const DeepCollectionEquality().hash(_recentMessages),eventCount,documentCount,pollCount);
}

@override
String toString() {
    return 'AdminTeamDetail(id: $id, ownerName: $ownerName, ownerEmail: $ownerEmail, status: $status, createdAt: $createdAt, tags: $tags, members: $members, players: $players, guardians: $guardians, invites: $invites, recentMessages: $recentMessages, eventCount: $eventCount, documentCount: $documentCount, pollCount: $pollCount)';
}


}

/// @nodoc
abstract mixin class _$AdminTeamDetailCopyWith<$Res> implements $AdminTeamDetailCopyWith<$Res> {
  factory _$AdminTeamDetailCopyWith(_AdminTeamDetail value, $Res Function(_AdminTeamDetail) _then) = __$AdminTeamDetailCopyWithImpl;
@override @useResult
$Res call({
 GroupId id, String ownerName, String? ownerEmail, TeamStatus status, DateTime? createdAt, List<String> tags, List<Membership> members, List<Player> players, List<GuardianLink> guardians, List<AdminInvite> invites, List<AdminMessage> recentMessages, int eventCount, int documentCount, int pollCount
});




}
/// @nodoc
class __$AdminTeamDetailCopyWithImpl<$Res>
    implements _$AdminTeamDetailCopyWith<$Res> {
  __$AdminTeamDetailCopyWithImpl(this._self, this._then);

  final _AdminTeamDetail _self;
  final $Res Function(_AdminTeamDetail) _then;

/// Create a copy of AdminTeamDetail
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? ownerName = null,Object? ownerEmail = freezed,Object? status = null,Object? createdAt = freezed,Object? tags = null,Object? members = null,Object? players = null,Object? guardians = null,Object? invites = null,Object? recentMessages = null,Object? eventCount = null,Object? documentCount = null,Object? pollCount = null,}) {
  return _then(_AdminTeamDetail(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as GroupId,ownerName: null == ownerName ? _self.ownerName : ownerName // ignore: cast_nullable_to_non_nullable
as String,ownerEmail: freezed == ownerEmail ? _self.ownerEmail : ownerEmail // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as TeamStatus,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,members: null == members ? _self._members : members // ignore: cast_nullable_to_non_nullable
as List<Membership>,players: null == players ? _self._players : players // ignore: cast_nullable_to_non_nullable
as List<Player>,guardians: null == guardians ? _self._guardians : guardians // ignore: cast_nullable_to_non_nullable
as List<GuardianLink>,invites: null == invites ? _self._invites : invites // ignore: cast_nullable_to_non_nullable
as List<AdminInvite>,recentMessages: null == recentMessages ? _self._recentMessages : recentMessages // ignore: cast_nullable_to_non_nullable
as List<AdminMessage>,eventCount: null == eventCount ? _self.eventCount : eventCount // ignore: cast_nullable_to_non_nullable
as int,documentCount: null == documentCount ? _self.documentCount : documentCount // ignore: cast_nullable_to_non_nullable
as int,pollCount: null == pollCount ? _self.pollCount : pollCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$AdminUserQuery {

/// A name or email prefix; blank lists everyone.
 String get query; AdminUserFilter? get filter; AdminUserSort get sort; bool get ascending;/// Only people with this tag (#203); null shows everyone.
 String? get tag;
/// Create a copy of AdminUserQuery
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminUserQueryCopyWith<AdminUserQuery> get copyWith => _$AdminUserQueryCopyWithImpl<AdminUserQuery>(this as AdminUserQuery, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminUserQuery;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminUserQuery&&(identical(other.query, _this.query) || other.query == _this.query)&&(identical(other.filter, _this.filter) || other.filter == _this.filter)&&(identical(other.sort, _this.sort) || other.sort == _this.sort)&&(identical(other.ascending, _this.ascending) || other.ascending == _this.ascending)&&(identical(other.tag, _this.tag) || other.tag == _this.tag));
}


@override
int get hashCode {
  final _this = this as AdminUserQuery;
  return Object.hash(runtimeType,_this.query,_this.filter,_this.sort,_this.ascending,_this.tag);
}

@override
String toString() {
  final _this = this as AdminUserQuery;
  return 'AdminUserQuery(query: ${_this.query}, filter: ${_this.filter}, sort: ${_this.sort}, ascending: ${_this.ascending}, tag: ${_this.tag})';
}


}

/// @nodoc
abstract mixin class $AdminUserQueryCopyWith<$Res>  {
  factory $AdminUserQueryCopyWith(AdminUserQuery value, $Res Function(AdminUserQuery) _then) = _$AdminUserQueryCopyWithImpl;
@useResult
$Res call({
 String query, AdminUserFilter? filter, AdminUserSort sort, bool ascending, String? tag
});




}
/// @nodoc
class _$AdminUserQueryCopyWithImpl<$Res>
    implements $AdminUserQueryCopyWith<$Res> {
  _$AdminUserQueryCopyWithImpl(this._self, this._then);

  final AdminUserQuery _self;
  final $Res Function(AdminUserQuery) _then;

/// Create a copy of AdminUserQuery
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? query = null,Object? filter = freezed,Object? sort = null,Object? ascending = null,Object? tag = freezed,}) {
  return _then(AdminUserQuery(
query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,filter: freezed == filter ? _self.filter : filter // ignore: cast_nullable_to_non_nullable
as AdminUserFilter?,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as AdminUserSort,ascending: null == ascending ? _self.ascending : ascending // ignore: cast_nullable_to_non_nullable
as bool,tag: freezed == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminUserQuery].
extension AdminUserQueryPatterns on AdminUserQuery {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminUserQuery value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminUserQuery() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminUserQuery value)  $default,){
final _that = this;
switch (_that) {
case _AdminUserQuery():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminUserQuery value)?  $default,){
final _that = this;
switch (_that) {
case _AdminUserQuery() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String query,  AdminUserFilter? filter,  AdminUserSort sort,  bool ascending,  String? tag)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminUserQuery() when $default != null:
return $default(_that.query,_that.filter,_that.sort,_that.ascending,_that.tag);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String query,  AdminUserFilter? filter,  AdminUserSort sort,  bool ascending,  String? tag)  $default,) {final _that = this;
switch (_that) {
case _AdminUserQuery():
return $default(_that.query,_that.filter,_that.sort,_that.ascending,_that.tag);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String query,  AdminUserFilter? filter,  AdminUserSort sort,  bool ascending,  String? tag)?  $default,) {final _that = this;
switch (_that) {
case _AdminUserQuery() when $default != null:
return $default(_that.query,_that.filter,_that.sort,_that.ascending,_that.tag);case _:
  return null;

}
}

}

/// @nodoc


class _AdminUserQuery implements AdminUserQuery {
  const _AdminUserQuery({this.query = '', this.filter, this.sort = AdminUserSort.joined, this.ascending = false, this.tag});
  

/// A name or email prefix; blank lists everyone.
@override@JsonKey() final  String query;
@override final  AdminUserFilter? filter;
@override@JsonKey() final  AdminUserSort sort;
@override@JsonKey() final  bool ascending;
/// Only people with this tag (#203); null shows everyone.
@override final  String? tag;

/// Create a copy of AdminUserQuery
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminUserQueryCopyWith<_AdminUserQuery> get copyWith => __$AdminUserQueryCopyWithImpl<_AdminUserQuery>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminUserQuery&&(identical(other.query, query) || other.query == query)&&(identical(other.filter, filter) || other.filter == filter)&&(identical(other.sort, sort) || other.sort == sort)&&(identical(other.ascending, ascending) || other.ascending == ascending)&&(identical(other.tag, tag) || other.tag == tag));
}


@override
int get hashCode {
    return Object.hash(runtimeType,query,filter,sort,ascending,tag);
}

@override
String toString() {
    return 'AdminUserQuery(query: $query, filter: $filter, sort: $sort, ascending: $ascending, tag: $tag)';
}


}

/// @nodoc
abstract mixin class _$AdminUserQueryCopyWith<$Res> implements $AdminUserQueryCopyWith<$Res> {
  factory _$AdminUserQueryCopyWith(_AdminUserQuery value, $Res Function(_AdminUserQuery) _then) = __$AdminUserQueryCopyWithImpl;
@override @useResult
$Res call({
 String query, AdminUserFilter? filter, AdminUserSort sort, bool ascending, String? tag
});




}
/// @nodoc
class __$AdminUserQueryCopyWithImpl<$Res>
    implements _$AdminUserQueryCopyWith<$Res> {
  __$AdminUserQueryCopyWithImpl(this._self, this._then);

  final _AdminUserQuery _self;
  final $Res Function(_AdminUserQuery) _then;

/// Create a copy of AdminUserQuery
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? query = null,Object? filter = freezed,Object? sort = null,Object? ascending = null,Object? tag = freezed,}) {
  return _then(_AdminUserQuery(
query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,filter: freezed == filter ? _self.filter : filter // ignore: cast_nullable_to_non_nullable
as AdminUserFilter?,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as AdminUserSort,ascending: null == ascending ? _self.ascending : ascending // ignore: cast_nullable_to_non_nullable
as bool,tag: freezed == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$AdminUserRow {

 UserId get uid; String get displayName; String? get email; UserStatus get status; bool get superAdmin; DateTime? get createdAt; DateTime? get lastActiveAt;/// The app they opened last (#169); null until an app has said.
 AdminAppSeen? get app;/// A super admin's tags on them (#203), A to Z.
 List<String> get tags;/// How they sign in (#204): password, google.com, apple.com or
/// emailLink, as their page lists them; empty from a server before.
 List<String> get signInMethods;
/// Create a copy of AdminUserRow
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminUserRowCopyWith<AdminUserRow> get copyWith => _$AdminUserRowCopyWithImpl<AdminUserRow>(this as AdminUserRow, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminUserRow;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminUserRow&&(identical(other.uid, _this.uid) || other.uid == _this.uid)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.email, _this.email) || other.email == _this.email)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.superAdmin, _this.superAdmin) || other.superAdmin == _this.superAdmin)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.lastActiveAt, _this.lastActiveAt) || other.lastActiveAt == _this.lastActiveAt)&&(identical(other.app, _this.app) || other.app == _this.app)&&const DeepCollectionEquality().equals(other.tags, _this.tags)&&const DeepCollectionEquality().equals(other.signInMethods, _this.signInMethods));
}


@override
int get hashCode {
  final _this = this as AdminUserRow;
  return Object.hash(runtimeType,_this.uid,_this.displayName,_this.email,_this.status,_this.superAdmin,_this.createdAt,_this.lastActiveAt,_this.app,const DeepCollectionEquality().hash(_this.tags),const DeepCollectionEquality().hash(_this.signInMethods));
}

@override
String toString() {
  final _this = this as AdminUserRow;
  return 'AdminUserRow(uid: ${_this.uid}, displayName: ${_this.displayName}, email: ${_this.email}, status: ${_this.status}, superAdmin: ${_this.superAdmin}, createdAt: ${_this.createdAt}, lastActiveAt: ${_this.lastActiveAt}, app: ${_this.app}, tags: ${_this.tags}, signInMethods: ${_this.signInMethods})';
}


}

/// @nodoc
abstract mixin class $AdminUserRowCopyWith<$Res>  {
  factory $AdminUserRowCopyWith(AdminUserRow value, $Res Function(AdminUserRow) _then) = _$AdminUserRowCopyWithImpl;
@useResult
$Res call({
 UserId uid, String displayName, String? email, UserStatus status, bool superAdmin, DateTime? createdAt, DateTime? lastActiveAt, AdminAppSeen? app, List<String> tags, List<String> signInMethods
});


$AdminAppSeenCopyWith<$Res>? get app;

}
/// @nodoc
class _$AdminUserRowCopyWithImpl<$Res>
    implements $AdminUserRowCopyWith<$Res> {
  _$AdminUserRowCopyWithImpl(this._self, this._then);

  final AdminUserRow _self;
  final $Res Function(AdminUserRow) _then;

/// Create a copy of AdminUserRow
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? uid = null,Object? displayName = null,Object? email = freezed,Object? status = null,Object? superAdmin = null,Object? createdAt = freezed,Object? lastActiveAt = freezed,Object? app = freezed,Object? tags = null,Object? signInMethods = null,}) {
  return _then(AdminUserRow(
uid: null == uid ? _self.uid : uid // ignore: cast_nullable_to_non_nullable
as UserId,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as UserStatus,superAdmin: null == superAdmin ? _self.superAdmin : superAdmin // ignore: cast_nullable_to_non_nullable
as bool,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,lastActiveAt: freezed == lastActiveAt ? _self.lastActiveAt : lastActiveAt // ignore: cast_nullable_to_non_nullable
as DateTime?,app: freezed == app ? _self.app : app // ignore: cast_nullable_to_non_nullable
as AdminAppSeen?,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,signInMethods: null == signInMethods ? _self.signInMethods : signInMethods // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}
/// Create a copy of AdminUserRow
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AdminAppSeenCopyWith<$Res>? get app {
    if (_self.app == null) {
    return null;
  }

  return $AdminAppSeenCopyWith<$Res>(_self.app!, (value) {
    return _then(_self.copyWith(app: value));
  });
}
}


/// Adds pattern-matching-related methods to [AdminUserRow].
extension AdminUserRowPatterns on AdminUserRow {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminUserRow value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminUserRow() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminUserRow value)  $default,){
final _that = this;
switch (_that) {
case _AdminUserRow():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminUserRow value)?  $default,){
final _that = this;
switch (_that) {
case _AdminUserRow() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( UserId uid,  String displayName,  String? email,  UserStatus status,  bool superAdmin,  DateTime? createdAt,  DateTime? lastActiveAt,  AdminAppSeen? app,  List<String> tags,  List<String> signInMethods)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminUserRow() when $default != null:
return $default(_that.uid,_that.displayName,_that.email,_that.status,_that.superAdmin,_that.createdAt,_that.lastActiveAt,_that.app,_that.tags,_that.signInMethods);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( UserId uid,  String displayName,  String? email,  UserStatus status,  bool superAdmin,  DateTime? createdAt,  DateTime? lastActiveAt,  AdminAppSeen? app,  List<String> tags,  List<String> signInMethods)  $default,) {final _that = this;
switch (_that) {
case _AdminUserRow():
return $default(_that.uid,_that.displayName,_that.email,_that.status,_that.superAdmin,_that.createdAt,_that.lastActiveAt,_that.app,_that.tags,_that.signInMethods);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( UserId uid,  String displayName,  String? email,  UserStatus status,  bool superAdmin,  DateTime? createdAt,  DateTime? lastActiveAt,  AdminAppSeen? app,  List<String> tags,  List<String> signInMethods)?  $default,) {final _that = this;
switch (_that) {
case _AdminUserRow() when $default != null:
return $default(_that.uid,_that.displayName,_that.email,_that.status,_that.superAdmin,_that.createdAt,_that.lastActiveAt,_that.app,_that.tags,_that.signInMethods);case _:
  return null;

}
}

}

/// @nodoc


class _AdminUserRow implements AdminUserRow {
  const _AdminUserRow({required this.uid, this.displayName = '', this.email, this.status = UserStatus.active, this.superAdmin = false, this.createdAt, this.lastActiveAt, this.app,  List<String> tags = const <String>[],  List<String> signInMethods = const <String>[]}): _tags = tags,_signInMethods = signInMethods;
  

@override final  UserId uid;
@override@JsonKey() final  String displayName;
@override final  String? email;
@override@JsonKey() final  UserStatus status;
@override@JsonKey() final  bool superAdmin;
@override final  DateTime? createdAt;
@override final  DateTime? lastActiveAt;
/// The app they opened last (#169); null until an app has said.
@override final  AdminAppSeen? app;
/// A super admin's tags on them (#203), A to Z.
 final  List<String> _tags;
/// A super admin's tags on them (#203), A to Z.
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

/// How they sign in (#204): password, google.com, apple.com or
/// emailLink, as their page lists them; empty from a server before.
 final  List<String> _signInMethods;
/// How they sign in (#204): password, google.com, apple.com or
/// emailLink, as their page lists them; empty from a server before.
@override@JsonKey() List<String> get signInMethods {
  if (_signInMethods is EqualUnmodifiableListView) return _signInMethods;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_signInMethods);
}


/// Create a copy of AdminUserRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminUserRowCopyWith<_AdminUserRow> get copyWith => __$AdminUserRowCopyWithImpl<_AdminUserRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminUserRow&&(identical(other.uid, uid) || other.uid == uid)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.email, email) || other.email == email)&&(identical(other.status, status) || other.status == status)&&(identical(other.superAdmin, superAdmin) || other.superAdmin == superAdmin)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.lastActiveAt, lastActiveAt) || other.lastActiveAt == lastActiveAt)&&(identical(other.app, app) || other.app == app)&&const DeepCollectionEquality().equals(other.tags, _tags)&&const DeepCollectionEquality().equals(other.signInMethods, _signInMethods));
}


@override
int get hashCode {
    return Object.hash(runtimeType,uid,displayName,email,status,superAdmin,createdAt,lastActiveAt,app,const DeepCollectionEquality().hash(_tags),const DeepCollectionEquality().hash(_signInMethods));
}

@override
String toString() {
    return 'AdminUserRow(uid: $uid, displayName: $displayName, email: $email, status: $status, superAdmin: $superAdmin, createdAt: $createdAt, lastActiveAt: $lastActiveAt, app: $app, tags: $tags, signInMethods: $signInMethods)';
}


}

/// @nodoc
abstract mixin class _$AdminUserRowCopyWith<$Res> implements $AdminUserRowCopyWith<$Res> {
  factory _$AdminUserRowCopyWith(_AdminUserRow value, $Res Function(_AdminUserRow) _then) = __$AdminUserRowCopyWithImpl;
@override @useResult
$Res call({
 UserId uid, String displayName, String? email, UserStatus status, bool superAdmin, DateTime? createdAt, DateTime? lastActiveAt, AdminAppSeen? app, List<String> tags, List<String> signInMethods
});


@override $AdminAppSeenCopyWith<$Res>? get app;

}
/// @nodoc
class __$AdminUserRowCopyWithImpl<$Res>
    implements _$AdminUserRowCopyWith<$Res> {
  __$AdminUserRowCopyWithImpl(this._self, this._then);

  final _AdminUserRow _self;
  final $Res Function(_AdminUserRow) _then;

/// Create a copy of AdminUserRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? uid = null,Object? displayName = null,Object? email = freezed,Object? status = null,Object? superAdmin = null,Object? createdAt = freezed,Object? lastActiveAt = freezed,Object? app = freezed,Object? tags = null,Object? signInMethods = null,}) {
  return _then(_AdminUserRow(
uid: null == uid ? _self.uid : uid // ignore: cast_nullable_to_non_nullable
as UserId,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as UserStatus,superAdmin: null == superAdmin ? _self.superAdmin : superAdmin // ignore: cast_nullable_to_non_nullable
as bool,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,lastActiveAt: freezed == lastActiveAt ? _self.lastActiveAt : lastActiveAt // ignore: cast_nullable_to_non_nullable
as DateTime?,app: freezed == app ? _self.app : app // ignore: cast_nullable_to_non_nullable
as AdminAppSeen?,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,signInMethods: null == signInMethods ? _self._signInMethods : signInMethods // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

/// Create a copy of AdminUserRow
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AdminAppSeenCopyWith<$Res>? get app {
    if (_self.app == null) {
    return null;
  }

  return $AdminAppSeenCopyWith<$Res>(_self.app!, (value) {
    return _then(_self.copyWith(app: value));
  });
}
}

/// @nodoc
mixin _$AdminUserTeam {

 GroupId get groupId; String get name; MemberRole get role;
/// Create a copy of AdminUserTeam
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminUserTeamCopyWith<AdminUserTeam> get copyWith => _$AdminUserTeamCopyWithImpl<AdminUserTeam>(this as AdminUserTeam, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminUserTeam;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminUserTeam&&(identical(other.groupId, _this.groupId) || other.groupId == _this.groupId)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.role, _this.role) || other.role == _this.role));
}


@override
int get hashCode {
  final _this = this as AdminUserTeam;
  return Object.hash(runtimeType,_this.groupId,_this.name,_this.role);
}

@override
String toString() {
  final _this = this as AdminUserTeam;
  return 'AdminUserTeam(groupId: ${_this.groupId}, name: ${_this.name}, role: ${_this.role})';
}


}

/// @nodoc
abstract mixin class $AdminUserTeamCopyWith<$Res>  {
  factory $AdminUserTeamCopyWith(AdminUserTeam value, $Res Function(AdminUserTeam) _then) = _$AdminUserTeamCopyWithImpl;
@useResult
$Res call({
 GroupId groupId, String name, MemberRole role
});




}
/// @nodoc
class _$AdminUserTeamCopyWithImpl<$Res>
    implements $AdminUserTeamCopyWith<$Res> {
  _$AdminUserTeamCopyWithImpl(this._self, this._then);

  final AdminUserTeam _self;
  final $Res Function(AdminUserTeam) _then;

/// Create a copy of AdminUserTeam
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? groupId = null,Object? name = null,Object? role = null,}) {
  return _then(AdminUserTeam(
groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as MemberRole,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminUserTeam].
extension AdminUserTeamPatterns on AdminUserTeam {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminUserTeam value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminUserTeam() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminUserTeam value)  $default,){
final _that = this;
switch (_that) {
case _AdminUserTeam():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminUserTeam value)?  $default,){
final _that = this;
switch (_that) {
case _AdminUserTeam() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( GroupId groupId,  String name,  MemberRole role)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminUserTeam() when $default != null:
return $default(_that.groupId,_that.name,_that.role);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( GroupId groupId,  String name,  MemberRole role)  $default,) {final _that = this;
switch (_that) {
case _AdminUserTeam():
return $default(_that.groupId,_that.name,_that.role);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( GroupId groupId,  String name,  MemberRole role)?  $default,) {final _that = this;
switch (_that) {
case _AdminUserTeam() when $default != null:
return $default(_that.groupId,_that.name,_that.role);case _:
  return null;

}
}

}

/// @nodoc


class _AdminUserTeam implements AdminUserTeam {
  const _AdminUserTeam({required this.groupId, this.name = '', this.role = MemberRole.member});
  

@override final  GroupId groupId;
@override@JsonKey() final  String name;
@override@JsonKey() final  MemberRole role;

/// Create a copy of AdminUserTeam
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminUserTeamCopyWith<_AdminUserTeam> get copyWith => __$AdminUserTeamCopyWithImpl<_AdminUserTeam>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminUserTeam&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.name, name) || other.name == name)&&(identical(other.role, role) || other.role == role));
}


@override
int get hashCode {
    return Object.hash(runtimeType,groupId,name,role);
}

@override
String toString() {
    return 'AdminUserTeam(groupId: $groupId, name: $name, role: $role)';
}


}

/// @nodoc
abstract mixin class _$AdminUserTeamCopyWith<$Res> implements $AdminUserTeamCopyWith<$Res> {
  factory _$AdminUserTeamCopyWith(_AdminUserTeam value, $Res Function(_AdminUserTeam) _then) = __$AdminUserTeamCopyWithImpl;
@override @useResult
$Res call({
 GroupId groupId, String name, MemberRole role
});




}
/// @nodoc
class __$AdminUserTeamCopyWithImpl<$Res>
    implements _$AdminUserTeamCopyWith<$Res> {
  __$AdminUserTeamCopyWithImpl(this._self, this._then);

  final _AdminUserTeam _self;
  final $Res Function(_AdminUserTeam) _then;

/// Create a copy of AdminUserTeam
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? groupId = null,Object? name = null,Object? role = null,}) {
  return _then(_AdminUserTeam(
groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as MemberRole,
  ));
}


}

/// @nodoc
mixin _$AdminUserDetail {

 AdminUserRow get user;/// `password`, `google.com`, `apple.com`.
 List<String> get signInMethods; List<AdminUserTeam> get teams; List<AdminAppSeen> get apps;
/// Create a copy of AdminUserDetail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminUserDetailCopyWith<AdminUserDetail> get copyWith => _$AdminUserDetailCopyWithImpl<AdminUserDetail>(this as AdminUserDetail, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminUserDetail;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminUserDetail&&(identical(other.user, _this.user) || other.user == _this.user)&&const DeepCollectionEquality().equals(other.signInMethods, _this.signInMethods)&&const DeepCollectionEquality().equals(other.teams, _this.teams)&&const DeepCollectionEquality().equals(other.apps, _this.apps));
}


@override
int get hashCode {
  final _this = this as AdminUserDetail;
  return Object.hash(runtimeType,_this.user,const DeepCollectionEquality().hash(_this.signInMethods),const DeepCollectionEquality().hash(_this.teams),const DeepCollectionEquality().hash(_this.apps));
}

@override
String toString() {
  final _this = this as AdminUserDetail;
  return 'AdminUserDetail(user: ${_this.user}, signInMethods: ${_this.signInMethods}, teams: ${_this.teams}, apps: ${_this.apps})';
}


}

/// @nodoc
abstract mixin class $AdminUserDetailCopyWith<$Res>  {
  factory $AdminUserDetailCopyWith(AdminUserDetail value, $Res Function(AdminUserDetail) _then) = _$AdminUserDetailCopyWithImpl;
@useResult
$Res call({
 AdminUserRow user, List<String> signInMethods, List<AdminUserTeam> teams, List<AdminAppSeen> apps
});


$AdminUserRowCopyWith<$Res> get user;

}
/// @nodoc
class _$AdminUserDetailCopyWithImpl<$Res>
    implements $AdminUserDetailCopyWith<$Res> {
  _$AdminUserDetailCopyWithImpl(this._self, this._then);

  final AdminUserDetail _self;
  final $Res Function(AdminUserDetail) _then;

/// Create a copy of AdminUserDetail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? user = null,Object? signInMethods = null,Object? teams = null,Object? apps = null,}) {
  return _then(AdminUserDetail(
user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as AdminUserRow,signInMethods: null == signInMethods ? _self.signInMethods : signInMethods // ignore: cast_nullable_to_non_nullable
as List<String>,teams: null == teams ? _self.teams : teams // ignore: cast_nullable_to_non_nullable
as List<AdminUserTeam>,apps: null == apps ? _self.apps : apps // ignore: cast_nullable_to_non_nullable
as List<AdminAppSeen>,
  ));
}
/// Create a copy of AdminUserDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AdminUserRowCopyWith<$Res> get user {
  
  return $AdminUserRowCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}


/// Adds pattern-matching-related methods to [AdminUserDetail].
extension AdminUserDetailPatterns on AdminUserDetail {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminUserDetail value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminUserDetail() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminUserDetail value)  $default,){
final _that = this;
switch (_that) {
case _AdminUserDetail():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminUserDetail value)?  $default,){
final _that = this;
switch (_that) {
case _AdminUserDetail() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( AdminUserRow user,  List<String> signInMethods,  List<AdminUserTeam> teams,  List<AdminAppSeen> apps)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminUserDetail() when $default != null:
return $default(_that.user,_that.signInMethods,_that.teams,_that.apps);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( AdminUserRow user,  List<String> signInMethods,  List<AdminUserTeam> teams,  List<AdminAppSeen> apps)  $default,) {final _that = this;
switch (_that) {
case _AdminUserDetail():
return $default(_that.user,_that.signInMethods,_that.teams,_that.apps);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( AdminUserRow user,  List<String> signInMethods,  List<AdminUserTeam> teams,  List<AdminAppSeen> apps)?  $default,) {final _that = this;
switch (_that) {
case _AdminUserDetail() when $default != null:
return $default(_that.user,_that.signInMethods,_that.teams,_that.apps);case _:
  return null;

}
}

}

/// @nodoc


class _AdminUserDetail implements AdminUserDetail {
  const _AdminUserDetail({required this.user,  List<String> signInMethods = const <String>[],  List<AdminUserTeam> teams = const <AdminUserTeam>[],  List<AdminAppSeen> apps = const <AdminAppSeen>[]}): _signInMethods = signInMethods,_teams = teams,_apps = apps;
  

@override final  AdminUserRow user;
/// `password`, `google.com`, `apple.com`.
 final  List<String> _signInMethods;
/// `password`, `google.com`, `apple.com`.
@override@JsonKey() List<String> get signInMethods {
  if (_signInMethods is EqualUnmodifiableListView) return _signInMethods;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_signInMethods);
}

 final  List<AdminUserTeam> _teams;
@override@JsonKey() List<AdminUserTeam> get teams {
  if (_teams is EqualUnmodifiableListView) return _teams;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_teams);
}

 final  List<AdminAppSeen> _apps;
@override@JsonKey() List<AdminAppSeen> get apps {
  if (_apps is EqualUnmodifiableListView) return _apps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_apps);
}


/// Create a copy of AdminUserDetail
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminUserDetailCopyWith<_AdminUserDetail> get copyWith => __$AdminUserDetailCopyWithImpl<_AdminUserDetail>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminUserDetail&&(identical(other.user, user) || other.user == user)&&const DeepCollectionEquality().equals(other.signInMethods, _signInMethods)&&const DeepCollectionEquality().equals(other.teams, _teams)&&const DeepCollectionEquality().equals(other.apps, _apps));
}


@override
int get hashCode {
    return Object.hash(runtimeType,user,const DeepCollectionEquality().hash(_signInMethods),const DeepCollectionEquality().hash(_teams),const DeepCollectionEquality().hash(_apps));
}

@override
String toString() {
    return 'AdminUserDetail(user: $user, signInMethods: $signInMethods, teams: $teams, apps: $apps)';
}


}

/// @nodoc
abstract mixin class _$AdminUserDetailCopyWith<$Res> implements $AdminUserDetailCopyWith<$Res> {
  factory _$AdminUserDetailCopyWith(_AdminUserDetail value, $Res Function(_AdminUserDetail) _then) = __$AdminUserDetailCopyWithImpl;
@override @useResult
$Res call({
 AdminUserRow user, List<String> signInMethods, List<AdminUserTeam> teams, List<AdminAppSeen> apps
});


@override $AdminUserRowCopyWith<$Res> get user;

}
/// @nodoc
class __$AdminUserDetailCopyWithImpl<$Res>
    implements _$AdminUserDetailCopyWith<$Res> {
  __$AdminUserDetailCopyWithImpl(this._self, this._then);

  final _AdminUserDetail _self;
  final $Res Function(_AdminUserDetail) _then;

/// Create a copy of AdminUserDetail
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? user = null,Object? signInMethods = null,Object? teams = null,Object? apps = null,}) {
  return _then(_AdminUserDetail(
user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as AdminUserRow,signInMethods: null == signInMethods ? _self._signInMethods : signInMethods // ignore: cast_nullable_to_non_nullable
as List<String>,teams: null == teams ? _self._teams : teams // ignore: cast_nullable_to_non_nullable
as List<AdminUserTeam>,apps: null == apps ? _self._apps : apps // ignore: cast_nullable_to_non_nullable
as List<AdminAppSeen>,
  ));
}

/// Create a copy of AdminUserDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AdminUserRowCopyWith<$Res> get user {
  
  return $AdminUserRowCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}

/// @nodoc
mixin _$AdminReport {

 String get id; GroupId get groupId; String get groupName;/// Reported in a direct conversation (CHAT-19), not a team: no team to
/// open, remove anyone from, or suspend.
 bool get direct; ReportTargetType get targetType; String get targetId; ReportReason get reason;/// The person it's about, and a copy of what was reported.
 String get subjectId; String get subjectName; String get excerpt; String? get details; String get reporterId; String get reporterName; ReportStatus get status;/// How it was closed, and the super admin's note.
 String? get resolution; String? get note; DateTime? get createdAt;
/// Create a copy of AdminReport
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminReportCopyWith<AdminReport> get copyWith => _$AdminReportCopyWithImpl<AdminReport>(this as AdminReport, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AdminReport;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminReport&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.groupId, _this.groupId) || other.groupId == _this.groupId)&&(identical(other.groupName, _this.groupName) || other.groupName == _this.groupName)&&(identical(other.direct, _this.direct) || other.direct == _this.direct)&&(identical(other.targetType, _this.targetType) || other.targetType == _this.targetType)&&(identical(other.targetId, _this.targetId) || other.targetId == _this.targetId)&&(identical(other.reason, _this.reason) || other.reason == _this.reason)&&(identical(other.subjectId, _this.subjectId) || other.subjectId == _this.subjectId)&&(identical(other.subjectName, _this.subjectName) || other.subjectName == _this.subjectName)&&(identical(other.excerpt, _this.excerpt) || other.excerpt == _this.excerpt)&&(identical(other.details, _this.details) || other.details == _this.details)&&(identical(other.reporterId, _this.reporterId) || other.reporterId == _this.reporterId)&&(identical(other.reporterName, _this.reporterName) || other.reporterName == _this.reporterName)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.resolution, _this.resolution) || other.resolution == _this.resolution)&&(identical(other.note, _this.note) || other.note == _this.note)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as AdminReport;
  return Object.hash(runtimeType,_this.id,_this.groupId,_this.groupName,_this.direct,_this.targetType,_this.targetId,_this.reason,_this.subjectId,_this.subjectName,_this.excerpt,_this.details,_this.reporterId,_this.reporterName,_this.status,_this.resolution,_this.note,_this.createdAt);
}

@override
String toString() {
  final _this = this as AdminReport;
  return 'AdminReport(id: ${_this.id}, groupId: ${_this.groupId}, groupName: ${_this.groupName}, direct: ${_this.direct}, targetType: ${_this.targetType}, targetId: ${_this.targetId}, reason: ${_this.reason}, subjectId: ${_this.subjectId}, subjectName: ${_this.subjectName}, excerpt: ${_this.excerpt}, details: ${_this.details}, reporterId: ${_this.reporterId}, reporterName: ${_this.reporterName}, status: ${_this.status}, resolution: ${_this.resolution}, note: ${_this.note}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $AdminReportCopyWith<$Res>  {
  factory $AdminReportCopyWith(AdminReport value, $Res Function(AdminReport) _then) = _$AdminReportCopyWithImpl;
@useResult
$Res call({
 String id, GroupId groupId, String groupName, bool direct, ReportTargetType targetType, String targetId, ReportReason reason, String subjectId, String subjectName, String excerpt, String? details, String reporterId, String reporterName, ReportStatus status, String? resolution, String? note, DateTime? createdAt
});




}
/// @nodoc
class _$AdminReportCopyWithImpl<$Res>
    implements $AdminReportCopyWith<$Res> {
  _$AdminReportCopyWithImpl(this._self, this._then);

  final AdminReport _self;
  final $Res Function(AdminReport) _then;

/// Create a copy of AdminReport
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? groupId = null,Object? groupName = null,Object? direct = null,Object? targetType = null,Object? targetId = null,Object? reason = null,Object? subjectId = null,Object? subjectName = null,Object? excerpt = null,Object? details = freezed,Object? reporterId = null,Object? reporterName = null,Object? status = null,Object? resolution = freezed,Object? note = freezed,Object? createdAt = freezed,}) {
  return _then(AdminReport(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,groupName: null == groupName ? _self.groupName : groupName // ignore: cast_nullable_to_non_nullable
as String,direct: null == direct ? _self.direct : direct // ignore: cast_nullable_to_non_nullable
as bool,targetType: null == targetType ? _self.targetType : targetType // ignore: cast_nullable_to_non_nullable
as ReportTargetType,targetId: null == targetId ? _self.targetId : targetId // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as ReportReason,subjectId: null == subjectId ? _self.subjectId : subjectId // ignore: cast_nullable_to_non_nullable
as String,subjectName: null == subjectName ? _self.subjectName : subjectName // ignore: cast_nullable_to_non_nullable
as String,excerpt: null == excerpt ? _self.excerpt : excerpt // ignore: cast_nullable_to_non_nullable
as String,details: freezed == details ? _self.details : details // ignore: cast_nullable_to_non_nullable
as String?,reporterId: null == reporterId ? _self.reporterId : reporterId // ignore: cast_nullable_to_non_nullable
as String,reporterName: null == reporterName ? _self.reporterName : reporterName // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ReportStatus,resolution: freezed == resolution ? _self.resolution : resolution // ignore: cast_nullable_to_non_nullable
as String?,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminReport].
extension AdminReportPatterns on AdminReport {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminReport value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminReport() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminReport value)  $default,){
final _that = this;
switch (_that) {
case _AdminReport():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminReport value)?  $default,){
final _that = this;
switch (_that) {
case _AdminReport() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  GroupId groupId,  String groupName,  bool direct,  ReportTargetType targetType,  String targetId,  ReportReason reason,  String subjectId,  String subjectName,  String excerpt,  String? details,  String reporterId,  String reporterName,  ReportStatus status,  String? resolution,  String? note,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminReport() when $default != null:
return $default(_that.id,_that.groupId,_that.groupName,_that.direct,_that.targetType,_that.targetId,_that.reason,_that.subjectId,_that.subjectName,_that.excerpt,_that.details,_that.reporterId,_that.reporterName,_that.status,_that.resolution,_that.note,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  GroupId groupId,  String groupName,  bool direct,  ReportTargetType targetType,  String targetId,  ReportReason reason,  String subjectId,  String subjectName,  String excerpt,  String? details,  String reporterId,  String reporterName,  ReportStatus status,  String? resolution,  String? note,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _AdminReport():
return $default(_that.id,_that.groupId,_that.groupName,_that.direct,_that.targetType,_that.targetId,_that.reason,_that.subjectId,_that.subjectName,_that.excerpt,_that.details,_that.reporterId,_that.reporterName,_that.status,_that.resolution,_that.note,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  GroupId groupId,  String groupName,  bool direct,  ReportTargetType targetType,  String targetId,  ReportReason reason,  String subjectId,  String subjectName,  String excerpt,  String? details,  String reporterId,  String reporterName,  ReportStatus status,  String? resolution,  String? note,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _AdminReport() when $default != null:
return $default(_that.id,_that.groupId,_that.groupName,_that.direct,_that.targetType,_that.targetId,_that.reason,_that.subjectId,_that.subjectName,_that.excerpt,_that.details,_that.reporterId,_that.reporterName,_that.status,_that.resolution,_that.note,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _AdminReport implements AdminReport {
  const _AdminReport({required this.id, required this.groupId, this.groupName = '', this.direct = false, this.targetType = ReportTargetType.message, this.targetId = '', this.reason = ReportReason.other, this.subjectId = '', this.subjectName = '', this.excerpt = '', this.details, this.reporterId = '', this.reporterName = '', this.status = ReportStatus.open, this.resolution, this.note, this.createdAt});
  

@override final  String id;
@override final  GroupId groupId;
@override@JsonKey() final  String groupName;
/// Reported in a direct conversation (CHAT-19), not a team: no team to
/// open, remove anyone from, or suspend.
@override@JsonKey() final  bool direct;
@override@JsonKey() final  ReportTargetType targetType;
@override@JsonKey() final  String targetId;
@override@JsonKey() final  ReportReason reason;
/// The person it's about, and a copy of what was reported.
@override@JsonKey() final  String subjectId;
@override@JsonKey() final  String subjectName;
@override@JsonKey() final  String excerpt;
@override final  String? details;
@override@JsonKey() final  String reporterId;
@override@JsonKey() final  String reporterName;
@override@JsonKey() final  ReportStatus status;
/// How it was closed, and the super admin's note.
@override final  String? resolution;
@override final  String? note;
@override final  DateTime? createdAt;

/// Create a copy of AdminReport
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminReportCopyWith<_AdminReport> get copyWith => __$AdminReportCopyWithImpl<_AdminReport>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminReport&&(identical(other.id, id) || other.id == id)&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.groupName, groupName) || other.groupName == groupName)&&(identical(other.direct, direct) || other.direct == direct)&&(identical(other.targetType, targetType) || other.targetType == targetType)&&(identical(other.targetId, targetId) || other.targetId == targetId)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.subjectId, subjectId) || other.subjectId == subjectId)&&(identical(other.subjectName, subjectName) || other.subjectName == subjectName)&&(identical(other.excerpt, excerpt) || other.excerpt == excerpt)&&(identical(other.details, details) || other.details == details)&&(identical(other.reporterId, reporterId) || other.reporterId == reporterId)&&(identical(other.reporterName, reporterName) || other.reporterName == reporterName)&&(identical(other.status, status) || other.status == status)&&(identical(other.resolution, resolution) || other.resolution == resolution)&&(identical(other.note, note) || other.note == note)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,groupId,groupName,direct,targetType,targetId,reason,subjectId,subjectName,excerpt,details,reporterId,reporterName,status,resolution,note,createdAt);
}

@override
String toString() {
    return 'AdminReport(id: $id, groupId: $groupId, groupName: $groupName, direct: $direct, targetType: $targetType, targetId: $targetId, reason: $reason, subjectId: $subjectId, subjectName: $subjectName, excerpt: $excerpt, details: $details, reporterId: $reporterId, reporterName: $reporterName, status: $status, resolution: $resolution, note: $note, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$AdminReportCopyWith<$Res> implements $AdminReportCopyWith<$Res> {
  factory _$AdminReportCopyWith(_AdminReport value, $Res Function(_AdminReport) _then) = __$AdminReportCopyWithImpl;
@override @useResult
$Res call({
 String id, GroupId groupId, String groupName, bool direct, ReportTargetType targetType, String targetId, ReportReason reason, String subjectId, String subjectName, String excerpt, String? details, String reporterId, String reporterName, ReportStatus status, String? resolution, String? note, DateTime? createdAt
});




}
/// @nodoc
class __$AdminReportCopyWithImpl<$Res>
    implements _$AdminReportCopyWith<$Res> {
  __$AdminReportCopyWithImpl(this._self, this._then);

  final _AdminReport _self;
  final $Res Function(_AdminReport) _then;

/// Create a copy of AdminReport
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? groupId = null,Object? groupName = null,Object? direct = null,Object? targetType = null,Object? targetId = null,Object? reason = null,Object? subjectId = null,Object? subjectName = null,Object? excerpt = null,Object? details = freezed,Object? reporterId = null,Object? reporterName = null,Object? status = null,Object? resolution = freezed,Object? note = freezed,Object? createdAt = freezed,}) {
  return _then(_AdminReport(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,groupName: null == groupName ? _self.groupName : groupName // ignore: cast_nullable_to_non_nullable
as String,direct: null == direct ? _self.direct : direct // ignore: cast_nullable_to_non_nullable
as bool,targetType: null == targetType ? _self.targetType : targetType // ignore: cast_nullable_to_non_nullable
as ReportTargetType,targetId: null == targetId ? _self.targetId : targetId // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as ReportReason,subjectId: null == subjectId ? _self.subjectId : subjectId // ignore: cast_nullable_to_non_nullable
as String,subjectName: null == subjectName ? _self.subjectName : subjectName // ignore: cast_nullable_to_non_nullable
as String,excerpt: null == excerpt ? _self.excerpt : excerpt // ignore: cast_nullable_to_non_nullable
as String,details: freezed == details ? _self.details : details // ignore: cast_nullable_to_non_nullable
as String?,reporterId: null == reporterId ? _self.reporterId : reporterId // ignore: cast_nullable_to_non_nullable
as String,reporterName: null == reporterName ? _self.reporterName : reporterName // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ReportStatus,resolution: freezed == resolution ? _self.resolution : resolution // ignore: cast_nullable_to_non_nullable
as String?,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$AuditEntry {

 String get id; String get actorId; String get action; GroupId? get groupId; String get targetType; String get targetId; Map<String, Object?>? get before; Map<String, Object?>? get after; DateTime? get createdAt;
/// Create a copy of AuditEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AuditEntryCopyWith<AuditEntry> get copyWith => _$AuditEntryCopyWithImpl<AuditEntry>(this as AuditEntry, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AuditEntry;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuditEntry&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.actorId, _this.actorId) || other.actorId == _this.actorId)&&(identical(other.action, _this.action) || other.action == _this.action)&&(identical(other.groupId, _this.groupId) || other.groupId == _this.groupId)&&(identical(other.targetType, _this.targetType) || other.targetType == _this.targetType)&&(identical(other.targetId, _this.targetId) || other.targetId == _this.targetId)&&const DeepCollectionEquality().equals(other.before, _this.before)&&const DeepCollectionEquality().equals(other.after, _this.after)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as AuditEntry;
  return Object.hash(runtimeType,_this.id,_this.actorId,_this.action,_this.groupId,_this.targetType,_this.targetId,const DeepCollectionEquality().hash(_this.before),const DeepCollectionEquality().hash(_this.after),_this.createdAt);
}

@override
String toString() {
  final _this = this as AuditEntry;
  return 'AuditEntry(id: ${_this.id}, actorId: ${_this.actorId}, action: ${_this.action}, groupId: ${_this.groupId}, targetType: ${_this.targetType}, targetId: ${_this.targetId}, before: ${_this.before}, after: ${_this.after}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $AuditEntryCopyWith<$Res>  {
  factory $AuditEntryCopyWith(AuditEntry value, $Res Function(AuditEntry) _then) = _$AuditEntryCopyWithImpl;
@useResult
$Res call({
 String id, String actorId, String action, GroupId? groupId, String targetType, String targetId, Map<String, Object?>? before, Map<String, Object?>? after, DateTime? createdAt
});




}
/// @nodoc
class _$AuditEntryCopyWithImpl<$Res>
    implements $AuditEntryCopyWith<$Res> {
  _$AuditEntryCopyWithImpl(this._self, this._then);

  final AuditEntry _self;
  final $Res Function(AuditEntry) _then;

/// Create a copy of AuditEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? actorId = null,Object? action = null,Object? groupId = freezed,Object? targetType = null,Object? targetId = null,Object? before = freezed,Object? after = freezed,Object? createdAt = freezed,}) {
  return _then(AuditEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,actorId: null == actorId ? _self.actorId : actorId // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,groupId: freezed == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId?,targetType: null == targetType ? _self.targetType : targetType // ignore: cast_nullable_to_non_nullable
as String,targetId: null == targetId ? _self.targetId : targetId // ignore: cast_nullable_to_non_nullable
as String,before: freezed == before ? _self.before : before // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,after: freezed == after ? _self.after : after // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [AuditEntry].
extension AuditEntryPatterns on AuditEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AuditEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AuditEntry() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AuditEntry value)  $default,){
final _that = this;
switch (_that) {
case _AuditEntry():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AuditEntry value)?  $default,){
final _that = this;
switch (_that) {
case _AuditEntry() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String actorId,  String action,  GroupId? groupId,  String targetType,  String targetId,  Map<String, Object?>? before,  Map<String, Object?>? after,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AuditEntry() when $default != null:
return $default(_that.id,_that.actorId,_that.action,_that.groupId,_that.targetType,_that.targetId,_that.before,_that.after,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String actorId,  String action,  GroupId? groupId,  String targetType,  String targetId,  Map<String, Object?>? before,  Map<String, Object?>? after,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _AuditEntry():
return $default(_that.id,_that.actorId,_that.action,_that.groupId,_that.targetType,_that.targetId,_that.before,_that.after,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String actorId,  String action,  GroupId? groupId,  String targetType,  String targetId,  Map<String, Object?>? before,  Map<String, Object?>? after,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _AuditEntry() when $default != null:
return $default(_that.id,_that.actorId,_that.action,_that.groupId,_that.targetType,_that.targetId,_that.before,_that.after,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _AuditEntry implements AuditEntry {
  const _AuditEntry({required this.id, required this.actorId, required this.action, this.groupId, this.targetType = '', this.targetId = '',  Map<String, Object?>? before,  Map<String, Object?>? after, this.createdAt}): _before = before,_after = after;
  

@override final  String id;
@override final  String actorId;
@override final  String action;
@override final  GroupId? groupId;
@override@JsonKey() final  String targetType;
@override@JsonKey() final  String targetId;
 final  Map<String, Object?>? _before;
@override Map<String, Object?>? get before {
  final value = _before;
  if (value == null) return null;
  if (_before is EqualUnmodifiableMapView) return _before;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

 final  Map<String, Object?>? _after;
@override Map<String, Object?>? get after {
  final value = _after;
  if (value == null) return null;
  if (_after is EqualUnmodifiableMapView) return _after;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override final  DateTime? createdAt;

/// Create a copy of AuditEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AuditEntryCopyWith<_AuditEntry> get copyWith => __$AuditEntryCopyWithImpl<_AuditEntry>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AuditEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.actorId, actorId) || other.actorId == actorId)&&(identical(other.action, action) || other.action == action)&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.targetType, targetType) || other.targetType == targetType)&&(identical(other.targetId, targetId) || other.targetId == targetId)&&const DeepCollectionEquality().equals(other.before, _before)&&const DeepCollectionEquality().equals(other.after, _after)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,actorId,action,groupId,targetType,targetId,const DeepCollectionEquality().hash(_before),const DeepCollectionEquality().hash(_after),createdAt);
}

@override
String toString() {
    return 'AuditEntry(id: $id, actorId: $actorId, action: $action, groupId: $groupId, targetType: $targetType, targetId: $targetId, before: $before, after: $after, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$AuditEntryCopyWith<$Res> implements $AuditEntryCopyWith<$Res> {
  factory _$AuditEntryCopyWith(_AuditEntry value, $Res Function(_AuditEntry) _then) = __$AuditEntryCopyWithImpl;
@override @useResult
$Res call({
 String id, String actorId, String action, GroupId? groupId, String targetType, String targetId, Map<String, Object?>? before, Map<String, Object?>? after, DateTime? createdAt
});




}
/// @nodoc
class __$AuditEntryCopyWithImpl<$Res>
    implements _$AuditEntryCopyWith<$Res> {
  __$AuditEntryCopyWithImpl(this._self, this._then);

  final _AuditEntry _self;
  final $Res Function(_AuditEntry) _then;

/// Create a copy of AuditEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? actorId = null,Object? action = null,Object? groupId = freezed,Object? targetType = null,Object? targetId = null,Object? before = freezed,Object? after = freezed,Object? createdAt = freezed,}) {
  return _then(_AuditEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,actorId: null == actorId ? _self.actorId : actorId // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,groupId: freezed == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId?,targetType: null == targetType ? _self.targetType : targetType // ignore: cast_nullable_to_non_nullable
as String,targetId: null == targetId ? _self.targetId : targetId // ignore: cast_nullable_to_non_nullable
as String,before: freezed == before ? _self._before : before // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,after: freezed == after ? _self._after : after // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$EmailFailure {

 String get id; EmailFailureKind get kind;/// The address it was to.
 String get to;/// The person it was to, when they have an account.
 UserId? get uid; String? get name; GroupId? get groupId; String? get teamName;/// Who caused it: the admin who added someone, whoever sent an invite.
 UserId? get byUid; String? get byName;/// The error in plain words: "The day's email limit was reached."
 String get plain;/// The provider's HTTP status or Firebase's code, '' when there's none.
 String get code;/// The raw error message, cut to 300 characters.
 String get message; DateTime? get createdAt;
/// Create a copy of EmailFailure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EmailFailureCopyWith<EmailFailure> get copyWith => _$EmailFailureCopyWithImpl<EmailFailure>(this as EmailFailure, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as EmailFailure;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EmailFailure&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.to, _this.to) || other.to == _this.to)&&(identical(other.uid, _this.uid) || other.uid == _this.uid)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.groupId, _this.groupId) || other.groupId == _this.groupId)&&(identical(other.teamName, _this.teamName) || other.teamName == _this.teamName)&&(identical(other.byUid, _this.byUid) || other.byUid == _this.byUid)&&(identical(other.byName, _this.byName) || other.byName == _this.byName)&&(identical(other.plain, _this.plain) || other.plain == _this.plain)&&(identical(other.code, _this.code) || other.code == _this.code)&&(identical(other.message, _this.message) || other.message == _this.message)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as EmailFailure;
  return Object.hash(runtimeType,_this.id,_this.kind,_this.to,_this.uid,_this.name,_this.groupId,_this.teamName,_this.byUid,_this.byName,_this.plain,_this.code,_this.message,_this.createdAt);
}

@override
String toString() {
  final _this = this as EmailFailure;
  return 'EmailFailure(id: ${_this.id}, kind: ${_this.kind}, to: ${_this.to}, uid: ${_this.uid}, name: ${_this.name}, groupId: ${_this.groupId}, teamName: ${_this.teamName}, byUid: ${_this.byUid}, byName: ${_this.byName}, plain: ${_this.plain}, code: ${_this.code}, message: ${_this.message}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $EmailFailureCopyWith<$Res>  {
  factory $EmailFailureCopyWith(EmailFailure value, $Res Function(EmailFailure) _then) = _$EmailFailureCopyWithImpl;
@useResult
$Res call({
 String id, EmailFailureKind kind, String to, UserId? uid, String? name, GroupId? groupId, String? teamName, UserId? byUid, String? byName, String plain, String code, String message, DateTime? createdAt
});




}
/// @nodoc
class _$EmailFailureCopyWithImpl<$Res>
    implements $EmailFailureCopyWith<$Res> {
  _$EmailFailureCopyWithImpl(this._self, this._then);

  final EmailFailure _self;
  final $Res Function(EmailFailure) _then;

/// Create a copy of EmailFailure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? kind = null,Object? to = null,Object? uid = freezed,Object? name = freezed,Object? groupId = freezed,Object? teamName = freezed,Object? byUid = freezed,Object? byName = freezed,Object? plain = null,Object? code = null,Object? message = null,Object? createdAt = freezed,}) {
  return _then(EmailFailure(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as EmailFailureKind,to: null == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as String,uid: freezed == uid ? _self.uid : uid // ignore: cast_nullable_to_non_nullable
as UserId?,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,groupId: freezed == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId?,teamName: freezed == teamName ? _self.teamName : teamName // ignore: cast_nullable_to_non_nullable
as String?,byUid: freezed == byUid ? _self.byUid : byUid // ignore: cast_nullable_to_non_nullable
as UserId?,byName: freezed == byName ? _self.byName : byName // ignore: cast_nullable_to_non_nullable
as String?,plain: null == plain ? _self.plain : plain // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [EmailFailure].
extension EmailFailurePatterns on EmailFailure {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _EmailFailure value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _EmailFailure() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _EmailFailure value)  $default,){
final _that = this;
switch (_that) {
case _EmailFailure():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _EmailFailure value)?  $default,){
final _that = this;
switch (_that) {
case _EmailFailure() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  EmailFailureKind kind,  String to,  UserId? uid,  String? name,  GroupId? groupId,  String? teamName,  UserId? byUid,  String? byName,  String plain,  String code,  String message,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _EmailFailure() when $default != null:
return $default(_that.id,_that.kind,_that.to,_that.uid,_that.name,_that.groupId,_that.teamName,_that.byUid,_that.byName,_that.plain,_that.code,_that.message,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  EmailFailureKind kind,  String to,  UserId? uid,  String? name,  GroupId? groupId,  String? teamName,  UserId? byUid,  String? byName,  String plain,  String code,  String message,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _EmailFailure():
return $default(_that.id,_that.kind,_that.to,_that.uid,_that.name,_that.groupId,_that.teamName,_that.byUid,_that.byName,_that.plain,_that.code,_that.message,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  EmailFailureKind kind,  String to,  UserId? uid,  String? name,  GroupId? groupId,  String? teamName,  UserId? byUid,  String? byName,  String plain,  String code,  String message,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _EmailFailure() when $default != null:
return $default(_that.id,_that.kind,_that.to,_that.uid,_that.name,_that.groupId,_that.teamName,_that.byUid,_that.byName,_that.plain,_that.code,_that.message,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _EmailFailure implements EmailFailure {
  const _EmailFailure({required this.id, required this.kind, required this.to, this.uid, this.name, this.groupId, this.teamName, this.byUid, this.byName, this.plain = '', this.code = '', this.message = '', this.createdAt});
  

@override final  String id;
@override final  EmailFailureKind kind;
/// The address it was to.
@override final  String to;
/// The person it was to, when they have an account.
@override final  UserId? uid;
@override final  String? name;
@override final  GroupId? groupId;
@override final  String? teamName;
/// Who caused it: the admin who added someone, whoever sent an invite.
@override final  UserId? byUid;
@override final  String? byName;
/// The error in plain words: "The day's email limit was reached."
@override@JsonKey() final  String plain;
/// The provider's HTTP status or Firebase's code, '' when there's none.
@override@JsonKey() final  String code;
/// The raw error message, cut to 300 characters.
@override@JsonKey() final  String message;
@override final  DateTime? createdAt;

/// Create a copy of EmailFailure
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EmailFailureCopyWith<_EmailFailure> get copyWith => __$EmailFailureCopyWithImpl<_EmailFailure>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _EmailFailure&&(identical(other.id, id) || other.id == id)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.to, to) || other.to == to)&&(identical(other.uid, uid) || other.uid == uid)&&(identical(other.name, name) || other.name == name)&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.teamName, teamName) || other.teamName == teamName)&&(identical(other.byUid, byUid) || other.byUid == byUid)&&(identical(other.byName, byName) || other.byName == byName)&&(identical(other.plain, plain) || other.plain == plain)&&(identical(other.code, code) || other.code == code)&&(identical(other.message, message) || other.message == message)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,kind,to,uid,name,groupId,teamName,byUid,byName,plain,code,message,createdAt);
}

@override
String toString() {
    return 'EmailFailure(id: $id, kind: $kind, to: $to, uid: $uid, name: $name, groupId: $groupId, teamName: $teamName, byUid: $byUid, byName: $byName, plain: $plain, code: $code, message: $message, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$EmailFailureCopyWith<$Res> implements $EmailFailureCopyWith<$Res> {
  factory _$EmailFailureCopyWith(_EmailFailure value, $Res Function(_EmailFailure) _then) = __$EmailFailureCopyWithImpl;
@override @useResult
$Res call({
 String id, EmailFailureKind kind, String to, UserId? uid, String? name, GroupId? groupId, String? teamName, UserId? byUid, String? byName, String plain, String code, String message, DateTime? createdAt
});




}
/// @nodoc
class __$EmailFailureCopyWithImpl<$Res>
    implements _$EmailFailureCopyWith<$Res> {
  __$EmailFailureCopyWithImpl(this._self, this._then);

  final _EmailFailure _self;
  final $Res Function(_EmailFailure) _then;

/// Create a copy of EmailFailure
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? kind = null,Object? to = null,Object? uid = freezed,Object? name = freezed,Object? groupId = freezed,Object? teamName = freezed,Object? byUid = freezed,Object? byName = freezed,Object? plain = null,Object? code = null,Object? message = null,Object? createdAt = freezed,}) {
  return _then(_EmailFailure(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as EmailFailureKind,to: null == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as String,uid: freezed == uid ? _self.uid : uid // ignore: cast_nullable_to_non_nullable
as UserId?,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,groupId: freezed == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId?,teamName: freezed == teamName ? _self.teamName : teamName // ignore: cast_nullable_to_non_nullable
as String?,byUid: freezed == byUid ? _self.byUid : byUid // ignore: cast_nullable_to_non_nullable
as UserId?,byName: freezed == byName ? _self.byName : byName // ignore: cast_nullable_to_non_nullable
as String?,plain: null == plain ? _self.plain : plain // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$BlockedEmail {

 String get pattern;/// Who put it there, and when.
 UserId? get by; DateTime? get at;
/// Create a copy of BlockedEmail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BlockedEmailCopyWith<BlockedEmail> get copyWith => _$BlockedEmailCopyWithImpl<BlockedEmail>(this as BlockedEmail, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BlockedEmail;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BlockedEmail&&(identical(other.pattern, _this.pattern) || other.pattern == _this.pattern)&&(identical(other.by, _this.by) || other.by == _this.by)&&(identical(other.at, _this.at) || other.at == _this.at));
}


@override
int get hashCode {
  final _this = this as BlockedEmail;
  return Object.hash(runtimeType,_this.pattern,_this.by,_this.at);
}

@override
String toString() {
  final _this = this as BlockedEmail;
  return 'BlockedEmail(pattern: ${_this.pattern}, by: ${_this.by}, at: ${_this.at})';
}


}

/// @nodoc
abstract mixin class $BlockedEmailCopyWith<$Res>  {
  factory $BlockedEmailCopyWith(BlockedEmail value, $Res Function(BlockedEmail) _then) = _$BlockedEmailCopyWithImpl;
@useResult
$Res call({
 String pattern, UserId? by, DateTime? at
});




}
/// @nodoc
class _$BlockedEmailCopyWithImpl<$Res>
    implements $BlockedEmailCopyWith<$Res> {
  _$BlockedEmailCopyWithImpl(this._self, this._then);

  final BlockedEmail _self;
  final $Res Function(BlockedEmail) _then;

/// Create a copy of BlockedEmail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? pattern = null,Object? by = freezed,Object? at = freezed,}) {
  return _then(BlockedEmail(
pattern: null == pattern ? _self.pattern : pattern // ignore: cast_nullable_to_non_nullable
as String,by: freezed == by ? _self.by : by // ignore: cast_nullable_to_non_nullable
as UserId?,at: freezed == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [BlockedEmail].
extension BlockedEmailPatterns on BlockedEmail {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BlockedEmail value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BlockedEmail() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BlockedEmail value)  $default,){
final _that = this;
switch (_that) {
case _BlockedEmail():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BlockedEmail value)?  $default,){
final _that = this;
switch (_that) {
case _BlockedEmail() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String pattern,  UserId? by,  DateTime? at)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BlockedEmail() when $default != null:
return $default(_that.pattern,_that.by,_that.at);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String pattern,  UserId? by,  DateTime? at)  $default,) {final _that = this;
switch (_that) {
case _BlockedEmail():
return $default(_that.pattern,_that.by,_that.at);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String pattern,  UserId? by,  DateTime? at)?  $default,) {final _that = this;
switch (_that) {
case _BlockedEmail() when $default != null:
return $default(_that.pattern,_that.by,_that.at);case _:
  return null;

}
}

}

/// @nodoc


class _BlockedEmail extends BlockedEmail {
  const _BlockedEmail({required this.pattern, this.by, this.at}): super._();
  

@override final  String pattern;
/// Who put it there, and when.
@override final  UserId? by;
@override final  DateTime? at;

/// Create a copy of BlockedEmail
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BlockedEmailCopyWith<_BlockedEmail> get copyWith => __$BlockedEmailCopyWithImpl<_BlockedEmail>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BlockedEmail&&(identical(other.pattern, pattern) || other.pattern == pattern)&&(identical(other.by, by) || other.by == by)&&(identical(other.at, at) || other.at == at));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pattern,by,at);
}

@override
String toString() {
    return 'BlockedEmail(pattern: $pattern, by: $by, at: $at)';
}


}

/// @nodoc
abstract mixin class _$BlockedEmailCopyWith<$Res> implements $BlockedEmailCopyWith<$Res> {
  factory _$BlockedEmailCopyWith(_BlockedEmail value, $Res Function(_BlockedEmail) _then) = __$BlockedEmailCopyWithImpl;
@override @useResult
$Res call({
 String pattern, UserId? by, DateTime? at
});




}
/// @nodoc
class __$BlockedEmailCopyWithImpl<$Res>
    implements _$BlockedEmailCopyWith<$Res> {
  __$BlockedEmailCopyWithImpl(this._self, this._then);

  final _BlockedEmail _self;
  final $Res Function(_BlockedEmail) _then;

/// Create a copy of BlockedEmail
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? pattern = null,Object? by = freezed,Object? at = freezed,}) {
  return _then(_BlockedEmail(
pattern: null == pattern ? _self.pattern : pattern // ignore: cast_nullable_to_non_nullable
as String,by: freezed == by ? _self.by : by // ignore: cast_nullable_to_non_nullable
as UserId?,at: freezed == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$BlockedEmails {

 List<BlockedEmail> get entries; List<BlockedEmail> get always;
/// Create a copy of BlockedEmails
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BlockedEmailsCopyWith<BlockedEmails> get copyWith => _$BlockedEmailsCopyWithImpl<BlockedEmails>(this as BlockedEmails, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BlockedEmails;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BlockedEmails&&const DeepCollectionEquality().equals(other.entries, _this.entries)&&const DeepCollectionEquality().equals(other.always, _this.always));
}


@override
int get hashCode {
  final _this = this as BlockedEmails;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.entries),const DeepCollectionEquality().hash(_this.always));
}

@override
String toString() {
  final _this = this as BlockedEmails;
  return 'BlockedEmails(entries: ${_this.entries}, always: ${_this.always})';
}


}

/// @nodoc
abstract mixin class $BlockedEmailsCopyWith<$Res>  {
  factory $BlockedEmailsCopyWith(BlockedEmails value, $Res Function(BlockedEmails) _then) = _$BlockedEmailsCopyWithImpl;
@useResult
$Res call({
 List<BlockedEmail> entries, List<BlockedEmail> always
});




}
/// @nodoc
class _$BlockedEmailsCopyWithImpl<$Res>
    implements $BlockedEmailsCopyWith<$Res> {
  _$BlockedEmailsCopyWithImpl(this._self, this._then);

  final BlockedEmails _self;
  final $Res Function(BlockedEmails) _then;

/// Create a copy of BlockedEmails
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? entries = null,Object? always = null,}) {
  return _then(BlockedEmails(
entries: null == entries ? _self.entries : entries // ignore: cast_nullable_to_non_nullable
as List<BlockedEmail>,always: null == always ? _self.always : always // ignore: cast_nullable_to_non_nullable
as List<BlockedEmail>,
  ));
}

}


/// Adds pattern-matching-related methods to [BlockedEmails].
extension BlockedEmailsPatterns on BlockedEmails {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BlockedEmails value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BlockedEmails() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BlockedEmails value)  $default,){
final _that = this;
switch (_that) {
case _BlockedEmails():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BlockedEmails value)?  $default,){
final _that = this;
switch (_that) {
case _BlockedEmails() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<BlockedEmail> entries,  List<BlockedEmail> always)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BlockedEmails() when $default != null:
return $default(_that.entries,_that.always);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<BlockedEmail> entries,  List<BlockedEmail> always)  $default,) {final _that = this;
switch (_that) {
case _BlockedEmails():
return $default(_that.entries,_that.always);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<BlockedEmail> entries,  List<BlockedEmail> always)?  $default,) {final _that = this;
switch (_that) {
case _BlockedEmails() when $default != null:
return $default(_that.entries,_that.always);case _:
  return null;

}
}

}

/// @nodoc


class _BlockedEmails implements BlockedEmails {
  const _BlockedEmails({ List<BlockedEmail> entries = const <BlockedEmail>[],  List<BlockedEmail> always = const <BlockedEmail>[]}): _entries = entries,_always = always;
  

 final  List<BlockedEmail> _entries;
@override@JsonKey() List<BlockedEmail> get entries {
  if (_entries is EqualUnmodifiableListView) return _entries;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_entries);
}

 final  List<BlockedEmail> _always;
@override@JsonKey() List<BlockedEmail> get always {
  if (_always is EqualUnmodifiableListView) return _always;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_always);
}


/// Create a copy of BlockedEmails
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BlockedEmailsCopyWith<_BlockedEmails> get copyWith => __$BlockedEmailsCopyWithImpl<_BlockedEmails>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BlockedEmails&&const DeepCollectionEquality().equals(other.entries, _entries)&&const DeepCollectionEquality().equals(other.always, _always));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_entries),const DeepCollectionEquality().hash(_always));
}

@override
String toString() {
    return 'BlockedEmails(entries: $entries, always: $always)';
}


}

/// @nodoc
abstract mixin class _$BlockedEmailsCopyWith<$Res> implements $BlockedEmailsCopyWith<$Res> {
  factory _$BlockedEmailsCopyWith(_BlockedEmails value, $Res Function(_BlockedEmails) _then) = __$BlockedEmailsCopyWithImpl;
@override @useResult
$Res call({
 List<BlockedEmail> entries, List<BlockedEmail> always
});




}
/// @nodoc
class __$BlockedEmailsCopyWithImpl<$Res>
    implements _$BlockedEmailsCopyWith<$Res> {
  __$BlockedEmailsCopyWithImpl(this._self, this._then);

  final _BlockedEmails _self;
  final $Res Function(_BlockedEmails) _then;

/// Create a copy of BlockedEmails
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? entries = null,Object? always = null,}) {
  return _then(_BlockedEmails(
entries: null == entries ? _self._entries : entries // ignore: cast_nullable_to_non_nullable
as List<BlockedEmail>,always: null == always ? _self._always : always // ignore: cast_nullable_to_non_nullable
as List<BlockedEmail>,
  ));
}


}

/// @nodoc
mixin _$AuditFilter {

 String? get actorId; String? get action; GroupId? get groupId;/// From the instant [from] up to [until]: the start of the first day
/// picked and the start of the day after the last, in the viewer's
/// zone (SET-7).
 DateTime? get from; DateTime? get until; AuditSort get sort; bool get ascending;
/// Create a copy of AuditFilter
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AuditFilterCopyWith<AuditFilter> get copyWith => _$AuditFilterCopyWithImpl<AuditFilter>(this as AuditFilter, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AuditFilter;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuditFilter&&(identical(other.actorId, _this.actorId) || other.actorId == _this.actorId)&&(identical(other.action, _this.action) || other.action == _this.action)&&(identical(other.groupId, _this.groupId) || other.groupId == _this.groupId)&&(identical(other.from, _this.from) || other.from == _this.from)&&(identical(other.until, _this.until) || other.until == _this.until)&&(identical(other.sort, _this.sort) || other.sort == _this.sort)&&(identical(other.ascending, _this.ascending) || other.ascending == _this.ascending));
}


@override
int get hashCode {
  final _this = this as AuditFilter;
  return Object.hash(runtimeType,_this.actorId,_this.action,_this.groupId,_this.from,_this.until,_this.sort,_this.ascending);
}

@override
String toString() {
  final _this = this as AuditFilter;
  return 'AuditFilter(actorId: ${_this.actorId}, action: ${_this.action}, groupId: ${_this.groupId}, from: ${_this.from}, until: ${_this.until}, sort: ${_this.sort}, ascending: ${_this.ascending})';
}


}

/// @nodoc
abstract mixin class $AuditFilterCopyWith<$Res>  {
  factory $AuditFilterCopyWith(AuditFilter value, $Res Function(AuditFilter) _then) = _$AuditFilterCopyWithImpl;
@useResult
$Res call({
 String? actorId, String? action, GroupId? groupId, DateTime? from, DateTime? until, AuditSort sort, bool ascending
});




}
/// @nodoc
class _$AuditFilterCopyWithImpl<$Res>
    implements $AuditFilterCopyWith<$Res> {
  _$AuditFilterCopyWithImpl(this._self, this._then);

  final AuditFilter _self;
  final $Res Function(AuditFilter) _then;

/// Create a copy of AuditFilter
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? actorId = freezed,Object? action = freezed,Object? groupId = freezed,Object? from = freezed,Object? until = freezed,Object? sort = null,Object? ascending = null,}) {
  return _then(AuditFilter(
actorId: freezed == actorId ? _self.actorId : actorId // ignore: cast_nullable_to_non_nullable
as String?,action: freezed == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String?,groupId: freezed == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId?,from: freezed == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as DateTime?,until: freezed == until ? _self.until : until // ignore: cast_nullable_to_non_nullable
as DateTime?,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as AuditSort,ascending: null == ascending ? _self.ascending : ascending // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [AuditFilter].
extension AuditFilterPatterns on AuditFilter {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AuditFilter value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AuditFilter() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AuditFilter value)  $default,){
final _that = this;
switch (_that) {
case _AuditFilter():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AuditFilter value)?  $default,){
final _that = this;
switch (_that) {
case _AuditFilter() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? actorId,  String? action,  GroupId? groupId,  DateTime? from,  DateTime? until,  AuditSort sort,  bool ascending)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AuditFilter() when $default != null:
return $default(_that.actorId,_that.action,_that.groupId,_that.from,_that.until,_that.sort,_that.ascending);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? actorId,  String? action,  GroupId? groupId,  DateTime? from,  DateTime? until,  AuditSort sort,  bool ascending)  $default,) {final _that = this;
switch (_that) {
case _AuditFilter():
return $default(_that.actorId,_that.action,_that.groupId,_that.from,_that.until,_that.sort,_that.ascending);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? actorId,  String? action,  GroupId? groupId,  DateTime? from,  DateTime? until,  AuditSort sort,  bool ascending)?  $default,) {final _that = this;
switch (_that) {
case _AuditFilter() when $default != null:
return $default(_that.actorId,_that.action,_that.groupId,_that.from,_that.until,_that.sort,_that.ascending);case _:
  return null;

}
}

}

/// @nodoc


class _AuditFilter extends AuditFilter {
  const _AuditFilter({this.actorId, this.action, this.groupId, this.from, this.until, this.sort = AuditSort.when, this.ascending = false}): super._();
  

@override final  String? actorId;
@override final  String? action;
@override final  GroupId? groupId;
/// From the instant [from] up to [until]: the start of the first day
/// picked and the start of the day after the last, in the viewer's
/// zone (SET-7).
@override final  DateTime? from;
@override final  DateTime? until;
@override@JsonKey() final  AuditSort sort;
@override@JsonKey() final  bool ascending;

/// Create a copy of AuditFilter
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AuditFilterCopyWith<_AuditFilter> get copyWith => __$AuditFilterCopyWithImpl<_AuditFilter>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AuditFilter&&(identical(other.actorId, actorId) || other.actorId == actorId)&&(identical(other.action, action) || other.action == action)&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.from, from) || other.from == from)&&(identical(other.until, until) || other.until == until)&&(identical(other.sort, sort) || other.sort == sort)&&(identical(other.ascending, ascending) || other.ascending == ascending));
}


@override
int get hashCode {
    return Object.hash(runtimeType,actorId,action,groupId,from,until,sort,ascending);
}

@override
String toString() {
    return 'AuditFilter(actorId: $actorId, action: $action, groupId: $groupId, from: $from, until: $until, sort: $sort, ascending: $ascending)';
}


}

/// @nodoc
abstract mixin class _$AuditFilterCopyWith<$Res> implements $AuditFilterCopyWith<$Res> {
  factory _$AuditFilterCopyWith(_AuditFilter value, $Res Function(_AuditFilter) _then) = __$AuditFilterCopyWithImpl;
@override @useResult
$Res call({
 String? actorId, String? action, GroupId? groupId, DateTime? from, DateTime? until, AuditSort sort, bool ascending
});




}
/// @nodoc
class __$AuditFilterCopyWithImpl<$Res>
    implements _$AuditFilterCopyWith<$Res> {
  __$AuditFilterCopyWithImpl(this._self, this._then);

  final _AuditFilter _self;
  final $Res Function(_AuditFilter) _then;

/// Create a copy of AuditFilter
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? actorId = freezed,Object? action = freezed,Object? groupId = freezed,Object? from = freezed,Object? until = freezed,Object? sort = null,Object? ascending = null,}) {
  return _then(_AuditFilter(
actorId: freezed == actorId ? _self.actorId : actorId // ignore: cast_nullable_to_non_nullable
as String?,action: freezed == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String?,groupId: freezed == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId?,from: freezed == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as DateTime?,until: freezed == until ? _self.until : until // ignore: cast_nullable_to_non_nullable
as DateTime?,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as AuditSort,ascending: null == ascending ? _self.ascending : ascending // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$Announcement {

 String get text; BannerSeverity get severity; DateTime get expiresAt;
/// Create a copy of Announcement
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AnnouncementCopyWith<Announcement> get copyWith => _$AnnouncementCopyWithImpl<Announcement>(this as Announcement, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Announcement;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Announcement&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.severity, _this.severity) || other.severity == _this.severity)&&(identical(other.expiresAt, _this.expiresAt) || other.expiresAt == _this.expiresAt));
}


@override
int get hashCode {
  final _this = this as Announcement;
  return Object.hash(runtimeType,_this.text,_this.severity,_this.expiresAt);
}

@override
String toString() {
  final _this = this as Announcement;
  return 'Announcement(text: ${_this.text}, severity: ${_this.severity}, expiresAt: ${_this.expiresAt})';
}


}

/// @nodoc
abstract mixin class $AnnouncementCopyWith<$Res>  {
  factory $AnnouncementCopyWith(Announcement value, $Res Function(Announcement) _then) = _$AnnouncementCopyWithImpl;
@useResult
$Res call({
 String text, BannerSeverity severity, DateTime expiresAt
});




}
/// @nodoc
class _$AnnouncementCopyWithImpl<$Res>
    implements $AnnouncementCopyWith<$Res> {
  _$AnnouncementCopyWithImpl(this._self, this._then);

  final Announcement _self;
  final $Res Function(Announcement) _then;

/// Create a copy of Announcement
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? text = null,Object? severity = null,Object? expiresAt = null,}) {
  return _then(Announcement(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,severity: null == severity ? _self.severity : severity // ignore: cast_nullable_to_non_nullable
as BannerSeverity,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [Announcement].
extension AnnouncementPatterns on Announcement {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Announcement value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Announcement() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Announcement value)  $default,){
final _that = this;
switch (_that) {
case _Announcement():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Announcement value)?  $default,){
final _that = this;
switch (_that) {
case _Announcement() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String text,  BannerSeverity severity,  DateTime expiresAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Announcement() when $default != null:
return $default(_that.text,_that.severity,_that.expiresAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String text,  BannerSeverity severity,  DateTime expiresAt)  $default,) {final _that = this;
switch (_that) {
case _Announcement():
return $default(_that.text,_that.severity,_that.expiresAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String text,  BannerSeverity severity,  DateTime expiresAt)?  $default,) {final _that = this;
switch (_that) {
case _Announcement() when $default != null:
return $default(_that.text,_that.severity,_that.expiresAt);case _:
  return null;

}
}

}

/// @nodoc


class _Announcement extends Announcement {
  const _Announcement({required this.text, required this.severity, required this.expiresAt}): super._();
  

@override final  String text;
@override final  BannerSeverity severity;
@override final  DateTime expiresAt;

/// Create a copy of Announcement
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AnnouncementCopyWith<_Announcement> get copyWith => __$AnnouncementCopyWithImpl<_Announcement>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Announcement&&(identical(other.text, text) || other.text == text)&&(identical(other.severity, severity) || other.severity == severity)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,text,severity,expiresAt);
}

@override
String toString() {
    return 'Announcement(text: $text, severity: $severity, expiresAt: $expiresAt)';
}


}

/// @nodoc
abstract mixin class _$AnnouncementCopyWith<$Res> implements $AnnouncementCopyWith<$Res> {
  factory _$AnnouncementCopyWith(_Announcement value, $Res Function(_Announcement) _then) = __$AnnouncementCopyWithImpl;
@override @useResult
$Res call({
 String text, BannerSeverity severity, DateTime expiresAt
});




}
/// @nodoc
class __$AnnouncementCopyWithImpl<$Res>
    implements _$AnnouncementCopyWith<$Res> {
  __$AnnouncementCopyWithImpl(this._self, this._then);

  final _Announcement _self;
  final $Res Function(_Announcement) _then;

/// Create a copy of Announcement
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? text = null,Object? severity = null,Object? expiresAt = null,}) {
  return _then(_Announcement(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,severity: null == severity ? _self.severity : severity // ignore: cast_nullable_to_non_nullable
as BannerSeverity,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

/// @nodoc
mixin _$AppConfig {

 int get maxGroupsCreatedPerUserPerDay; int get defaultStorageQuotaMb; int get maxUploadMb; String get supportEmail;/// Email super admins when someone finishes signing up and when a team
/// is created or deleted (ADMIN-9).
 bool get emailAdminAlerts;/// The email plan's daily limit for this project, every email counted
/// (#47); null until set, when the server uses this project's default
/// ([defaultEmailsPerDay]).
 int? get emailsPerDay;/// The color scheme people who haven't picked one see (#142,
/// `config/app.defaultScheme`): new accounts, mostly. Null is the
/// app's own (Black, `defaultTeamScheme`). A person's own pick always
/// wins.
 TeamScheme? get defaultScheme;/// The color scheme the website is in for a visitor who hasn't picked
/// one there (#192, `config/app.websiteScheme`). Null is the pages' own
/// ([websiteOwnScheme]). A visitor's pick wins, for the day it lasts.
 TeamScheme? get websiteScheme; Announcement? get announcementBanner;/// The first theme editor's colors (#82): changes to the schemes before
/// Boot Camp Mix, and the saved themes in their slots, by scheme. Read
/// only for what an old pick of a saved theme looks like (#85).
 Map<TeamScheme, ThemeOverride> get themes;/// The theme editor's Boot Camp Mix changes (#88), by scheme: the tokens
/// a super admin changed and the header background (#91),
/// `config/app.campThemes`.
 Map<TeamScheme, CampTheme> get campThemes;/// Each Boot Camp Mix scheme's twelve custom colors in the theme editor
/// (#128), `config/app.campCustomColors`: colors to pick from, never
/// drawn.
 Map<TeamScheme, CampCustomColors> get campCustomColors;/// The dues tags' words, colors and days as super admins set them for
/// everyone (#176), `config/app.dueTags`; as the app ships until set.
/// Saved apart from the rest, by saveDueTags.
 DueTagSettings get dueTags;/// What each plan has (#205), `config/app.plans`: its features and
/// limits, as super admins set them in the Super Admin Panel's Plans;
/// each as the app ships until set. Saved apart from the rest, by
/// savePlan, one plan at a time.
 Plans get plans;/// The kill switches that are on (#206, ADMIN-20),
/// `config/app.killSwitches`: each stops what it names for everyone at
/// once, until a super admin turns it off. Platform settings' older
/// "Anyone can create teams" turned off reads as team creation on.
/// Saved apart from the rest, by setKillSwitch, one at a time.
 Map<KillSwitch, KillSwitchState> get killSwitches;
/// Create a copy of AppConfig
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppConfigCopyWith<AppConfig> get copyWith => _$AppConfigCopyWithImpl<AppConfig>(this as AppConfig, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AppConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppConfig&&(identical(other.maxGroupsCreatedPerUserPerDay, _this.maxGroupsCreatedPerUserPerDay) || other.maxGroupsCreatedPerUserPerDay == _this.maxGroupsCreatedPerUserPerDay)&&(identical(other.defaultStorageQuotaMb, _this.defaultStorageQuotaMb) || other.defaultStorageQuotaMb == _this.defaultStorageQuotaMb)&&(identical(other.maxUploadMb, _this.maxUploadMb) || other.maxUploadMb == _this.maxUploadMb)&&(identical(other.supportEmail, _this.supportEmail) || other.supportEmail == _this.supportEmail)&&(identical(other.emailAdminAlerts, _this.emailAdminAlerts) || other.emailAdminAlerts == _this.emailAdminAlerts)&&(identical(other.emailsPerDay, _this.emailsPerDay) || other.emailsPerDay == _this.emailsPerDay)&&(identical(other.defaultScheme, _this.defaultScheme) || other.defaultScheme == _this.defaultScheme)&&(identical(other.websiteScheme, _this.websiteScheme) || other.websiteScheme == _this.websiteScheme)&&(identical(other.announcementBanner, _this.announcementBanner) || other.announcementBanner == _this.announcementBanner)&&const DeepCollectionEquality().equals(other.themes, _this.themes)&&const DeepCollectionEquality().equals(other.campThemes, _this.campThemes)&&const DeepCollectionEquality().equals(other.campCustomColors, _this.campCustomColors)&&(identical(other.dueTags, _this.dueTags) || other.dueTags == _this.dueTags)&&(identical(other.plans, _this.plans) || other.plans == _this.plans)&&const DeepCollectionEquality().equals(other.killSwitches, _this.killSwitches));
}


@override
int get hashCode {
  final _this = this as AppConfig;
  return Object.hash(runtimeType,_this.maxGroupsCreatedPerUserPerDay,_this.defaultStorageQuotaMb,_this.maxUploadMb,_this.supportEmail,_this.emailAdminAlerts,_this.emailsPerDay,_this.defaultScheme,_this.websiteScheme,_this.announcementBanner,const DeepCollectionEquality().hash(_this.themes),const DeepCollectionEquality().hash(_this.campThemes),const DeepCollectionEquality().hash(_this.campCustomColors),_this.dueTags,_this.plans,const DeepCollectionEquality().hash(_this.killSwitches));
}

@override
String toString() {
  final _this = this as AppConfig;
  return 'AppConfig(maxGroupsCreatedPerUserPerDay: ${_this.maxGroupsCreatedPerUserPerDay}, defaultStorageQuotaMb: ${_this.defaultStorageQuotaMb}, maxUploadMb: ${_this.maxUploadMb}, supportEmail: ${_this.supportEmail}, emailAdminAlerts: ${_this.emailAdminAlerts}, emailsPerDay: ${_this.emailsPerDay}, defaultScheme: ${_this.defaultScheme}, websiteScheme: ${_this.websiteScheme}, announcementBanner: ${_this.announcementBanner}, themes: ${_this.themes}, campThemes: ${_this.campThemes}, campCustomColors: ${_this.campCustomColors}, dueTags: ${_this.dueTags}, plans: ${_this.plans}, killSwitches: ${_this.killSwitches})';
}


}

/// @nodoc
abstract mixin class $AppConfigCopyWith<$Res>  {
  factory $AppConfigCopyWith(AppConfig value, $Res Function(AppConfig) _then) = _$AppConfigCopyWithImpl;
@useResult
$Res call({
 int maxGroupsCreatedPerUserPerDay, int defaultStorageQuotaMb, int maxUploadMb, String supportEmail, bool emailAdminAlerts, int? emailsPerDay, TeamScheme? defaultScheme, TeamScheme? websiteScheme, Announcement? announcementBanner, Map<TeamScheme, ThemeOverride> themes, Map<TeamScheme, CampTheme> campThemes, Map<TeamScheme, CampCustomColors> campCustomColors, DueTagSettings dueTags, Plans plans, Map<KillSwitch, KillSwitchState> killSwitches
});


$AnnouncementCopyWith<$Res>? get announcementBanner;$DueTagSettingsCopyWith<$Res> get dueTags;$PlansCopyWith<$Res> get plans;

}
/// @nodoc
class _$AppConfigCopyWithImpl<$Res>
    implements $AppConfigCopyWith<$Res> {
  _$AppConfigCopyWithImpl(this._self, this._then);

  final AppConfig _self;
  final $Res Function(AppConfig) _then;

/// Create a copy of AppConfig
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? maxGroupsCreatedPerUserPerDay = null,Object? defaultStorageQuotaMb = null,Object? maxUploadMb = null,Object? supportEmail = null,Object? emailAdminAlerts = null,Object? emailsPerDay = freezed,Object? defaultScheme = freezed,Object? websiteScheme = freezed,Object? announcementBanner = freezed,Object? themes = null,Object? campThemes = null,Object? campCustomColors = null,Object? dueTags = null,Object? plans = null,Object? killSwitches = null,}) {
  return _then(AppConfig(
maxGroupsCreatedPerUserPerDay: null == maxGroupsCreatedPerUserPerDay ? _self.maxGroupsCreatedPerUserPerDay : maxGroupsCreatedPerUserPerDay // ignore: cast_nullable_to_non_nullable
as int,defaultStorageQuotaMb: null == defaultStorageQuotaMb ? _self.defaultStorageQuotaMb : defaultStorageQuotaMb // ignore: cast_nullable_to_non_nullable
as int,maxUploadMb: null == maxUploadMb ? _self.maxUploadMb : maxUploadMb // ignore: cast_nullable_to_non_nullable
as int,supportEmail: null == supportEmail ? _self.supportEmail : supportEmail // ignore: cast_nullable_to_non_nullable
as String,emailAdminAlerts: null == emailAdminAlerts ? _self.emailAdminAlerts : emailAdminAlerts // ignore: cast_nullable_to_non_nullable
as bool,emailsPerDay: freezed == emailsPerDay ? _self.emailsPerDay : emailsPerDay // ignore: cast_nullable_to_non_nullable
as int?,defaultScheme: freezed == defaultScheme ? _self.defaultScheme : defaultScheme // ignore: cast_nullable_to_non_nullable
as TeamScheme?,websiteScheme: freezed == websiteScheme ? _self.websiteScheme : websiteScheme // ignore: cast_nullable_to_non_nullable
as TeamScheme?,announcementBanner: freezed == announcementBanner ? _self.announcementBanner : announcementBanner // ignore: cast_nullable_to_non_nullable
as Announcement?,themes: null == themes ? _self.themes : themes // ignore: cast_nullable_to_non_nullable
as Map<TeamScheme, ThemeOverride>,campThemes: null == campThemes ? _self.campThemes : campThemes // ignore: cast_nullable_to_non_nullable
as Map<TeamScheme, CampTheme>,campCustomColors: null == campCustomColors ? _self.campCustomColors : campCustomColors // ignore: cast_nullable_to_non_nullable
as Map<TeamScheme, CampCustomColors>,dueTags: null == dueTags ? _self.dueTags : dueTags // ignore: cast_nullable_to_non_nullable
as DueTagSettings,plans: null == plans ? _self.plans : plans // ignore: cast_nullable_to_non_nullable
as Plans,killSwitches: null == killSwitches ? _self.killSwitches : killSwitches // ignore: cast_nullable_to_non_nullable
as Map<KillSwitch, KillSwitchState>,
  ));
}
/// Create a copy of AppConfig
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AnnouncementCopyWith<$Res>? get announcementBanner {
    if (_self.announcementBanner == null) {
    return null;
  }

  return $AnnouncementCopyWith<$Res>(_self.announcementBanner!, (value) {
    return _then(_self.copyWith(announcementBanner: value));
  });
}/// Create a copy of AppConfig
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DueTagSettingsCopyWith<$Res> get dueTags {
  
  return $DueTagSettingsCopyWith<$Res>(_self.dueTags, (value) {
    return _then(_self.copyWith(dueTags: value));
  });
}/// Create a copy of AppConfig
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PlansCopyWith<$Res> get plans {
  
  return $PlansCopyWith<$Res>(_self.plans, (value) {
    return _then(_self.copyWith(plans: value));
  });
}
}


/// Adds pattern-matching-related methods to [AppConfig].
extension AppConfigPatterns on AppConfig {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AppConfig value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AppConfig() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AppConfig value)  $default,){
final _that = this;
switch (_that) {
case _AppConfig():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AppConfig value)?  $default,){
final _that = this;
switch (_that) {
case _AppConfig() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int maxGroupsCreatedPerUserPerDay,  int defaultStorageQuotaMb,  int maxUploadMb,  String supportEmail,  bool emailAdminAlerts,  int? emailsPerDay,  TeamScheme? defaultScheme,  TeamScheme? websiteScheme,  Announcement? announcementBanner,  Map<TeamScheme, ThemeOverride> themes,  Map<TeamScheme, CampTheme> campThemes,  Map<TeamScheme, CampCustomColors> campCustomColors,  DueTagSettings dueTags,  Plans plans,  Map<KillSwitch, KillSwitchState> killSwitches)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AppConfig() when $default != null:
return $default(_that.maxGroupsCreatedPerUserPerDay,_that.defaultStorageQuotaMb,_that.maxUploadMb,_that.supportEmail,_that.emailAdminAlerts,_that.emailsPerDay,_that.defaultScheme,_that.websiteScheme,_that.announcementBanner,_that.themes,_that.campThemes,_that.campCustomColors,_that.dueTags,_that.plans,_that.killSwitches);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int maxGroupsCreatedPerUserPerDay,  int defaultStorageQuotaMb,  int maxUploadMb,  String supportEmail,  bool emailAdminAlerts,  int? emailsPerDay,  TeamScheme? defaultScheme,  TeamScheme? websiteScheme,  Announcement? announcementBanner,  Map<TeamScheme, ThemeOverride> themes,  Map<TeamScheme, CampTheme> campThemes,  Map<TeamScheme, CampCustomColors> campCustomColors,  DueTagSettings dueTags,  Plans plans,  Map<KillSwitch, KillSwitchState> killSwitches)  $default,) {final _that = this;
switch (_that) {
case _AppConfig():
return $default(_that.maxGroupsCreatedPerUserPerDay,_that.defaultStorageQuotaMb,_that.maxUploadMb,_that.supportEmail,_that.emailAdminAlerts,_that.emailsPerDay,_that.defaultScheme,_that.websiteScheme,_that.announcementBanner,_that.themes,_that.campThemes,_that.campCustomColors,_that.dueTags,_that.plans,_that.killSwitches);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int maxGroupsCreatedPerUserPerDay,  int defaultStorageQuotaMb,  int maxUploadMb,  String supportEmail,  bool emailAdminAlerts,  int? emailsPerDay,  TeamScheme? defaultScheme,  TeamScheme? websiteScheme,  Announcement? announcementBanner,  Map<TeamScheme, ThemeOverride> themes,  Map<TeamScheme, CampTheme> campThemes,  Map<TeamScheme, CampCustomColors> campCustomColors,  DueTagSettings dueTags,  Plans plans,  Map<KillSwitch, KillSwitchState> killSwitches)?  $default,) {final _that = this;
switch (_that) {
case _AppConfig() when $default != null:
return $default(_that.maxGroupsCreatedPerUserPerDay,_that.defaultStorageQuotaMb,_that.maxUploadMb,_that.supportEmail,_that.emailAdminAlerts,_that.emailsPerDay,_that.defaultScheme,_that.websiteScheme,_that.announcementBanner,_that.themes,_that.campThemes,_that.campCustomColors,_that.dueTags,_that.plans,_that.killSwitches);case _:
  return null;

}
}

}

/// @nodoc


class _AppConfig extends AppConfig {
  const _AppConfig({this.maxGroupsCreatedPerUserPerDay = Limits.groupsCreatedPerUserPerDay, this.defaultStorageQuotaMb = Limits.defaultStorageQuotaMb, this.maxUploadMb = Limits.maxUploadMb, this.supportEmail = '', this.emailAdminAlerts = true, this.emailsPerDay, this.defaultScheme, this.websiteScheme, this.announcementBanner,  Map<TeamScheme, ThemeOverride> themes = const <TeamScheme, ThemeOverride>{},  Map<TeamScheme, CampTheme> campThemes = const <TeamScheme, CampTheme>{},  Map<TeamScheme, CampCustomColors> campCustomColors = const <TeamScheme, CampCustomColors>{}, this.dueTags = const DueTagSettings(), this.plans = const Plans(),  Map<KillSwitch, KillSwitchState> killSwitches = const <KillSwitch, KillSwitchState>{}}): _themes = themes,_campThemes = campThemes,_campCustomColors = campCustomColors,_killSwitches = killSwitches,super._();
  

@override@JsonKey() final  int maxGroupsCreatedPerUserPerDay;
@override@JsonKey() final  int defaultStorageQuotaMb;
@override@JsonKey() final  int maxUploadMb;
@override@JsonKey() final  String supportEmail;
/// Email super admins when someone finishes signing up and when a team
/// is created or deleted (ADMIN-9).
@override@JsonKey() final  bool emailAdminAlerts;
/// The email plan's daily limit for this project, every email counted
/// (#47); null until set, when the server uses this project's default
/// ([defaultEmailsPerDay]).
@override final  int? emailsPerDay;
/// The color scheme people who haven't picked one see (#142,
/// `config/app.defaultScheme`): new accounts, mostly. Null is the
/// app's own (Black, `defaultTeamScheme`). A person's own pick always
/// wins.
@override final  TeamScheme? defaultScheme;
/// The color scheme the website is in for a visitor who hasn't picked
/// one there (#192, `config/app.websiteScheme`). Null is the pages' own
/// ([websiteOwnScheme]). A visitor's pick wins, for the day it lasts.
@override final  TeamScheme? websiteScheme;
@override final  Announcement? announcementBanner;
/// The first theme editor's colors (#82): changes to the schemes before
/// Boot Camp Mix, and the saved themes in their slots, by scheme. Read
/// only for what an old pick of a saved theme looks like (#85).
 final  Map<TeamScheme, ThemeOverride> _themes;
/// The first theme editor's colors (#82): changes to the schemes before
/// Boot Camp Mix, and the saved themes in their slots, by scheme. Read
/// only for what an old pick of a saved theme looks like (#85).
@override@JsonKey() Map<TeamScheme, ThemeOverride> get themes {
  if (_themes is EqualUnmodifiableMapView) return _themes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_themes);
}

/// The theme editor's Boot Camp Mix changes (#88), by scheme: the tokens
/// a super admin changed and the header background (#91),
/// `config/app.campThemes`.
 final  Map<TeamScheme, CampTheme> _campThemes;
/// The theme editor's Boot Camp Mix changes (#88), by scheme: the tokens
/// a super admin changed and the header background (#91),
/// `config/app.campThemes`.
@override@JsonKey() Map<TeamScheme, CampTheme> get campThemes {
  if (_campThemes is EqualUnmodifiableMapView) return _campThemes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_campThemes);
}

/// Each Boot Camp Mix scheme's twelve custom colors in the theme editor
/// (#128), `config/app.campCustomColors`: colors to pick from, never
/// drawn.
 final  Map<TeamScheme, CampCustomColors> _campCustomColors;
/// Each Boot Camp Mix scheme's twelve custom colors in the theme editor
/// (#128), `config/app.campCustomColors`: colors to pick from, never
/// drawn.
@override@JsonKey() Map<TeamScheme, CampCustomColors> get campCustomColors {
  if (_campCustomColors is EqualUnmodifiableMapView) return _campCustomColors;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_campCustomColors);
}

/// The dues tags' words, colors and days as super admins set them for
/// everyone (#176), `config/app.dueTags`; as the app ships until set.
/// Saved apart from the rest, by saveDueTags.
@override@JsonKey() final  DueTagSettings dueTags;
/// What each plan has (#205), `config/app.plans`: its features and
/// limits, as super admins set them in the Super Admin Panel's Plans;
/// each as the app ships until set. Saved apart from the rest, by
/// savePlan, one plan at a time.
@override@JsonKey() final  Plans plans;
/// The kill switches that are on (#206, ADMIN-20),
/// `config/app.killSwitches`: each stops what it names for everyone at
/// once, until a super admin turns it off. Platform settings' older
/// "Anyone can create teams" turned off reads as team creation on.
/// Saved apart from the rest, by setKillSwitch, one at a time.
 final  Map<KillSwitch, KillSwitchState> _killSwitches;
/// The kill switches that are on (#206, ADMIN-20),
/// `config/app.killSwitches`: each stops what it names for everyone at
/// once, until a super admin turns it off. Platform settings' older
/// "Anyone can create teams" turned off reads as team creation on.
/// Saved apart from the rest, by setKillSwitch, one at a time.
@override@JsonKey() Map<KillSwitch, KillSwitchState> get killSwitches {
  if (_killSwitches is EqualUnmodifiableMapView) return _killSwitches;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_killSwitches);
}


/// Create a copy of AppConfig
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AppConfigCopyWith<_AppConfig> get copyWith => __$AppConfigCopyWithImpl<_AppConfig>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AppConfig&&(identical(other.maxGroupsCreatedPerUserPerDay, maxGroupsCreatedPerUserPerDay) || other.maxGroupsCreatedPerUserPerDay == maxGroupsCreatedPerUserPerDay)&&(identical(other.defaultStorageQuotaMb, defaultStorageQuotaMb) || other.defaultStorageQuotaMb == defaultStorageQuotaMb)&&(identical(other.maxUploadMb, maxUploadMb) || other.maxUploadMb == maxUploadMb)&&(identical(other.supportEmail, supportEmail) || other.supportEmail == supportEmail)&&(identical(other.emailAdminAlerts, emailAdminAlerts) || other.emailAdminAlerts == emailAdminAlerts)&&(identical(other.emailsPerDay, emailsPerDay) || other.emailsPerDay == emailsPerDay)&&(identical(other.defaultScheme, defaultScheme) || other.defaultScheme == defaultScheme)&&(identical(other.websiteScheme, websiteScheme) || other.websiteScheme == websiteScheme)&&(identical(other.announcementBanner, announcementBanner) || other.announcementBanner == announcementBanner)&&const DeepCollectionEquality().equals(other.themes, _themes)&&const DeepCollectionEquality().equals(other.campThemes, _campThemes)&&const DeepCollectionEquality().equals(other.campCustomColors, _campCustomColors)&&(identical(other.dueTags, dueTags) || other.dueTags == dueTags)&&(identical(other.plans, plans) || other.plans == plans)&&const DeepCollectionEquality().equals(other.killSwitches, _killSwitches));
}


@override
int get hashCode {
    return Object.hash(runtimeType,maxGroupsCreatedPerUserPerDay,defaultStorageQuotaMb,maxUploadMb,supportEmail,emailAdminAlerts,emailsPerDay,defaultScheme,websiteScheme,announcementBanner,const DeepCollectionEquality().hash(_themes),const DeepCollectionEquality().hash(_campThemes),const DeepCollectionEquality().hash(_campCustomColors),dueTags,plans,const DeepCollectionEquality().hash(_killSwitches));
}

@override
String toString() {
    return 'AppConfig(maxGroupsCreatedPerUserPerDay: $maxGroupsCreatedPerUserPerDay, defaultStorageQuotaMb: $defaultStorageQuotaMb, maxUploadMb: $maxUploadMb, supportEmail: $supportEmail, emailAdminAlerts: $emailAdminAlerts, emailsPerDay: $emailsPerDay, defaultScheme: $defaultScheme, websiteScheme: $websiteScheme, announcementBanner: $announcementBanner, themes: $themes, campThemes: $campThemes, campCustomColors: $campCustomColors, dueTags: $dueTags, plans: $plans, killSwitches: $killSwitches)';
}


}

/// @nodoc
abstract mixin class _$AppConfigCopyWith<$Res> implements $AppConfigCopyWith<$Res> {
  factory _$AppConfigCopyWith(_AppConfig value, $Res Function(_AppConfig) _then) = __$AppConfigCopyWithImpl;
@override @useResult
$Res call({
 int maxGroupsCreatedPerUserPerDay, int defaultStorageQuotaMb, int maxUploadMb, String supportEmail, bool emailAdminAlerts, int? emailsPerDay, TeamScheme? defaultScheme, TeamScheme? websiteScheme, Announcement? announcementBanner, Map<TeamScheme, ThemeOverride> themes, Map<TeamScheme, CampTheme> campThemes, Map<TeamScheme, CampCustomColors> campCustomColors, DueTagSettings dueTags, Plans plans, Map<KillSwitch, KillSwitchState> killSwitches
});


@override $AnnouncementCopyWith<$Res>? get announcementBanner;@override $DueTagSettingsCopyWith<$Res> get dueTags;@override $PlansCopyWith<$Res> get plans;

}
/// @nodoc
class __$AppConfigCopyWithImpl<$Res>
    implements _$AppConfigCopyWith<$Res> {
  __$AppConfigCopyWithImpl(this._self, this._then);

  final _AppConfig _self;
  final $Res Function(_AppConfig) _then;

/// Create a copy of AppConfig
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? maxGroupsCreatedPerUserPerDay = null,Object? defaultStorageQuotaMb = null,Object? maxUploadMb = null,Object? supportEmail = null,Object? emailAdminAlerts = null,Object? emailsPerDay = freezed,Object? defaultScheme = freezed,Object? websiteScheme = freezed,Object? announcementBanner = freezed,Object? themes = null,Object? campThemes = null,Object? campCustomColors = null,Object? dueTags = null,Object? plans = null,Object? killSwitches = null,}) {
  return _then(_AppConfig(
maxGroupsCreatedPerUserPerDay: null == maxGroupsCreatedPerUserPerDay ? _self.maxGroupsCreatedPerUserPerDay : maxGroupsCreatedPerUserPerDay // ignore: cast_nullable_to_non_nullable
as int,defaultStorageQuotaMb: null == defaultStorageQuotaMb ? _self.defaultStorageQuotaMb : defaultStorageQuotaMb // ignore: cast_nullable_to_non_nullable
as int,maxUploadMb: null == maxUploadMb ? _self.maxUploadMb : maxUploadMb // ignore: cast_nullable_to_non_nullable
as int,supportEmail: null == supportEmail ? _self.supportEmail : supportEmail // ignore: cast_nullable_to_non_nullable
as String,emailAdminAlerts: null == emailAdminAlerts ? _self.emailAdminAlerts : emailAdminAlerts // ignore: cast_nullable_to_non_nullable
as bool,emailsPerDay: freezed == emailsPerDay ? _self.emailsPerDay : emailsPerDay // ignore: cast_nullable_to_non_nullable
as int?,defaultScheme: freezed == defaultScheme ? _self.defaultScheme : defaultScheme // ignore: cast_nullable_to_non_nullable
as TeamScheme?,websiteScheme: freezed == websiteScheme ? _self.websiteScheme : websiteScheme // ignore: cast_nullable_to_non_nullable
as TeamScheme?,announcementBanner: freezed == announcementBanner ? _self.announcementBanner : announcementBanner // ignore: cast_nullable_to_non_nullable
as Announcement?,themes: null == themes ? _self._themes : themes // ignore: cast_nullable_to_non_nullable
as Map<TeamScheme, ThemeOverride>,campThemes: null == campThemes ? _self._campThemes : campThemes // ignore: cast_nullable_to_non_nullable
as Map<TeamScheme, CampTheme>,campCustomColors: null == campCustomColors ? _self._campCustomColors : campCustomColors // ignore: cast_nullable_to_non_nullable
as Map<TeamScheme, CampCustomColors>,dueTags: null == dueTags ? _self.dueTags : dueTags // ignore: cast_nullable_to_non_nullable
as DueTagSettings,plans: null == plans ? _self.plans : plans // ignore: cast_nullable_to_non_nullable
as Plans,killSwitches: null == killSwitches ? _self._killSwitches : killSwitches // ignore: cast_nullable_to_non_nullable
as Map<KillSwitch, KillSwitchState>,
  ));
}

/// Create a copy of AppConfig
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AnnouncementCopyWith<$Res>? get announcementBanner {
    if (_self.announcementBanner == null) {
    return null;
  }

  return $AnnouncementCopyWith<$Res>(_self.announcementBanner!, (value) {
    return _then(_self.copyWith(announcementBanner: value));
  });
}/// Create a copy of AppConfig
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DueTagSettingsCopyWith<$Res> get dueTags {
  
  return $DueTagSettingsCopyWith<$Res>(_self.dueTags, (value) {
    return _then(_self.copyWith(dueTags: value));
  });
}/// Create a copy of AppConfig
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PlansCopyWith<$Res> get plans {
  
  return $PlansCopyWith<$Res>(_self.plans, (value) {
    return _then(_self.copyWith(plans: value));
  });
}
}

// dart format on
