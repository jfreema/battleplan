// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'plans.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PlanSettings {

/// The features its teams have: special edition color schemes (#200),
/// which a super admin may then turn on for one, and Pester mode
/// (#202), which its teams' admins may then turn on.
 Set<PlanFeature> get features;/// Each team's storage limit in MB (STORE-1), unless a super admin gave
/// it its own (STORE-6); null is the platform default (ADMIN-7).
 int? get storageMb;/// How many players a team may have, up to the platform's
/// [Limits.playersPerGroupMax].
 int get playersMax;/// How many RSVP emails a team may send a day (SCHED-14), Pester mode's
/// among them (SCHED-16).
 int get rsvpEmailsPerDay;
/// Create a copy of PlanSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PlanSettingsCopyWith<PlanSettings> get copyWith => _$PlanSettingsCopyWithImpl<PlanSettings>(this as PlanSettings, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PlanSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PlanSettings&&const DeepCollectionEquality().equals(other.features, _this.features)&&(identical(other.storageMb, _this.storageMb) || other.storageMb == _this.storageMb)&&(identical(other.playersMax, _this.playersMax) || other.playersMax == _this.playersMax)&&(identical(other.rsvpEmailsPerDay, _this.rsvpEmailsPerDay) || other.rsvpEmailsPerDay == _this.rsvpEmailsPerDay));
}


@override
int get hashCode {
  final _this = this as PlanSettings;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.features),_this.storageMb,_this.playersMax,_this.rsvpEmailsPerDay);
}

@override
String toString() {
  final _this = this as PlanSettings;
  return 'PlanSettings(features: ${_this.features}, storageMb: ${_this.storageMb}, playersMax: ${_this.playersMax}, rsvpEmailsPerDay: ${_this.rsvpEmailsPerDay})';
}


}

/// @nodoc
abstract mixin class $PlanSettingsCopyWith<$Res>  {
  factory $PlanSettingsCopyWith(PlanSettings value, $Res Function(PlanSettings) _then) = _$PlanSettingsCopyWithImpl;
@useResult
$Res call({
 Set<PlanFeature> features, int? storageMb, int playersMax, int rsvpEmailsPerDay
});




}
/// @nodoc
class _$PlanSettingsCopyWithImpl<$Res>
    implements $PlanSettingsCopyWith<$Res> {
  _$PlanSettingsCopyWithImpl(this._self, this._then);

  final PlanSettings _self;
  final $Res Function(PlanSettings) _then;

/// Create a copy of PlanSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? features = null,Object? storageMb = freezed,Object? playersMax = null,Object? rsvpEmailsPerDay = null,}) {
  return _then(PlanSettings(
features: null == features ? _self.features : features // ignore: cast_nullable_to_non_nullable
as Set<PlanFeature>,storageMb: freezed == storageMb ? _self.storageMb : storageMb // ignore: cast_nullable_to_non_nullable
as int?,playersMax: null == playersMax ? _self.playersMax : playersMax // ignore: cast_nullable_to_non_nullable
as int,rsvpEmailsPerDay: null == rsvpEmailsPerDay ? _self.rsvpEmailsPerDay : rsvpEmailsPerDay // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [PlanSettings].
extension PlanSettingsPatterns on PlanSettings {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PlanSettings value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PlanSettings() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PlanSettings value)  $default,){
final _that = this;
switch (_that) {
case _PlanSettings():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PlanSettings value)?  $default,){
final _that = this;
switch (_that) {
case _PlanSettings() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Set<PlanFeature> features,  int? storageMb,  int playersMax,  int rsvpEmailsPerDay)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PlanSettings() when $default != null:
return $default(_that.features,_that.storageMb,_that.playersMax,_that.rsvpEmailsPerDay);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Set<PlanFeature> features,  int? storageMb,  int playersMax,  int rsvpEmailsPerDay)  $default,) {final _that = this;
switch (_that) {
case _PlanSettings():
return $default(_that.features,_that.storageMb,_that.playersMax,_that.rsvpEmailsPerDay);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Set<PlanFeature> features,  int? storageMb,  int playersMax,  int rsvpEmailsPerDay)?  $default,) {final _that = this;
switch (_that) {
case _PlanSettings() when $default != null:
return $default(_that.features,_that.storageMb,_that.playersMax,_that.rsvpEmailsPerDay);case _:
  return null;

}
}

}

/// @nodoc


class _PlanSettings extends PlanSettings {
  const _PlanSettings({ Set<PlanFeature> features = const <PlanFeature>{}, this.storageMb, this.playersMax = Limits.playersPerGroupMax, this.rsvpEmailsPerDay = Limits.rsvpEmailsPerTeamPerDay}): _features = features,super._();
  

/// The features its teams have: special edition color schemes (#200),
/// which a super admin may then turn on for one, and Pester mode
/// (#202), which its teams' admins may then turn on.
 final  Set<PlanFeature> _features;
/// The features its teams have: special edition color schemes (#200),
/// which a super admin may then turn on for one, and Pester mode
/// (#202), which its teams' admins may then turn on.
@override@JsonKey() Set<PlanFeature> get features {
  if (_features is EqualUnmodifiableSetView) return _features;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_features);
}

/// Each team's storage limit in MB (STORE-1), unless a super admin gave
/// it its own (STORE-6); null is the platform default (ADMIN-7).
@override final  int? storageMb;
/// How many players a team may have, up to the platform's
/// [Limits.playersPerGroupMax].
@override@JsonKey() final  int playersMax;
/// How many RSVP emails a team may send a day (SCHED-14), Pester mode's
/// among them (SCHED-16).
@override@JsonKey() final  int rsvpEmailsPerDay;

