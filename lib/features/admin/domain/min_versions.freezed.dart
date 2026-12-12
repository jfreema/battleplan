// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'min_versions.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$MinVersionChoice {

 String get version; int get people;
/// Create a copy of MinVersionChoice
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MinVersionChoiceCopyWith<MinVersionChoice> get copyWith => _$MinVersionChoiceCopyWithImpl<MinVersionChoice>(this as MinVersionChoice, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MinVersionChoice;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MinVersionChoice&&(identical(other.version, _this.version) || other.version == _this.version)&&(identical(other.people, _this.people) || other.people == _this.people));
}


@override
int get hashCode {
  final _this = this as MinVersionChoice;
  return Object.hash(runtimeType,_this.version,_this.people);
}

@override
String toString() {
  final _this = this as MinVersionChoice;
  return 'MinVersionChoice(version: ${_this.version}, people: ${_this.people})';
}


}

/// @nodoc
abstract mixin class $MinVersionChoiceCopyWith<$Res>  {
  factory $MinVersionChoiceCopyWith(MinVersionChoice value, $Res Function(MinVersionChoice) _then) = _$MinVersionChoiceCopyWithImpl;
@useResult
$Res call({
 String version, int people
});




}
/// @nodoc
class _$MinVersionChoiceCopyWithImpl<$Res>
    implements $MinVersionChoiceCopyWith<$Res> {
  _$MinVersionChoiceCopyWithImpl(this._self, this._then);

  final MinVersionChoice _self;
  final $Res Function(MinVersionChoice) _then;

/// Create a copy of MinVersionChoice
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? version = null,Object? people = null,}) {
  return _then(MinVersionChoice(
version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,people: null == people ? _self.people : people // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [MinVersionChoice].
extension MinVersionChoicePatterns on MinVersionChoice {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MinVersionChoice value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MinVersionChoice() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MinVersionChoice value)  $default,){
final _that = this;
switch (_that) {
case _MinVersionChoice():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MinVersionChoice value)?  $default,){
final _that = this;
switch (_that) {
case _MinVersionChoice() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String version,  int people)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MinVersionChoice() when $default != null:
return $default(_that.version,_that.people);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String version,  int people)  $default,) {final _that = this;
switch (_that) {
case _MinVersionChoice():
return $default(_that.version,_that.people);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String version,  int people)?  $default,) {final _that = this;
switch (_that) {
case _MinVersionChoice() when $default != null:
return $default(_that.version,_that.people);case _:
  return null;

}
}

}

/// @nodoc


class _MinVersionChoice implements MinVersionChoice {
  const _MinVersionChoice({required this.version, this.people = 0});
  

@override final  String version;
@override@JsonKey() final  int people;

/// Create a copy of MinVersionChoice
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MinVersionChoiceCopyWith<_MinVersionChoice> get copyWith => __$MinVersionChoiceCopyWithImpl<_MinVersionChoice>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MinVersionChoice&&(identical(other.version, version) || other.version == version)&&(identical(other.people, people) || other.people == people));
}


@override
int get hashCode {
    return Object.hash(runtimeType,version,people);
}

@override
String toString() {
    return 'MinVersionChoice(version: $version, people: $people)';
}


}

