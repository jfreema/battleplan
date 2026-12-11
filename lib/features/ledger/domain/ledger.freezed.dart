// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'ledger.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LedgerReceipt {

 String get path; String get name; String get contentType; int get sizeBytes;
/// Create a copy of LedgerReceipt
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LedgerReceiptCopyWith<LedgerReceipt> get copyWith => _$LedgerReceiptCopyWithImpl<LedgerReceipt>(this as LedgerReceipt, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LedgerReceipt;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerReceipt&&(identical(other.path, _this.path) || other.path == _this.path)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.contentType, _this.contentType) || other.contentType == _this.contentType)&&(identical(other.sizeBytes, _this.sizeBytes) || other.sizeBytes == _this.sizeBytes));
}


@override
int get hashCode {
  final _this = this as LedgerReceipt;
  return Object.hash(runtimeType,_this.path,_this.name,_this.contentType,_this.sizeBytes);
}

@override
String toString() {
  final _this = this as LedgerReceipt;
  return 'LedgerReceipt(path: ${_this.path}, name: ${_this.name}, contentType: ${_this.contentType}, sizeBytes: ${_this.sizeBytes})';
}


}

/// @nodoc
abstract mixin class $LedgerReceiptCopyWith<$Res>  {
  factory $LedgerReceiptCopyWith(LedgerReceipt value, $Res Function(LedgerReceipt) _then) = _$LedgerReceiptCopyWithImpl;
@useResult
$Res call({
 String path, String name, String contentType, int sizeBytes
});




}
/// @nodoc
class _$LedgerReceiptCopyWithImpl<$Res>
    implements $LedgerReceiptCopyWith<$Res> {
  _$LedgerReceiptCopyWithImpl(this._self, this._then);

  final LedgerReceipt _self;
  final $Res Function(LedgerReceipt) _then;

/// Create a copy of LedgerReceipt
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? path = null,Object? name = null,Object? contentType = null,Object? sizeBytes = null,}) {
  return _then(LedgerReceipt(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,contentType: null == contentType ? _self.contentType : contentType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [LedgerReceipt].
extension LedgerReceiptPatterns on LedgerReceipt {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LedgerReceipt value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LedgerReceipt() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LedgerReceipt value)  $default,){
final _that = this;
switch (_that) {
case _LedgerReceipt():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LedgerReceipt value)?  $default,){
final _that = this;
switch (_that) {
case _LedgerReceipt() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String path,  String name,  String contentType,  int sizeBytes)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LedgerReceipt() when $default != null:
return $default(_that.path,_that.name,_that.contentType,_that.sizeBytes);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String path,  String name,  String contentType,  int sizeBytes)  $default,) {final _that = this;
switch (_that) {
case _LedgerReceipt():
return $default(_that.path,_that.name,_that.contentType,_that.sizeBytes);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String path,  String name,  String contentType,  int sizeBytes)?  $default,) {final _that = this;
switch (_that) {
case _LedgerReceipt() when $default != null:
return $default(_that.path,_that.name,_that.contentType,_that.sizeBytes);case _:
  return null;

}
}

}

/// @nodoc


class _LedgerReceipt extends LedgerReceipt {
  const _LedgerReceipt({required this.path, required this.name, required this.contentType, required this.sizeBytes}): super._();
  

@override final  String path;
@override final  String name;
@override final  String contentType;
@override final  int sizeBytes;

/// Create a copy of LedgerReceipt
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LedgerReceiptCopyWith<_LedgerReceipt> get copyWith => __$LedgerReceiptCopyWithImpl<_LedgerReceipt>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerReceipt&&(identical(other.path, path) || other.path == path)&&(identical(other.name, name) || other.name == name)&&(identical(other.contentType, contentType) || other.contentType == contentType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path,name,contentType,sizeBytes);
}

@override
String toString() {
    return 'LedgerReceipt(path: $path, name: $name, contentType: $contentType, sizeBytes: $sizeBytes)';
}


}

