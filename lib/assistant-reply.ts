/** Assistant replies are shown as plain text; drop Markdown marks a model may still add. */
export function plainReply(text: string): string {
  return text
    .replace(/^[ \t]*#{1,6}[ \t]+/gm, "")
    .replace(/\*\*(.+?)\*\*/g, "$1")
    .replace(/^[ \t]*\*[ \t]+/gm, "- ")
    // Tables, also ones squeezed onto one line: drop divider runs, start a new
    // line between rows and after a sentence, and show cell borders as dots.
    .replace(/\|?(?:[ \t]*:?-{3,}:?[ \t]*\|)+/g, "\n")
    .replace(/[ \t]*\|[ \t]*\|[ \t]*/g, "\n")
    .replace(/([:.!?])[ \t]*\|[ \t]*/g, "$1\n")
    .replace(/^[ \t]*\|[ \t]*|[ \t]*\|[ \t]*$/gm, "")
    .replace(/[ \t]*\|[ \t]*/g, " · ")
    .replace(/\n[ \t]+/g, "\n")
    .replace(/\n{2,}/g, "\n")
    .trim();
}