/// @nodoc
abstract mixin class _$MinVersionChoiceCopyWith<$Res> implements $MinVersionChoiceCopyWith<$Res> {
  factory _$MinVersionChoiceCopyWith(_MinVersionChoice value, $Res Function(_MinVersionChoice) _then) = __$MinVersionChoiceCopyWithImpl;
@override @useResult
$Res call({
 String version, int people
});




}
/// @nodoc
class __$MinVersionChoiceCopyWithImpl<$Res>
    implements _$MinVersionChoiceCopyWith<$Res> {
  __$MinVersionChoiceCopyWithImpl(this._self, this._then);

  final _MinVersionChoice _self;
  final $Res Function(_MinVersionChoice) _then;

/// Create a copy of MinVersionChoice
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? version = null,Object? people = null,}) {
  return _then(_MinVersionChoice(
version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,people: null == people ? _self.people : people // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$MinVersionSettings {

 MinVersionsStatus get status;/// Each platform's minimum, [noMinimumVersion] for none.
 Map<DevicePlatform, String> get versions;/// What each may be set to, newest first: none, its minimum as it
/// stands, and the versions people opened lately.
 Map<DevicePlatform, List<MinVersionChoice>> get choices;/// How many days "lately" is.
 int get days;
/// Create a copy of MinVersionSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MinVersionSettingsCopyWith<MinVersionSettings> get copyWith => _$MinVersionSettingsCopyWithImpl<MinVersionSettings>(this as MinVersionSettings, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MinVersionSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MinVersionSettings&&(identical(other.status, _this.status) || other.status == _this.status)&&const DeepCollectionEquality().equals(other.versions, _this.versions)&&const DeepCollectionEquality().equals(other.choices, _this.choices)&&(identical(other.days, _this.days) || other.days == _this.days));
}


@override
int get hashCode {
  final _this = this as MinVersionSettings;
  return Object.hash(runtimeType,_this.status,const DeepCollectionEquality().hash(_this.versions),const DeepCollectionEquality().hash(_this.choices),_this.days);
}

@override
String toString() {
  final _this = this as MinVersionSettings;
  return 'MinVersionSettings(status: ${_this.status}, versions: ${_this.versions}, choices: ${_this.choices}, days: ${_this.days})';
}


}

/// @nodoc
abstract mixin class $MinVersionSettingsCopyWith<$Res>  {
  factory $MinVersionSettingsCopyWith(MinVersionSettings value, $Res Function(MinVersionSettings) _then) = _$MinVersionSettingsCopyWithImpl;
@useResult
$Res call({
 MinVersionsStatus status, Map<DevicePlatform, String> versions, Map<DevicePlatform, List<MinVersionChoice>> choices, int days
});




}
/// @nodoc
class _$MinVersionSettingsCopyWithImpl<$Res>
    implements $MinVersionSettingsCopyWith<$Res> {
  _$MinVersionSettingsCopyWithImpl(this._self, this._then);

  final MinVersionSettings _self;
  final $Res Function(MinVersionSettings) _then;

/// Create a copy of MinVersionSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? status = null,Object? versions = null,Object? choices = null,Object? days = null,}) {
  return _then(MinVersionSettings(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as MinVersionsStatus,versions: null == versions ? _self.versions : versions // ignore: cast_nullable_to_non_nullable
as Map<DevicePlatform, String>,choices: null == choices ? _self.choices : choices // ignore: cast_nullable_to_non_nullable
as Map<DevicePlatform, List<MinVersionChoice>>,days: null == days ? _self.days : days // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [MinVersionSettings].
extension MinVersionSettingsPatterns on MinVersionSettings {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MinVersionSettings value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MinVersionSettings() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MinVersionSettings value)  $default,){
final _that = this;
switch (_that) {
case _MinVersionSettings():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MinVersionSettings value)?  $default,){
final _that = this;
switch (_that) {
case _MinVersionSettings() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( MinVersionsStatus status,  Map<DevicePlatform, String> versions,  Map<DevicePlatform, List<MinVersionChoice>> choices,  int days)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MinVersionSettings() when $default != null:
return $default(_that.status,_that.versions,_that.choices,_that.days);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( MinVersionsStatus status,  Map<DevicePlatform, String> versions,  Map<DevicePlatform, List<MinVersionChoice>> choices,  int days)  $default,) {final _that = this;
switch (_that) {
case _MinVersionSettings():
return $default(_that.status,_that.versions,_that.choices,_that.days);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( MinVersionsStatus status,  Map<DevicePlatform, String> versions,  Map<DevicePlatform, List<MinVersionChoice>> choices,  int days)?  $default,) {final _that = this;
switch (_that) {
case _MinVersionSettings() when $default != null:
return $default(_that.status,_that.versions,_that.choices,_that.days);case _:
  return null;

}
}

}

/// @nodoc


class _MinVersionSettings extends MinVersionSettings {
  const _MinVersionSettings({this.status = MinVersionsStatus.ok,  Map<DevicePlatform, String> versions = const {},  Map<DevicePlatform, List<MinVersionChoice>> choices = const {}, this.days = 30}): _versions = versions,_choices = choices,super._();
  

@override@JsonKey() final  MinVersionsStatus status;
/// Each platform's minimum, [noMinimumVersion] for none.
 final  Map<DevicePlatform, String> _versions;
/// Each platform's minimum, [noMinimumVersion] for none.
@override@JsonKey() Map<DevicePlatform, String> get versions {
  if (_versions is EqualUnmodifiableMapView) return _versions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_versions);
}

/// What each may be set to, newest first: none, its minimum as it
/// stands, and the versions people opened lately.
 final  Map<DevicePlatform, List<MinVersionChoice>> _choices;
/// What each may be set to, newest first: none, its minimum as it
/// stands, and the versions people opened lately.
@override@JsonKey() Map<DevicePlatform, List<MinVersionChoice>> get choices {
  if (_choices is EqualUnmodifiableMapView) return _choices;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_choices);
}

/// How many days "lately" is.
@override@JsonKey() final  int days;

/// Create a copy of MinVersionSettings
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MinVersionSettingsCopyWith<_MinVersionSettings> get copyWith => __$MinVersionSettingsCopyWithImpl<_MinVersionSettings>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MinVersionSettings&&(identical(other.status, status) || other.status == status)&&const DeepCollectionEquality().equals(other.versions, _versions)&&const DeepCollectionEquality().equals(other.choices, _choices)&&(identical(other.days, days) || other.days == days));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status,const DeepCollectionEquality().hash(_versions),const DeepCollectionEquality().hash(_choices),days);
}

@override
String toString() {
    return 'MinVersionSettings(status: $status, versions: $versions, choices: $choices, days: $days)';
}


}

/// @nodoc
abstract mixin class _$MinVersionSettingsCopyWith<$Res> implements $MinVersionSettingsCopyWith<$Res> {
  factory _$MinVersionSettingsCopyWith(_MinVersionSettings value, $Res Function(_MinVersionSettings) _then) = __$MinVersionSettingsCopyWithImpl;
@override @useResult
$Res call({
 MinVersionsStatus status, Map<DevicePlatform, String> versions, Map<DevicePlatform, List<MinVersionChoice>> choices, int days
});




}
/// @nodoc
class __$MinVersionSettingsCopyWithImpl<$Res>
    implements _$MinVersionSettingsCopyWith<$Res> {
  __$MinVersionSettingsCopyWithImpl(this._self, this._then);

  final _MinVersionSettings _self;
  final $Res Function(_MinVersionSettings) _then;

/// Create a copy of MinVersionSettings
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? status = null,Object? versions = null,Object? choices = null,Object? days = null,}) {
  return _then(_MinVersionSettings(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as MinVersionsStatus,versions: null == versions ? _self._versions : versions // ignore: cast_nullable_to_non_nullable
as Map<DevicePlatform, String>,choices: null == choices ? _self._choices : choices // ignore: cast_nullable_to_non_nullable
as Map<DevicePlatform, List<MinVersionChoice>>,days: null == days ? _self.days : days // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
