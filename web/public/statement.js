// Customer statement page. The token travels in the URL fragment (after #),
// which browsers never send to the web server; this script posts it only to
// the get_statement function. Every value from the server is inserted with
// textContent, so names and notes cannot inject markup.
(function () {
  'use strict';

  var TOKEN_PATTERN = /^[A-Za-z0-9_-]{43}$/;
  var root = document.getElementById('statement');
  var config = window.REMINDAM_CONFIG || {};
  var token = decodeURIComponent((location.hash || '').slice(1));

  function el(tag, text, className) {
    var node = document.createElement(tag);
    if (text !== undefined && text !== null) node.textContent = text;
    if (className) node.className = className;
    return node;
  }

  function show(message) {
    root.replaceChildren(el('div', null, 'card'));
    root.firstChild.appendChild(el('p', message));
  }

  // Integer kobo to "₦12,750.50" without floating point rounding.
  function naira(kobo) {
    var negative = kobo < 0;
    var abs = Math.abs(kobo);
    var whole = String(Math.floor(abs / 100)).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    var rest = abs % 100;
    return (negative ? '−' : '') + '₦' + whole + (rest ? '.' + String(rest).padStart(2, '0') : '');
  }

  // Lagos is UTC+1 all year.
  function lagos(ms) {
    var d = new Date(ms + 3600000);
    var months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    var hh = String(d.getUTCHours()).padStart(2, '0');
    var mm = String(d.getUTCMinutes()).padStart(2, '0');
    return d.getUTCDate() + ' ' + months[d.getUTCMonth()] + ' ' + d.getUTCFullYear() + ', ' + hh + ':' + mm;
  }

  // cursor is null for the first page, then the nextCursor the server sent
  // with the previous page, passed back unchanged.
  function fetchPage(cursor) {
    return fetch(config.supabaseUrl.replace(/\/$/, '') + '/rest/v1/rpc/get_statement', {
      method: 'POST',
      headers: {
        'apikey': config.publishableKey,
        'Authorization': 'Bearer ' + config.publishableKey,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({ p_token: token, p_limit: 50, p_cursor: cursor }),
      cache: 'no-store',
      credentials: 'omit',
      referrerPolicy: 'no-referrer'
    }).then(function (res) {
      if (!res.ok) throw new Error('status ' + res.status);
      return res.json();
    });
  }

  function render(s) {
    root.replaceChildren();
    root.appendChild(el('h1', s.shopName));
    root.appendChild(el('p', 'Statement for ' + s.customerName));

    var card = el('div', null, 'card');
    var b = s.balanceKobo;
    card.appendChild(el('p', b > 0 ? 'You owe' : b < 0 ? 'Your credit with the shop' : 'Balance', 'label'));
    card.appendChild(el('p', b === 0 ? 'Settled' : naira(Math.abs(b)), 'amount'));
    card.appendChild(el('p', 'Last updated ' + lagos(Date.parse(s.lastUpdated)) +
      '. Anything the shop recorded after that is not shown yet.', 'muted'));
    root.appendChild(card);

    root.appendChild(el('h2', 'History'));
    var list = el('ul', null, 'entries');
    root.appendChild(list);
    appendEntries(list, s.entries);

    if (s.hasMore && s.nextCursor) {
      var cursor = s.nextCursor;
      var more = el('button', 'Show older entries', 'more');
      more.type = 'button';
      more.addEventListener('click', function () {
        more.disabled = true;
        fetchPage(cursor).then(function (next) {
          if (!next) { more.remove(); return; }
          appendEntries(list, next.entries);
          if (next.hasMore && next.nextCursor) {
            cursor = next.nextCursor;
            more.disabled = false;
          } else {
            more.remove();
          }
        }).catch(function () { more.disabled = false; });
      });
      root.appendChild(more);
    }

    root.appendChild(el('p', 'Anyone who has this link can see this statement. ' +
      'If something looks wrong, contact the shop.', 'muted'));
  }

  function appendEntries(list, entries) {
    entries.forEach(function (e) {
      var item = el('li');
      var label = e.type === 'credit' ? 'Credit' : e.type === 'paid' ? 'Paid' : 'Correction';
      var head = el('p', null, 'entry-head');
      head.appendChild(el('span', label + (e.cancelled ? ' (cancelled)' : '')));
      var sign = e.effectKobo >= 0 ? '+' : '−';
      head.appendChild(el('span', sign + naira(e.amountKobo), e.cancelled ? 'amount-small cancelled' : 'amount-small'));
      item.appendChild(head);
      item.appendChild(el('p', lagos(e.recordedAt), 'muted'));
      if (e.note) item.appendChild(el('p', e.note));
      list.appendChild(item);
    });
  }

  if (!config.supabaseUrl || !config.publishableKey) {
    show('Customer statements are not connected yet.');
    return;
  }
  if (!TOKEN_PATTERN.test(token)) {
    show('This statement link is not complete. Ask the shop to send it again.');
    return;
  }
  fetchPage(null).then(function (s) {
    if (!s) show('This link is not valid or the shop has turned it off. Ask the shop for a new one.');
    else render(s);
  }).catch(function () {
    show('The statement could not load. Check your internet connection and try again.');
  });
})();
