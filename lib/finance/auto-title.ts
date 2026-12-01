/**
 * The description after a category is picked: the category name, unless the
 * user wrote their own text. `auto` is the last text filled in this way.
 */
export function titleForCategory(title: string, auto: string, label: string) {
  return title.trim() === "" || title === auto ? label : title;
}
