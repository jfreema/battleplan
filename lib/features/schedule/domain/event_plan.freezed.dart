// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'event_plan.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$EventPlan {

 GroupId get groupId; EventId get eventId;/// A practice's activities, in the order they're done.
 List<PlanActivity> get activities;/// A game's lineup, in batting order for baseball and softball.
 List<LineupSpot> get lineup;/// The coaches' notes; '' when none.
 String get notes;/// Who changed it last, by uid.
 String? get updatedBy; DateTime? get updatedAt;
/// Create a copy of EventPlan
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EventPlanCopyWith<EventPlan> get copyWith => _$EventPlanCopyWithImpl<EventPlan>(this as EventPlan, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as EventPlan;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EventPlan&&(identical(other.groupId, _this.groupId) || other.groupId == _this.groupId)&&(identical(other.eventId, _this.eventId) || other.eventId == _this.eventId)&&const DeepCollectionEquality().equals(other.activities, _this.activities)&&const DeepCollectionEquality().equals(other.lineup, _this.lineup)&&(identical(other.notes, _this.notes) || other.notes == _this.notes)&&(identical(other.updatedBy, _this.updatedBy) || other.updatedBy == _this.updatedBy)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}


@override
int get hashCode {
  final _this = this as EventPlan;
  return Object.hash(runtimeType,_this.groupId,_this.eventId,const DeepCollectionEquality().hash(_this.activities),const DeepCollectionEquality().hash(_this.lineup),_this.notes,_this.updatedBy,_this.updatedAt);
}

@override
String toString() {
  final _this = this as EventPlan;
  return 'EventPlan(groupId: ${_this.groupId}, eventId: ${_this.eventId}, activities: ${_this.activities}, lineup: ${_this.lineup}, notes: ${_this.notes}, updatedBy: ${_this.updatedBy}, updatedAt: ${_this.updatedAt})';
}


}

