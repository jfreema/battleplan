// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'chat_queue_store.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SavedText {

 String get id; String get text;/// Who wrote it, so it's only ever sent as theirs (#214). Null when
/// that isn't known: apps before 1.5.19 didn't save it.
 String? get authorId; String? get replyToId; List<String> get mentions; Map<String, String> get mentionNames; bool get mentionsEveryone; bool get announcement;
/// Create a copy of SavedText
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SavedTextCopyWith<SavedText> get copyWith => _$SavedTextCopyWithImpl<SavedText>(this as SavedText, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as SavedText;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SavedText&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.authorId, _this.authorId) || other.authorId == _this.authorId)&&(identical(other.replyToId, _this.replyToId) || other.replyToId == _this.replyToId)&&const DeepCollectionEquality().equals(other.mentions, _this.mentions)&&const DeepCollectionEquality().equals(other.mentionNames, _this.mentionNames)&&(identical(other.mentionsEveryone, _this.mentionsEveryone) || other.mentionsEveryone == _this.mentionsEveryone)&&(identical(other.announcement, _this.announcement) || other.announcement == _this.announcement));
}


@override
int get hashCode {
  final _this = this as SavedText;
  return Object.hash(runtimeType,_this.id,_this.text,_this.authorId,_this.replyToId,const DeepCollectionEquality().hash(_this.mentions),const DeepCollectionEquality().hash(_this.mentionNames),_this.mentionsEveryone,_this.announcement);
}

@override
String toString() {
  final _this = this as SavedText;
  return 'SavedText(id: ${_this.id}, text: ${_this.text}, authorId: ${_this.authorId}, replyToId: ${_this.replyToId}, mentions: ${_this.mentions}, mentionNames: ${_this.mentionNames}, mentionsEveryone: ${_this.mentionsEveryone}, announcement: ${_this.announcement})';
}


}

/// @nodoc
abstract mixin class $SavedTextCopyWith<$Res>  {
  factory $SavedTextCopyWith(SavedText value, $Res Function(SavedText) _then) = _$SavedTextCopyWithImpl;
@useResult
$Res call({
 String id, String text, String? authorId, String? replyToId, List<String> mentions, Map<String, String> mentionNames, bool mentionsEveryone, bool announcement
});




}
/// @nodoc
class _$SavedTextCopyWithImpl<$Res>
    implements $SavedTextCopyWith<$Res> {
  _$SavedTextCopyWithImpl(this._self, this._then);

  final SavedText _self;
  final $Res Function(SavedText) _then;

/// Create a copy of SavedText
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? text = null,Object? authorId = freezed,Object? replyToId = freezed,Object? mentions = null,Object? mentionNames = null,Object? mentionsEveryone = null,Object? announcement = null,}) {
  return _then(SavedText(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,authorId: freezed == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String?,replyToId: freezed == replyToId ? _self.replyToId : replyToId // ignore: cast_nullable_to_non_nullable
as String?,mentions: null == mentions ? _self.mentions : mentions // ignore: cast_nullable_to_non_nullable
as List<String>,mentionNames: null == mentionNames ? _self.mentionNames : mentionNames // ignore: cast_nullable_to_non_nullable
as Map<String, String>,mentionsEveryone: null == mentionsEveryone ? _self.mentionsEveryone : mentionsEveryone // ignore: cast_nullable_to_non_nullable
as bool,announcement: null == announcement ? _self.announcement : announcement // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [SavedText].
extension SavedTextPatterns on SavedText {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SavedText value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SavedText() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SavedText value)  $default,){
final _that = this;
switch (_that) {
case _SavedText():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SavedText value)?  $default,){
final _that = this;
switch (_that) {
case _SavedText() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String text,  String? authorId,  String? replyToId,  List<String> mentions,  Map<String, String> mentionNames,  bool mentionsEveryone,  bool announcement)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SavedText() when $default != null:
return $default(_that.id,_that.text,_that.authorId,_that.replyToId,_that.mentions,_that.mentionNames,_that.mentionsEveryone,_that.announcement);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String text,  String? authorId,  String? replyToId,  List<String> mentions,  Map<String, String> mentionNames,  bool mentionsEveryone,  bool announcement)  $default,) {final _that = this;
switch (_that) {
case _SavedText():
return $default(_that.id,_that.text,_that.authorId,_that.replyToId,_that.mentions,_that.mentionNames,_that.mentionsEveryone,_that.announcement);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String text,  String? authorId,  String? replyToId,  List<String> mentions,  Map<String, String> mentionNames,  bool mentionsEveryone,  bool announcement)?  $default,) {final _that = this;
switch (_that) {
case _SavedText() when $default != null:
return $default(_that.id,_that.text,_that.authorId,_that.replyToId,_that.mentions,_that.mentionNames,_that.mentionsEveryone,_that.announcement);case _:
  return null;

}
}

}

