// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'providers.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LedgerLinesState {

/// Newest first.
 List<LedgerEntry> get entries; bool get loading; bool get loadingMore;/// True once there's nothing more to load.
 bool get reachedEnd; bool get failed;
/// Create a copy of LedgerLinesState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LedgerLinesStateCopyWith<LedgerLinesState> get copyWith => _$LedgerLinesStateCopyWithImpl<LedgerLinesState>(this as LedgerLinesState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LedgerLinesState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerLinesState&&const DeepCollectionEquality().equals(other.entries, _this.entries)&&(identical(other.loading, _this.loading) || other.loading == _this.loading)&&(identical(other.loadingMore, _this.loadingMore) || other.loadingMore == _this.loadingMore)&&(identical(other.reachedEnd, _this.reachedEnd) || other.reachedEnd == _this.reachedEnd)&&(identical(other.failed, _this.failed) || other.failed == _this.failed));
}


@override
int get hashCode {
  final _this = this as LedgerLinesState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.entries),_this.loading,_this.loadingMore,_this.reachedEnd,_this.failed);
}

@override
String toString() {
  final _this = this as LedgerLinesState;
  return 'LedgerLinesState(entries: ${_this.entries}, loading: ${_this.loading}, loadingMore: ${_this.loadingMore}, reachedEnd: ${_this.reachedEnd}, failed: ${_this.failed})';
}


}

/// @nodoc
abstract mixin class $LedgerLinesStateCopyWith<$Res>  {
  factory $LedgerLinesStateCopyWith(LedgerLinesState value, $Res Function(LedgerLinesState) _then) = _$LedgerLinesStateCopyWithImpl;
@useResult
$Res call({
 List<LedgerEntry> entries, bool loading, bool loadingMore, bool reachedEnd, bool failed
});




}
/// @nodoc
class _$LedgerLinesStateCopyWithImpl<$Res>
    implements $LedgerLinesStateCopyWith<$Res> {
  _$LedgerLinesStateCopyWithImpl(this._self, this._then);

  final LedgerLinesState _self;
  final $Res Function(LedgerLinesState) _then;

/// Create a copy of LedgerLinesState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? entries = null,Object? loading = null,Object? loadingMore = null,Object? reachedEnd = null,Object? failed = null,}) {
  return _then(LedgerLinesState(
entries: null == entries ? _self.entries : entries // ignore: cast_nullable_to_non_nullable
as List<LedgerEntry>,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,loadingMore: null == loadingMore ? _self.loadingMore : loadingMore // ignore: cast_nullable_to_non_nullable
as bool,reachedEnd: null == reachedEnd ? _self.reachedEnd : reachedEnd // ignore: cast_nullable_to_non_nullable
as bool,failed: null == failed ? _self.failed : failed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [LedgerLinesState].
extension LedgerLinesStatePatterns on LedgerLinesState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LedgerLinesState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LedgerLinesState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LedgerLinesState value)  $default,){
final _that = this;
switch (_that) {
case _LedgerLinesState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LedgerLinesState value)?  $default,){
final _that = this;
switch (_that) {
case _LedgerLinesState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<LedgerEntry> entries,  bool loading,  bool loadingMore,  bool reachedEnd,  bool failed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LedgerLinesState() when $default != null:
return $default(_that.entries,_that.loading,_that.loadingMore,_that.reachedEnd,_that.failed);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<LedgerEntry> entries,  bool loading,  bool loadingMore,  bool reachedEnd,  bool failed)  $default,) {final _that = this;
switch (_that) {
case _LedgerLinesState():
return $default(_that.entries,_that.loading,_that.loadingMore,_that.reachedEnd,_that.failed);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<LedgerEntry> entries,  bool loading,  bool loadingMore,  bool reachedEnd,  bool failed)?  $default,) {final _that = this;
switch (_that) {
case _LedgerLinesState() when $default != null:
return $default(_that.entries,_that.loading,_that.loadingMore,_that.reachedEnd,_that.failed);case _:
  return null;

}
}

}

/// @nodoc


class _LedgerLinesState implements LedgerLinesState {
  const _LedgerLinesState({ List<LedgerEntry> entries = const <LedgerEntry>[], this.loading = true, this.loadingMore = false, this.reachedEnd = false, this.failed = false}): _entries = entries;
  

/// Newest first.
 final  List<LedgerEntry> _entries;
/// Newest first.
@override@JsonKey() List<LedgerEntry> get entries {
  if (_entries is EqualUnmodifiableListView) return _entries;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_entries);
}

@override@JsonKey() final  bool loading;
@override@JsonKey() final  bool loadingMore;
/// True once there's nothing more to load.
@override@JsonKey() final  bool reachedEnd;
@override@JsonKey() final  bool failed;

/// Create a copy of LedgerLinesState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LedgerLinesStateCopyWith<_LedgerLinesState> get copyWith => __$LedgerLinesStateCopyWithImpl<_LedgerLinesState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerLinesState&&const DeepCollectionEquality().equals(other.entries, _entries)&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.loadingMore, loadingMore) || other.loadingMore == loadingMore)&&(identical(other.reachedEnd, reachedEnd) || other.reachedEnd == reachedEnd)&&(identical(other.failed, failed) || other.failed == failed));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_entries),loading,loadingMore,reachedEnd,failed);
}

@override
String toString() {
    return 'LedgerLinesState(entries: $entries, loading: $loading, loadingMore: $loadingMore, reachedEnd: $reachedEnd, failed: $failed)';
}


}

/// @nodoc
abstract mixin class _$LedgerLinesStateCopyWith<$Res> implements $LedgerLinesStateCopyWith<$Res> {
  factory _$LedgerLinesStateCopyWith(_LedgerLinesState value, $Res Function(_LedgerLinesState) _then) = __$LedgerLinesStateCopyWithImpl;
@override @useResult
$Res call({
 List<LedgerEntry> entries, bool loading, bool loadingMore, bool reachedEnd, bool failed
});




}
/// @nodoc
class __$LedgerLinesStateCopyWithImpl<$Res>
    implements _$LedgerLinesStateCopyWith<$Res> {
  __$LedgerLinesStateCopyWithImpl(this._self, this._then);

  final _LedgerLinesState _self;
  final $Res Function(_LedgerLinesState) _then;

/// Create a copy of LedgerLinesState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? entries = null,Object? loading = null,Object? loadingMore = null,Object? reachedEnd = null,Object? failed = null,}) {
  return _then(_LedgerLinesState(
entries: null == entries ? _self._entries : entries // ignore: cast_nullable_to_non_nullable
as List<LedgerEntry>,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,loadingMore: null == loadingMore ? _self.loadingMore : loadingMore // ignore: cast_nullable_to_non_nullable
as bool,reachedEnd: null == reachedEnd ? _self.reachedEnd : reachedEnd // ignore: cast_nullable_to_non_nullable
as bool,failed: null == failed ? _self.failed : failed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