/// @nodoc
abstract mixin class $EventPlanCopyWith<$Res>  {
  factory $EventPlanCopyWith(EventPlan value, $Res Function(EventPlan) _then) = _$EventPlanCopyWithImpl;
@useResult
$Res call({
 GroupId groupId, EventId eventId, List<PlanActivity> activities, List<LineupSpot> lineup, String notes, String? updatedBy, DateTime? updatedAt
});




}
/// @nodoc
class _$EventPlanCopyWithImpl<$Res>
    implements $EventPlanCopyWith<$Res> {
  _$EventPlanCopyWithImpl(this._self, this._then);

  final EventPlan _self;
  final $Res Function(EventPlan) _then;

/// Create a copy of EventPlan
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? groupId = null,Object? eventId = null,Object? activities = null,Object? lineup = null,Object? notes = null,Object? updatedBy = freezed,Object? updatedAt = freezed,}) {
  return _then(EventPlan(
groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,eventId: null == eventId ? _self.eventId : eventId // ignore: cast_nullable_to_non_nullable
as EventId,activities: null == activities ? _self.activities : activities // ignore: cast_nullable_to_non_nullable
as List<PlanActivity>,lineup: null == lineup ? _self.lineup : lineup // ignore: cast_nullable_to_non_nullable
as List<LineupSpot>,notes: null == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String,updatedBy: freezed == updatedBy ? _self.updatedBy : updatedBy // ignore: cast_nullable_to_non_nullable
as String?,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [EventPlan].
extension EventPlanPatterns on EventPlan {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _EventPlan value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _EventPlan() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _EventPlan value)  $default,){
final _that = this;
switch (_that) {
case _EventPlan():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _EventPlan value)?  $default,){
final _that = this;
switch (_that) {
case _EventPlan() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( GroupId groupId,  EventId eventId,  List<PlanActivity> activities,  List<LineupSpot> lineup,  String notes,  String? updatedBy,  DateTime? updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _EventPlan() when $default != null:
return $default(_that.groupId,_that.eventId,_that.activities,_that.lineup,_that.notes,_that.updatedBy,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( GroupId groupId,  EventId eventId,  List<PlanActivity> activities,  List<LineupSpot> lineup,  String notes,  String? updatedBy,  DateTime? updatedAt)  $default,) {final _that = this;
switch (_that) {
case _EventPlan():
return $default(_that.groupId,_that.eventId,_that.activities,_that.lineup,_that.notes,_that.updatedBy,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( GroupId groupId,  EventId eventId,  List<PlanActivity> activities,  List<LineupSpot> lineup,  String notes,  String? updatedBy,  DateTime? updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _EventPlan() when $default != null:
return $default(_that.groupId,_that.eventId,_that.activities,_that.lineup,_that.notes,_that.updatedBy,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc


class _EventPlan extends EventPlan {
  const _EventPlan({required this.groupId, required this.eventId,  List<PlanActivity> activities = const <PlanActivity>[],  List<LineupSpot> lineup = const <LineupSpot>[], this.notes = '', this.updatedBy, this.updatedAt}): _activities = activities,_lineup = lineup,super._();
  

@override final  GroupId groupId;
@override final  EventId eventId;
/// A practice's activities, in the order they're done.
 final  List<PlanActivity> _activities;
/// A practice's activities, in the order they're done.
@override@JsonKey() List<PlanActivity> get activities {
  if (_activities is EqualUnmodifiableListView) return _activities;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_activities);
}

/// A game's lineup, in batting order for baseball and softball.
 final  List<LineupSpot> _lineup;
/// A game's lineup, in batting order for baseball and softball.
@override@JsonKey() List<LineupSpot> get lineup {
  if (_lineup is EqualUnmodifiableListView) return _lineup;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_lineup);
}

/// The coaches' notes; '' when none.
@override@JsonKey() final  String notes;
/// Who changed it last, by uid.
@override final  String? updatedBy;
@override final  DateTime? updatedAt;

/// Create a copy of EventPlan
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EventPlanCopyWith<_EventPlan> get copyWith => __$EventPlanCopyWithImpl<_EventPlan>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _EventPlan&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.eventId, eventId) || other.eventId == eventId)&&const DeepCollectionEquality().equals(other.activities, _activities)&&const DeepCollectionEquality().equals(other.lineup, _lineup)&&(identical(other.notes, notes) || other.notes == notes)&&(identical(other.updatedBy, updatedBy) || other.updatedBy == updatedBy)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,groupId,eventId,const DeepCollectionEquality().hash(_activities),const DeepCollectionEquality().hash(_lineup),notes,updatedBy,updatedAt);
}

@override
String toString() {
    return 'EventPlan(groupId: $groupId, eventId: $eventId, activities: $activities, lineup: $lineup, notes: $notes, updatedBy: $updatedBy, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$EventPlanCopyWith<$Res> implements $EventPlanCopyWith<$Res> {
  factory _$EventPlanCopyWith(_EventPlan value, $Res Function(_EventPlan) _then) = __$EventPlanCopyWithImpl;
@override @useResult
$Res call({
 GroupId groupId, EventId eventId, List<PlanActivity> activities, List<LineupSpot> lineup, String notes, String? updatedBy, DateTime? updatedAt
});




}
/// @nodoc
class __$EventPlanCopyWithImpl<$Res>
    implements _$EventPlanCopyWith<$Res> {
  __$EventPlanCopyWithImpl(this._self, this._then);

  final _EventPlan _self;
  final $Res Function(_EventPlan) _then;

/// Create a copy of EventPlan
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? groupId = null,Object? eventId = null,Object? activities = null,Object? lineup = null,Object? notes = null,Object? updatedBy = freezed,Object? updatedAt = freezed,}) {
  return _then(_EventPlan(
groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,eventId: null == eventId ? _self.eventId : eventId // ignore: cast_nullable_to_non_nullable
as EventId,activities: null == activities ? _self._activities : activities // ignore: cast_nullable_to_non_nullable
as List<PlanActivity>,lineup: null == lineup ? _self._lineup : lineup // ignore: cast_nullable_to_non_nullable
as List<LineupSpot>,notes: null == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String,updatedBy: freezed == updatedBy ? _self.updatedBy : updatedBy // ignore: cast_nullable_to_non_nullable
as String?,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$PlanActivity {

/// Its own within the plan, so one being edited is still found after
/// another coach moves it.
 String get id; String get name; int get minutes; String? get note;
/// Create a copy of PlanActivity
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PlanActivityCopyWith<PlanActivity> get copyWith => _$PlanActivityCopyWithImpl<PlanActivity>(this as PlanActivity, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PlanActivity;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PlanActivity&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.minutes, _this.minutes) || other.minutes == _this.minutes)&&(identical(other.note, _this.note) || other.note == _this.note));
}


@override
int get hashCode {
  final _this = this as PlanActivity;
  return Object.hash(runtimeType,_this.id,_this.name,_this.minutes,_this.note);
}

@override
String toString() {
  final _this = this as PlanActivity;
  return 'PlanActivity(id: ${_this.id}, name: ${_this.name}, minutes: ${_this.minutes}, note: ${_this.note})';
}


}

/// @nodoc
abstract mixin class $PlanActivityCopyWith<$Res>  {
  factory $PlanActivityCopyWith(PlanActivity value, $Res Function(PlanActivity) _then) = _$PlanActivityCopyWithImpl;
@useResult
$Res call({
 String id, String name, int minutes, String? note
});




}
/// @nodoc
class _$PlanActivityCopyWithImpl<$Res>
    implements $PlanActivityCopyWith<$Res> {
  _$PlanActivityCopyWithImpl(this._self, this._then);

  final PlanActivity _self;
  final $Res Function(PlanActivity) _then;

/// Create a copy of PlanActivity
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? minutes = null,Object? note = freezed,}) {
  return _then(PlanActivity(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,minutes: null == minutes ? _self.minutes : minutes // ignore: cast_nullable_to_non_nullable
as int,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [PlanActivity].
extension PlanActivityPatterns on PlanActivity {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PlanActivity value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PlanActivity() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PlanActivity value)  $default,){
final _that = this;
switch (_that) {
case _PlanActivity():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PlanActivity value)?  $default,){
final _that = this;
switch (_that) {
case _PlanActivity() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  int minutes,  String? note)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PlanActivity() when $default != null:
return $default(_that.id,_that.name,_that.minutes,_that.note);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  int minutes,  String? note)  $default,) {final _that = this;
switch (_that) {
case _PlanActivity():
return $default(_that.id,_that.name,_that.minutes,_that.note);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  int minutes,  String? note)?  $default,) {final _that = this;
switch (_that) {
case _PlanActivity() when $default != null:
return $default(_that.id,_that.name,_that.minutes,_that.note);case _:
  return null;

}
}

}

/// @nodoc


class _PlanActivity implements PlanActivity {
  const _PlanActivity({required this.id, required this.name, this.minutes = 0, this.note});
  

/// Its own within the plan, so one being edited is still found after
/// another coach moves it.
@override final  String id;
@override final  String name;
@override@JsonKey() final  int minutes;
@override final  String? note;

/// Create a copy of PlanActivity
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PlanActivityCopyWith<_PlanActivity> get copyWith => __$PlanActivityCopyWithImpl<_PlanActivity>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PlanActivity&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.minutes, minutes) || other.minutes == minutes)&&(identical(other.note, note) || other.note == note));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,minutes,note);
}

