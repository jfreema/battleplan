// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'due_tags.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$DueTagSettings {

/// Each tag's own words, by language ("en") and then tag, trimmed and
/// never blank: a tag with none says the app's own word in that
/// language. Kept by language so the words typed in English never
/// stand in for another language's when the app has one.
 Map<String, Map<DueTag, String>> get labels;/// Each tag's own color on the light schemes (owner, 2026-12-07: "would
/// it be a bad idea to have dark and light color schemes separate to
/// help avoid having pills disappear?", then "yes, add it"), opaque
/// `0xFFRRGGBB`: its face, which its lettering is picked to read on.
/// A tag with none is drawn as it ships (Paid in the scheme's green,
/// Waived in an outline). Light or dark goes by what the pill sits on:
/// the scheme's page, or its cards, which every scheme ships the same
/// way round.
 Map<DueTag, int> get lightColors;/// The same on the dark schemes.
 Map<DueTag, int> get darkColors;/// Due soon from this many days before the date (0 never says it),
/// through the day before.
 int get soonDays;/// Past due from this many days after the date (at least 1), until
/// it's paid or waived.
 int get pastDueDays;
/// Create a copy of DueTagSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DueTagSettingsCopyWith<DueTagSettings> get copyWith => _$DueTagSettingsCopyWithImpl<DueTagSettings>(this as DueTagSettings, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DueTagSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DueTagSettings&&const DeepCollectionEquality().equals(other.labels, _this.labels)&&const DeepCollectionEquality().equals(other.lightColors, _this.lightColors)&&const DeepCollectionEquality().equals(other.darkColors, _this.darkColors)&&(identical(other.soonDays, _this.soonDays) || other.soonDays == _this.soonDays)&&(identical(other.pastDueDays, _this.pastDueDays) || other.pastDueDays == _this.pastDueDays));
}


@override
int get hashCode {
  final _this = this as DueTagSettings;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.labels),const DeepCollectionEquality().hash(_this.lightColors),const DeepCollectionEquality().hash(_this.darkColors),_this.soonDays,_this.pastDueDays);
}

@override
String toString() {
  final _this = this as DueTagSettings;
  return 'DueTagSettings(labels: ${_this.labels}, lightColors: ${_this.lightColors}, darkColors: ${_this.darkColors}, soonDays: ${_this.soonDays}, pastDueDays: ${_this.pastDueDays})';
}


}

/// @nodoc
abstract mixin class $DueTagSettingsCopyWith<$Res>  {
  factory $DueTagSettingsCopyWith(DueTagSettings value, $Res Function(DueTagSettings) _then) = _$DueTagSettingsCopyWithImpl;
@useResult
$Res call({
 Map<String, Map<DueTag, String>> labels, Map<DueTag, int> lightColors, Map<DueTag, int> darkColors, int soonDays, int pastDueDays
});




}
/// @nodoc
class _$DueTagSettingsCopyWithImpl<$Res>
    implements $DueTagSettingsCopyWith<$Res> {
  _$DueTagSettingsCopyWithImpl(this._self, this._then);

  final DueTagSettings _self;
  final $Res Function(DueTagSettings) _then;

/// Create a copy of DueTagSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? labels = null,Object? lightColors = null,Object? darkColors = null,Object? soonDays = null,Object? pastDueDays = null,}) {
  return _then(DueTagSettings(
labels: null == labels ? _self.labels : labels // ignore: cast_nullable_to_non_nullable
as Map<String, Map<DueTag, String>>,lightColors: null == lightColors ? _self.lightColors : lightColors // ignore: cast_nullable_to_non_nullable
as Map<DueTag, int>,darkColors: null == darkColors ? _self.darkColors : darkColors // ignore: cast_nullable_to_non_nullable
as Map<DueTag, int>,soonDays: null == soonDays ? _self.soonDays : soonDays // ignore: cast_nullable_to_non_nullable
as int,pastDueDays: null == pastDueDays ? _self.pastDueDays : pastDueDays // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [DueTagSettings].
extension DueTagSettingsPatterns on DueTagSettings {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DueTagSettings value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DueTagSettings() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DueTagSettings value)  $default,){
final _that = this;
switch (_that) {
case _DueTagSettings():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DueTagSettings value)?  $default,){
final _that = this;
switch (_that) {
case _DueTagSettings() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Map<String, Map<DueTag, String>> labels,  Map<DueTag, int> lightColors,  Map<DueTag, int> darkColors,  int soonDays,  int pastDueDays)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DueTagSettings() when $default != null:
return $default(_that.labels,_that.lightColors,_that.darkColors,_that.soonDays,_that.pastDueDays);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Map<String, Map<DueTag, String>> labels,  Map<DueTag, int> lightColors,  Map<DueTag, int> darkColors,  int soonDays,  int pastDueDays)  $default,) {final _that = this;
switch (_that) {
case _DueTagSettings():
return $default(_that.labels,_that.lightColors,_that.darkColors,_that.soonDays,_that.pastDueDays);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Map<String, Map<DueTag, String>> labels,  Map<DueTag, int> lightColors,  Map<DueTag, int> darkColors,  int soonDays,  int pastDueDays)?  $default,) {final _that = this;
switch (_that) {
case _DueTagSettings() when $default != null:
return $default(_that.labels,_that.lightColors,_that.darkColors,_that.soonDays,_that.pastDueDays);case _:
  return null;

}
}

}

/// @nodoc