/// Create a copy of PlanSettings
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PlanSettingsCopyWith<_PlanSettings> get copyWith => __$PlanSettingsCopyWithImpl<_PlanSettings>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PlanSettings&&const DeepCollectionEquality().equals(other.features, _features)&&(identical(other.storageMb, storageMb) || other.storageMb == storageMb)&&(identical(other.playersMax, playersMax) || other.playersMax == playersMax)&&(identical(other.rsvpEmailsPerDay, rsvpEmailsPerDay) || other.rsvpEmailsPerDay == rsvpEmailsPerDay));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_features),storageMb,playersMax,rsvpEmailsPerDay);
}

@override
String toString() {
    return 'PlanSettings(features: $features, storageMb: $storageMb, playersMax: $playersMax, rsvpEmailsPerDay: $rsvpEmailsPerDay)';
}


}

/// @nodoc
abstract mixin class _$PlanSettingsCopyWith<$Res> implements $PlanSettingsCopyWith<$Res> {
  factory _$PlanSettingsCopyWith(_PlanSettings value, $Res Function(_PlanSettings) _then) = __$PlanSettingsCopyWithImpl;
@override @useResult
$Res call({
 Set<PlanFeature> features, int? storageMb, int playersMax, int rsvpEmailsPerDay
});




}
/// @nodoc
class __$PlanSettingsCopyWithImpl<$Res>
    implements _$PlanSettingsCopyWith<$Res> {
  __$PlanSettingsCopyWithImpl(this._self, this._then);

  final _PlanSettings _self;
  final $Res Function(_PlanSettings) _then;

/// Create a copy of PlanSettings
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? features = null,Object? storageMb = freezed,Object? playersMax = null,Object? rsvpEmailsPerDay = null,}) {
  return _then(_PlanSettings(
features: null == features ? _self._features : features // ignore: cast_nullable_to_non_nullable
as Set<PlanFeature>,storageMb: freezed == storageMb ? _self.storageMb : storageMb // ignore: cast_nullable_to_non_nullable
as int?,playersMax: null == playersMax ? _self.playersMax : playersMax // ignore: cast_nullable_to_non_nullable
as int,rsvpEmailsPerDay: null == rsvpEmailsPerDay ? _self.rsvpEmailsPerDay : rsvpEmailsPerDay // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$Plans {

 Map<TeamPlan, PlanSettings> get saved;
/// Create a copy of Plans
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PlansCopyWith<Plans> get copyWith => _$PlansCopyWithImpl<Plans>(this as Plans, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Plans;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Plans&&const DeepCollectionEquality().equals(other.saved, _this.saved));
}


@override
int get hashCode {
  final _this = this as Plans;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.saved));
}

@override
String toString() {
  final _this = this as Plans;
  return 'Plans(saved: ${_this.saved})';
}


}

/// @nodoc
abstract mixin class $PlansCopyWith<$Res>  {
  factory $PlansCopyWith(Plans value, $Res Function(Plans) _then) = _$PlansCopyWithImpl;
@useResult
$Res call({
 Map<TeamPlan, PlanSettings> saved
});




}
/// @nodoc
class _$PlansCopyWithImpl<$Res>
    implements $PlansCopyWith<$Res> {
  _$PlansCopyWithImpl(this._self, this._then);

  final Plans _self;
  final $Res Function(Plans) _then;

/// Create a copy of Plans
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? saved = null,}) {
  return _then(Plans(
saved: null == saved ? _self.saved : saved // ignore: cast_nullable_to_non_nullable
as Map<TeamPlan, PlanSettings>,
  ));
}

}


/// Adds pattern-matching-related methods to [Plans].
extension PlansPatterns on Plans {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Plans value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Plans() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Plans value)  $default,){
final _that = this;
switch (_that) {
case _Plans():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Plans value)?  $default,){
final _that = this;
switch (_that) {
case _Plans() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Map<TeamPlan, PlanSettings> saved)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Plans() when $default != null:
return $default(_that.saved);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Map<TeamPlan, PlanSettings> saved)  $default,) {final _that = this;
switch (_that) {
case _Plans():
return $default(_that.saved);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Map<TeamPlan, PlanSettings> saved)?  $default,) {final _that = this;
switch (_that) {
case _Plans() when $default != null:
return $default(_that.saved);case _:
  return null;

}
}

}

/// @nodoc


class _Plans extends Plans {
  const _Plans({ Map<TeamPlan, PlanSettings> saved = const <TeamPlan, PlanSettings>{}}): _saved = saved,super._();
  

 final  Map<TeamPlan, PlanSettings> _saved;
@override@JsonKey() Map<TeamPlan, PlanSettings> get saved {
  if (_saved is EqualUnmodifiableMapView) return _saved;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_saved);
}


/// Create a copy of Plans
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PlansCopyWith<_Plans> get copyWith => __$PlansCopyWithImpl<_Plans>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Plans&&const DeepCollectionEquality().equals(other.saved, _saved));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_saved));
}

@override
String toString() {
    return 'Plans(saved: $saved)';
}


}

/// @nodoc
abstract mixin class _$PlansCopyWith<$Res> implements $PlansCopyWith<$Res> {
  factory _$PlansCopyWith(_Plans value, $Res Function(_Plans) _then) = __$PlansCopyWithImpl;
@override @useResult
$Res call({
 Map<TeamPlan, PlanSettings> saved
});




}
/// @nodoc
class __$PlansCopyWithImpl<$Res>
    implements _$PlansCopyWith<$Res> {
  __$PlansCopyWithImpl(this._self, this._then);

  final _Plans _self;
  final $Res Function(_Plans) _then;

/// Create a copy of Plans
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? saved = null,}) {
  return _then(_Plans(
saved: null == saved ? _self._saved : saved // ignore: cast_nullable_to_non_nullable
as Map<TeamPlan, PlanSettings>,
  ));
}


}

// dart format on