/// @nodoc
abstract mixin class _$LedgerReceiptCopyWith<$Res> implements $LedgerReceiptCopyWith<$Res> {
  factory _$LedgerReceiptCopyWith(_LedgerReceipt value, $Res Function(_LedgerReceipt) _then) = __$LedgerReceiptCopyWithImpl;
@override @useResult
$Res call({
 String path, String name, String contentType, int sizeBytes
});




}
/// @nodoc
class __$LedgerReceiptCopyWithImpl<$Res>
    implements _$LedgerReceiptCopyWith<$Res> {
  __$LedgerReceiptCopyWithImpl(this._self, this._then);

  final _LedgerReceipt _self;
  final $Res Function(_LedgerReceipt) _then;

/// Create a copy of LedgerReceipt
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,Object? name = null,Object? contentType = null,Object? sizeBytes = null,}) {
  return _then(_LedgerReceipt(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,contentType: null == contentType ? _self.contentType : contentType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$LedgerEntry {

 String get id; GroupId get groupId; LedgerDirection get direction;/// 1 cent to [Limits.ledgerAmountMaxCents].
 int get amountCents;/// The day it happened, "2026-12-03", so it never moves a day between
/// time zones.
 String get occurredOn; String get title; String get note; LedgerCategory get category;/// Paid to (money out) or received from (money in); may be empty.
 String get party; LedgerMethod? get method; List<LedgerReceipt> get receipts; LedgerSource get source;/// A dues line's due, share, and payment (LEDGER-5).
 String? get dueId; String? get chargeId; String? get paymentId;/// Removed (LEDGER-3): when, by whom (a uid), and, when the server did
/// it because the payment was taken back or its due deleted in Dues,
/// why. [removedBy] is set the moment the app removes it, before the
/// server's time comes back.
 DateTime? get removedAt; String? get removedBy; LedgerRemovedReason? get removedReason; String get createdBy; DateTime? get createdAt; String get updatedBy; DateTime? get updatedAt;
/// Create a copy of LedgerEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LedgerEntryCopyWith<LedgerEntry> get copyWith => _$LedgerEntryCopyWithImpl<LedgerEntry>(this as LedgerEntry, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LedgerEntry;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerEntry&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.groupId, _this.groupId) || other.groupId == _this.groupId)&&(identical(other.direction, _this.direction) || other.direction == _this.direction)&&(identical(other.amountCents, _this.amountCents) || other.amountCents == _this.amountCents)&&(identical(other.occurredOn, _this.occurredOn) || other.occurredOn == _this.occurredOn)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.note, _this.note) || other.note == _this.note)&&(identical(other.category, _this.category) || other.category == _this.category)&&(identical(other.party, _this.party) || other.party == _this.party)&&(identical(other.method, _this.method) || other.method == _this.method)&&const DeepCollectionEquality().equals(other.receipts, _this.receipts)&&(identical(other.source, _this.source) || other.source == _this.source)&&(identical(other.dueId, _this.dueId) || other.dueId == _this.dueId)&&(identical(other.chargeId, _this.chargeId) || other.chargeId == _this.chargeId)&&(identical(other.paymentId, _this.paymentId) || other.paymentId == _this.paymentId)&&(identical(other.removedAt, _this.removedAt) || other.removedAt == _this.removedAt)&&(identical(other.removedBy, _this.removedBy) || other.removedBy == _this.removedBy)&&(identical(other.removedReason, _this.removedReason) || other.removedReason == _this.removedReason)&&(identical(other.createdBy, _this.createdBy) || other.createdBy == _this.createdBy)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedBy, _this.updatedBy) || other.updatedBy == _this.updatedBy)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}


@override
int get hashCode {
  final _this = this as LedgerEntry;
  return Object.hashAll([runtimeType,_this.id,_this.groupId,_this.direction,_this.amountCents,_this.occurredOn,_this.title,_this.note,_this.category,_this.party,_this.method,const DeepCollectionEquality().hash(_this.receipts),_this.source,_this.dueId,_this.chargeId,_this.paymentId,_this.removedAt,_this.removedBy,_this.removedReason,_this.createdBy,_this.createdAt,_this.updatedBy,_this.updatedAt]);
}

@override
String toString() {
  final _this = this as LedgerEntry;
  return 'LedgerEntry(id: ${_this.id}, groupId: ${_this.groupId}, direction: ${_this.direction}, amountCents: ${_this.amountCents}, occurredOn: ${_this.occurredOn}, title: ${_this.title}, note: ${_this.note}, category: ${_this.category}, party: ${_this.party}, method: ${_this.method}, receipts: ${_this.receipts}, source: ${_this.source}, dueId: ${_this.dueId}, chargeId: ${_this.chargeId}, paymentId: ${_this.paymentId}, removedAt: ${_this.removedAt}, removedBy: ${_this.removedBy}, removedReason: ${_this.removedReason}, createdBy: ${_this.createdBy}, createdAt: ${_this.createdAt}, updatedBy: ${_this.updatedBy}, updatedAt: ${_this.updatedAt})';
}


}

/// @nodoc
abstract mixin class $LedgerEntryCopyWith<$Res>  {
  factory $LedgerEntryCopyWith(LedgerEntry value, $Res Function(LedgerEntry) _then) = _$LedgerEntryCopyWithImpl;
@useResult
$Res call({
 String id, GroupId groupId, LedgerDirection direction, int amountCents, String occurredOn, String title, String note, LedgerCategory category, String party, LedgerMethod? method, List<LedgerReceipt> receipts, LedgerSource source, String? dueId, String? chargeId, String? paymentId, DateTime? removedAt, String? removedBy, LedgerRemovedReason? removedReason, String createdBy, DateTime? createdAt, String updatedBy, DateTime? updatedAt
});




}
/// @nodoc
class _$LedgerEntryCopyWithImpl<$Res>
    implements $LedgerEntryCopyWith<$Res> {
  _$LedgerEntryCopyWithImpl(this._self, this._then);

  final LedgerEntry _self;
  final $Res Function(LedgerEntry) _then;

/// Create a copy of LedgerEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? groupId = null,Object? direction = null,Object? amountCents = null,Object? occurredOn = null,Object? title = null,Object? note = null,Object? category = null,Object? party = null,Object? method = freezed,Object? receipts = null,Object? source = null,Object? dueId = freezed,Object? chargeId = freezed,Object? paymentId = freezed,Object? removedAt = freezed,Object? removedBy = freezed,Object? removedReason = freezed,Object? createdBy = null,Object? createdAt = freezed,Object? updatedBy = null,Object? updatedAt = freezed,}) {
  return _then(LedgerEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,direction: null == direction ? _self.direction : direction // ignore: cast_nullable_to_non_nullable
as LedgerDirection,amountCents: null == amountCents ? _self.amountCents : amountCents // ignore: cast_nullable_to_non_nullable
as int,occurredOn: null == occurredOn ? _self.occurredOn : occurredOn // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as LedgerCategory,party: null == party ? _self.party : party // ignore: cast_nullable_to_non_nullable
as String,method: freezed == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as LedgerMethod?,receipts: null == receipts ? _self.receipts : receipts // ignore: cast_nullable_to_non_nullable
as List<LedgerReceipt>,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as LedgerSource,dueId: freezed == dueId ? _self.dueId : dueId // ignore: cast_nullable_to_non_nullable
as String?,chargeId: freezed == chargeId ? _self.chargeId : chargeId // ignore: cast_nullable_to_non_nullable
as String?,paymentId: freezed == paymentId ? _self.paymentId : paymentId // ignore: cast_nullable_to_non_nullable
as String?,removedAt: freezed == removedAt ? _self.removedAt : removedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,removedBy: freezed == removedBy ? _self.removedBy : removedBy // ignore: cast_nullable_to_non_nullable
as String?,removedReason: freezed == removedReason ? _self.removedReason : removedReason // ignore: cast_nullable_to_non_nullable
as LedgerRemovedReason?,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,updatedBy: null == updatedBy ? _self.updatedBy : updatedBy // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [LedgerEntry].
extension LedgerEntryPatterns on LedgerEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LedgerEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LedgerEntry() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LedgerEntry value)  $default,){
final _that = this;
switch (_that) {
case _LedgerEntry():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LedgerEntry value)?  $default,){
final _that = this;
switch (_that) {
case _LedgerEntry() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  GroupId groupId,  LedgerDirection direction,  int amountCents,  String occurredOn,  String title,  String note,  LedgerCategory category,  String party,  LedgerMethod? method,  List<LedgerReceipt> receipts,  LedgerSource source,  String? dueId,  String? chargeId,  String? paymentId,  DateTime? removedAt,  String? removedBy,  LedgerRemovedReason? removedReason,  String createdBy,  DateTime? createdAt,  String updatedBy,  DateTime? updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LedgerEntry() when $default != null:
return $default(_that.id,_that.groupId,_that.direction,_that.amountCents,_that.occurredOn,_that.title,_that.note,_that.category,_that.party,_that.method,_that.receipts,_that.source,_that.dueId,_that.chargeId,_that.paymentId,_that.removedAt,_that.removedBy,_that.removedReason,_that.createdBy,_that.createdAt,_that.updatedBy,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  GroupId groupId,  LedgerDirection direction,  int amountCents,  String occurredOn,  String title,  String note,  LedgerCategory category,  String party,  LedgerMethod? method,  List<LedgerReceipt> receipts,  LedgerSource source,  String? dueId,  String? chargeId,  String? paymentId,  DateTime? removedAt,  String? removedBy,  LedgerRemovedReason? removedReason,  String createdBy,  DateTime? createdAt,  String updatedBy,  DateTime? updatedAt)  $default,) {final _that = this;
switch (_that) {
case _LedgerEntry():
return $default(_that.id,_that.groupId,_that.direction,_that.amountCents,_that.occurredOn,_that.title,_that.note,_that.category,_that.party,_that.method,_that.receipts,_that.source,_that.dueId,_that.chargeId,_that.paymentId,_that.removedAt,_that.removedBy,_that.removedReason,_that.createdBy,_that.createdAt,_that.updatedBy,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  GroupId groupId,  LedgerDirection direction,  int amountCents,  String occurredOn,  String title,  String note,  LedgerCategory category,  String party,  LedgerMethod? method,  List<LedgerReceipt> receipts,  LedgerSource source,  String? dueId,  String? chargeId,  String? paymentId,  DateTime? removedAt,  String? removedBy,  LedgerRemovedReason? removedReason,  String createdBy,  DateTime? createdAt,  String updatedBy,  DateTime? updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _LedgerEntry() when $default != null:
return $default(_that.id,_that.groupId,_that.direction,_that.amountCents,_that.occurredOn,_that.title,_that.note,_that.category,_that.party,_that.method,_that.receipts,_that.source,_that.dueId,_that.chargeId,_that.paymentId,_that.removedAt,_that.removedBy,_that.removedReason,_that.createdBy,_that.createdAt,_that.updatedBy,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc


class _LedgerEntry extends LedgerEntry {
  const _LedgerEntry({required this.id, required this.groupId, required this.direction, required this.amountCents, required this.occurredOn, required this.title, this.note = '', this.category = LedgerCategory.other, this.party = '', this.method,  List<LedgerReceipt> receipts = const <LedgerReceipt>[], this.source = LedgerSource.manual, this.dueId, this.chargeId, this.paymentId, this.removedAt, this.removedBy, this.removedReason, this.createdBy = '', this.createdAt, this.updatedBy = '', this.updatedAt}): _receipts = receipts,super._();
  

@override final  String id;
@override final  GroupId groupId;
@override final  LedgerDirection direction;
/// 1 cent to [Limits.ledgerAmountMaxCents].
@override final  int amountCents;
/// The day it happened, "2026-12-03", so it never moves a day between
/// time zones.
@override final  String occurredOn;
@override final  String title;
@override@JsonKey() final  String note;
@override@JsonKey() final  LedgerCategory category;
/// Paid to (money out) or received from (money in); may be empty.
@override@JsonKey() final  String party;
@override final  LedgerMethod? method;
 final  List<LedgerReceipt> _receipts;
@override@JsonKey() List<LedgerReceipt> get receipts {
  if (_receipts is EqualUnmodifiableListView) return _receipts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_receipts);
}

@override@JsonKey() final  LedgerSource source;
/// A dues line's due, share, and payment (LEDGER-5).
@override final  String? dueId;
@override final  String? chargeId;
@override final  String? paymentId;
/// Removed (LEDGER-3): when, by whom (a uid), and, when the server did
/// it because the payment was taken back or its due deleted in Dues,
/// why. [removedBy] is set the moment the app removes it, before the
/// server's time comes back.
@override final  DateTime? removedAt;
@override final  String? removedBy;
@override final  LedgerRemovedReason? removedReason;
@override@JsonKey() final  String createdBy;
@override final  DateTime? createdAt;
@override@JsonKey() final  String updatedBy;
@override final  DateTime? updatedAt;

/// Create a copy of LedgerEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LedgerEntryCopyWith<_LedgerEntry> get copyWith => __$LedgerEntryCopyWithImpl<_LedgerEntry>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.direction, direction) || other.direction == direction)&&(identical(other.amountCents, amountCents) || other.amountCents == amountCents)&&(identical(other.occurredOn, occurredOn) || other.occurredOn == occurredOn)&&(identical(other.title, title) || other.title == title)&&(identical(other.note, note) || other.note == note)&&(identical(other.category, category) || other.category == category)&&(identical(other.party, party) || other.party == party)&&(identical(other.method, method) || other.method == method)&&const DeepCollectionEquality().equals(other.receipts, _receipts)&&(identical(other.source, source) || other.source == source)&&(identical(other.dueId, dueId) || other.dueId == dueId)&&(identical(other.chargeId, chargeId) || other.chargeId == chargeId)&&(identical(other.paymentId, paymentId) || other.paymentId == paymentId)&&(identical(other.removedAt, removedAt) || other.removedAt == removedAt)&&(identical(other.removedBy, removedBy) || other.removedBy == removedBy)&&(identical(other.removedReason, removedReason) || other.removedReason == removedReason)&&(identical(other.createdBy, createdBy) || other.createdBy == createdBy)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedBy, updatedBy) || other.updatedBy == updatedBy)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,id,groupId,direction,amountCents,occurredOn,title,note,category,party,method,const DeepCollectionEquality().hash(_receipts),source,dueId,chargeId,paymentId,removedAt,removedBy,removedReason,createdBy,createdAt,updatedBy,updatedAt]);
}

@override
String toString() {
    return 'LedgerEntry(id: $id, groupId: $groupId, direction: $direction, amountCents: $amountCents, occurredOn: $occurredOn, title: $title, note: $note, category: $category, party: $party, method: $method, receipts: $receipts, source: $source, dueId: $dueId, chargeId: $chargeId, paymentId: $paymentId, removedAt: $removedAt, removedBy: $removedBy, removedReason: $removedReason, createdBy: $createdBy, createdAt: $createdAt, updatedBy: $updatedBy, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$LedgerEntryCopyWith<$Res> implements $LedgerEntryCopyWith<$Res> {
  factory _$LedgerEntryCopyWith(_LedgerEntry value, $Res Function(_LedgerEntry) _then) = __$LedgerEntryCopyWithImpl;
@override @useResult
$Res call({
 String id, GroupId groupId, LedgerDirection direction, int amountCents, String occurredOn, String title, String note, LedgerCategory category, String party, LedgerMethod? method, List<LedgerReceipt> receipts, LedgerSource source, String? dueId, String? chargeId, String? paymentId, DateTime? removedAt, String? removedBy, LedgerRemovedReason? removedReason, String createdBy, DateTime? createdAt, String updatedBy, DateTime? updatedAt
});




}
/// @nodoc
class __$LedgerEntryCopyWithImpl<$Res>
    implements _$LedgerEntryCopyWith<$Res> {
  __$LedgerEntryCopyWithImpl(this._self, this._then);

  final _LedgerEntry _self;
  final $Res Function(_LedgerEntry) _then;

/// Create a copy of LedgerEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? groupId = null,Object? direction = null,Object? amountCents = null,Object? occurredOn = null,Object? title = null,Object? note = null,Object? category = null,Object? party = null,Object? method = freezed,Object? receipts = null,Object? source = null,Object? dueId = freezed,Object? chargeId = freezed,Object? paymentId = freezed,Object? removedAt = freezed,Object? removedBy = freezed,Object? removedReason = freezed,Object? createdBy = null,Object? createdAt = freezed,Object? updatedBy = null,Object? updatedAt = freezed,}) {
  return _then(_LedgerEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as GroupId,direction: null == direction ? _self.direction : direction // ignore: cast_nullable_to_non_nullable
as LedgerDirection,amountCents: null == amountCents ? _self.amountCents : amountCents // ignore: cast_nullable_to_non_nullable
as int,occurredOn: null == occurredOn ? _self.occurredOn : occurredOn // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as LedgerCategory,party: null == party ? _self.party : party // ignore: cast_nullable_to_non_nullable
as String,method: freezed == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as LedgerMethod?,receipts: null == receipts ? _self._receipts : receipts // ignore: cast_nullable_to_non_nullable
as List<LedgerReceipt>,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as LedgerSource,dueId: freezed == dueId ? _self.dueId : dueId // ignore: cast_nullable_to_non_nullable
as String?,chargeId: freezed == chargeId ? _self.chargeId : chargeId // ignore: cast_nullable_to_non_nullable
as String?,paymentId: freezed == paymentId ? _self.paymentId : paymentId // ignore: cast_nullable_to_non_nullable
as String?,removedAt: freezed == removedAt ? _self.removedAt : removedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,removedBy: freezed == removedBy ? _self.removedBy : removedBy // ignore: cast_nullable_to_non_nullable
as String?,removedReason: freezed == removedReason ? _self.removedReason : removedReason // ignore: cast_nullable_to_non_nullable
as LedgerRemovedReason?,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,updatedBy: null == updatedBy ? _self.updatedBy : updatedBy // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$LedgerSummary {

 int get inCents; int get outCents; int get balanceCents; int get entryCount;/// What's still unpaid across every due (DUES-5's Unpaid), kept beside
/// the balance for the owner and the treasurers, who don't see whose
/// it is (LEDGER-1); null on a team that has never had dues.
 int? get duesUnpaidCents;
/// Create a copy of LedgerSummary
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LedgerSummaryCopyWith<LedgerSummary> get copyWith => _$LedgerSummaryCopyWithImpl<LedgerSummary>(this as LedgerSummary, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LedgerSummary;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerSummary&&(identical(other.inCents, _this.inCents) || other.inCents == _this.inCents)&&(identical(other.outCents, _this.outCents) || other.outCents == _this.outCents)&&(identical(other.balanceCents, _this.balanceCents) || other.balanceCents == _this.balanceCents)&&(identical(other.entryCount, _this.entryCount) || other.entryCount == _this.entryCount)&&(identical(other.duesUnpaidCents, _this.duesUnpaidCents) || other.duesUnpaidCents == _this.duesUnpaidCents));
}


@override
int get hashCode {
  final _this = this as LedgerSummary;
  return Object.hash(runtimeType,_this.inCents,_this.outCents,_this.balanceCents,_this.entryCount,_this.duesUnpaidCents);
}

@override
String toString() {
  final _this = this as LedgerSummary;
  return 'LedgerSummary(inCents: ${_this.inCents}, outCents: ${_this.outCents}, balanceCents: ${_this.balanceCents}, entryCount: ${_this.entryCount}, duesUnpaidCents: ${_this.duesUnpaidCents})';
}


}

/// @nodoc
abstract mixin class $LedgerSummaryCopyWith<$Res>  {
  factory $LedgerSummaryCopyWith(LedgerSummary value, $Res Function(LedgerSummary) _then) = _$LedgerSummaryCopyWithImpl;
@useResult
$Res call({
 int inCents, int outCents, int balanceCents, int entryCount, int? duesUnpaidCents
});




}
/// @nodoc
class _$LedgerSummaryCopyWithImpl<$Res>
    implements $LedgerSummaryCopyWith<$Res> {
  _$LedgerSummaryCopyWithImpl(this._self, this._then);

  final LedgerSummary _self;
  final $Res Function(LedgerSummary) _then;

/// Create a copy of LedgerSummary
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? inCents = null,Object? outCents = null,Object? balanceCents = null,Object? entryCount = null,Object? duesUnpaidCents = freezed,}) {
  return _then(LedgerSummary(
inCents: null == inCents ? _self.inCents : inCents // ignore: cast_nullable_to_non_nullable
as int,outCents: null == outCents ? _self.outCents : outCents // ignore: cast_nullable_to_non_nullable
as int,balanceCents: null == balanceCents ? _self.balanceCents : balanceCents // ignore: cast_nullable_to_non_nullable
as int,entryCount: null == entryCount ? _self.entryCount : entryCount // ignore: cast_nullable_to_non_nullable
as int,duesUnpaidCents: freezed == duesUnpaidCents ? _self.duesUnpaidCents : duesUnpaidCents // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [LedgerSummary].
extension LedgerSummaryPatterns on LedgerSummary {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LedgerSummary value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LedgerSummary() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LedgerSummary value)  $default,){
final _that = this;
switch (_that) {
case _LedgerSummary():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LedgerSummary value)?  $default,){
final _that = this;
switch (_that) {
case _LedgerSummary() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int inCents,  int outCents,  int balanceCents,  int entryCount,  int? duesUnpaidCents)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LedgerSummary() when $default != null:
return $default(_that.inCents,_that.outCents,_that.balanceCents,_that.entryCount,_that.duesUnpaidCents);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int inCents,  int outCents,  int balanceCents,  int entryCount,  int? duesUnpaidCents)  $default,) {final _that = this;
switch (_that) {
case _LedgerSummary():
return $default(_that.inCents,_that.outCents,_that.balanceCents,_that.entryCount,_that.duesUnpaidCents);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int inCents,  int outCents,  int balanceCents,  int entryCount,  int? duesUnpaidCents)?  $default,) {final _that = this;
switch (_that) {
case _LedgerSummary() when $default != null:
return $default(_that.inCents,_that.outCents,_that.balanceCents,_that.entryCount,_that.duesUnpaidCents);case _:
  return null;

}
}

}

/// @nodoc


class _LedgerSummary implements LedgerSummary {
  const _LedgerSummary({this.inCents = 0, this.outCents = 0, this.balanceCents = 0, this.entryCount = 0, this.duesUnpaidCents});
  

@override@JsonKey() final  int inCents;
@override@JsonKey() final  int outCents;
@override@JsonKey() final  int balanceCents;
@override@JsonKey() final  int entryCount;
/// What's still unpaid across every due (DUES-5's Unpaid), kept beside
/// the balance for the owner and the treasurers, who don't see whose
/// it is (LEDGER-1); null on a team that has never had dues.
@override final  int? duesUnpaidCents;

/// Create a copy of LedgerSummary
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LedgerSummaryCopyWith<_LedgerSummary> get copyWith => __$LedgerSummaryCopyWithImpl<_LedgerSummary>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerSummary&&(identical(other.inCents, inCents) || other.inCents == inCents)&&(identical(other.outCents, outCents) || other.outCents == outCents)&&(identical(other.balanceCents, balanceCents) || other.balanceCents == balanceCents)&&(identical(other.entryCount, entryCount) || other.entryCount == entryCount)&&(identical(other.duesUnpaidCents, duesUnpaidCents) || other.duesUnpaidCents == duesUnpaidCents));
}


@override
int get hashCode {
    return Object.hash(runtimeType,inCents,outCents,balanceCents,entryCount,duesUnpaidCents);
}

@override
String toString() {
    return 'LedgerSummary(inCents: $inCents, outCents: $outCents, balanceCents: $balanceCents, entryCount: $entryCount, duesUnpaidCents: $duesUnpaidCents)';
}


}

/// @nodoc
abstract mixin class _$LedgerSummaryCopyWith<$Res> implements $LedgerSummaryCopyWith<$Res> {
  factory _$LedgerSummaryCopyWith(_LedgerSummary value, $Res Function(_LedgerSummary) _then) = __$LedgerSummaryCopyWithImpl;
@override @useResult
$Res call({
 int inCents, int outCents, int balanceCents, int entryCount, int? duesUnpaidCents
});




}
/// @nodoc
class __$LedgerSummaryCopyWithImpl<$Res>
    implements _$LedgerSummaryCopyWith<$Res> {
  __$LedgerSummaryCopyWithImpl(this._self, this._then);

  final _LedgerSummary _self;
  final $Res Function(_LedgerSummary) _then;

/// Create a copy of LedgerSummary
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? inCents = null,Object? outCents = null,Object? balanceCents = null,Object? entryCount = null,Object? duesUnpaidCents = freezed,}) {
  return _then(_LedgerSummary(
inCents: null == inCents ? _self.inCents : inCents // ignore: cast_nullable_to_non_nullable
as int,outCents: null == outCents ? _self.outCents : outCents // ignore: cast_nullable_to_non_nullable
as int,balanceCents: null == balanceCents ? _self.balanceCents : balanceCents // ignore: cast_nullable_to_non_nullable
as int,entryCount: null == entryCount ? _self.entryCount : entryCount // ignore: cast_nullable_to_non_nullable
as int,duesUnpaidCents: freezed == duesUnpaidCents ? _self.duesUnpaidCents : duesUnpaidCents // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

/// @nodoc
mixin _$LedgerFilter {

 LedgerDirection? get direction; LedgerCategory? get category; bool get showRemoved;
/// Create a copy of LedgerFilter
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LedgerFilterCopyWith<LedgerFilter> get copyWith => _$LedgerFilterCopyWithImpl<LedgerFilter>(this as LedgerFilter, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LedgerFilter;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerFilter&&(identical(other.direction, _this.direction) || other.direction == _this.direction)&&(identical(other.category, _this.category) || other.category == _this.category)&&(identical(other.showRemoved, _this.showRemoved) || other.showRemoved == _this.showRemoved));
}


@override
int get hashCode {
  final _this = this as LedgerFilter;
  return Object.hash(runtimeType,_this.direction,_this.category,_this.showRemoved);
}

@override
String toString() {
  final _this = this as LedgerFilter;
  return 'LedgerFilter(direction: ${_this.direction}, category: ${_this.category}, showRemoved: ${_this.showRemoved})';
}


}

/// @nodoc
abstract mixin class $LedgerFilterCopyWith<$Res>  {
  factory $LedgerFilterCopyWith(LedgerFilter value, $Res Function(LedgerFilter) _then) = _$LedgerFilterCopyWithImpl;
@useResult
$Res call({
 LedgerDirection? direction, LedgerCategory? category, bool showRemoved
});




}
/// @nodoc
class _$LedgerFilterCopyWithImpl<$Res>
    implements $LedgerFilterCopyWith<$Res> {
  _$LedgerFilterCopyWithImpl(this._self, this._then);

  final LedgerFilter _self;
  final $Res Function(LedgerFilter) _then;

/// Create a copy of LedgerFilter
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? direction = freezed,Object? category = freezed,Object? showRemoved = null,}) {
  return _then(LedgerFilter(
direction: freezed == direction ? _self.direction : direction // ignore: cast_nullable_to_non_nullable
as LedgerDirection?,category: freezed == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as LedgerCategory?,showRemoved: null == showRemoved ? _self.showRemoved : showRemoved // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [LedgerFilter].
extension LedgerFilterPatterns on LedgerFilter {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LedgerFilter value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LedgerFilter() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LedgerFilter value)  $default,){
final _that = this;
switch (_that) {
case _LedgerFilter():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LedgerFilter value)?  $default,){
final _that = this;
switch (_that) {
case _LedgerFilter() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( LedgerDirection? direction,  LedgerCategory? category,  bool showRemoved)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LedgerFilter() when $default != null:
return $default(_that.direction,_that.category,_that.showRemoved);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( LedgerDirection? direction,  LedgerCategory? category,  bool showRemoved)  $default,) {final _that = this;
switch (_that) {
case _LedgerFilter():
return $default(_that.direction,_that.category,_that.showRemoved);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( LedgerDirection? direction,  LedgerCategory? category,  bool showRemoved)?  $default,) {final _that = this;
switch (_that) {
case _LedgerFilter() when $default != null:
return $default(_that.direction,_that.category,_that.showRemoved);case _:
  return null;

}
}

}

/// @nodoc


class _LedgerFilter extends LedgerFilter {
  const _LedgerFilter({this.direction, this.category, this.showRemoved = false}): super._();
  

@override final  LedgerDirection? direction;
@override final  LedgerCategory? category;
@override@JsonKey() final  bool showRemoved;

/// Create a copy of LedgerFilter
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LedgerFilterCopyWith<_LedgerFilter> get copyWith => __$LedgerFilterCopyWithImpl<_LedgerFilter>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerFilter&&(identical(other.direction, direction) || other.direction == direction)&&(identical(other.category, category) || other.category == category)&&(identical(other.showRemoved, showRemoved) || other.showRemoved == showRemoved));
}


@override
int get hashCode {
    return Object.hash(runtimeType,direction,category,showRemoved);
}

@override
String toString() {
    return 'LedgerFilter(direction: $direction, category: $category, showRemoved: $showRemoved)';
}


}

/// @nodoc
abstract mixin class _$LedgerFilterCopyWith<$Res> implements $LedgerFilterCopyWith<$Res> {
  factory _$LedgerFilterCopyWith(_LedgerFilter value, $Res Function(_LedgerFilter) _then) = __$LedgerFilterCopyWithImpl;
@override @useResult
$Res call({
 LedgerDirection? direction, LedgerCategory? category, bool showRemoved
});




}
/// @nodoc
class __$LedgerFilterCopyWithImpl<$Res>
    implements _$LedgerFilterCopyWith<$Res> {
  __$LedgerFilterCopyWithImpl(this._self, this._then);

  final _LedgerFilter _self;
  final $Res Function(_LedgerFilter) _then;

/// Create a copy of LedgerFilter
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? direction = freezed,Object? category = freezed,Object? showRemoved = null,}) {
  return _then(_LedgerFilter(
direction: freezed == direction ? _self.direction : direction // ignore: cast_nullable_to_non_nullable
as LedgerDirection?,category: freezed == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as LedgerCategory?,showRemoved: null == showRemoved ? _self.showRemoved : showRemoved // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$LedgerExportRange {

 String? get from; String? get to;
/// Create a copy of LedgerExportRange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LedgerExportRangeCopyWith<LedgerExportRange> get copyWith => _$LedgerExportRangeCopyWithImpl<LedgerExportRange>(this as LedgerExportRange, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LedgerExportRange;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerExportRange&&(identical(other.from, _this.from) || other.from == _this.from)&&(identical(other.to, _this.to) || other.to == _this.to));
}


@override
int get hashCode {
  final _this = this as LedgerExportRange;
  return Object.hash(runtimeType,_this.from,_this.to);
}

@override
String toString() {
  final _this = this as LedgerExportRange;
  return 'LedgerExportRange(from: ${_this.from}, to: ${_this.to})';
}


}

/// @nodoc
abstract mixin class $LedgerExportRangeCopyWith<$Res>  {
  factory $LedgerExportRangeCopyWith(LedgerExportRange value, $Res Function(LedgerExportRange) _then) = _$LedgerExportRangeCopyWithImpl;
@useResult
$Res call({
 String? from, String? to
});




}
/// @nodoc
class _$LedgerExportRangeCopyWithImpl<$Res>
    implements $LedgerExportRangeCopyWith<$Res> {
  _$LedgerExportRangeCopyWithImpl(this._self, this._then);

  final LedgerExportRange _self;
  final $Res Function(LedgerExportRange) _then;

/// Create a copy of LedgerExportRange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? from = freezed,Object? to = freezed,}) {
  return _then(LedgerExportRange(
from: freezed == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String?,to: freezed == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [LedgerExportRange].
extension LedgerExportRangePatterns on LedgerExportRange {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LedgerExportRange value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LedgerExportRange() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LedgerExportRange value)  $default,){
final _that = this;
switch (_that) {
case _LedgerExportRange():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LedgerExportRange value)?  $default,){
final _that = this;
switch (_that) {
case _LedgerExportRange() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? from,  String? to)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LedgerExportRange() when $default != null:
return $default(_that.from,_that.to);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? from,  String? to)  $default,) {final _that = this;
switch (_that) {
case _LedgerExportRange():
return $default(_that.from,_that.to);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? from,  String? to)?  $default,) {final _that = this;
switch (_that) {
case _LedgerExportRange() when $default != null:
return $default(_that.from,_that.to);case _:
  return null;

}
}

}

/// @nodoc


class _LedgerExportRange extends LedgerExportRange {
  const _LedgerExportRange({this.from, this.to}): super._();
  

@override final  String? from;
@override final  String? to;

/// Create a copy of LedgerExportRange
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LedgerExportRangeCopyWith<_LedgerExportRange> get copyWith => __$LedgerExportRangeCopyWithImpl<_LedgerExportRange>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerExportRange&&(identical(other.from, from) || other.from == from)&&(identical(other.to, to) || other.to == to));
}


@override
int get hashCode {
    return Object.hash(runtimeType,from,to);
}

@override
String toString() {
    return 'LedgerExportRange(from: $from, to: $to)';
}


}

/// @nodoc
abstract mixin class _$LedgerExportRangeCopyWith<$Res> implements $LedgerExportRangeCopyWith<$Res> {
  factory _$LedgerExportRangeCopyWith(_LedgerExportRange value, $Res Function(_LedgerExportRange) _then) = __$LedgerExportRangeCopyWithImpl;
@override @useResult
$Res call({
 String? from, String? to
});




}
/// @nodoc
class __$LedgerExportRangeCopyWithImpl<$Res>
    implements _$LedgerExportRangeCopyWith<$Res> {
  __$LedgerExportRangeCopyWithImpl(this._self, this._then);

  final _LedgerExportRange _self;
  final $Res Function(_LedgerExportRange) _then;

/// Create a copy of LedgerExportRange
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? from = freezed,Object? to = freezed,}) {
  return _then(_LedgerExportRange(
from: freezed == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String?,to: freezed == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
