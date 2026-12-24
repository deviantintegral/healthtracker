import Foundation

/// The JavaScript `MenuPageRenderer` runs in a page.
enum MenuPageScripts {
    /// Runs before the page's own scripts. Off screen, WebKit never calls
    /// `requestAnimationFrame`, so a page that draws with it would stay empty.
    /// And a page nobody sees shouldn't play a video or its sound.
    static let preparation = """
        window.requestAnimationFrame = callback => setTimeout(() => callback(performance.now()), 16);
        window.cancelAnimationFrame = id => clearTimeout(id);
        document.addEventListener("play", event => { event.target.muted = true; event.target.pause(); }, true);
        """

    /// How much text the page holds, shown or not; 0 while it shows none.
    static let textLength = """
        const body = document.body;
        const shown = body ? body.innerText.trim().length : 0;
        return shown ? shown + body.textContent.length : 0;
        """

    /// What both scripts below agree is hidden.
    private static let visibility = """
        const notContent = new Set(["SCRIPT", "STYLE", "NOSCRIPT", "TEMPLATE"]);
        const isNotContent = element => notContent.has(element.tagName.toUpperCase());

        // The box, when the element cuts off what doesn't fit in it.
        function cuttingBox(element, style) {
          if (style.display === "none" || style.display === "inline" || style.display === "contents") return null;
          if (style.overflowX === "visible" && style.overflowY === "visible") return null;
          return element.getBoundingClientRect();
        }

        // Text for screen readers only: clipped to nothing, or to about a pixel.
        function isForScreenReaders(element, style) {
          const clip = /^rect\\((.*)\\)$/.exec(style.clip);
          if (clip && (style.position === "absolute" || style.position === "fixed")) {
            const [top, right, bottom, left] = clip[1].split(/[ ,]+/).map(parseFloat);
            if (right - left < 2 || bottom - top < 2) return true;
          }
          if (/^(inset\\((5\\d|[6-9]\\d|100)(\\.\\d+)?%|circle\\(0)/.test(style.clipPath)) return true;
          const box = cuttingBox(element, style);
          return box !== null && box.width < 2 && box.height < 2;
        }

        // A section folded to no height or width, or a closed <details>.
        function isCollapsed(element, style) {
          if (element.tagName === "DETAILS" && !element.open) return true;
          if (style.contentVisibility === "hidden") return true;
          const box = cuttingBox(element, style);
          return box !== null && (box.width < 2 || box.height < 2);
        }
        """