@override
String toString() {
    return 'PlanActivity(id: $id, name: $name, minutes: $minutes, note: $note)';
}


}

/// @nodoc
abstract mixin class _$PlanActivityCopyWith<$Res> implements $PlanActivityCopyWith<$Res> {
  factory _$PlanActivityCopyWith(_PlanActivity value, $Res Function(_PlanActivity) _then) = __$PlanActivityCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, int minutes, String? note
});




}
/// @nodoc
class __$PlanActivityCopyWithImpl<$Res>
    implements _$PlanActivityCopyWith<$Res> {
  __$PlanActivityCopyWithImpl(this._self, this._then);

  final _PlanActivity _self;
  final $Res Function(_PlanActivity) _then;

/// Create a copy of PlanActivity
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? minutes = null,Object? note = freezed,}) {
  return _then(_PlanActivity(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,minutes: null == minutes ? _self.minutes : minutes // ignore: cast_nullable_to_non_nullable
as int,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$LineupSpot {

 PlayerId get playerId;/// "SS", "Left field"; null when none is given.
 String? get position;/// On the bench at the start. Never in a batting order.
 bool get bench;
/// Create a copy of LineupSpot
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LineupSpotCopyWith<LineupSpot> get copyWith => _$LineupSpotCopyWithImpl<LineupSpot>(this as LineupSpot, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LineupSpot;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LineupSpot&&(identical(other.playerId, _this.playerId) || other.playerId == _this.playerId)&&(identical(other.position, _this.position) || other.position == _this.position)&&(identical(other.bench, _this.bench) || other.bench == _this.bench));
}


@override
int get hashCode {
  final _this = this as LineupSpot;
  return Object.hash(runtimeType,_this.playerId,_this.position,_this.bench);
}

@override
String toString() {
  final _this = this as LineupSpot;
  return 'LineupSpot(playerId: ${_this.playerId}, position: ${_this.position}, bench: ${_this.bench})';
}


}

/// @nodoc
abstract mixin class $LineupSpotCopyWith<$Res>  {
  factory $LineupSpotCopyWith(LineupSpot value, $Res Function(LineupSpot) _then) = _$LineupSpotCopyWithImpl;
@useResult
$Res call({
 PlayerId playerId, String? position, bool bench
});




}
/// @nodoc
class _$LineupSpotCopyWithImpl<$Res>
    implements $LineupSpotCopyWith<$Res> {
  _$LineupSpotCopyWithImpl(this._self, this._then);

  final LineupSpot _self;
  final $Res Function(LineupSpot) _then;

/// Create a copy of LineupSpot
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? playerId = null,Object? position = freezed,Object? bench = null,}) {
  return _then(LineupSpot(
playerId: null == playerId ? _self.playerId : playerId // ignore: cast_nullable_to_non_nullable
as PlayerId,position: freezed == position ? _self.position : position // ignore: cast_nullable_to_non_nullable
as String?,bench: null == bench ? _self.bench : bench // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [LineupSpot].
extension LineupSpotPatterns on LineupSpot {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LineupSpot value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LineupSpot() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LineupSpot value)  $default,){
final _that = this;
switch (_that) {
case _LineupSpot():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LineupSpot value)?  $default,){
final _that = this;
switch (_that) {
case _LineupSpot() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( PlayerId playerId,  String? position,  bool bench)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LineupSpot() when $default != null:
return $default(_that.playerId,_that.position,_that.bench);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( PlayerId playerId,  String? position,  bool bench)  $default,) {final _that = this;
switch (_that) {
case _LineupSpot():
return $default(_that.playerId,_that.position,_that.bench);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( PlayerId playerId,  String? position,  bool bench)?  $default,) {final _that = this;
switch (_that) {
case _LineupSpot() when $default != null:
return $default(_that.playerId,_that.position,_that.bench);case _:
  return null;

}
}

}

/// @nodoc


class _LineupSpot implements LineupSpot {
  const _LineupSpot({required this.playerId, this.position, this.bench = false});
  

@override final  PlayerId playerId;
/// "SS", "Left field"; null when none is given.
@override final  String? position;
/// On the bench at the start. Never in a batting order.
@override@JsonKey() final  bool bench;

/// Create a copy of LineupSpot
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LineupSpotCopyWith<_LineupSpot> get copyWith => __$LineupSpotCopyWithImpl<_LineupSpot>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LineupSpot&&(identical(other.playerId, playerId) || other.playerId == playerId)&&(identical(other.position, position) || other.position == position)&&(identical(other.bench, bench) || other.bench == bench));
}


@override
int get hashCode {
    return Object.hash(runtimeType,playerId,position,bench);
}

@override
String toString() {
    return 'LineupSpot(playerId: $playerId, position: $position, bench: $bench)';
}


}

/// @nodoc
abstract mixin class _$LineupSpotCopyWith<$Res> implements $LineupSpotCopyWith<$Res> {
  factory _$LineupSpotCopyWith(_LineupSpot value, $Res Function(_LineupSpot) _then) = __$LineupSpotCopyWithImpl;
@override @useResult
$Res call({
 PlayerId playerId, String? position, bool bench
});




}
/// @nodoc
class __$LineupSpotCopyWithImpl<$Res>
    implements _$LineupSpotCopyWith<$Res> {
  __$LineupSpotCopyWithImpl(this._self, this._then);

  final _LineupSpot _self;
  final $Res Function(_LineupSpot) _then;

/// Create a copy of LineupSpot
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? playerId = null,Object? position = freezed,Object? bench = null,}) {
  return _then(_LineupSpot(
playerId: null == playerId ? _self.playerId : playerId // ignore: cast_nullable_to_non_nullable
as PlayerId,position: freezed == position ? _self.position : position // ignore: cast_nullable_to_non_nullable
as String?,bench: null == bench ? _self.bench : bench // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