class _DueTagSettings extends DueTagSettings {
  const _DueTagSettings({ Map<String, Map<DueTag, String>> labels = const <String, Map<DueTag, String>>{},  Map<DueTag, int> lightColors = const <DueTag, int>{},  Map<DueTag, int> darkColors = const <DueTag, int>{}, this.soonDays = Limits.dueSoonDays, this.pastDueDays = Limits.duePastDueDays}): _labels = labels,_lightColors = lightColors,_darkColors = darkColors,super._();
  

/// Each tag's own words, by language ("en") and then tag, trimmed and
/// never blank: a tag with none says the app's own word in that
/// language. Kept by language so the words typed in English never
/// stand in for another language's when the app has one.
 final  Map<String, Map<DueTag, String>> _labels;
/// Each tag's own words, by language ("en") and then tag, trimmed and
/// never blank: a tag with none says the app's own word in that
/// language. Kept by language so the words typed in English never
/// stand in for another language's when the app has one.
@override@JsonKey() Map<String, Map<DueTag, String>> get labels {
  if (_labels is EqualUnmodifiableMapView) return _labels;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_labels);
}

/// Each tag's own color on the light schemes (owner, 2026-12-07: "would
/// it be a bad idea to have dark and light color schemes separate to
/// help avoid having pills disappear?", then "yes, add it"), opaque
/// `0xFFRRGGBB`: its face, which its lettering is picked to read on.
/// A tag with none is drawn as it ships (Paid in the scheme's green,
/// Waived in an outline). Light or dark goes by what the pill sits on:
/// the scheme's page, or its cards, which every scheme ships the same
/// way round.
 final  Map<DueTag, int> _lightColors;
/// Each tag's own color on the light schemes (owner, 2026-12-07: "would
/// it be a bad idea to have dark and light color schemes separate to
/// help avoid having pills disappear?", then "yes, add it"), opaque
/// `0xFFRRGGBB`: its face, which its lettering is picked to read on.
/// A tag with none is drawn as it ships (Paid in the scheme's green,
/// Waived in an outline). Light or dark goes by what the pill sits on:
/// the scheme's page, or its cards, which every scheme ships the same
/// way round.
@override@JsonKey() Map<DueTag, int> get lightColors {
  if (_lightColors is EqualUnmodifiableMapView) return _lightColors;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_lightColors);
}

/// The same on the dark schemes.
 final  Map<DueTag, int> _darkColors;
/// The same on the dark schemes.
@override@JsonKey() Map<DueTag, int> get darkColors {
  if (_darkColors is EqualUnmodifiableMapView) return _darkColors;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_darkColors);
}

/// Due soon from this many days before the date (0 never says it),
/// through the day before.
@override@JsonKey() final  int soonDays;
/// Past due from this many days after the date (at least 1), until
/// it's paid or waived.
@override@JsonKey() final  int pastDueDays;

/// Create a copy of DueTagSettings
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DueTagSettingsCopyWith<_DueTagSettings> get copyWith => __$DueTagSettingsCopyWithImpl<_DueTagSettings>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DueTagSettings&&const DeepCollectionEquality().equals(other.labels, _labels)&&const DeepCollectionEquality().equals(other.lightColors, _lightColors)&&const DeepCollectionEquality().equals(other.darkColors, _darkColors)&&(identical(other.soonDays, soonDays) || other.soonDays == soonDays)&&(identical(other.pastDueDays, pastDueDays) || other.pastDueDays == pastDueDays));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_labels),const DeepCollectionEquality().hash(_lightColors),const DeepCollectionEquality().hash(_darkColors),soonDays,pastDueDays);
}

@override
String toString() {
    return 'DueTagSettings(labels: $labels, lightColors: $lightColors, darkColors: $darkColors, soonDays: $soonDays, pastDueDays: $pastDueDays)';
}


}

/// @nodoc
abstract mixin class _$DueTagSettingsCopyWith<$Res> implements $DueTagSettingsCopyWith<$Res> {
  factory _$DueTagSettingsCopyWith(_DueTagSettings value, $Res Function(_DueTagSettings) _then) = __$DueTagSettingsCopyWithImpl;
@override @useResult
$Res call({
 Map<String, Map<DueTag, String>> labels, Map<DueTag, int> lightColors, Map<DueTag, int> darkColors, int soonDays, int pastDueDays
});




}
/// @nodoc
class __$DueTagSettingsCopyWithImpl<$Res>
    implements _$DueTagSettingsCopyWith<$Res> {
  __$DueTagSettingsCopyWithImpl(this._self, this._then);

  final _DueTagSettings _self;
  final $Res Function(_DueTagSettings) _then;

/// Create a copy of DueTagSettings
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? labels = null,Object? lightColors = null,Object? darkColors = null,Object? soonDays = null,Object? pastDueDays = null,}) {
  return _then(_DueTagSettings(
labels: null == labels ? _self._labels : labels // ignore: cast_nullable_to_non_nullable
as Map<String, Map<DueTag, String>>,lightColors: null == lightColors ? _self._lightColors : lightColors // ignore: cast_nullable_to_non_nullable
as Map<DueTag, int>,darkColors: null == darkColors ? _self._darkColors : darkColors // ignore: cast_nullable_to_non_nullable
as Map<DueTag, int>,soonDays: null == soonDays ? _self.soonDays : soonDays // ignore: cast_nullable_to_non_nullable
as int,pastDueDays: null == pastDueDays ? _self.pastDueDays : pastDueDays // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
