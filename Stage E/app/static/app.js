// Pick-lists for foreign keys: while the user types a name, ask the server
// for matching names and show them in the list under the field.
document.querySelectorAll("input[data-lookup]").forEach(function (input) {
  var list = document.getElementById(input.getAttribute("list"));
  var timer = null;
  function load() {
    fetch(input.dataset.lookup + "?q=" + encodeURIComponent(input.value))
      .then(function (r) { return r.json(); })
      .then(function (items) {
        list.innerHTML = "";
        items.forEach(function (text) {
          var opt = document.createElement("option");
          opt.value = text;
          list.appendChild(opt);
        });
      });
  }
  input.addEventListener("input", function () {
    if (/\(#\d+\)\s*$/.test(input.value)) return;   // a value was picked
    clearTimeout(timer);
    timer = setTimeout(load, 200);
  });
  input.addEventListener("focus", function () { if (!list.children.length) load(); });
});
