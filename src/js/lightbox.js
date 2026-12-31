// The photo viewer: shows a photo whole, in a full-screen <dialog>.
// - A stream photo (a.lightbox) opens on its own.
// - An album page's photo (a.mosaic__link) opens with its caption, and previous
//   and next. A link to #photo-N opens the viewer on that photo.
// Without JavaScript, or with a modifier key held, the links work as links.
(() => {
  const SWIPE = 50; // px
  let viewer = null; // { photos, at, show, move } while open

  const make = (tag, props = {}) => Object.assign(document.createElement(tag), props);

  function open(link) {
    const album = link.closest(".mosaic");
    const photos = album ? [...album.querySelectorAll("a.mosaic__link")] : [link];
    const dialog = make("dialog", { className: "lightbox-dialog" });
    const text = make("p");
    text.setAttribute("aria-live", "polite");
    const close = make("button", { type: "button", textContent: "Close" });
    const previous = make("button", { type: "button", textContent: "Previous" });
    const next = make("button", { type: "button", textContent: "Next" });
    const bar = make("div", { className: "lightbox-bar" });
    bar.append(...(photos.length > 1 ? [text, previous, next, close] : [close]));
    dialog.append(make("picture"), bar);

    const move = (by) => { if (photos.length > 1) show(viewer.at + by); };
    viewer = { photos, at: 0, show, move };
    show(photos.indexOf(link));

    function show(index) {
      viewer.at = (index + photos.length) % photos.length;
      const current = photos[viewer.at];
      const picture = current.querySelector("picture").cloneNode(true);
      picture.querySelectorAll("source, img").forEach((el) => el.setAttribute("sizes", "100vw"));
      const img = picture.querySelector("img");
      img.removeAttribute("loading");
      dialog.querySelector("picture").replaceWith(picture);
      dialog.setAttribute("aria-label", img.alt);
      const caption = current.closest("figure")?.querySelector("figcaption")?.textContent ?? "";
      text.textContent = [`${viewer.at + 1} / ${photos.length}`, caption].filter(Boolean).join("  ");
    }

    previous.addEventListener("click", () => move(-1));
    next.addEventListener("click", () => move(1));
    close.addEventListener("click", () => dialog.close());

    // A one-finger sideways swipe moves. Neither a swipe nor a pinch may also
    // count as the tap that closes, so clicks just after one are ignored. When
    // zoomed in, one finger pans instead.
    let start = null;
    let pinched = false;
    let ignoreUntil = 0;
    dialog.addEventListener("touchstart", (event) => {
      pinched = event.touches.length > 1;
      start = pinched || window.visualViewport?.scale > 1.01 ? null : event.touches[0];
    }, { passive: true });
    dialog.addEventListener("touchend", (event) => {
      if (pinched) ignoreUntil = event.timeStamp + 500;
      if (!start) return;
      const x = event.changedTouches[0].clientX - start.clientX;
      const y = event.changedTouches[0].clientY - start.clientY;
      start = null;
      if (Math.abs(x) <= SWIPE || Math.abs(x) <= Math.abs(y)) return;
      ignoreUntil = event.timeStamp + 500;
      move(x < 0 ? 1 : -1);
    });
    dialog.addEventListener("touchcancel", () => { start = null; });
    dialog.addEventListener("click", (event) => { // the photo or the space around it
      if (!event.target.closest(".lightbox-bar") && event.timeStamp > ignoreUntil) dialog.close();
    });

    // Going to #photo-N as the page loads can take focus from the viewer after
    // it opens. Put it back, so screen readers and Tab stay in the viewer.
    dialog.addEventListener("focusout", () => setTimeout(() => {
      if (dialog.open && document.activeElement === document.body) close.focus();
    }));

    dialog.addEventListener("close", () => {
      const last = photos[viewer.at];
      viewer = null;
      dialog.remove();
      last.focus();
    });
    document.body.append(dialog);
    dialog.showModal();
    close.focus();
  }

  document.addEventListener("click", (event) => {
    const link = event.target.closest("a.lightbox, a.mosaic__link");
    if (!link || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    open(link);
  });

  // On the document, not the dialog: focus can briefly be outside it.
  document.addEventListener("keydown", (event) => {
    if (!viewer || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    if (event.key === "ArrowLeft") viewer.move(-1);
    if (event.key === "ArrowRight") viewer.move(1);
  });

  function openFromHash() {
    if (!/^#photo-\d+$/.test(location.hash)) return;
    const link = document.getElementById(location.hash.slice(1))?.querySelector("a.mosaic__link");
    if (!link) return;
    if (viewer) viewer.show(viewer.photos.indexOf(link));
    else open(link);
  }
  window.addEventListener("hashchange", openFromHash);
  openFromHash();
})();
