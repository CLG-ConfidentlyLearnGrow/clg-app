// Summary: turns a CLG document kept in the app (such as the Child Safe
// Policy or the Staff Code of Conduct) into a PDF (Carla's notes, 21 Dec
// 2026: clicking these documents on the Child safety page opens the PDF).
// The PDF is made fresh from the wording saved in the app each time, so when
// the owner pastes in and approves the final wording, the PDF changes with
// it. The wording is simple Markdown (the same as ContractText reads):
// # headings, paragraphs, bullet and numbered lists, tables, quotes,
// **bold**, *italic* and [links](https://...).
//   * Paragraphs and lists are justified, and tables are not (Carla's style
//     rule for official documents, 21 Dec 2026).
//   * Links stay clickable in the PDF. Links to pages in this app become full
//     web addresses (for example https://app.clgtutoring.com/policies/...).
//   * Every page has a footer with the document's name and "Page x of y".
//   * The text is in Poppins, CLG's brand font (Carla, 27 Dec 2026). Only
//     the letters used are packed into the PDF, so it stays small.
//   * Several linked words in a row with the same address are one link,
//     underlined as one (Carla, 27 Dec 2026).
//
import "server-only"; // Stops this file being sent to the browser.

import { readFile } from "node:fs/promises"; // Reads the font files from the app's own folder.
import path from "node:path"; // Builds the font files' paths.
import fontkit from "@pdf-lib/fontkit"; // Lets the PDF maker use a real font file (Poppins) instead of a built-in one.
import { PDFDocument, PDFString, rgb, type PDFFont, type PDFPage } from "pdf-lib"; // The PDF maker, its strings (for link addresses), colours and types.

// What goes into the PDF.
export type PolicyPdfDetails = { // the details:
  title: string; // the document's name, e.g. "CLG Child Safe Policy",
  body: string; // its wording (Markdown),
  approved: boolean; // whether the owner has approved it (a draft gets a "Draft" note),
  updatedOn: string; // when it was last changed, in words,
  siteUrl: string; // the app's web address, for turning app links into full addresses,
  logo: Uint8Array | null; // CLG's logo (PNG), if it could be read.
}; // End of the shape.

// CLG's brand colours as PDF colours.
const BRONZE = rgb(0xa8 / 255, 0x81 / 255, 0x5b / 255); // bronze #a8815b
const CHARCOAL = rgb(0x41 / 255, 0x40 / 255, 0x42 / 255); // charcoal #414042
const SAND = rgb(0xed / 255, 0xe8 / 255, 0xe4 / 255); // sand #ede8e4
const LINK = rgb(0x11 / 255, 0x5e / 255, 0x59 / 255); // teal for links, like the app's links
const GREY = rgb(0.45, 0.45, 0.45); // grey for the footer
const AMBER = rgb(0.99, 0.95, 0.85); // pale amber behind the draft note

// The page and its margins (A4, in points: 72 points to an inch).
const PAGE_W = 595; // A4 width.
const PAGE_H = 842; // A4 height.
const MARGIN = 56; // The space around the text (about 2 cm).
const BOTTOM = 64; // The lowest the text goes (room for the footer below it).
const TEXT_W = PAGE_W - MARGIN * 2; // How wide a line of text can be.

// The four fonts a run of text can use.
type Fonts = { regular: PDFFont; bold: PDFFont; italic: PDFFont; boldItalic: PDFFont }; // plain, bold, italic, and both.

// A piece of text with one look: plain, bold or italic, and perhaps a link.
type Run = { text: string; bold: boolean; italic: boolean; href: string | null }; // the words, the look and the link (if any).

// A piece of a word as it will be drawn.
type Piece = { text: string; font: PDFFont; width: number; href: string | null }; // the letters, the font, how wide they are, and the link.

// A word: one or more pieces with no space between them (for example a bold word and the comma after it).
type Word = { pieces: Piece[]; width: number }; // the pieces and their total width.

// One line of words, ready to draw.
type Line = { words: Word[]; width: number }; // the words and their width (with normal spaces).

// A link's clickable area, kept until the end so it can be added to its page.
type LinkBox = { page: PDFPage; x: number; y: number; w: number; h: number; url: string }; // the page, the box and the address.

// The Poppins font files (kept in the app, with their free licence, OFL.txt).
const FONT_DIR = path.join(process.cwd(), "src", "assets", "fonts"); // Where they are.

