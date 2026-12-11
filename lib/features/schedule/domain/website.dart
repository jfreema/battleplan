import 'package:battleplan/core/constants.g.dart';

// An event's website (#185, the owner 2026-12-11: "add a field called
// "website" that can be added to events. It should be a hyperlink URL that
// can open to the device's default browser. Only show it on the events
// card if it is used."): a web address, http or https only. The rules
// (`validEvent`) and the server (`isWebsite`,
// functions/src/schedule/website.ts) check a saved one the same way, and
// functions/test/unit/fixtures/website_vectors.json holds all three to it.

/// A web address as it's kept: "http://" or "https://", then a host of
/// plain letters, digits, hyphens and dots with a dot in it, a port if
/// any, and a path, query or fragment with no spaces. Nothing else opens
/// from an event: no "mailto:", "tel:" or "javascript:", no "name@host"
/// that reads as one site and opens another, and no host in look-alike
/// letters from another alphabet.
final _website = RegExp(
  r'^https?://[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+(?::[0-9]{1,5})?(?:[/?#]\S*)?$',
);

/// What's typed in the Website box as the link it saves: trimmed, with
/// "https://" put before an address typed without it ("example.com/cup"),
/// and a typed "HTTPS://" in small letters. '' when nothing is typed.
/// [isWebsite] says whether the result can be kept.
String websiteFrom(String typed) {
  final text = typed.trim();
  if (text.isEmpty) return '';
  final scheme = RegExp('^(https?)://', caseSensitive: false).firstMatch(text);
  if (scheme == null) return 'https://$text';
  return '${scheme.group(1)!.toLowerCase()}://${text.substring(scheme.end)}';
}

/// Whether [link] is a web address an event can keep: [_website]'s shape,
/// no longer than [Limits.eventWebsiteMax], and one the device can open.
bool isWebsite(String link) {
  if (link.length > Limits.eventWebsiteMax || !_website.hasMatch(link)) {
    return false;
  }
  return Uri.tryParse(link)?.host.isNotEmpty ?? false;
}

/// A stored `website` as the link to show and open, or null: none saved,
/// or something no app of ours would have written, which is never opened.
String? websiteOf(Object? stored) =>
    stored is String && isWebsite(stored) ? stored : null;

/// [link] as the event's page writes it: without "https://", and without
/// the slash after a bare host ("example.com").
String websiteLabel(String link) {
  final shown = link.replaceFirst(RegExp('^https?://'), '');
  return shown.indexOf('/') == shown.length - 1
      ? shown.substring(0, shown.length - 1)
      : shown;
}
