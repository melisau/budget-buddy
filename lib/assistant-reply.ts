/** Assistant replies are shown as plain text; drop Markdown marks a model may still add. */
export function plainReply(text: string): string {
  return text
    .replace(/^[ \t]*#{1,6}[ \t]+/gm, "")
    .replace(/\*\*(.+?)\*\*/g, "$1")
    .replace(/^[ \t]*\|?[ \t:-]*-{3,}[ \t|:-]*(\n|$)/gm, "")
    .replace(/^[ \t]*\*[ \t]+/gm, "- ")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
}