// Reads one font file's bytes.
const fontFile = (name: string) => readFile(path.join(FONT_DIR, `${name}.ttf`)); // e.g. "Poppins-Regular".

// Swaps characters the font cannot draw for ones it can.
function cleaner(font: PDFFont): (text: string) => string { // Takes a font, gives back a cleaning function.
  const known = new Set(font.getCharacterSet()); // Every character the font can draw.
  const swaps: Record<string, string> = { "\u2192": "->", "\u2190": "<-", "\u2265": ">=", "\u2264": "<=", "\u2713": "Yes", "\u2717": "No", "\u00A0": " ", "\u2011": "-", "\u2212": "-" }; // Common ones and what to use instead.
  return (text: string) => Array.from(text).map((c) => (known.has(c.codePointAt(0) ?? 0) ? c : swaps[c] ?? "")).join(""); // Keeps drawable characters, swaps the common others, and drops the rest.
} // End of cleaner.

// Removes Markdown's backslash escapes (for example \[ becomes [).
function unescape(text: string): string { // Takes some text.
  return text.replace(/\\([\\`*_{}[\]()#+\-.!|>~])/g, "$1"); // Drops the backslash before any character Markdown lets you escape.
} // End of unescape.

// Turns a link into a full, safe web address, or nothing if it is not safe.
function fullUrl(href: string, site: string): string | null { // Takes the link and the app's address.
  const h = href.trim(); // Without spaces at the ends.
  if (/^https:\/\//i.test(h)) return h; // A web address: kept as it is.
  if (h.startsWith("/") && !h.startsWith("//")) return `${site}${h}`; // A page in this app: made into a full address.
  if (/^mailto:[^\s]+$/i.test(h) || /^tel:[+\d\s]+$/i.test(h)) return h; // An email address or phone number: kept.
  return null; // Anything else: shown as plain words.
} // End of fullUrl.

// Splits one line's Markdown (bold, italic, links) into runs of text.
function parseInline(text: string, site: string, bold = false, italic = false, href: string | null = null): Run[] { // Takes the text, the app's address, and the look it starts with.
  const runs: Run[] = []; // The runs made so far.
  const pattern = /\*\*([^*]+?)\*\*|\[([^\]]+?)\]\(([^)\s]+)\)|(?<![\w*])\*([^*]+?)\*(?!\w)|(?<!\w)_([^_]+?)_(?!\w)/g; // Bold, links, then italic (with * or _), as ContractText reads them.
  let last = 0; // Where the plain text before the next match starts.
  for (const m of text.matchAll(pattern)) { // Goes through each match:
    if (m.index > last) runs.push({ text: unescape(text.slice(last, m.index)), bold, italic, href }); // the plain text before it,
    if (m[1] !== undefined) runs.push(...parseInline(m[1], site, true, italic, href)); // bold text (which may hold links or italic),
    else if (m[2] !== undefined) runs.push(...parseInline(m[2], site, bold, italic, fullUrl(m[3], site))); // a link (its words, pointing at the full address),
    else runs.push({ text: unescape(m[4] ?? m[5] ?? ""), bold, italic: true, href }); // italic text.
    last = m.index + m[0].length; // Moves past the match.
  } // End of the matches.
  if (last < text.length) runs.push({ text: unescape(text.slice(last)), bold, italic, href }); // The plain text after the last match.
  return runs; // Hands back the runs.
} // End of parseInline.

// Splits a table row like "| a | b |" into its cells.
function cells(row: string): string[] { // Takes the row's text.
  return row.trim().replace(/^\|/, "").replace(/\|$/, "").split(/(?<!\\)\|/).map((c) => c.trim()); // Drops the outer bars, then splits on bars that are not escaped.
} // End of cells.

// Makes the PDF and gives back its bytes.
export async function makePolicyPdf(d: PolicyPdfDetails): Promise<Uint8Array> { // Takes the details.
  const doc = await PDFDocument.create(); // A new, empty PDF.
  doc.registerFontkit(fontkit); // Lets it use the Poppins font files.
  const [regular, bold, italic, boldItalic] = await Promise.all(["Poppins-Regular", "Poppins-Bold", "Poppins-Italic", "Poppins-BoldItalic"].map(fontFile)); // Reads the four font files at once.
  const fonts: Fonts = { // The four fonts (only the letters used are packed in):
    regular: await doc.embedFont(regular, { subset: true }), // plain,
    bold: await doc.embedFont(bold, { subset: true }), // bold,
    italic: await doc.embedFont(italic, { subset: true }), // italic,
    boldItalic: await doc.embedFont(boldItalic, { subset: true }), // bold and italic.
  }; // End of the fonts.
  const clean = cleaner(fonts.regular); // The character cleaner (all four fonts draw the same characters).
  doc.setTitle(clean(d.title)); // The PDF's title (shown in the browser tab).
  doc.setAuthor("CLG Tutoring"); // Who made it.
  doc.setCreator("CLG app"); // What made it.

  const links: LinkBox[] = []; // The clickable link areas, added at the end.
  let page = doc.addPage([PAGE_W, PAGE_H]); // The first page.
  let y = PAGE_H - MARGIN; // Where the next thing is drawn (measured up from the bottom of the page).

  // Starts a new page when the next thing (this tall) will not fit.
  const ensure = (height: number) => { // Takes how much room is needed.
    if (y - height < BOTTOM) { page = doc.addPage([PAGE_W, PAGE_H]); y = PAGE_H - MARGIN; } // Not enough room: a new page, starting at the top.
  }; // End of ensure.

  // Picks the font for a run's look.
  const fontFor = (r: { bold: boolean; italic: boolean }) => (r.bold ? (r.italic ? fonts.boldItalic : fonts.bold) : r.italic ? fonts.italic : fonts.regular); // bold, italic, both or plain.

  // Breaks runs of text into lines that fit a width, at a text size.
  const layout = (runs: Run[], width: number, size: number): Line[] => { // Takes the runs, the width and the size.
    const words: Word[] = []; // Every word, in order.
    let current: Word | null = null; // The word being built.
    for (const r of runs) { // Goes through each run:
      const font = fontFor(r); // its font,
      const parts = clean(r.text).split(/(\s+)/); // its words and the spaces between them,
      for (const part of parts) { // for each word or space:
        if (part === "") continue; // nothing: skip it.
        if (/^\s+$/.test(part)) { current = null; continue; } // a space: the next letters start a new word.
        const piece: Piece = { text: part, font, width: font.widthOfTextAtSize(part, size), href: r.href }; // the piece, measured,
        if (!current) { current = { pieces: [], width: 0 }; words.push(current); } // starts a word if needed,
        current.pieces.push(piece); // adds the piece to the word,
        current.width += piece.width; // and adds its width.
      } // End of the parts.
    } // End of the runs.
    const space = fonts.regular.widthOfTextAtSize(" ", size); // How wide a normal space is.
    const lines: Line[] = []; // The lines made so far.
    let line: Line = { words: [], width: 0 }; // The line being filled.
    for (const w of words) { // Goes through each word:
      const extra = line.words.length ? space + w.width : w.width; // how much wider the line gets with it,
      if (line.words.length && line.width + extra > width) { lines.push(line); line = { words: [], width: 0 }; } // too wide: the word starts the next line,
      if (!line.words.length && w.width > width) { // a single word wider than the whole line (such as a long web address):
        for (const p of w.pieces) { // for each piece of it:
          let chunk = ""; // the letters that fit so far,
          for (const ch of Array.from(p.text)) { // goes letter by letter:
            const next = chunk + ch; // the chunk with this letter,
            if (p.font.widthOfTextAtSize(next, size) > width && chunk) { // too wide:
              lines.push({ words: [{ pieces: [{ ...p, text: chunk, width: p.font.widthOfTextAtSize(chunk, size) }], width: p.font.widthOfTextAtSize(chunk, size) }], width: p.font.widthOfTextAtSize(chunk, size) }); // finishes a line with the chunk,
              chunk = ch; // and starts again with this letter.
            } else chunk = next; // fits: keeps going.
          } // End of the letters.
          if (chunk) { const cw = p.font.widthOfTextAtSize(chunk, size); line = { words: [{ pieces: [{ ...p, text: chunk, width: cw }], width: cw }], width: cw }; } // what is left starts the next line.
        } // End of the pieces.
        continue; // Moves on to the next word.
      } // End of the very long word.
      line.width += line.words.length ? space + w.width : w.width; // adds the word's width (and a space before it, if not first),
      line.words.push(w); // and adds the word.
    } // End of the words.
    if (line.words.length) lines.push(line); // The last line.
    return lines; // Hands back the lines.
  }; // End of layout.

  // Draws one line at a place, justified (spread to the full width) or not.
  // Linked words in a row with the same address become one link: one
  // underline (across the spaces too) and one clickable area.
  const drawLine = (target: PDFPage, line: Line, x: number, baseline: number, size: number, width: number, justify: boolean) => { // Takes the page, the line, where, the size, the width, and whether to justify.
    const space = fonts.regular.widthOfTextAtSize(" ", size); // How wide a normal space is.
    const gaps = line.words.length - 1; // How many spaces are on the line.
    const spread = justify && gaps > 0 ? (width - line.width) / gaps : 0; // How much to add to each space to fill the width.
    const gap = space + (spread > space * 4 ? 0 : spread); // The space to use (left as normal if spreading would leave big holes).
    let link: { url: string; start: number; end: number } | null = null; // The link being drawn (its address, where it starts and ends).
    // Finishes the link being drawn: underlines it and keeps its clickable area.
    const endLink = () => { // No inputs.
      if (!link) return; // No link: nothing to do.
      target.drawLine({ start: { x: link.start, y: baseline - 1.5 }, end: { x: link.end, y: baseline - 1.5 }, thickness: 0.5, color: LINK }); // one underline for the whole link,
      links.push({ page: target, x: link.start, y: baseline - 3, w: link.end - link.start, h: size + 3, url: link.url }); // and one clickable area.
      link = null; // Ready for the next one.
    }; // End of endLink.
    let cx = x; // Where the next word starts.
    for (const w of line.words) { // For each word:
      for (const p of w.pieces) { // for each piece of it:
        target.drawText(p.text, { x: cx, y: baseline, size, font: p.font, color: p.href ? LINK : CHARCOAL }); // draws the letters (teal for links),
        if (p.href && link && link.url === p.href) link.end = cx + p.width; // the same link carries on: stretches it,
        else { endLink(); if (p.href) link = { url: p.href, start: cx, end: cx + p.width }; } // otherwise finishes any link and starts a new one if this piece is linked.
        cx += p.width; // moves past the piece.
      } // End of the pieces.
      cx += gap; // Moves past the space after the word.
    } // End of the words.
    endLink(); // Finishes a link at the end of the line.
  }; // End of drawLine.

  // Draws a block of text (a paragraph, list item or quote) that can run over pages.
  const drawBlock = (runs: Run[], x: number, width: number, size: number, justify: boolean) => { // Takes the runs, where, the width, the size, and whether to justify.
    const lead = size * 1.45; // The distance from one line to the next.
    const lines = layout(runs, width, size); // Breaks the text into lines.
    lines.forEach((line, i) => { // For each line:
      ensure(lead); // a new page if it will not fit,
      y -= lead; // moves down a line,
      drawLine(page, line, x, y + lead * 0.28, size, width, justify && i < lines.length - 1); // and draws it (the last line of a paragraph is never stretched).
    }); // End of the lines.
  }; // End of drawBlock.

  // The heading area on page one: logo, title, draft note and date.
  if (d.logo) { // If the logo could be read:
    try { // tries to add it (a broken image must not stop the PDF):
      const img = await doc.embedPng(d.logo); // reads the PNG,
      const h = 40; // its height on the page,
      const w = (img.width / img.height) * h; // its width, keeping its shape,
      page.drawImage(img, { x: MARGIN, y: y - h, width: w, height: h }); // draws it at the top left,
      y -= h + 16; // and moves below it.
    } catch { /* No logo: carries on without it. */ } // End of the logo attempt.
  } // End of the logo.
  for (const line of layout([{ text: d.title, bold: true, italic: false, href: null }], TEXT_W, 20)) { // The title, in big bold letters:
    y -= 26; // moves down a line,
    drawLine(page, line, MARGIN, y, 20, TEXT_W, false); // and draws it.
  } // End of the title.
  y -= 6; // A little space.
  page.drawLine({ start: { x: MARGIN, y }, end: { x: PAGE_W - MARGIN, y }, thickness: 1.5, color: BRONZE }); // A bronze rule under the title.
  y -= 6; // A little space.
  if (!d.approved) { // A draft:
    const note = "Draft: CLG is still finalising this document. The final version will replace this one."; // the note's words,
    page.drawRectangle({ x: MARGIN, y: y - 24, width: TEXT_W, height: 22, color: AMBER }); // a pale amber band,
    page.drawText(clean(note), { x: MARGIN + 8, y: y - 17, size: 9.5, font: fonts.bold, color: CHARCOAL }); // with the note in it,
    y -= 30; // and moves below it.
  } // End of the draft note.
  y -= 4; // A little space.
  drawBlock([{ text: `Last updated ${d.updatedOn}.`, bold: false, italic: true, href: null }], MARGIN, TEXT_W, 9, false); // When it was last changed.
  y -= 6; // A little space before the wording.

  // The wording, part by part.
  const lines = d.body.replace(/\r\n?/g, "\n").split("\n"); // The wording, one line at a time (any line ending).
  let i = 0; // The line being read.
  while (i < lines.length) { // Goes through every line:
    const text = lines[i]; // this line.
    if (!text.trim()) { i++; continue; } // A blank line: skip it.
    const heading = text.match(/^(#{1,4})\s+(.*)$/); // A heading ("# Title")?
    if (heading) { // Yes:
      const level = heading[1].length; // how many # marks (1 is the biggest),
      const size = level === 1 ? 15 : level === 2 ? 12.5 : 11; // its size,
      y -= level <= 2 ? 10 : 6; // space above it,
      ensure(size * 1.45 + 11 * 1.45 * 2); // keeps it on the same page as the start of what follows,
      drawBlock(parseInline(heading[2], d.siteUrl, true), MARGIN, TEXT_W, size, false); // draws it in bold,
      y -= 2; // a little space below it,
      i++; continue; // and moves on.
    } // End of the heading case.
    if (/^\s*\|/.test(text)) { // A table (lines starting with "|"):
      const rows: string[] = []; // its rows,
      while (i < lines.length && /^\s*\|/.test(lines[i])) rows.push(lines[i++]); // gathers every table line,
      const body = rows.filter((r) => !/^\s*\|?\s*:?-{2,}/.test(r)).map(cells); // leaves out the "| --- |" line and splits each row into cells,
      const cols = Math.max(...body.map((r) => r.length)); // the number of columns,
      const size = 8.5; // the table's text size,
      const pad = 4; // the space inside each cell,
      const natural = Array.from({ length: cols }, (_, c) => Math.min(220, Math.max(40, ...body.map((r) => fonts.regular.widthOfTextAtSize(clean(r[c] ?? ""), size) + pad * 2)))); // each column's natural width (kept between 40 and 220),
      const total = natural.reduce((a, b) => a + b, 0); // their total,
      const widths = natural.map((n) => (n / total) * TEXT_W); // each column's share of the page width.
      const hasHead = body[0]?.some(Boolean) ?? false; // whether the first row is a heading row with words.
      // Lays out and draws one row; gives back nothing.
      const drawRow = (row: string[], head: boolean) => { // Takes the row's cells and whether it is the heading row.
        const laid = widths.map((w, c) => layout(parseInline(row[c] ?? "", d.siteUrl, head), w - pad * 2, size)); // each cell's lines,
        const lead = size * 1.35; // the line spacing,
        const h = Math.max(...laid.map((l) => l.length), 1) * lead + pad * 2; // the row's height (its tallest cell),
        if (y - h < BOTTOM) { // not enough room:
          page = doc.addPage([PAGE_W, PAGE_H]); y = PAGE_H - MARGIN; // a new page,
          if (!head && hasHead) drawRow(body[0], true); // with the heading row again on top.
        } // End of the page check.
        let x = MARGIN; // the left edge of the first cell.
        widths.forEach((w, c) => { // for each cell:
          page.drawRectangle({ x, y: y - h, width: w, height: h, borderColor: rgb(0.8, 0.8, 0.8), borderWidth: 0.5, color: head ? SAND : undefined }); // its box (sand behind the heading row),
          laid[c].forEach((line, li) => drawLine(page, line, x + pad, y - pad - (li + 1) * lead + lead * 0.28, size, w - pad * 2, false)); // its lines (tables are never justified),
          x += w; // and moves to the next cell.
        }); // End of the cells.
        y -= h; // Moves below the row.
      }; // End of drawRow.
      y -= 4; // A little space above the table.
      body.forEach((r, ri) => { if (ri === 0 && !hasHead) return; drawRow(r, ri === 0); }); // Draws every row (skipping an empty heading row).
      y -= 8; // A little space below the table.
      continue; // Moves on (the loop already moved past the table).
    } // End of the table case.
    if (/^\s*([-*+]|\d+\.)\s+/.test(text)) { // A list item ("- item" or "1. item"):
      let n = 0; // counts numbered items,
      while (i < lines.length && /^\s*([-*+]|\d+\.)\s+/.test(lines[i])) { // for each item in the list:
        const item = lines[i++]; // its line,
        const numbered = /^\s*\d+\.\s+/.test(item); // whether it is numbered,
        n += 1; // counts it,
        const mark = numbered ? `${item.match(/^\s*(\d+)\./)?.[1] ?? n}.` : "\u2022"; // its number (as written) or a bullet,
        const words = item.replace(/^\s*([-*+]|\d+\.)\s+/, "").replace(/^\[[ xX]\]\s+/, ""); // its words (without any tick-box mark),
        const lead = 10 * 1.45; // the line spacing for list text,
        ensure(lead); // a new page first if even one line will not fit, so the mark sits beside the first line,
        const markPage = page; // the page the item starts on,
        const markY = y - lead + lead * 0.28; // where its first line sits,
        drawBlock(parseInline(words, d.siteUrl), MARGIN + 16, TEXT_W - 16, 10, true); // draws the words, indented and justified,
        markPage.drawText(mark, { x: MARGIN + 2, y: markY, size: 10, font: fonts.regular, color: CHARCOAL }); // and the bullet or number beside the first line.
        y -= 2; // a little space between items.
      } // End of the items.
      y -= 4; // A little space after the list.
      continue; // Moves on.
    } // End of the list case.
    if (/^\s*>/.test(text)) { // A quote ("> note"):
      const quoted: string[] = []; // its lines,
      while (i < lines.length && /^\s*>/.test(lines[i])) quoted.push(lines[i++].replace(/^\s*>\s?/, "")); // gathers each quoted line,
      const top = y; // where it starts,
      const startPage = page; // and on which page,
      drawBlock(parseInline(quoted.join(" "), d.siteUrl), MARGIN + 12, TEXT_W - 12, 10, true); // draws it indented and justified,
      if (page === startPage) page.drawRectangle({ x: MARGIN, y, width: 3, height: top - y, color: BRONZE }); // with a bronze bar beside it (when it stays on one page).
      y -= 6; // A little space after it.
      continue; // Moves on.
    } // End of the quote case.
    const para: string[] = []; // A paragraph: its lines,
    while (i < lines.length && lines[i].trim() && !/^(#{1,4}\s|\s*\||\s*([-*+]|\d+\.)\s+|\s*>)/.test(lines[i])) para.push(lines[i++].trim()); // gathers lines until a blank line or another kind of part,
    drawBlock(parseInline(para.join(" "), d.siteUrl), MARGIN, TEXT_W, 10, true); // draws it, justified,
    y -= 6; // and leaves a little space after it.
  } // End of the lines.
  if (!d.body.trim()) drawBlock([{ text: "CLG is finalising this document. Please check back soon, or ask CLG in the Help chat.", bold: false, italic: false, href: null }], MARGIN, TEXT_W, 10, false); // No wording yet: says so.

  // The clickable link areas.
  for (const l of links) { // For each link:
    const annot = doc.context.register(doc.context.obj({ // makes a link area:
      Type: "Annot", // an annotation,
      Subtype: "Link", // of the link kind,
      Rect: [l.x, l.y, l.x + l.w, l.y + l.h], // over the link's words,
      Border: [0, 0, 0], // with no box drawn round it,
      A: { Type: "Action", S: "URI", URI: PDFString.of(l.url) }, // that opens the address.
    })); // End of the link area.
    l.page.node.addAnnot(annot); // Adds it to its page.
  } // End of the links.

  // The footer on every page: the document's name and the page number.
  const pages = doc.getPages(); // Every page.
  pages.forEach((p, n) => { // For each page:
    const left = clean(`CLG Tutoring  |  ${d.title}`); // the words on the left,
    const right = `Page ${n + 1} of ${pages.length}`; // and on the right.
    p.drawLine({ start: { x: MARGIN, y: 44 }, end: { x: PAGE_W - MARGIN, y: 44 }, thickness: 0.5, color: SAND }); // a thin line above the footer,
    p.drawText(left, { x: MARGIN, y: 32, size: 8, font: fonts.regular, color: GREY }); // the left words,
    p.drawText(right, { x: PAGE_W - MARGIN - fonts.regular.widthOfTextAtSize(right, 8), y: 32, size: 8, font: fonts.regular, color: GREY }); // and the page number, lined up on the right.
  }); // End of the pages.
  return doc.save(); // Hands back the PDF's bytes.
} // End of makePolicyPdf.