    /// Returns `MenuPageRenderer.PageText` as JSON: every run of text the page
    /// shows, in document coordinates. Text that wraps gives a run per line.
    ///
    /// Table cells are first set apart and kept from wrapping, with a row's
    /// numbers level with the first line of its name: the reader joins text
    /// that is about a space apart, as a PDF's words are, and a page's columns
    /// can be as close as that. Text also keeps its stated size, which iOS
    /// enlarges unevenly on a page wider than the screen.
    static let visibleText = visibility + """

        // A page's content security policy can block a <style> element, but
        // not this.
        const spacing = new CSSStyleSheet();
        spacing.replaceSync(`
          * { -webkit-text-size-adjust: 100% !important; }
          table { table-layout: auto !important; }
          th, td { white-space: nowrap !important; max-width: none !important; padding-left: 1.5em !important; padding-right: 1.5em !important; }
          td { vertical-align: top !important; }`);
        document.adoptedStyleSheets = [...document.adoptedStyleSheets, spacing];

        const known = new Map();
        function hides(element) {
          if (!element || element === document.body || element === document.documentElement) return false;
          if (known.has(element)) return known.get(element);
          let hidden = isNotContent(element) || hides(element.parentElement);
          if (!hidden) {
            const style = getComputedStyle(element);
            const parent = element.parentElement;
            const isSummary = parent && parent.tagName === "DETAILS" && element === parent.querySelector(":scope > summary");
            hidden = isForScreenReaders(element, style)
              || (element.tagName !== "DETAILS" && isCollapsed(element, style))
              || (parent && parent.tagName === "DETAILS" && !parent.open && !isSummary);
          }
          known.set(element, hidden);
          return hidden;
        }

        const range = document.createRange();
        // The boxes of part of a text node, without empty ones.
        function boxes(node, start, end) {
          range.setStart(node, start);
          range.setEnd(node, end);
          return [...range.getClientRects()].filter(box => box.width > 0 && box.height > 0);
        }

        const runs = [];
        const round = value => Math.round(value * 10) / 10;
        function add(text, box) {
          const x = box.left + scrollX, y = box.top + scrollY;
          if (box.width < 2 || box.height < 2 || x + box.width <= 0 || y + box.height <= 0) return;
          runs.push({ text, x: round(x), y: round(y), width: round(box.width), height: round(box.height) });
        }

        const walker = document.createTreeWalker(document.body ?? document.documentElement, NodeFilter.SHOW_TEXT);
        while (walker.nextNode() && runs.length <= limit) {
          const node = walker.currentNode, parent = node.parentElement;
          const words = [...node.data.matchAll(/\\S+/g)];
          if (!words.length || hides(parent) || getComputedStyle(parent).visibility !== "visible") continue;
          const last = words[words.length - 1];
          const whole = boxes(node, words[0].index, last.index + last[0].length);
          if (whole.length === 1) {
            add(words.map(word => word[0]).join(" "), whole[0]);
            continue;
          }
          let line = null;
          for (const word of words) {
            const box = boxes(node, word.index, word.index + word[0].length)[0];
            if (!box) continue;
            // The next word on the same line, or stacked on it in turned text.
            const sameLine = line && Math.abs(line.box.top - box.top) < 1 && box.left >= line.box.left;
            const sameColumn = line && Math.abs(line.box.left - box.left) < 1 && box.height > box.width && line.box.height > line.box.width;
            if (sameLine || sameColumn) {
              const left = Math.min(line.box.left, box.left), top = Math.min(line.box.top, box.top);
              const right = Math.max(line.box.right, box.right), bottom = Math.max(line.box.bottom, box.bottom);
              line = { text: line.text + " " + word[0], box: new DOMRect(left, top, right - left, bottom - top) };
            } else {
              if (line) add(line.text, line.box);
              line = { text: word[0], box };
            }
          }
          if (line) add(line.text, line.box);
        }
        return JSON.stringify({ title: document.title, runs });
        """

    /// Opens hidden sections that mention nutrition, without a click, and
    /// returns how many. Text for screen readers stays hidden.
    static let revealNutrition = visibility + """

        const nutrition = /calorie|\\bkcal\\b|\\bfat\\b|sodium|protein|protéine|énergie|energy|lipide|\\bgras\\b|matières grasses/i;
        let count = 0;
        // In document order, so an opened section's own sections are measured
        // once it has a size.
        for (const element of document.body?.querySelectorAll("*") ?? []) {
          if (isNotContent(element)) continue;
          const style = getComputedStyle(element);
          const isHidden = style.display === "none" || style.visibility !== "visible";
          if (!isHidden && !isCollapsed(element, style)) continue;
          if (isForScreenReaders(element, style) || !nutrition.test(element.textContent)) continue;
          const set = (name, value) => element.style.setProperty(name, value, "important");
          if (element.tagName === "DETAILS") element.open = true;
          element.removeAttribute("hidden");
          set("transition", "none");
          set("animation", "none");
          if (style.display === "none") {
            // The element's own kind of box, such as a table row.
            set("display", "revert");
            if (style.display === "none") set("display", "block");
          }
          set("visibility", "visible");
          set("content-visibility", "visible");
          set("overflow", "visible");
          for (const name of ["width", "height"]) {
            set(name, "auto");
            set("max-" + name, "none");
          }
          // Overlays would all open on the same spot.
          if (style.position === "absolute" || style.position === "fixed") set("position", "static");
          count += 1;
        }
        return count;
        """
}
