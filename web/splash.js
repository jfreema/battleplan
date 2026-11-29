// Fades the loading screen out once Flutter draws its first frame. In a file
// of its own, not inline in index.html, so the app's Content-Security-Policy
// needs no exception for it (#5).
window.addEventListener('flutter-first-frame', function () {
  var s = document.getElementById('splash');
  if (!s) return;
  s.style.opacity = '0';
  setTimeout(function () { s.remove(); }, 250);
});