/// @nodoc


class _SavedText extends SavedText {
  const _SavedText({required this.id, required this.text, this.authorId, this.replyToId,  List<String> mentions = const <String>[],  Map<String, String> mentionNames = const <String, String>{}, this.mentionsEveryone = false, this.announcement = false}): _mentions = mentions,_mentionNames = mentionNames,super._();
  

@override final  String id;
@override final  String text;
/// Who wrote it, so it's only ever sent as theirs (#214). Null when
/// that isn't known: apps before 1.5.19 didn't save it.
@override final  String? authorId;
@override final  String? replyToId;
 final  List<String> _mentions;
@override@JsonKey() List<String> get mentions {
  if (_mentions is EqualUnmodifiableListView) return _mentions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mentions);
}

 final  Map<String, String> _mentionNames;
@override@JsonKey() Map<String, String> get mentionNames {
  if (_mentionNames is EqualUnmodifiableMapView) return _mentionNames;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_mentionNames);
}

@override@JsonKey() final  bool mentionsEveryone;
@override@JsonKey() final  bool announcement;

/// Create a copy of SavedText
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SavedTextCopyWith<_SavedText> get copyWith => __$SavedTextCopyWithImpl<_SavedText>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SavedText&&(identical(other.id, id) || other.id == id)&&(identical(other.text, text) || other.text == text)&&(identical(other.authorId, authorId) || other.authorId == authorId)&&(identical(other.replyToId, replyToId) || other.replyToId == replyToId)&&const DeepCollectionEquality().equals(other.mentions, _mentions)&&const DeepCollectionEquality().equals(other.mentionNames, _mentionNames)&&(identical(other.mentionsEveryone, mentionsEveryone) || other.mentionsEveryone == mentionsEveryone)&&(identical(other.announcement, announcement) || other.announcement == announcement));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,text,authorId,replyToId,const DeepCollectionEquality().hash(_mentions),const DeepCollectionEquality().hash(_mentionNames),mentionsEveryone,announcement);
}

@override
String toString() {
    return 'SavedText(id: $id, text: $text, authorId: $authorId, replyToId: $replyToId, mentions: $mentions, mentionNames: $mentionNames, mentionsEveryone: $mentionsEveryone, announcement: $announcement)';
}


}

/// @nodoc
abstract mixin class _$SavedTextCopyWith<$Res> implements $SavedTextCopyWith<$Res> {
  factory _$SavedTextCopyWith(_SavedText value, $Res Function(_SavedText) _then) = __$SavedTextCopyWithImpl;
@override @useResult
$Res call({
 String id, String text, String? authorId, String? replyToId, List<String> mentions, Map<String, String> mentionNames, bool mentionsEveryone, bool announcement
});




}
/// @nodoc
class __$SavedTextCopyWithImpl<$Res>
    implements _$SavedTextCopyWith<$Res> {
  __$SavedTextCopyWithImpl(this._self, this._then);

  final _SavedText _self;
  final $Res Function(_SavedText) _then;

/// Create a copy of SavedText
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? text = null,Object? authorId = freezed,Object? replyToId = freezed,Object? mentions = null,Object? mentionNames = null,Object? mentionsEveryone = null,Object? announcement = null,}) {
  return _then(_SavedText(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,authorId: freezed == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String?,replyToId: freezed == replyToId ? _self.replyToId : replyToId // ignore: cast_nullable_to_non_nullable
as String?,mentions: null == mentions ? _self._mentions : mentions // ignore: cast_nullable_to_non_nullable
as List<String>,mentionNames: null == mentionNames ? _self._mentionNames : mentionNames // ignore: cast_nullable_to_non_nullable
as Map<String, String>,mentionsEveryone: null == mentionsEveryone ? _self.mentionsEveryone : mentionsEveryone // ignore: cast_nullable_to_non_nullable
as bool,announcement: null == announcement ? _self.announcement : announcement // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
